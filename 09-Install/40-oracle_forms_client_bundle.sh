#!/bin/bash
# =============================================================================
# Script   : 40-oracle_forms_client_bundle.sh
# Purpose  : Build the Forms client bundle that Nginx serves under
#            FORMS_CLIENT_URL_PATH from FORMS_CLIENT_DIR (concept
#            docs/40-forms_client_distribution.md):
#              - Windows Java runtime: jlink from the jmods of the client JDK
#                (MOS patch, platform CLIENT_JDK_PLATFORM, downloaded by
#                04-oracle_pre_download.sh into client/jdk/<nr>/) or the full JDK
#              - CA of the Nginx TLS certificate inside the runtime's cacerts
#              - frmsal.jar of THIS Forms server, JACOB x64 DLL
#              - manifest.json (versions, sizes, SHA-256, start parameters)
#            Files carry their version in the name; the new manifest.json is
#            moved into place last (atomic switch), the previous one stays as
#            manifest.prev.json (rollback).
# Call     : ./09-Install/40-oracle_forms_client_bundle.sh
#            ./09-Install/40-oracle_forms_client_bundle.sh --apply [--force]
#            ./09-Install/40-oracle_forms_client_bundle.sh --apply --rollback
# Options  : (none)      Read-only: sources, current bundle, planned actions
#            --apply     Build when a source changed
#            --force     With --apply: rebuild every component
#            --rollback  With --apply: make manifest.prev.json current again
#            --help      Show usage
# Runs as  : oracle
# Requires : FORMS_CLIENT_DIST=true (Forms installs), FORMS_CLIENT_DIR (03-),
#            client JDK in the patch storage (04- --apply --mos), JDK_HOME
#            with jlink/keytool, unzip, zip, sha256sum, python3
# Author   : Gunther Pipperr | https://pipperr.de
# License  : Apache 2.0
# Ref      : 09-Install/docs/40-forms_client_distribution.md (§10)
#            80-FMW-Architecture/java_jlink_forms_env.md
# =============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
LIB="$ROOT_DIR/00-Setup/IHateWeblogic_lib.sh"
ENV_CONF="$ROOT_DIR/environment.conf"
SW_CONF="$SCRIPT_DIR/oracle_software_version.conf"
TEMPLATE_DIR="$SCRIPT_DIR/client_templates"

# --- Source library -----------------------------------------------------------
if [ ! -f "$LIB" ]; then
    printf "\033[31mFATAL\033[0m: Library not found: %s\n" "$LIB" >&2; exit 2
fi
# shellcheck source=../00-Setup/IHateWeblogic_lib.sh
source "$LIB"
# shellcheck source=../06-FormsDiag/forms_lib.sh
source "$ROOT_DIR/06-FormsDiag/forms_lib.sh"   # frm_find_files, frm_sections, frm_cfg_get

check_env_conf "$ENV_CONF" || exit 2
# shellcheck source=../environment.conf
source "$ENV_CONF"
# shellcheck source=./oracle_software_version.conf
[ -f "$SW_CONF" ] && source "$SW_CONF"

init_log

# =============================================================================
# Arguments
# =============================================================================
APPLY=false
FORCE=false
ROLLBACK=false

_usage() {
    printf "Usage: %s [--apply] [--force] [--rollback] [--help]\n\n" "$(basename "$0")"
    printf "  %-12s %s\n" "(none)"     "Read-only: sources, current bundle, planned actions"
    printf "  %-12s %s\n" "--apply"    "Build the bundle when a source changed"
    printf "  %-12s %s\n" "--force"    "With --apply: rebuild every component"
    printf "  %-12s %s\n" "--rollback" "With --apply: make manifest.prev.json current again"
    printf "\nRef: 09-Install/docs/40-forms_client_distribution.md\n"
    exit 0
}

for _arg in "$@"; do
    case "$_arg" in
        --apply)    APPLY=true ;;
        --force)    FORCE=true ;;
        --rollback) ROLLBACK=true ;;
        --help|-h)  _usage ;;
        *) printf "\033[31mERROR\033[0m Unknown option: %s\n" "$_arg" >&2; exit 2 ;;
    esac
done
unset _arg

# =============================================================================
# Settings
# =============================================================================
CLIENT_DIR="${FORMS_CLIENT_DIR:-/srv/formsWeb}"; CLIENT_DIR="${CLIENT_DIR%/}"
URL_PATH="${FORMS_CLIENT_URL_PATH:-/formsWeb}";  URL_PATH="${URL_PATH%/}"
BASE_URL="${FORMS_CLIENT_BASE_URL:-https://${WLS_SERVER_FQDN:-$(_get_hostname)}}"; BASE_URL="${BASE_URL%/}"
RUNTIME_MODE="${FORMS_CLIENT_RUNTIME:-jlink}"
CJ_NR="${CLIENT_JDK_PATCH_NR:-${JDK_PATCH_NR:-}}"
CJ_DIR="$PATCH_STORAGE/client/jdk/$CJ_NR"
# Module list – java_jlink_forms_env.md §3 (Windows modules included)
# java.sql since 2026-11-24: older JavaBeans / PJCs reference it (customer jars)
JLINK_MODULES="${FORMS_CLIENT_JLINK_MODULES:-java.base,java.desktop,java.management,java.net.http,jdk.jsobject,java.logging,java.naming,java.xml,java.prefs,java.sql,jdk.crypto.ec,jdk.crypto.mscapi,jdk.charsets,jdk.localedata,jdk.unsupported,jdk.zipfs,jdk.accessibility}"
# Further directories with client jars of archive= (colon separated); default
# only $ORACLE_HOME/forms/java (where /forms/java/ of formsweb.cfg points)
EXTRA_JAR_DIRS="${FORMS_CLIENT_EXTRA_JAR_DIRS:-}"
# JDK whose jlink / jdeps link the client runtime - jlink reads only jmods of
# its OWN feature release (jlink 21 refuses JDK 25 jmods, tested 2026-11-24):
# client JDK 25 -> FORMS_CLIENT_JLINK_HOME=/u01/app/oracle/java/jdk-25
JLINK_HOME="${FORMS_CLIENT_JLINK_HOME:-$JDK_HOME}"
# Locales of jdk.localedata kept in the image (java_jlink_forms_env.md §3.1):
# "de,en" = de_DE/AT/CH + en formats, -10 MB; "*" = all locales (old behaviour)
JLINK_LOCALES="${FORMS_CLIENT_JLINK_LOCALES:-de,en}"
# Build options that change the image - part of the fingerprint (rebuild on change):
# modules uncompressed (zip-0), the download ZIP compresses them better than
# jimage zip-6 does (45.6 -> 28.2 MB with de,en, measured 2026-11-24)
JLINK_OPTS_ID="v2|zip-0|locales=${JLINK_LOCALES}|no-lib"
# JVM options for the FSAL start on the client (manifest start.javaOptions, placed
# before -jar by FormsWeb-Setup.ps1 1.0.3+), e.g. "-Djava.net.useSystemProxies=true"
# for clients behind a proxy (Oracle FSAL brief 12.2.1.19, "Running Through a Proxy
# Server"). Space separated, only -D / -X options, no values with blanks, never a
# password (the manifest is public) - see 80-FMW-Architecture/forms_fsal.md
JAVA_OPTS="${FORMS_CLIENT_JAVA_OPTIONS:-}"
CA_ALIAS="ihw-forms-ca"
MANIFEST="$CLIENT_DIR/manifest.json"
MANIFEST_PREV="$CLIENT_DIR/manifest.prev.json"

