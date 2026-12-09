#!/bin/bash
# =============================================================================
# Script   : 04-root_nginx.sh
# Purpose  : Phase 0 – Install Nginx and deploy WLS proxy configuration.
#            One file per product (80-FMW-Architecture/nginx_as_secure_proxy.md):
#              /etc/nginx/conf.d/oracle-wls.conf        nginx-wls.conf.template
#              /etc/nginx/oracle-wls.d/weblogic_admin.conf, forms.conf, reports.conf
#              /etc/nginx/ihw.d/allow_admin.inc, allow_admin_cmds.inc,
#                                allow_internal.inc   (the only place of ADMIN_IP_RANGE)
#            ##VARIABLE## substitution from environment.conf. Does NOT start
#            Nginx yet – SSL certs must be in place first (05-root_nginx_ssl.sh).
# Call     : ./09-Install/04-root_nginx.sh
#            ./09-Install/04-root_nginx.sh --apply
# Options  : --apply               Install Nginx and write configuration
#            --admin-range <list>  Admin networks for /console, /em and the Reports
#                                  admin web commands ("10.10.10.0/24,10.10.10.50") or
#                                  "any" (no IP restriction) – saved in environment.conf.
#                                  Not set: asked here (not in the interview)
#            --render-only <dir>   Write the rendered file set below <dir> (same
#                                  tree as /etc/nginx), change nothing else, no root
#            --help                Show usage
# Requires : dnf, nginx
# Runs as  : root or oracle with sudo
# Author   : Gunther Pipperr | https://pipperr.de
# License  : Apache 2.0
# Ref      : 09-Install/docs/04-root_nginx.md
# =============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
ENV_CONF="$ROOT_DIR/environment.conf"

LIB="$ROOT_DIR/00-Setup/IHateWeblogic_lib.sh"
if [ ! -f "$LIB" ]; then
    printf "\033[31mERROR\033[0m IHateWeblogic_lib.sh not found: %s\n" "$LIB" >&2
    exit 2
fi
# shellcheck source=../00-Setup/IHateWeblogic_lib.sh
source "$LIB"

check_env_conf "$ENV_CONF" || exit 2
source "$ENV_CONF"
init_log

# =============================================================================
# Arguments
# =============================================================================

APPLY_MODE=0
ARG_ADMIN_RANGE=""
RENDER_DIR=""

_usage() {
    printf "Usage: %s [options]\n\n" "$(basename "$0")"
    printf "  %-22s %s\n" "--apply"               "Install Nginx and deploy proxy configuration"
    printf "  %-22s %s\n" "--admin-range <list>"  "Admin networks (CIDR/IP, comma separated) or \"any\""
    printf "  %-22s %s\n" ""                      "for /console, /em, Reports admin web commands"
    printf "  %-22s %s\n" "--render-only <dir>"   "Write the rendered files below <dir> only (test, review)"
    printf "  %-22s %s\n" "--help"                "Show this help"
    printf "\nNote: Nginx is NOT started after this script.\n"
    printf "      Run 05-root_nginx_ssl.sh to install SSL certs and start Nginx.\n"
    exit 1
}

while [ $# -gt 0 ]; do
    case "$1" in
        --apply)   APPLY_MODE=1; shift ;;
        --admin-range)
            [ -n "${2:-}" ] || { printf "\033[31mERROR\033[0m --admin-range needs a value\n" >&2; _usage; }
            ARG_ADMIN_RANGE="$2"; shift 2 ;;
        --render-only)
            [ -n "${2:-}" ] || { printf "\033[31mERROR\033[0m --render-only needs a directory\n" >&2; _usage; }
            RENDER_DIR="$2"; shift 2 ;;
        --help|-h) _usage ;;
        *)
            printf "\033[31mERROR\033[0m Unknown option: %s\n" "$1" >&2
            _usage
            ;;
    esac