_sha() { sha256sum "$1" 2>/dev/null | cut -d' ' -f1; }
_size() { stat -c %s "$1" 2>/dev/null; }

# _mf_get <manifest> <component> <key> – value from a manifest (empty if none)
_mf_get() {
    [ -f "$1" ] || return 0
    python3 -I -c '
import json, sys
try:
    m = json.load(open(sys.argv[1]))
    print(m.get("components", {}).get(sys.argv[2], {}).get(sys.argv[3], ""))
except Exception:
    pass' "$1" "$2" "$3"
}

# _index_html – landing page index.html from client_templates/index.html.template
# with the values of the CURRENT manifest (Nginx shows it for <URL_PATH>/
# instead of a 403; needs "text/html html" in the location, 04-root_nginx.sh).
# Writes only when the content changed; dry run only reports. Rc 0 always.
_index_html() {
    local tpl="$TEMPLATE_DIR/index.html.template" out="$CLIENT_DIR/index.html" tmp app gen sv
    [ -f "$tpl" ] || { info "index.html: no template $tpl – skipped"; return 0; }
    [ -f "$MANIFEST" ] || { info "index.html: no manifest.json yet – after the first build"; return 0; }
    # HTML-escape the shortcut name (& < > ")
    app="$(printf '%s' "${FORMS_CLIENT_APP_NAME:-Oracle Forms}" | sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g; s/"/\&quot;/g')"
    # then for the sed replacement below: \ & | are special there
    app="$(printf '%s' "$app" | sed 's/[\\&|]/\\&/g')"
    gen="$(python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1])).get("generated","")[:16].replace("T"," "))' "$MANIFEST" 2>/dev/null)"
    sv="$(python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1])).get("setup",{}).get("version","-"))' "$MANIFEST" 2>/dev/null)"
    tmp="$(mktemp)"
    sed -e "s|@@APP_NAME@@|${app}|g" \
        -e "s|@@BASE_URL@@|${BASE_URL}${URL_PATH}/|g" \
        -e "s|@@JAVA_VERSION@@|$(_mf_get "$MANIFEST" java version)|g" \
        -e "s|@@FSAL_VERSION@@|$(_mf_get "$MANIFEST" fsal version)|g" \
        -e "s|@@SETUP_VERSION@@|${sv:--}|g" \
        -e "s|@@GENERATED@@|${gen:--}|g" "$tpl" > "$tmp"
    if cmp -s "$tmp" "$out"; then
        ok "index.html   : up to date"
    elif $APPLY; then
        install -m 644 "$tmp" "$out" && ok "$(printf "index.html   : written – %s%s/" "$BASE_URL" "$URL_PATH")"
    else
        info "index.html   : would be written (landing page of ${URL_PATH}/)"
    fi
    rm -f "$tmp"
    return 0
}

printLine
section "Forms client bundle – $(date '+%Y-%m-%d %H:%M:%S')"
ok "$(printf "%-22s %s" "FORMS_CLIENT_DIR:" "$CLIENT_DIR")"
ok "$(printf "%-22s %s" "URL:" "${BASE_URL}${URL_PATH}/")"
ok "$(printf "%-22s %s" "Runtime mode:" "$RUNTIME_MODE")"
[ "$RUNTIME_MODE" = "jlink" ] && ok "$(printf "%-22s %s" "jlink locales:" "${JLINK_LOCALES:-*} (FORMS_CLIENT_JLINK_LOCALES, \"*\" = all)")"
$APPLY && info "Mode: APPLY" || info "Mode: read-only (use --apply to build)"

# =============================================================================
# 1. Pre-checks
# =============================================================================
section "Pre-checks"

case "${INSTALL_COMPONENTS:-FORMS_AND_REPORTS}" in
    REPORTS_ONLY)
        info "INSTALL_COMPONENTS=REPORTS_ONLY – no Forms client, nothing to do"
        print_summary; exit 0 ;;
esac
if [ "${FORMS_CLIENT_DIST:-false}" != "true" ]; then
    info "FORMS_CLIENT_DIST is not true – client distribution not configured, nothing to do"
    info "  Enable: 09-Install/01-setup-interview.sh (Forms client distribution)"
    print_summary; exit 0
fi

PRE_FAIL=0
for _t in unzip zip sha256sum python3; do
    command -v "$_t" >/dev/null 2>&1 || { fail "$_t not installed"; PRE_FAIL=1; }
done
for _t in jlink keytool; do
    [ -x "$JLINK_HOME/bin/$_t" ] || { fail "$JLINK_HOME/bin/$_t missing (FORMS_CLIENT_JLINK_HOME / JDK_HOME)"; PRE_FAIL=1; }
done
unset _t
case "$RUNTIME_MODE" in
    jlink|jdk) ;;
    *) fail "FORMS_CLIENT_RUNTIME=$RUNTIME_MODE – allowed: jlink, jdk"; PRE_FAIL=1 ;;
esac
if [ -d "$CLIENT_DIR" ] && [ -w "$CLIENT_DIR" ]; then
    ok "$CLIENT_DIR exists and is writable"
else
    fail "$CLIENT_DIR missing or not writable – as root: 09-Install/03-root_user_oracle.sh --apply"
    PRE_FAIL=1
fi
[ "$PRE_FAIL" -ne 0 ] && { print_summary; exit 2; }

# =============================================================================
# Rollback: previous manifest becomes current
# =============================================================================
if $ROLLBACK; then
    section "Rollback"
    if [ ! -f "$MANIFEST_PREV" ]; then
        fail "No $MANIFEST_PREV – nothing to roll back to"
        print_summary; exit 2
    fi
    if ! $APPLY; then
        info "Would switch: manifest.prev.json -> manifest.json (use --apply --rollback)"
        print_summary; exit 0
    fi
    cp -p "$MANIFEST" "$CLIENT_DIR/.manifest.rollback.tmp" 2>/dev/null
    mv -f "$MANIFEST_PREV" "$MANIFEST" \
        && ok "manifest.prev.json is current again – clients switch at their next start"
    [ -f "$CLIENT_DIR/.manifest.rollback.tmp" ] && mv -f "$CLIENT_DIR/.manifest.rollback.tmp" "$MANIFEST_PREV" \
        && info "The replaced manifest is kept as manifest.prev.json"
    print_summary; exit $EXIT_CODE
fi

# =============================================================================
# 2. Sources
# =============================================================================
section "Sources"

# --- Client JDK (Windows) ----------------------------------------------------
CJ_ZIP=""
[ -n "$CJ_NR" ] && CJ_ZIP="$(ls -t "$CJ_DIR"/p"${CJ_NR}"_*.zip 2>/dev/null | grep -v Linux | head -1)"
if [ -z "$CJ_ZIP" ]; then
    fail "No client JDK ZIP in $CJ_DIR"
    info "  Download: 09-Install/04-oracle_pre_download.sh --apply --mos"
    archive_pull_hint
    print_summary; exit 2
fi
CJ_INNER="$(unzip -Z1 "$CJ_ZIP" 2>/dev/null | grep -E '^jdk-[0-9.]+_windows-x64_bin\.zip$' | head -1)"
if [ -z "$CJ_INNER" ]; then
    fail "No jdk-*_windows-x64_bin.zip in $(basename "$CJ_ZIP") – wrong platform?"
    print_summary; exit 2
fi
CJ_VER="$(printf '%s' "$CJ_INNER" | sed -n 's/^jdk-\([0-9.]*\)_windows-x64_bin\.zip$/\1/p')"
CJ_SHA_EXP="$(unzip -p "$CJ_ZIP" SHA256_VALUES 2>/dev/null | grep -F "($CJ_INNER)" | awk '{print $NF}')"
ok "$(printf "%-22s %s" "Client JDK:" "$(basename "$CJ_ZIP") → $CJ_INNER")"
# jlink and jmods must be of the same feature release (21 / 25 ...)
if [ "$RUNTIME_MODE" = "jlink" ]; then
    _jl_ver="$("$JLINK_HOME/bin/jlink" --version 2>/dev/null)"
    if [ "${_jl_ver%%.*}" != "${CJ_VER%%.*}" ]; then
        fail "$(printf "%-22s %s" "jlink version:" "jlink ${_jl_ver:-?} ($JLINK_HOME) cannot link JDK $CJ_VER jmods – same feature release needed")"
        info "  set FORMS_CLIENT_JLINK_HOME to a JDK ${CJ_VER%%.*} (e.g. /u01/app/oracle/java/jdk-${CJ_VER%%.*})"
        print_summary; exit 2
    fi
    ok "$(printf "%-22s %s" "jlink version:" "${_jl_ver} ($JLINK_HOME) – matches JDK $CJ_VER")"
    unset _jl_ver
fi
# outer ZIP against the sha256 of the patch list (row client_jdk, 233P regexp) –
# soft check like 05- / 06-; the inner jdk ZIP is checked against SHA256_VALUES
patch_zip_sha_check "$CJ_ZIP" "$CJ_NR"

# --- frmsal.jar -------------------------------------------------------------
FSAL_SRC="$ORACLE_HOME/forms/java/frmsal.jar"
if [ ! -f "$FSAL_SRC" ]; then
    fail "frmsal.jar missing: $FSAL_SRC (Forms installed?)"
    print_summary; exit 2
fi
FSAL_SHA="$(_sha "$FSAL_SRC")"
FSAL_VER="${FMW_PRODUCT_RELEASE:-14.1.2.0.0}-${FSAL_SHA:0:8}"
ok "$(printf "%-22s %s" "frmsal.jar:" "$FSAL_SRC ($FSAL_VER)")"

# --- JACOB x64 DLL (only FORMS_WEBUTIL_JACOB=true) --------------------------
JACOB_ON=false
JACOB_DLL_NAME=""
if [ "${FORMS_WEBUTIL_JACOB:-false}" = "true" ]; then
    JACOB_SRC_ZIP="$PATCH_STORAGE/jacob/${JACOB_ZIP:-jacob-1.21.zip}"
    JACOB_DLL_NAME="jacob-${JACOB_VERSION:-1.21}-x64.dll"
    if [ -f "$JACOB_SRC_ZIP" ] && unzip -Z1 "$JACOB_SRC_ZIP" 2>/dev/null | grep -q "/${JACOB_DLL_NAME}\$"; then
        JACOB_ON=true
        JACOB_ZIP_SHA="$(_sha "$JACOB_SRC_ZIP")"   # fingerprint – no server path in the public manifest
        ok "$(printf "%-22s %s" "JACOB DLL:" "$JACOB_DLL_NAME from $(basename "$JACOB_SRC_ZIP")")"
    else
        warn "FORMS_WEBUTIL_JACOB=true but $JACOB_DLL_NAME not found in $JACOB_SRC_ZIP – bundle without JACOB"
    fi
else
    info "$(printf "%-22s %s" "JACOB DLL:" "not part of the bundle (FORMS_WEBUTIL_JACOB=false)")"
fi