done
if [ -n "$RENDER_DIR" ]; then
    [ "$APPLY_MODE" -eq 1 ] && { printf "\033[31mERROR\033[0m --render-only and --apply exclude each other\n" >&2; exit 2; }
    case "$RENDER_DIR" in /|/etc|/etc/*|/usr*|/var*) printf "\033[31mERROR\033[0m --render-only needs a test directory\n" >&2; exit 2 ;; esac
fi

# =============================================================================
# Root / sudo helpers
# =============================================================================

_can_sudo() { sudo -n true 2>/dev/null; }

_run_root() {
    if [ "$(id -u)" -eq 0 ]; then
        "$@"
    elif _can_sudo; then
        sudo "$@"
    else
        warn "No root/sudo for: $*"
        info "  Run manually: sudo $*"
        return 1
    fi
}

_check_root_access() {
    if [ "$(id -u)" -eq 0 ]; then
        ok "Running as root"
    elif _can_sudo; then
        ok "Running as $(id -un) with sudo"
    else
        fail "Root or sudo access required"
        print_summary; exit 2
    fi
}

# =============================================================================
# Configuration (with defaults)
# =============================================================================

TEMPLATE="$SCRIPT_DIR/nginx-wls.conf.template"
INDEX_TEMPLATE="$SCRIPT_DIR/nginx-index.html.template"
INDEX_DIR="/usr/share/nginx/ihw-html"          # location = / of nginx-wls.conf.template
NGINX_CONF_DIR="/etc/nginx/conf.d"
NGINX_CONF="$NGINX_CONF_DIR/oracle-wls.conf"
NGINX_INC_DIR="/etc/nginx/oracle-wls.d"         # product files, inside the 443 server block
NGINX_IHW_DIR="/etc/nginx/ihw.d"                # allow_*.inc - the only place of the addresses
# private ranges of the class "internal" (nginx_as_secure_proxy.md section 4.2)
INTERNAL_RANGES="127.0.0.0/8 ::1/128 10.0.0.0/8 172.16.0.0/12 192.168.0.0/16 fc00::/7"
NGINX_SSL_DIR="/etc/nginx/ssl"

# Public server name (interview: WLS_SERVER_FQDN) – may differ from the host
# name (cloud host behind a DNS alias); then both names go into server_name
HOST_FQDN="$(hostname -f 2>/dev/null || hostname)"
SERVER_NAME="${WLS_SERVER_FQDN:-$HOST_FQDN}"
NGINX_SERVER_NAMES="$SERVER_NAME"
[ "$HOST_FQDN" != "$SERVER_NAME" ] && NGINX_SERVER_NAMES="$SERVER_NAME $HOST_FQDN"
WLS_FORMS_PORT="${WLS_FORMS_PORT:-9001}"
WLS_REPORTS_PORT="${WLS_REPORTS_PORT:-9002}"
WLS_ADMIN_PORT="${WLS_ADMIN_PORT:-7001}"

# SSL cert paths (will be created by 05-root_nginx_ssl.sh)
SSL_CERT="${NGINX_SSL_DIR}/fullchain.pem"
SSL_KEY="${NGINX_SSL_DIR}/privkey.pem"

# =============================================================================
# Admin network (ADMIN_IP_RANGE) – optional
# =============================================================================
# /console, /em and the Reports admin web commands are limited to the admin
# network – only useful where the admin PCs have their own network. Without
# a clean separation: "any" (no IP restriction for /console + /em; they keep
# their WebLogic login; Reports admin web commands then localhost only).
# Asked here instead of the interview; the answer goes to environment.conf.

# _host_subnets – IPv4 networks of the interface with the default route
_host_subnets() {
    local dev
    dev="$(ip -4 route show default 2>/dev/null | awk '{for(i=1;i<NF;i++) if($i=="dev"){print $(i+1); exit}}')"
    [ -n "$dev" ] || return 0
    ip -o -4 route show scope link dev "$dev" 2>/dev/null | awk '{print $1}' | paste -sd, -
}

# _admin_range_valid <list> – "any" or comma/space separated IPv4/IPv6 [/prefix]
_admin_range_valid() {
    local e
    [ "$1" = "any" ] && return 0
    [ -n "$1" ] || return 1
    for e in ${1//,/ }; do
        printf '%s' "$e" | grep -qE '^([0-9]{1,3}\.){3}[0-9]{1,3}(/[0-9]{1,2})?$|^[0-9A-Fa-f:]+:[0-9A-Fa-f:]*(/[0-9]{1,3})?$' \
            || return 1
    done
}

# _save_admin_range <value> – write ADMIN_IP_RANGE to environment.conf (backup)
_save_admin_range() {
    local f="$ENV_CONF"
    if [ "$APPLY_MODE" -ne 1 ]; then
        info "  Dry-run: --apply writes ADMIN_IP_RANGE=\"$1\" to environment.conf"
        return 0
    fi
    backup_file "$(readlink -f "$f")" > /dev/null 2>&1
    if grep -q '^ADMIN_IP_RANGE=' "$f"; then
        sed -i --follow-symlinks "s|^ADMIN_IP_RANGE=.*|ADMIN_IP_RANGE=\"$1\"|" "$f"
    else
        printf '# Admin networks for /console, /em, Reports admin web commands ("any" = no IP restriction) – 04-root_nginx.sh\nADMIN_IP_RANGE="%s"\n' "$1" \
            >> "$(readlink -f "$f")"
    fi
    ok "environment.conf: ADMIN_IP_RANGE=\"$1\""
}

_ADMIN_PROPOSAL="$(_host_subnets)"
if [ -n "$ARG_ADMIN_RANGE" ]; then
    ADMIN_IP_RANGE="$ARG_ADMIN_RANGE"
    _ADMIN_SAVE=1
elif [ -z "${ADMIN_IP_RANGE:-}" ]; then
    _ADMIN_SAVE=1
    if [ "$APPLY_MODE" -eq 1 ]; then
        readSelection "ADMIN_IP_RANGE not set – who may reach /console, /em and the Reports admin web commands?" 1 \
            "Host network only: ${_ADMIN_PROPOSAL:-(not detected)}" \
            "Own list (admin PCs / admin network, CIDR, comma separated)" \
            "any – no IP restriction (no separate admin network)"
        case "$SELECTION_IDX" in
            1) ADMIN_IP_RANGE="$_ADMIN_PROPOSAL" ;;
            2) printf "  Admin networks (e.g. 10.10.10.0/24,10.10.10.50): " >&2
               read -r ADMIN_IP_RANGE ;;
            3) ADMIN_IP_RANGE="any" ;;
        esac
    else
        ADMIN_IP_RANGE="${_ADMIN_PROPOSAL:-any}"
        info "ADMIN_IP_RANGE not set – preview with \"$ADMIN_IP_RANGE\"; --apply asks (or --admin-range <list>|any)"
    fi
else
    _ADMIN_SAVE=0
fi
ADMIN_IP_RANGE="$(printf '%s' "$ADMIN_IP_RANGE" | tr -s ' ,' ',' | sed 's/^,//; s/,$//')"
if ! _admin_range_valid "$ADMIN_IP_RANGE"; then
    fail "ADMIN_IP_RANGE invalid: \"$ADMIN_IP_RANGE\" – CIDR/IP list (comma separated) or \"any\""
    print_summary; exit 2
fi

# =============================================================================
# Banner
# =============================================================================

printLine
section "Nginx Installation & Configuration – $(date '+%Y-%m-%d %H:%M:%S')"
printf "  %-26s %s\n" "Host:"             "$SERVER_NAME"      | tee -a "${LOG_FILE:-/dev/null}"
printf "  %-26s %s\n" "WLS_FORMS_PORT:"   "$WLS_FORMS_PORT"   | tee -a "${LOG_FILE:-/dev/null}"
printf "  %-26s %s\n" "WLS_REPORTS_PORT:" "$WLS_REPORTS_PORT" | tee -a "${LOG_FILE:-/dev/null}"
printf "  %-26s %s\n" "WLS_ADMIN_PORT:"   "$WLS_ADMIN_PORT"   | tee -a "${LOG_FILE:-/dev/null}"
printf "  %-26s %s\n" "ADMIN_IP_RANGE:"   "$ADMIN_IP_RANGE"   | tee -a "${LOG_FILE:-/dev/null}"
printf "  %-26s %s\n" "Target config:"    "$NGINX_CONF"       | tee -a "${LOG_FILE:-/dev/null}"
[ "$APPLY_MODE" -eq 1 ] && \
    printf "  %-26s %s\n" "Mode:" "APPLY (will install and configure)" \
        | tee -a "${LOG_FILE:-/dev/null}"
printLine

if [ -n "$RENDER_DIR" ]; then
    info "Render only: files go below $RENDER_DIR, nothing else is changed"
else
    _check_root_access
fi

if [ -z "${WLS_SERVER_FQDN:-}" ]; then
    warn "WLS_SERVER_FQDN not set – server_name falls back to the host name $HOST_FQDN"
    info "  Users / certificate use another name (cloud, DNS alias)? Set the public name:"
    info "  09-Install/01-setup-interview.sh --apply (Block 3), then re-run this script"
elif [ "$HOST_FQDN" != "$SERVER_NAME" ]; then
    info "Public name $SERVER_NAME differs from the host name $HOST_FQDN (cloud / DNS alias)"
    info "  server_name: both names; the certificate must contain $SERVER_NAME"
fi

[ "$_ADMIN_SAVE" -eq 1 ] && [ -z "$RENDER_DIR" ] && _save_admin_range "$ADMIN_IP_RANGE"
if [ "$ADMIN_IP_RANGE" = "any" ]; then
    warn "ADMIN_IP_RANGE=any – /console and /em reachable from every network (WebLogic login only)"
    info "  Reports admin web commands (showjobs, killjobid, stopserver …) stay localhost only"
    info "  Narrow later: $0 --apply --admin-range 10.10.10.0/24"
fi

# =============================================================================
# 1. Template
# =============================================================================

section "Configuration Template"

if [ ! -f "$TEMPLATE" ]; then
    fail "Template not found: $TEMPLATE"
    info "  Expected: $SCRIPT_DIR/nginx-wls.conf.template"
    print_summary; exit 2
fi
ok "Template found: $TEMPLATE"

# Show which variables will be substituted
printf "\n  Substitutions:\n" | tee -a "${LOG_FILE:-/dev/null}"
printf "  %-28s → %s\n" "##SERVER_NAME##"        "$NGINX_SERVER_NAMES" | tee -a "${LOG_FILE:-/dev/null}"
printf "  %-28s → %s\n" "##WLS_FORMS_PORT##"     "$WLS_FORMS_PORT"   | tee -a "${LOG_FILE:-/dev/null}"
printf "  %-28s → %s\n" "##WLS_REPORTS_PORT##"   "$WLS_REPORTS_PORT" | tee -a "${LOG_FILE:-/dev/null}"
printf "  %-28s → %s\n" "##WLS_ADMIN_PORT##"     "$WLS_ADMIN_PORT"   | tee -a "${LOG_FILE:-/dev/null}"
printf "  %-28s → %s\n" "##SSL_CERT##"           "$SSL_CERT"         | tee -a "${LOG_FILE:-/dev/null}"
printf "  %-28s → %s\n" "##SSL_KEY##"            "$SSL_KEY"          | tee -a "${LOG_FILE:-/dev/null}"
printf "  %-28s → %s\n" "ADMIN_IP_RANGE"         "$ADMIN_IP_RANGE -> $NGINX_IHW_DIR/allow_*.inc (any = no IP restriction for /console, /em)" \
    | tee -a "${LOG_FILE:-/dev/null}"

# Check for unset ##PARA## (SERVER_NAME must be a valid FQDN)
if ! printf "%s" "$SERVER_NAME" | grep -qE '\.' ; then
    warn "SERVER_NAME '$SERVER_NAME' is not an FQDN (no dot) – Nginx config may not match requests"
    info "  Set WLS_SERVER_FQDN=<fqdn> in environment.conf (e.g. orafusion01.pipperr.local)"
fi

# =============================================================================
# 2. Nginx Installation
# =============================================================================

section "Nginx Installation"

if [ -n "$RENDER_DIR" ]; then
    info "Render only: installation, service and SSL checks skipped"
elif command -v nginx > /dev/null 2>&1; then
    NGINX_VERSION="$(nginx -v 2>&1 | head -1)"
    ok "Nginx installed: $NGINX_VERSION"
else
    fail "Nginx not installed"
    if [ "$APPLY_MODE" -eq 1 ]; then
        if askYesNo "Install nginx via dnf?" "y"; then
            _run_root dnf install -y nginx
            if command -v nginx > /dev/null 2>&1; then
                ok "Nginx installed: $(nginx -v 2>&1 | head -1)"
            else
                fail "Nginx installation failed"
                print_summary; exit 2
            fi
        else
            fail "Nginx is required – aborting"
            print_summary; exit 2
        fi
    else
        info "Install: dnf install -y nginx"
    fi
fi

# Enable nginx service (autostart), but do NOT start yet (SSL certs not in place)
if [ -n "$RENDER_DIR" ]; then
    :
elif systemctl is-enabled nginx > /dev/null 2>&1; then
    ok "Nginx service enabled (autostart)"
else
    warn "Nginx service not enabled for autostart"
    if [ "$APPLY_MODE" -eq 1 ]; then
        _run_root systemctl enable nginx && ok "Nginx service enabled"
    else
        info "Enable: systemctl enable nginx"
    fi
fi

# =============================================================================
# 3. SSL directory
# =============================================================================

section "SSL Directory"

if [ -n "$RENDER_DIR" ]; then
    :
elif [ -d "$NGINX_SSL_DIR" ]; then
    ok "SSL directory exists: $NGINX_SSL_DIR"
else
    warn "SSL directory missing: $NGINX_SSL_DIR"
    if [ "$APPLY_MODE" -eq 1 ]; then
        _run_root mkdir -p "$NGINX_SSL_DIR"
        _run_root chmod 700 "$NGINX_SSL_DIR"
        ok "SSL directory created: $NGINX_SSL_DIR"
    else
        info "Will be created: $NGINX_SSL_DIR"
    fi
fi

# Warn if cert files don't exist yet (expected – 05-root_nginx_ssl.sh places them).
# /etc/nginx/ssl is root-only (700) - test as root, else "as oracle with sudo"
# always reported "not in place" and skipped nginx -t (2026-10-23)
_certs_ok() { _run_root test -f "$SSL_CERT" 2>/dev/null && _run_root test -f "$SSL_KEY" 2>/dev/null; }
if [ -n "$RENDER_DIR" ]; then
    :
elif _certs_ok; then
    ok "SSL certificate found: $SSL_CERT"
    ok "SSL key found: $SSL_KEY"
else
    info "SSL certificate not yet in place (will be deployed by 05-root_nginx_ssl.sh)"
    info "  Expected cert: $SSL_CERT"
    info "  Expected key:  $SSL_KEY"
fi

# =============================================================================
# 4. Generate and deploy configuration
# =============================================================================

section "Nginx Configuration"

# One file per product + the address snippets (80-FMW-Architecture/nginx_as_secure_proxy.md
# section 5.2). Everything is rendered into a stage directory first; --apply
# deploys the whole set, checks it with "nginx -t" and restores every file of
# this run if the check fails.

COMPONENTS="${INSTALL_COMPONENTS:-FORMS_AND_REPORTS}"

# Existing configuration: one-file layout of the library before 2026-12-09?
if [ -f "$NGINX_CONF" ]; then
    ok "Existing config found: $NGINX_CONF"
    grep -E "server_name|upstream|proxy_pass|ssl_certificate" "$NGINX_CONF" 2>/dev/null \
        | head -10 | while IFS= read -r line; do info "  $line"; done
    if grep -qE '^[[:space:]]*location[[:space:]]+/console' "$NGINX_CONF" 2>/dev/null; then
        info "One-file layout found (/console in oracle-wls.conf) – --apply moves the product"
        info "  locations to $NGINX_INC_DIR/ and the addresses to $NGINX_IHW_DIR/"
    fi
fi

STAGE="$(mktemp -d /tmp/nginx-wls-XXXXXX)"
mkdir -p "$STAGE/conf.d" "$STAGE/oracle-wls.d" "$STAGE/ihw.d"

# target path -> stage path, in deploy order (snippets first, main file last)
DEPLOY_TARGETS=()
DEPLOY_STAGED=()
_stage_add() { DEPLOY_TARGETS+=("$1"); DEPLOY_STAGED+=("$2"); }

# _render_tpl TEMPLATE OUT – the ##VARIABLE## substitution of this script
_render_tpl() {
    sed -e "s|##SERVER_NAME##|${NGINX_SERVER_NAMES}|g" \
        -e "s|##WLS_FORMS_PORT##|${WLS_FORMS_PORT}|g" \
        -e "s|##WLS_REPORTS_PORT##|${WLS_REPORTS_PORT}|g" \
        -e "s|##WLS_ADMIN_PORT##|${WLS_ADMIN_PORT}|g" \
        -e "s|##SSL_CERT##|${SSL_CERT}|g" \
        -e "s|##SSL_KEY##|${SSL_KEY}|g" \
        "$1" > "$2"
}

# _write_allow_inc KIND OUT – address snippet, the only place of ADMIN_IP_RANGE
#   admin       /console, /em: admin networks + deny all; "any" = allow all
#   admin_cmds  Reports admin web commands: 127.0.0.1 + admin networks + deny all;
#               "any" = 127.0.0.1 only (these commands are never open)
#   internal    class internal: loopback, private ranges, admin networks + deny all
_write_allow_inc() {
    local kind="$1" out="$2" net
    {
        printf '# %s – generated by 09-Install/04-root_nginx.sh (no date: unchanged input = unchanged file)\n' "$(basename "$out")"
        printf '# Source: ADMIN_IP_RANGE="%s" (environment.conf). Do not edit by hand:\n' "$ADMIN_IP_RANGE"
        printf '# re-run 04-root_nginx.sh --apply [--admin-range <list>|any].\n'
        printf '# Concept: 80-FMW-Architecture/nginx_as_secure_proxy.md section 5.2\n'
        case "$kind" in
            admin)
                printf '# Used by /console, /em (oracle-wls.d/weblogic_admin.conf)\n'
                if [ "$ADMIN_IP_RANGE" = "any" ]; then
                    printf 'allow all;    # ADMIN_IP_RANGE=any – WebLogic login only\n'
                else
                    for net in ${ADMIN_IP_RANGE//,/ }; do printf 'allow %s;\n' "$net"; done
                    printf 'deny  all;\n'
                fi ;;
            admin_cmds)
                printf '# Used by the Reports admin web commands (oracle-wls.d/reports.conf)\n'
                printf 'allow 127.0.0.1;\n'
                if [ "$ADMIN_IP_RANGE" != "any" ]; then
                    for net in ${ADMIN_IP_RANGE//,/ }; do printf 'allow %s;\n' "$net"; done
                fi
                printf 'deny  all;\n' ;;
            internal)
                printf '# Class internal: loopback, private ranges, admin networks (e.g. /ords/_/)\n'
                for net in $INTERNAL_RANGES; do printf 'allow %s;\n' "$net"; done
                if [ "$ADMIN_IP_RANGE" != "any" ]; then
                    for net in ${ADMIN_IP_RANGE//,/ }; do printf 'allow %s;\n' "$net"; done
                fi
                printf 'deny  all;\n' ;;
        esac
    } > "$out"
}

_write_allow_inc admin      "$STAGE/ihw.d/allow_admin.inc"
_write_allow_inc admin_cmds "$STAGE/ihw.d/allow_admin_cmds.inc"
_write_allow_inc internal   "$STAGE/ihw.d/allow_internal.inc"
_stage_add "$NGINX_IHW_DIR/allow_admin.inc"      "$STAGE/ihw.d/allow_admin.inc"
_stage_add "$NGINX_IHW_DIR/allow_admin_cmds.inc" "$STAGE/ihw.d/allow_admin_cmds.inc"
_stage_add "$NGINX_IHW_DIR/allow_internal.inc"   "$STAGE/ihw.d/allow_internal.inc"
ok "Address snippets: allow_admin.inc, allow_admin_cmds.inc, allow_internal.inc (ADMIN_IP_RANGE=$ADMIN_IP_RANGE)"

# Product files – only for installed components; the rest is removed on --apply
OBSOLETE=()
_product() {   # _product NAME WANTED(true|false)
    local name="$1" wanted="$2" tpl="$SCRIPT_DIR/nginx-$1.conf.template"
    if [ "$wanted" = "true" ]; then
        if [ ! -f "$tpl" ]; then
            fail "Template not found: $tpl"; return 1
        fi
        _render_tpl "$tpl" "$STAGE/oracle-wls.d/$name.conf"
        _stage_add "$NGINX_INC_DIR/$name.conf" "$STAGE/oracle-wls.d/$name.conf"
        ok "Product file: $NGINX_INC_DIR/$name.conf"
    else
        OBSOLETE+=("$NGINX_INC_DIR/$name.conf")
        info "Product file $name.conf not needed (INSTALL_COMPONENTS=$COMPONENTS)"
    fi
}
_product weblogic_admin true
case "$COMPONENTS" in
    REPORTS_ONLY) _product forms false; _product reports true ;;
    FORMS_ONLY)   _product forms true;  _product reports false ;;
    *)            _product forms true;  _product reports true ;;
esac

# Optional Forms client bundle location (docs/40-forms_client_distribution.md):
# keep the marked block of forms.conf only with FORMS_CLIENT_DIST=true
if [ -f "$STAGE/oracle-wls.d/forms.conf" ]; then
    if [ "${FORMS_CLIENT_DIST:-false}" = "true" ]; then
        _fc_path="${FORMS_CLIENT_URL_PATH:-/formsWeb}"; _fc_path="${_fc_path%/}"
        _fc_dir="${FORMS_CLIENT_DIR:-/srv/formsWeb}";   _fc_dir="${_fc_dir%/}"
        sed -i -e '/#@FORMS_CLIENT_\(BEGIN\|END\)@/d' \
               -e "s|##FORMS_CLIENT_URL_PATH##|${_fc_path}|g" \
               -e "s|##FORMS_CLIENT_DIR##|${_fc_dir}|g" "$STAGE/oracle-wls.d/forms.conf"
        ok "Forms client bundle: location ${_fc_path}/ -> ${_fc_dir}/"
        [ -d "$_fc_dir" ] || warn "FORMS_CLIENT_DIR $_fc_dir does not exist yet (03-root_user_oracle.sh --apply)"
        unset _fc_path _fc_dir
    else
        sed -i '/#@FORMS_CLIENT_BEGIN@/,/#@FORMS_CLIENT_END@/d' "$STAGE/oracle-wls.d/forms.conf"
        info "Forms client bundle location not configured (FORMS_CLIENT_DIST != true)"
    fi
fi

# Main file last: it includes the product files
_render_tpl "$TEMPLATE" "$STAGE/conf.d/oracle-wls.conf"
_stage_add "$NGINX_CONF" "$STAGE/conf.d/oracle-wls.conf"

# Check no ##PARA## placeholders remain (comment lines are ignored – the
# template headers document the ##PARA## syntax)
REMAINING="$(cat "${DEPLOY_STAGED[@]}" | grep -v '^[[:space:]]*#' | grep -c '##[A-Z_]*##')"
if [ "$REMAINING" -gt 0 ]; then
    warn "Unreplaced placeholders in generated config:"
    cat "${DEPLOY_STAGED[@]}" | grep -v '^[[:space:]]*#' | grep -o '##[A-Z_]*##' | sort -u \
        | while IFS= read -r p; do warn "  $p"; done
else
    ok "All ##PARA## placeholders substituted"
fi

printf "\n  Generated files:\n" | tee -a "${LOG_FILE:-/dev/null}"
for _i in "${!DEPLOY_TARGETS[@]}"; do
    if [ -n "$RENDER_DIR" ]; then _st="render"
    elif ! _run_root test -f "${DEPLOY_TARGETS[$_i]}" 2>/dev/null; then _st="new"
    elif ! _run_root cmp -s "${DEPLOY_STAGED[$_i]}" "${DEPLOY_TARGETS[$_i]}" 2>/dev/null; then _st="changed"
    else _st="same"; fi
    printf "  %-48s %4s lines  %s\n" "${DEPLOY_TARGETS[$_i]}" "$(wc -l < "${DEPLOY_STAGED[$_i]}")" "$_st" \
        | tee -a "${LOG_FILE:-/dev/null}"
done
for _f in "${OBSOLETE[@]}"; do
    [ -f "$_f" ] && printf "  %-48s %s\n" "$_f" "remove (not installed)" | tee -a "${LOG_FILE:-/dev/null}"
done
printf "\n  %s:\n" "allow_admin.inc" | tee -a "${LOG_FILE:-/dev/null}"
grep -v '^#' "$STAGE/ihw.d/allow_admin.inc" | while IFS= read -r line; do
    printf "    %s\n" "$line" | tee -a "${LOG_FILE:-/dev/null}"
done
unset _i _st _f

# --render-only: copy the set and stop here (no root, nothing else changed)
if [ -n "$RENDER_DIR" ]; then
    mkdir -p "$RENDER_DIR" || { fail "Cannot create $RENDER_DIR"; rm -rf "$STAGE"; print_summary; exit 2; }
    for _i in "${!DEPLOY_TARGETS[@]}"; do
        _dst="$RENDER_DIR${DEPLOY_TARGETS[$_i]}"
        mkdir -p "$(dirname "$_dst")" && cp "${DEPLOY_STAGED[$_i]}" "$_dst"
    done
    ok "Rendered below $RENDER_DIR (tree of /etc/nginx)"
    unset _i _dst
    rm -rf "$STAGE"
    printLine
    print_summary
    exit "$EXIT_CODE"
fi

if [ "$APPLY_MODE" -eq 1 ]; then
    if askYesNo "Deploy the generated files (${#DEPLOY_TARGETS[@]})?" "y"; then
        _ts="$(date +%Y%m%d_%H%M%S)"
        _done_t=(); _done_b=()          # deployed target -> its backup ("NEW" = did not exist)
        _deploy_ok=true
        _run_root mkdir -p "$NGINX_INC_DIR" "$NGINX_IHW_DIR" \
            && _run_root chmod 755 "$NGINX_INC_DIR" "$NGINX_IHW_DIR" || _deploy_ok=false

        # _bak_name TARGET – backup next to the file; in the include directories a
        # dot file, so no "*.conf" / "*.inc" glob loads it
        _bak_name() {
            case "$1" in
                "$NGINX_CONF") printf '%s.bak_%s' "$1" "$_ts" ;;
                *)             printf '%s/.%s.bak_%s' "$(dirname "$1")" "$(basename "$1")" "$_ts" ;;
            esac
        }

        for _i in "${!DEPLOY_TARGETS[@]}"; do
            $_deploy_ok || break
            _t="${DEPLOY_TARGETS[$_i]}"; _s="${DEPLOY_STAGED[$_i]}"
            if _run_root cmp -s "$_s" "$_t" 2>/dev/null; then
                continue                                    # unchanged
            fi
            if _run_root test -f "$_t" 2>/dev/null; then
                _b="$(_bak_name "$_t")"
                if ! _run_root cp -p "$_t" "$_b"; then
                    fail "Backup of $_t failed – stop"; _deploy_ok=false; break
                fi
                ok "Backup created: $_b"
            else
                _b="NEW"
            fi
            if _run_root install -m 644 "$_s" "$_t"; then
                _done_t+=("$_t"); _done_b+=("$_b")
                ok "Deployed: $_t"
            else
                fail "Cannot write $_t"; _deploy_ok=false
            fi
        done
        # product files of components that are not installed
        if $_deploy_ok; then
            for _t in "${OBSOLETE[@]}"; do
                _run_root test -f "$_t" 2>/dev/null || continue
                _b="$(_bak_name "$_t")"
                if _run_root mv "$_t" "$_b"; then
                    _done_t+=("$_t"); _done_b+=("MOVED:$_b"); ok "Removed (backup $_b): $_t"
                fi
            done
        fi

        # _restore_all – undo every file of this run
        _restore_all() {
            local k
            for k in "${!_done_t[@]}"; do
                case "${_done_b[$k]}" in
                    NEW)     _run_root rm -f "${_done_t[$k]}" ;;
                    MOVED:*) _run_root mv "${_done_b[$k]#MOVED:}" "${_done_t[$k]}" ;;
                    *)       _run_root cp -p "${_done_b[$k]}" "${_done_t[$k]}" ;;
                esac
            done
            warn "Previous configuration restored (${#_done_t[@]} file(s)) – Nginx unchanged"
        }

        if ! $_deploy_ok; then
            [ "${#_done_t[@]}" -gt 0 ] && _restore_all
        elif [ "${#_done_t[@]}" -eq 0 ]; then
            ok "All files up to date – nothing deployed"
        elif _certs_ok; then
            # Validate syntax, reload a running Nginx; a broken set is rolled back at once
            if _run_root nginx -t 2>/dev/null; then
                ok "Nginx config syntax valid (nginx -t)"
                if _run_root systemctl is-active --quiet nginx; then
                    _run_root systemctl reload nginx && ok "Nginx reloaded – new configuration active" \
                        || fail "systemctl reload nginx failed"
                else
                    info "Nginx not running – start it: sudo systemctl start nginx"
                fi
            else
                fail "Nginx config syntax error: $(_run_root nginx -t 2>&1 | grep -m1 emerg)"
                _restore_all
            fi
        else
            info "Skipping nginx -t (SSL certs not yet in place)"
            info "  Full validation after 05-root_nginx_ssl.sh deploys the certificates"
        fi
        unset _ts _i _t _s _b _deploy_ok _done_t _done_b
    fi
else
    info "Run with --apply to deploy these files"
    info "  Review them first: $0 --render-only /tmp/nginx-review"
fi

rm -rf "$STAGE"

# =============================================================================
# 4b. Start page https://<host>/ (index.html, own directory)
# =============================================================================
# Links only to what is installed: /formsWeb/ (FORMS_CLIENT_DIST=true) and
# /ords/ (an ORDS include of 12-APEX-Ords in /etc/nginx/oracle-wls.d/).
section "Start page"
if [ ! -f "$INDEX_TEMPLATE" ]; then
    info "No $INDEX_TEMPLATE – start page skipped"
else
    _idx_tmp="$(mktemp /tmp/nginx-index-XXXXXX.html)"
    _app="$(printf '%s' "${FORMS_CLIENT_APP_NAME:-Oracle Forms}" | sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g; s/"/\&quot;/g' | sed 's/[\\&|]/\\&/g')"
    _fw="${FORMS_CLIENT_URL_PATH:-/formsWeb}"; _fw="${_fw%/}/"
    sed -e "s|@@SERVER_NAME@@|${SERVER_NAME}|g" -e "s|@@APP_NAME@@|${_app}|g" \
        -e "s|@@FORMSWEB_URL@@|${_fw}|g" -e "s|@@GENERATED@@|$(date '+%Y-%m-%d')|g" \
        "$INDEX_TEMPLATE" > "$_idx_tmp"
    if [ "${FORMS_CLIENT_DIST:-false}" = "true" ] && [ "${INSTALL_COMPONENTS:-FORMS_AND_REPORTS}" != "REPORTS_ONLY" ]; then
        sed -i '/<!--@FORMSWEB_\(BEGIN\|END\)@-->/d' "$_idx_tmp"; ok "Start page: link to ${_fw} (Forms client)"
    else
        sed -i '/<!--@FORMSWEB_BEGIN@-->/,/<!--@FORMSWEB_END@-->/d' "$_idx_tmp"
    fi
    if ls /etc/nginx/oracle-wls.d/ords*.conf >/dev/null 2>&1; then
        sed -i '/<!--@APEX_\(BEGIN\|END\)@-->/d' "$_idx_tmp"; ok "Start page: link to /ords/ (APEX)"
    else
        sed -i '/<!--@APEX_BEGIN@-->/,/<!--@APEX_END@-->/d' "$_idx_tmp"
    fi
    # unchanged apart from the date? then leave it (no root call, no new date)
    if _run_root test -f "$INDEX_DIR/index.html" 2>/dev/null \
       && [ "$(sed '/Stand /d' "$_idx_tmp")" = "$(_run_root cat "$INDEX_DIR/index.html" 2>/dev/null | sed '/Stand /d')" ]; then
        ok "Start page up to date: $INDEX_DIR/index.html"
    elif [ "$APPLY_MODE" -eq 1 ]; then
        _run_root install -d -m 755 "$INDEX_DIR" \
            && _run_root install -m 644 "$_idx_tmp" "$INDEX_DIR/index.html" \
            && ok "Start page written: $INDEX_DIR/index.html (https://${SERVER_NAME}/)"
    else
        info "Dry-run: would write $INDEX_DIR/index.html (https://${SERVER_NAME}/)"
    fi
    rm -f "$_idx_tmp"; unset _idx_tmp _app _fw
fi

# =============================================================================
# 5. Default nginx.conf check
# =============================================================================

section "Default Nginx Config"

NGINX_DEFAULT="/etc/nginx/nginx.conf"
if [ -f "$NGINX_DEFAULT" ]; then
    # Check it includes conf.d (standard OL9 nginx package does this)
    if grep -q "conf\.d" "$NGINX_DEFAULT" 2>/dev/null; then
        ok "nginx.conf includes conf.d/ directory"
    else
        warn "nginx.conf does not include conf.d/ – oracle-wls.conf will not be loaded"
        info "  Add to nginx.conf http{} block:"
        info '  include /etc/nginx/conf.d/*.conf;'
    fi

    # server_tokens (2026-12-07): the template sets "server_tokens off;" in the http
    # context of conf.d/oracle-wls.conf - a second line on http level elsewhere
    # makes "nginx -t" fail (duplicate directive)
    _st_other="$(grep -lE '^[[:space:]]*server_tokens[[:space:]]' "$NGINX_DEFAULT" /etc/nginx/conf.d/*.conf 2>/dev/null | grep -v '/oracle-wls\.conf$' | paste -sd' ' -)"
    if [ -n "$_st_other" ]; then
        warn "server_tokens also set in: $_st_other"
        info "  The template sets it in oracle-wls.conf (http context) - keep only one line,"
        info "  else 'nginx -t' reports: \"server_tokens\" directive is duplicate"
    elif grep -qE '^[[:space:]]*server_tokens[[:space:]]+off' /etc/nginx/conf.d/oracle-wls.conf 2>/dev/null; then
        ok "server_tokens off - Nginx does not show its version (Server header, error pages)"
    else
        warn "server_tokens not off - Nginx shows its version in the Server header and on error pages"
        info "  Installed oracle-wls.conf is older than the template (2026-12-07): re-run with --apply"
    fi
    unset _st_other

    # Check for conflicting default server block (OL9 nginx ships a default server)
    if [ -f "/etc/nginx/conf.d/default.conf" ]; then
        warn "Default server config exists: /etc/nginx/conf.d/default.conf"
        info "  This may conflict with oracle-wls.conf on port 80"
        if [ "$APPLY_MODE" -eq 1 ]; then
            if askYesNo "Rename default.conf to default.conf.disabled?" "y"; then
                _run_root mv /etc/nginx/conf.d/default.conf \
                             /etc/nginx/conf.d/default.conf.disabled
                ok "default.conf disabled"
            fi
        fi
    else
        ok "No conflicting default.conf found"
    fi
fi

# =============================================================================
# Summary
# =============================================================================

printLine
if [ "$CNT_FAIL" -eq 0 ]; then
    info "Nginx configuration ready."
    info "Next step: ./09-Install/05-root_nginx_ssl.sh --apply"
    info "  → copies SSL certificate, validates config, starts Nginx"
else
    info "Fix reported issues and re-run with --apply"
fi

print_summary
exit "$EXIT_CODE"