# --- CA ----------------------------------------------------------------------
CA_FILE="${FORMS_CLIENT_TRUST_CA:-}"
CA_SHA=""
if [ -n "$CA_FILE" ]; then
    # PEM or DER (a Windows export as .crt is often DER) – keytool imports both;
    # every failure says why (customer 2026-11-05: "no readable certificate")
    _ca_form=""
    if [ ! -e "$CA_FILE" ]; then
        fail "FORMS_CLIENT_TRUST_CA $CA_FILE does not exist"
        # the interview proposes .../customer/root.crt for SSL_CERT_SOURCE=customer;
        # only ssl_customer_certs.sh writes it - when the customer root came in
        # (customer 2026-11-05: path set, file never delivered). Which root the
        # clients need: the top of the chain Nginx sends.
        _top="$(printf '' | timeout 10 openssl s_client -connect 127.0.0.1:443 \
                    -servername "${WLS_SERVER_FQDN:-localhost}" -showcerts 2>/dev/null \
                | awk '/-----BEGIN CERTIFICATE-----/{b=""} {b=b $0 "\n"} /-----END CERTIFICATE-----/{last=b} END{printf "%s", last}')"
        if [ -n "$_top" ]; then
            info "  Nginx sends a chain up to: $(printf '%s' "$_top" | openssl x509 -noout -subject 2>/dev/null | sed 's/^subject=//')"
            info "    issued by              : $(printf '%s' "$_top" | openssl x509 -noout -issuer  2>/dev/null | sed 's/^issuer=//')"
            if printf '' | timeout 10 openssl s_client -connect 127.0.0.1:443 -servername "${WLS_SERVER_FQDN:-localhost}" \
                   2>/dev/null | grep -q 'Verify return code: 0 (ok)'; then
                info "  -> the chain verifies against the OS trust store (public CA?): Java's default cacerts"
                info "     usually knows it too - then set FORMS_CLIENT_TRUST_CA= (empty) and run 40- again"
            else
                info "  -> the chain does NOT verify against the OS trust store: the clients need this root"
            fi
        fi
        unset _top
        info "  company root: get the root CA of the issuer above from the customer (PEM / DER / .p7b),"
        info "    -> 08-SSL/user_certs/root.crt, ./08-SSL/ssl_customer_certs.sh --apply (writes $CA_FILE)"
        info "  public CA   : FORMS_CLIENT_TRUST_CA= (empty) in $(basename "$(readlink -f "$ENV_CONF")")"
    elif [ ! -r "$CA_FILE" ]; then
        fail "FORMS_CLIENT_TRUST_CA $CA_FILE is not readable for $(id -un)"
        info "  $(ls -ld "$CA_FILE" 2>&1)"
        info "  $(ls -ld "$(dirname "$CA_FILE")" 2>&1)"
        info "  as root: chmod 644 the file, chmod 755 (or o+x) the directories above it"
    elif openssl x509 -inform PEM -in "$CA_FILE" -noout 2>/dev/null; then
        _ca_form=PEM
    elif openssl x509 -inform DER -in "$CA_FILE" -noout 2>/dev/null; then
        _ca_form=DER
    else
        fail "FORMS_CLIENT_TRUST_CA $CA_FILE is neither a PEM nor a DER certificate"
        info "  file: $(file -b "$CA_FILE" 2>/dev/null) – $(wc -c < "$CA_FILE") bytes – PEM blocks: $(grep -o -- '-----BEGIN [A-Z0-9 ]*-----' "$CA_FILE" 2>/dev/null | sort | uniq -c | xargs)"
        info "  PKCS#7 (.p7b), a BOM or text before the PEM block: ./08-SSL/ssl_customer_certs.sh --apply normalises it"
    fi
    if [ -z "$_ca_form" ]; then
        print_summary; exit 2
    fi
    CA_SHA="$(_sha "$CA_FILE")"
    ok "$(printf "%-22s %s" "Truststore CA:" "$CA_FILE ($_ca_form, $(openssl x509 -inform "$_ca_form" -in "$CA_FILE" -noout -subject 2>/dev/null | sed 's/^subject=//'))")"
    [ "$_ca_form" = DER ] && info "  DER is fine for keytool; ssl_customer_certs.sh --apply would store it as PEM"
    _is_ca="$(openssl x509 -inform "$_ca_form" -in "$CA_FILE" -noout -ext basicConstraints 2>/dev/null | grep -c 'CA:TRUE')"
    [ "$_is_ca" -gt 0 ] || warn "  $CA_FILE has no basicConstraints CA:TRUE – a server certificate instead of the root?"
    unset _ca_form _is_ca
else
    info "$(printf "%-22s %s" "Truststore CA:" "none (public CA – Java's default cacerts)")"
fi

# --- Shortcut icon (optional, FORMS_CLIENT_ICON: .ico, or .png <= 256 px) ---
# FORMS_CLIENT_ICON may be a URL – then 04- downloaded it to $PATCH_STORAGE/icon/
ICON_SRC="$(forms_client_icon_path)"
ICON_TMP=""
ICON_FILE=""
# a missing icon must not block the bundle (e.g. a Java update) – warn, build without
if [ -n "$ICON_SRC" ] && [ ! -s "$ICON_SRC" ]; then
    warn "Shortcut icon $ICON_SRC missing – bundle without own icon"
    case "${FORMS_CLIENT_ICON:-}" in
        http://*|https://*) info "  Download: 09-Install/04-oracle_pre_download.sh --apply (or place the file there by hand)" ;;
    esac
    ICON_SRC=""
fi
if [ -n "$ICON_SRC" ]; then
    ICON_TMP="$(mktemp "${TMPDIR:-/tmp}/ihw_icon_XXXXXX.ico")"
    # .ico is taken as it is; a PNG is wrapped into an ICO container
    # (PNG-compressed icon entry, readable by Windows Vista and later)
    if _imsg="$(python3 -I - "$ICON_SRC" "$ICON_TMP" <<'PYEOF'
import struct, sys
src, out = sys.argv[1], sys.argv[2]
data = open(src, "rb").read()
if data[:4] == b"\x00\x00\x01\x00":
    open(out, "wb").write(data); print("ico"); sys.exit(0)
if data[:8] != b"\x89PNG\r\n\x1a\n":
    print("neither ICO nor PNG"); sys.exit(1)
w, h = struct.unpack(">II", data[16:24])
if w > 256 or h > 256:
    print("PNG %dx%d is larger than 256x256" % (w, h)); sys.exit(1)
hdr = struct.pack("<HHH", 0, 1, 1)
ent = struct.pack("<BBBBHHII", w % 256, h % 256, 0, 0, 1, 32, len(data), 6 + 16)
open(out, "wb").write(hdr + ent + data)
print("png %dx%d -> ico" % (w, h))
PYEOF
)"; then
        ICON_FILE="icon-$(_sha "$ICON_TMP" | cut -c1-8).ico"
        ok "$(printf "%-22s %s" "Shortcut icon:" "$ICON_SRC ($_imsg)")"
    else
        fail "FORMS_CLIENT_ICON $ICON_SRC: ${_imsg:-not readable}"
        rm -f "$ICON_TMP"; print_summary; exit 2
    fi
    unset _imsg
else
    info "$(printf "%-22s %s" "Shortcut icon:" "Windows default (FORMS_CLIENT_ICON empty)")"
fi

# --- Start section in the deployed formsweb.cfg --------------------------------
# FORMS_CLIENT_CONFIG is the section the FSAL shortcut starts. After a customer
# import it is one of the customer's sections - it must exist, and a section
# with WebUtil needs the FSAL WebUtil base file (baseSAAfile=webutilsaa.txt,
# like Oracle's [webutil_standaloneapp]); [default] has basesaa.txt, without
# WebUtil the client starts but every WebUtil call fails.
_sec="${FORMS_CLIENT_CONFIG:-standaloneapp}"
if frm_find_files; then
    if ! frm_sections "$FRM_CFG" | grep -qxF "$_sec"; then
        fail "$(printf "%-22s %s" "Start section:" "[$_sec] not in $FRM_CFG – FSAL would get an error page")"
        info "  set FORMS_CLIENT_CONFIG to one of: $(frm_sections "$FRM_CFG" | grep -vx default | xargs)"
        info "  (customer sections come with 14-oracle_setup_forms.sh --apply)"
    else
        _saa="$(frm_cfg_get "$FRM_CFG" "$_sec" baseSAAfile)"
        # WebUtil in THIS section: own WebUtilArchive or a webutil base file
        # ([default] carries WebUtilArchive for every section - not counted)
        _wua=""
        [ "$(frm_cfg_where "$FRM_CFG" "$_sec" WebUtilArchive)" = "$_sec" ] && _wua=yes
        frm_cfg_get "$FRM_CFG" "$_sec" baseHTMLjpi | grep -qi webutil && _wua=yes
        frm_cfg_get "$FRM_CFG" "$_sec" basejnlp    | grep -qi webutil && _wua=yes
        if [ -n "$_wua" ] && [ "$_saa" != "webutilsaa.txt" ]; then
            warn "$(printf "%-22s %s" "Start section:" "[$_sec] uses WebUtil, but baseSAAfile=${_saa:-<none>} – FSAL needs webutilsaa.txt")"
            info "  add baseSAAfile=webutilsaa.txt to [$_sec] (customer overlay forms/formsweb.sections.cfg), then 14- --apply"
        else
            ok "$(printf "%-22s %s" "Start section:" "[$_sec] (baseSAAfile=${_saa:-<none>}${_wua:+, WebUtil})${FORMS_CLIENT_FORM:+, form=$FORMS_CLIENT_FORM}")"
        fi
        unset _saa _wua
        # start form: FORMS_CLIENT_FORM, else form= of the section - its .fmx
        # must be in FORMS_PATH of the section's envFile (customer 2026-11-05:
        # main.fmb kept from the library conf, not on the host)
        _frm="${FORMS_CLIENT_FORM:-$(frm_cfg_get "$FRM_CFG" "$_sec" form)}"
        if [ -n "$_frm" ]; then
            _envf="$(frm_cfg_get "$FRM_CFG" "$_sec" envFile)"
            case "${_envf:-default.env}" in /*) ;; *) _envf="$FRM_CONFIG_DIR/${_envf:-default.env}" ;; esac
            _fpath="$(frm_env_get "$_envf" FORMS_PATH)"
            _base="${_frm%.*}"                           # main.fmb / main.fmx / main -> main
            _hit=""
            for _d in ${_fpath//:/ }; do
                [ -f "$_d/$_base.fmx" ] && { _hit="$_d/$_base.fmx"; break; }
            done
            if [ -n "$_hit" ]; then
                ok "$(printf "%-22s %s" "Start form:" "$_frm -> $_hit")"
            else
                warn "$(printf "%-22s %s" "Start form:" "$_base.fmx not found in FORMS_PATH of $(basename "$_envf") – the client starts into FRM-40010")"
                info "  FORMS_PATH: ${_fpath:-<not set>}"
                info "  set FORMS_CLIENT_FORM (e.g. test_form of 15-, or the customer start form), then 40- --apply"
            fi
            case "$_frm" in *.fmb) info "  form=$_frm: Forms runs the .fmx – give the name without .fmb" ;; esac
            unset _envf _fpath _base _hit _d
        fi
        unset _frm
    fi
else
    warn "$(printf "%-22s %s" "Start section:" "formsweb.cfg of the domain not found – [$_sec] not checked")"
fi
unset _sec

# --- Client jars of formsweb.cfg -> modules of the jlink runtime -------------
# archive= / WebUtilArchive of every section name the jars the client loads
# (Forms jars and own JavaBeans / PJCs). jdeps lists the modules they
# reference; modules beyond JLINK_MODULES are added (part of the fingerprint,
# a new jar rebuilds the runtime). Jars that use JDK APIs removed since Java 9
# (sun.misc.BASE64Encoder ...) get a WARN - no module list fixes them, the jar
# has to be rebuilt (java_jlink_forms_env.md §3.2). jdeps sees static
# references only: reflection / ServiceLoader -> FORMS_CLIENT_JLINK_MODULES.
JLINK_EXTRA=""
if [ "$RUNTIME_MODE" = "jlink" ] && [ -n "${FRM_CFG:-}" ] && [ -f "$FRM_CFG" ]; then
    _jdeps="$JLINK_HOME/bin/jdeps"
    _jars=(); _miss=()
    while IFS= read -r _j; do
        # relative to /forms/java/ (also lib/x.jar), else by name in the extra
        # directories; an absolute URL path (/app/x.jar) is another web location
        _b="$(basename "$_j")"; _hit=""
        case "$_j" in /*|http*) ;; *) [ -f "$ORACLE_HOME/forms/java/$_j" ] && _hit="$ORACLE_HOME/forms/java/$_j" ;; esac
        if [ -z "$_hit" ]; then
            for _d in "$ORACLE_HOME/forms/java" ${EXTRA_JAR_DIRS//:/ }; do
                [ -f "$_d/$_b" ] && { _hit="$_d/$_b"; break; }
            done
        fi
        [ -n "$_hit" ] && _jars+=("$_hit") || _miss+=("$_j")
    done < <(awk '/^[[:space:]]*[#;]/ {next}
                  { i = index($0, "="); if (!i) next
                    k = substr($0, 1, i - 1); gsub(/[[:space:]]/, "", k)
                    if (k == "archive" || k == "WebUtilArchive") print substr($0, i + 1) }' "$FRM_CFG" \
             | tr ',' '\n' | sed 's/^[[:space:]]*//; s/[[:space:]]*$//' | grep -E '\.jar$' | sort -u)
    if [ "${#_jars[@]}" -eq 0 ]; then
        info "$(printf "%-22s %s" "Client jars:" "no archive= jar found in $ORACLE_HOME/forms/java – module list not checked")"
    elif [ ! -x "$_jdeps" ]; then
        warn "$(printf "%-22s %s" "Client jars:" "$_jdeps missing – ${#_jars[@]} jar(s) not checked")"
    else
        mapfile -t _jars < <(printf '%s\n' "${_jars[@]}" | sort -u)
        _own=0; _removed=()
        for _j in "${_jars[@]}"; do
            # per jar WITHOUT class path: --print-module-deps is recursive, with
            # -cp the modules of other jars would be attributed to this one
            _mods="$("$_jdeps" --ignore-missing-deps --print-module-deps --multi-release 21 "$_j" 2>/dev/null | tail -1)"
            _add="$(printf '%s' "$_mods" | tr ',' '\n' | grep -E '^[a-z][a-z0-9.]*$' \
                    | grep -vxF -f <(printf '%s' "$JLINK_MODULES,$JLINK_EXTRA" | tr ',' '\n') | paste -sd, -)"
            if [ -n "$_add" ]; then
                JLINK_EXTRA="${JLINK_EXTRA:+$JLINK_EXTRA,}$_add"
                info "$(printf "  %-26s needs %s (added)" "$(basename "$_j")" "$_add")"
            fi
            case "$(basename "$_j")" in frm*.jar|jacob.jar) ;; *) _own=$(( _own + 1 )) ;; esac
        done
        while IFS= read -r _j; do _removed+=("$_j"); done < <("$_jdeps" --jdk-internals --multi-release 21 "${_jars[@]}" 2>/dev/null \
            | sed -n 's/^\([^ ]*\.jar\) -> JDK removed internal API.*/\1/p' | sort -u)
        ok "$(printf "%-22s %s" "Client jars:" "${#_jars[@]} from archive= / WebUtilArchive (${_own} own), modules added: ${JLINK_EXTRA:-none}")"
        if [ "${#_removed[@]}" -gt 0 ]; then
            warn "$(printf "%-22s %s" "Removed JDK API:" "${_removed[*]} – sun.misc.* etc. gone since Java 9, these classes fail on every Java 17+ client (FSAL)")"
            info "  details: $_jdeps --jdk-internals <jar>; fix: rebuild the jar (java.util.Base64) / newer version of the library"
        fi
        unset _own _removed _mods _add
    fi
    [ "${#_miss[@]}" -gt 0 ] && info "$(printf "%-22s %s" "Jars not found:" "${_miss[*]} (not in forms/java / FORMS_CLIENT_EXTRA_JAR_DIRS – not checked)")"
    unset _jdeps _jars _miss _j _b _hit _d
fi
JLINK_MODULES_ALL="$JLINK_MODULES${JLINK_EXTRA:+,$JLINK_EXTRA}"

# --- Setup templates (Baustein 3, optional) ---------------------------------
SETUP_PS1="$TEMPLATE_DIR/FormsWeb-Setup.ps1"
SETUP_CMD="$TEMPLATE_DIR/FormsWeb-Install.cmd"
if [ -f "$SETUP_PS1" ] && [ -f "$SETUP_CMD" ]; then
    ok "$(printf "%-22s %s" "Setup scripts:" "$TEMPLATE_DIR")"
else
    warn "$(printf "%-22s %s" "Setup scripts:" "not yet in $TEMPLATE_DIR – manifest without \"setup\"")"
fi

# =============================================================================
# 3. Change check against the current manifest
# =============================================================================
section "Change check"

JAVA_FP="$(printf '%s|%s|%s|%s|%s|%s' "$(_sha "$CJ_ZIP")" "$CJ_INNER" "$RUNTIME_MODE" "$JLINK_MODULES_ALL" "$CA_SHA" "$JLINK_OPTS_ID" | sha256sum | cut -d' ' -f1)"
NEED_JAVA=true; NEED_FSAL=true; NEED_JACOB=$JACOB_ON
if ! $FORCE && [ -f "$MANIFEST" ]; then
    _cur_java_fp="$(_mf_get "$MANIFEST" java source)"
    _cur_java_file="$(_mf_get "$MANIFEST" java file)"
    [ "$_cur_java_fp" = "$JAVA_FP" ] && [ -f "$CLIENT_DIR/$_cur_java_file" ] && NEED_JAVA=false
    _cur_fsal_fp="$(_mf_get "$MANIFEST" fsal source)"
    _cur_fsal_file="$(_mf_get "$MANIFEST" fsal file)"
    [ "$_cur_fsal_fp" = "$FSAL_SHA" ] && [ -f "$CLIENT_DIR/$_cur_fsal_file" ] && NEED_FSAL=false
    if $JACOB_ON; then
        _cur_jacob_file="$(_mf_get "$MANIFEST" jacob file)"
        [ -n "$_cur_jacob_file" ] && [ -f "$CLIENT_DIR/$_cur_jacob_file" ] && NEED_JACOB=false
    fi
    unset _cur_java_fp _cur_java_file _cur_fsal_fp _cur_fsal_file _cur_jacob_file
fi
_setup_changed=false
# "setup" lives at the top level of the manifest, not under "components"
[ -f "$SETUP_PS1" ] && _setup_changed=true
if [ -f "$SETUP_PS1" ] && [ -f "$MANIFEST" ] && ! $FORCE; then
    _cur_setup="$(python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1])).get("setup",{}).get("sha256",""))' "$MANIFEST" 2>/dev/null)"
    [ "$_cur_setup" = "$(_sha "$SETUP_PS1")" ] && _setup_changed=false || _setup_changed=true
    # the bootstrap .cmd carries the bundle URL (@@BASE_URL@@) – compare the rendered file
    if [ -f "$SETUP_CMD" ] && ! sed "s|@@BASE_URL@@|${BASE_URL}${URL_PATH}/|g" "$SETUP_CMD" \
            | cmp -s - "$CLIENT_DIR/FormsWeb-Install.cmd"; then
        _setup_changed=true
    fi
    unset _cur_setup
fi

$NEED_JAVA  && info "Java runtime : build ($CJ_VER, $RUNTIME_MODE)" || ok "Java runtime : up to date"
$NEED_FSAL  && info "frmsal.jar   : copy ($FSAL_VER)"               || ok "frmsal.jar   : up to date"
if $JACOB_ON; then
    $NEED_JACOB && info "JACOB DLL    : copy ($JACOB_DLL_NAME)" || ok "JACOB DLL    : up to date"
fi
[ -f "$SETUP_PS1" ] && { $_setup_changed && info "Setup script : copy" || ok "Setup script : up to date"; }

# start parameters (URL with config= / form=, shortcut name, JVM options) – compare with "start"
START_URL="${BASE_URL}/forms/frmservlet?config=${FORMS_CLIENT_CONFIG:-standaloneapp}"
[ -n "${FORMS_CLIENT_FORM:-}" ] && START_URL="${START_URL}&form=${FORMS_CLIENT_FORM}"
# JVM options: only -D / -X, never a password (manifest + shortcut are readable)
JAVA_OPTS="$(printf '%s' "$JAVA_OPTS" | xargs)"
for _o in $JAVA_OPTS; do
    case "$_o" in
        *[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]*)
            fail "FORMS_CLIENT_JAVA_OPTIONS: no password options ($_o) - the manifest is public"
            print_summary; exit 2 ;;
        -D?*|-X?*) ;;
        *)  fail "FORMS_CLIENT_JAVA_OPTIONS: only -D / -X options allowed, got: $_o"
            print_summary; exit 2 ;;
    esac
done
unset _o
[ -n "$JAVA_OPTS" ] && ok "$(printf "%-22s %s" "Java options:" "$JAVA_OPTS (FORMS_CLIENT_JAVA_OPTIONS)")"
NEED_START=false
_cur_start="$(python3 -I -c 'import json,sys; st=json.load(open(sys.argv[1])).get("start",{}); print(st.get("url","")+"|"+st.get("shortcutName","")+"|"+" ".join(st.get("javaOptions",[])))' "$MANIFEST" 2>/dev/null)"
if [ "$_cur_start" != "${START_URL}|${FORMS_CLIENT_APP_NAME:-Oracle Forms}|${JAVA_OPTS}" ]; then
    NEED_START=true
    info "Start parameters: ${START_URL} / \"${FORMS_CLIENT_APP_NAME:-Oracle Forms}\"${JAVA_OPTS:+ / $JAVA_OPTS}"
fi
unset _cur_start

# icon: the file name carries its hash – compare with start.icon of the manifest
_cur_icon="$(python3 -I -c 'import json,sys; print((json.load(open(sys.argv[1])).get("start",{}).get("icon") or {}).get("file",""))' "$MANIFEST" 2>/dev/null)"
NEED_ICON=false
if [ "$_cur_icon" != "$ICON_FILE" ] || { [ -n "$ICON_FILE" ] && [ ! -f "$CLIENT_DIR/$ICON_FILE" ]; } || $FORCE; then
    NEED_ICON=true
    info "Shortcut icon: ${ICON_FILE:-removed (Windows default)}"
fi
unset _cur_icon

if ! $NEED_JAVA && ! $NEED_FSAL && ! $NEED_JACOB && ! $_setup_changed && ! $NEED_ICON && ! $NEED_START && [ -f "$MANIFEST" ]; then
    rm -f "$ICON_TMP"
    ok "Bundle is up to date – nothing to do (--force rebuilds)"
    _index_html
    print_summary; exit $EXIT_CODE
fi

if ! $APPLY; then
    rm -f "$ICON_TMP"
    info "Read-only – run with --apply to build"
    print_summary; exit $EXIT_CODE
fi

# =============================================================================
# 4. Build
# =============================================================================
WORK="$(mktemp -d "${TMPDIR:-/tmp}/ihw_fcb_XXXXXX")"
trap 'rm -rf "$WORK"' EXIT
umask 022

# --- 4a Java runtime ---------------------------------------------------------
if $NEED_JAVA; then
    section "Java runtime ($RUNTIME_MODE)"
    if ! unzip -q -o "$CJ_ZIP" "$CJ_INNER" -d "$WORK"; then
        fail "Cannot extract $CJ_INNER from $CJ_ZIP"; print_summary; exit 2
    fi
    _sha_act="$(_sha "$WORK/$CJ_INNER")"
    if [ -z "$CJ_SHA_EXP" ]; then
        warn "No SHA256_VALUES entry for $CJ_INNER – checksum not verified ($_sha_act)"
    elif [ "${_sha_act,,}" = "${CJ_SHA_EXP,,}" ]; then
        ok "SHA-256 of $CJ_INNER matches SHA256_VALUES"
    else
        fail "SHA-256 mismatch for $CJ_INNER: $_sha_act (expected $CJ_SHA_EXP)"
        print_summary; exit 2
    fi
    unset _sha_act

    RT="$WORK/runtime"
    if [ "$RUNTIME_MODE" = "jlink" ]; then
        if ! unzip -q -o "$WORK/$CJ_INNER" '*/jmods/*' -d "$WORK/jdk"; then
            fail "No jmods/ in $CJ_INNER – use FORMS_CLIENT_RUNTIME=jdk"; print_summary; exit 2
        fi
        _jmods="$(ls -d "$WORK"/jdk/*/jmods 2>/dev/null | head -1)"
        info "jlink $("$JLINK_HOME/bin/jlink" --version) with $(ls "$_jmods" | wc -l) jmods of $CJ_VER"
        _loc_opt=()
        [ -n "$JLINK_LOCALES" ] && [ "$JLINK_LOCALES" != "*" ] && [[ ",$JLINK_MODULES_ALL," == *",jdk.localedata,"* ]] && _loc_opt=("--include-locales=$JLINK_LOCALES")
        if ! "$JLINK_HOME/bin/jlink" --module-path "$_jmods" --add-modules "$JLINK_MODULES_ALL" \
                --strip-debug --no-header-files --no-man-pages --compress=zip-0 "${_loc_opt[@]}" \
                --output "$RT" >> "${LOG_FILE:-/dev/null}" 2>&1; then
            fail "jlink failed – see $LOG_FILE"; print_summary; exit 2
        fi
        # import libraries for building native code against the JVM - not used at run time
        rm -f "$RT"/lib/*.lib
        info "jlink: modules uncompressed, locales ${JLINK_LOCALES:-*}, lib/*.lib removed"
        unset _loc_opt
        unset _jmods
    else
        unzip -q -o "$WORK/$CJ_INNER" -d "$WORK/jdk" || { fail "Cannot extract $CJ_INNER"; print_summary; exit 2; }
        mv "$(ls -d "$WORK"/jdk/*/ | head -1)" "$RT"
    fi
    rm -rf "${WORK:?}/jdk" "${WORK:?}/$CJ_INNER"

    RT_VER="$(sed -n 's/^JAVA_VERSION="\(.*\)"/\1/p' "$RT/release")"
    [ -f "$RT/bin/javaw.exe" ] || { fail "javaw.exe missing in the built runtime"; print_summary; exit 2; }
    ok "$(printf "Runtime %s built: %s, %s modules" "$RT_VER" "$(du -sh "$RT" | cut -f1)" \
        "$(sed -n 's/^MODULES="\(.*\)"/\1/p' "$RT/release" | wc -w)")"

    if [ -n "$CA_FILE" ]; then
        if "$JDK_HOME/bin/keytool" -importcert -noprompt -alias "$CA_ALIAS" -file "$CA_FILE" \
                -keystore "$RT/lib/security/cacerts" -storepass changeit >> "${LOG_FILE:-/dev/null}" 2>&1; then
            ok "CA imported into lib/security/cacerts (alias $CA_ALIAS)"
        else
            fail "keytool import of $CA_FILE failed"; print_summary; exit 2
        fi
    fi

    # "formsWeb-" = built by this script (jlink runtime + CA), not Oracle's JDK ZIP;
    # jdk mode ships the whole JDK -> formsWeb-jdk-
    _kind="jre"; [ "$RUNTIME_MODE" = "jdk" ] && _kind="jdk"
    JAVA_FILE="formsWeb-${_kind}-${RT_VER}-win-x64.zip"
    # never overwrite a file a manifest may reference (clients could be downloading it)
    [ -f "$CLIENT_DIR/$JAVA_FILE" ] && JAVA_FILE="formsWeb-${_kind}-${RT_VER}-win-x64-${JAVA_FP:0:8}.zip"
    [ -f "$CLIENT_DIR/$JAVA_FILE" ] && JAVA_FILE="formsWeb-${_kind}-${RT_VER}-win-x64-${JAVA_FP:0:8}-$(date +%Y%m%d%H%M%S).zip"
    unset _kind
    ( cd "$RT" && zip -q -r -X -9 "$WORK/$JAVA_FILE" . ) || { fail "zip of the runtime failed"; print_summary; exit 2; }
    install -m 644 "$WORK/$JAVA_FILE" "$CLIENT_DIR/$JAVA_FILE"
    ok "$(printf "%-22s %s (%s)" "Java runtime:" "$JAVA_FILE" "$(du -h "$CLIENT_DIR/$JAVA_FILE" | cut -f1)")"
    JAVA_VERSION_OUT="$RT_VER"
    rm -rf "$RT"
else
    JAVA_FILE="$(_mf_get "$MANIFEST" java file)"
    JAVA_VERSION_OUT="$(_mf_get "$MANIFEST" java version)"
fi

# --- 4b frmsal.jar -----------------------------------------------------------
FSAL_FILE="frmsal-${FSAL_VER}.jar"
if $NEED_FSAL; then
    install -m 644 "$FSAL_SRC" "$CLIENT_DIR/$FSAL_FILE"
    ok "$(printf "%-22s %s" "frmsal.jar:" "$FSAL_FILE")"
fi

# --- 4c JACOB DLL --------------------------------------------------------------
if $JACOB_ON && $NEED_JACOB; then
    unzip -q -o -j "$JACOB_SRC_ZIP" "*/$JACOB_DLL_NAME" -d "$WORK" \
        && install -m 644 "$WORK/$JACOB_DLL_NAME" "$CLIENT_DIR/$JACOB_DLL_NAME"
    _jsize="$(_size "$CLIENT_DIR/$JACOB_DLL_NAME")"
    if [ -n "${JACOB_DLL_X64_SIZE:-}" ] && [ "$_jsize" != "$JACOB_DLL_X64_SIZE" ]; then
        warn "$JACOB_DLL_NAME has $_jsize bytes, webutil.cfg expects $JACOB_DLL_X64_SIZE"
    else
        ok "$(printf "%-22s %s (%s bytes)" "JACOB DLL:" "$JACOB_DLL_NAME" "$_jsize")"
    fi
    unset _jsize
fi

# --- 4c2 Shortcut icon ---------------------------------------------------------
if [ -n "$ICON_FILE" ]; then
    install -m 644 "$ICON_TMP" "$CLIENT_DIR/$ICON_FILE"
    $NEED_ICON && ok "$(printf "%-22s %s" "Shortcut icon:" "$ICON_FILE")"
fi
rm -f "$ICON_TMP"

# --- 4d Setup scripts ----------------------------------------------------------
if [ -f "$SETUP_PS1" ] && [ -f "$SETUP_CMD" ]; then
    install -m 644 "$SETUP_PS1" "$CLIENT_DIR/FormsWeb-Setup.ps1"
    sed "s|@@BASE_URL@@|${BASE_URL}${URL_PATH}/|g" "$SETUP_CMD" > "$CLIENT_DIR/FormsWeb-Install.cmd"
    chmod 644 "$CLIENT_DIR/FormsWeb-Install.cmd"
    ok "$(printf "%-22s %s" "Setup scripts:" "FormsWeb-Setup.ps1 $(sed -n "s/^\\\$FormsWebSetupVersion *= *'\\(.*\\)'.*/\\1/p" "$SETUP_PS1" | tr -d '\r'), FormsWeb-Install.cmd -> ${BASE_URL}${URL_PATH}/")"
fi

# =============================================================================
# 5. Manifest (atomic switch)
# =============================================================================
section "manifest.json"

_tmp_mf="$CLIENT_DIR/.manifest.json.tmp"
if ! IHW_JAVA_OPTS="$JAVA_OPTS" python3 -I - "$CLIENT_DIR" "$_tmp_mf" <<PYEOF
import hashlib, json, os, sys, datetime
d, out = sys.argv[1], sys.argv[2]
def comp(f, version, source):
    p = os.path.join(d, f)
    h = hashlib.sha256(open(p, "rb").read()).hexdigest()
    return {"version": version, "file": f, "size": os.path.getsize(p), "sha256": h, "source": source}
m = {
    "schemaVersion": 1,
    "generated": datetime.datetime.now().astimezone().isoformat(timespec="seconds"),
    "server": "${BASE_URL}",
    "baseUrl": "${BASE_URL}${URL_PATH}/",
    "components": {
        "java": comp("${JAVA_FILE}", "${JAVA_VERSION_OUT}", "${JAVA_FP}"),
        "fsal": comp("${FSAL_FILE}", "${FSAL_VER}", "${FSAL_SHA}"),
    },
    "start": {
        "url": "${START_URL}",
        "fsalArgs": ["-t", "30000", "-cert_truststore", "java"],
        "shortcutName": "${FORMS_CLIENT_APP_NAME:-Oracle Forms}",
    },
}
if os.environ.get("IHW_JAVA_OPTS", "").split():
    m["start"]["javaOptions"] = os.environ["IHW_JAVA_OPTS"].split()
if "${ICON_FILE}":
    m["start"]["icon"] = comp("${ICON_FILE}", "", "")
    for k in ("version", "source"):
        m["start"]["icon"].pop(k, None)
if "${JACOB_ON}" == "true":
    m["components"]["jacob"] = comp("${JACOB_DLL_NAME}", "${JACOB_VERSION:-1.21}", "${JACOB_ZIP_SHA:-}")
setup = os.path.join(d, "FormsWeb-Setup.ps1")
if os.path.exists(setup):
    h = hashlib.sha256(open(setup, "rb").read()).hexdigest()
    ver = "0"
    for line in open(setup, encoding="utf-8", errors="replace"):
        if line.startswith("\$FormsWebSetupVersion"):
            ver = line.split("=", 1)[1].strip().strip("'\"")
            break
    m["setup"] = {"version": ver, "file": "FormsWeb-Setup.ps1", "sha256": h,
                  "bootstrap": "FormsWeb-Install.cmd"}
json.dump(m, open(out, "w"), indent=2)
PYEOF
then
    fail "Writing the manifest failed"; rm -f "$_tmp_mf"; print_summary; exit 2
fi
chmod 644 "$_tmp_mf"
[ -f "$MANIFEST" ] && mv -f "$MANIFEST" "$MANIFEST_PREV" && info "Previous manifest kept as manifest.prev.json"
mv -f "$_tmp_mf" "$MANIFEST"
ok "manifest.json switched – clients see the new bundle at their next start"
unset _tmp_mf
_index_html

# =============================================================================
# 6. Clean-up: own files referenced by neither manifest
# =============================================================================
section "Clean-up"
_keep="$(python3 -I -c '
import json, sys
for f in sys.argv[1:]:
    try:
        m = json.load(open(f))
    except Exception:
        continue
    for c in m.get("components", {}).values():
        print(c.get("file", ""))
    print((m.get("start", {}).get("icon") or {}).get("file", ""))
' "$MANIFEST" "$MANIFEST_PREV")"
_removed=0
# jre-*.zip = names before 2026-11-24
for _f in "$CLIENT_DIR"/formsWeb-jre-*.zip "$CLIENT_DIR"/formsWeb-jdk-*.zip "$CLIENT_DIR"/jre-*.zip "$CLIENT_DIR"/frmsal-*.jar "$CLIENT_DIR"/jacob-*.dll "$CLIENT_DIR"/icon-*.ico; do
    [ -f "$_f" ] || continue
    if ! printf '%s\n' "$_keep" | grep -qxF "$(basename "$_f")"; then
        rm -f "$_f" && info "Removed (no longer referenced): $(basename "$_f")"
        _removed=$(( _removed + 1 ))
    fi
done
[ "$_removed" -eq 0 ] && ok "Nothing to remove"
unset _keep _removed _f

section "Result"
ls -la "$CLIENT_DIR" | tail -n +2 | while IFS= read -r _l; do info "  $_l"; done
info "Check: curl -sk ${BASE_URL}${URL_PATH}/manifest.json"

print_summary
exit $EXIT_CODE
