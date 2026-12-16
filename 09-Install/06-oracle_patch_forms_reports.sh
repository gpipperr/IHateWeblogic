#!/bin/bash
# =============================================================================
# Script   : 06-oracle_patch_forms_reports.sh
# Purpose  : Apply Forms & Reports specific patches after base F&R install.
#            Patches are listed in INSTALL_PATCHES_FR_COMMON (PERL, OHS, WebGate –
#            components only the F&R installer brings) / INSTALL_PATCHES_FORMS /
#            INSTALL_PATCHES_REPORTS (download/patches_fmw.csv) and applied
#            only for the component(s)
#            actually present in ORACLE_HOME (Reports-only installs supported —
#            Forms patches are skipped automatically if forms/ does not exist).
#            Superseded QPRs (see SUPERSEDES map in this script) are rolled back
#            automatically before the replacing patch is applied.
#            If no applicable patch is configured, the script exits OK.
#            OPatch upgrade is NOT repeated here (done in 05-oracle_patch_weblogic.sh).
#            Forms patches are applied before Reports patches; lib/libzrc.so.0 is
#            rebuilt against lib/stubs if a Reports QPR linked it against the
#            system glibc (OL9 – breaks the Forms relink, see doc).
#            FMW_JDK_PATCH_NR (role fmw_jdk, since CSPU Dec 2026) updates the
#            bundled $ORACLE_HOME/oracle_common/jdk – applied last, with OPatch
#            running on the external JDK_HOME (-jre), never on the bundled JDK.
# Call     : ./09-Install/06-oracle_patch_forms_reports.sh
#            ./09-Install/06-oracle_patch_forms_reports.sh --apply
#            ./09-Install/06-oracle_patch_forms_reports.sh --check-only
#            ./09-Install/06-oracle_patch_forms_reports.sh --help
# Options  : (none)        Dry-run: show pending Forms/Reports patches
#            --apply       Apply applicable patches, skip already-installed
#            --check-only  Conflict check only, do not apply
#            --help        Show usage
# Runs as  : oracle
# Requires : 06-oracle_install_forms_reports.sh completed (forms/ and/or reports/ exists)
#            05-oracle_patch_weblogic.sh completed (OPatch already upgraded)
# Author   : Gunther Pipperr | https://pipperr.de
# License  : Apache 2.0
# Ref      : 09-Install/docs/06-oracle_patch_forms_reports.md
#            09-Install/oracle_software_version.conf
# =============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
LIB="$ROOT_DIR/00-Setup/IHateWeblogic_lib.sh"
ENV_CONF="$ROOT_DIR/environment.conf"
SW_CONF="$SCRIPT_DIR/oracle_software_version.conf"

# --- Source library -----------------------------------------------------------
if [ ! -f "$LIB" ]; then
    printf "\033[31mFATAL\033[0m: Library not found: %s\n" "$LIB" >&2; exit 2
fi
# shellcheck source=../00-Setup/IHateWeblogic_lib.sh
source "$LIB"

# --- Source environment.conf --------------------------------------------------
if [ ! -f "$ENV_CONF" ]; then
    printf "\033[31mFATAL\033[0m: environment.conf not found: %s\n" "$ENV_CONF" >&2
    printf "  Run first: 00-Setup/detect_env_conf.sh --apply\n" >&2; exit 2
fi
# shellcheck source=../environment.conf
source "$ENV_CONF"

# --- Source oracle_software_version.conf --------------------------------------
if [ ! -f "$SW_CONF" ]; then
    printf "\033[31mFATAL\033[0m: oracle_software_version.conf not found: %s\n" "$SW_CONF" >&2; exit 2
fi
# shellcheck source=./oracle_software_version.conf
source "$SW_CONF"

# --- Bootstrap log ------------------------------------------------------------
DIAG_LOG_DIR="${DIAG_LOG_DIR:-$ROOT_DIR/log/$(date +%Y%m%d)}"
init_log "$DIAG_LOG_DIR"

# =============================================================================
# Arguments
# =============================================================================

APPLY=false
CHECK_ONLY=false

_usage() {
    printf "Usage: %s [--apply] [--check-only] [--help]\n\n" "$(basename "$0")"
    printf "  %-14s %s\n" "(none)"       "Dry-run: show pending Forms/Reports patches for installed components"
    printf "  %-14s %s\n" "--apply"      "Apply applicable patches, skip already-installed"
    printf "  %-14s %s\n" "--check-only" "Conflict check only, do not apply"
    printf "  %-14s %s\n" "--help"       "Show this help"
    printf "\nRuns as: oracle\n"
    printf "Requires: 06-oracle_install_forms_reports.sh and 05-oracle_patch_weblogic.sh done.\n"
    exit 0
}

for _arg in "$@"; do
    case "$_arg" in
        --apply)       APPLY=true ;;
        --check-only)  CHECK_ONLY=true ;;
        --help|-h)     _usage ;;
        *)
            printf "\033[31mERROR\033[0m Unknown option: %s\n" "$_arg" >&2; exit 1 ;;
    esac
done
unset _arg

# =============================================================================
# Helper: libzrc.so glibc fix (OL9, confirmed 2026-10-14)
# =============================================================================
# A Reports QPR (e.g. 39600348) rebuilds lib/libzrc.so.0 via bin/genshlib,
# which on Linux links with plain "gcc -shared" against the SYSTEM glibc
# (OL9: 2.34 → dlsym@GLIBC_2.34). The Forms relink (frmweb, dejvm) links
# against the glibc 2.28 stubs in lib/stubs/ and then fails with
#   libzrc.so: undefined reference to `dlsym@GLIBC_2.34'
# → opatch apply rc=73 (and OPatch's own restore fails too).
# Oracle: MOS KB873815 / Bug 38892485 (no fix patch yet, 2026-10).
# Fix: rebuild libzrc.so.0 from lib/libzrc.a against the stubs.

# _libzrc_bad_versions – prints the GLIBC versions libzrc.so.0 needs that the
# stubs do not provide (empty = OK or nothing to check)
_libzrc_bad_versions() {
    local lib="$ORACLE_HOME/lib/libzrc.so.0" stubs="$ORACLE_HOME/lib/stubs"
    local need have v
    [ -f "$lib" ] && [ -f "$stubs/libc.so.6" ] || return 0
    need="$(nm -D --undefined-only "$lib" 2>/dev/null | grep -oE 'GLIBC_[0-9.]+' | sort -u)"
    have="$(readelf -V "$stubs"/libc.so.6 "$stubs"/libdl.so.2 2>/dev/null \
        | grep -oE 'GLIBC_[0-9.]+' | sort -u)"
    for v in $need; do
        printf '%s\n' "$have" | grep -qx "$v" || printf '%s ' "$v"
    done
}

# _fix_libzrc_glibc – check (dry-run/check-only) or rebuild (--apply)
_fix_libzrc_glibc() {
    local bad lib="$ORACLE_HOME/lib/libzrc.so.0" tmpd bak
    $HAS_FORMS || return 0
    bad="$(_libzrc_bad_versions)"
    if [ -z "$bad" ]; then
        ok "libzrc.so.0 links against the lib/stubs glibc (Forms relink safe)"
        return 0
    fi
    warn "libzrc.so.0 needs ${bad% } – not in lib/stubs, a Forms relink would fail"
    if ! $APPLY; then
        info "  --apply rebuilds libzrc.so.0 from lib/libzrc.a against lib/stubs"
        return 0
    fi
    [ -f "$ORACLE_HOME/lib/libzrc.a" ] || { fail "libzrc.a not found – cannot rebuild libzrc.so.0"; return 1; }
    command -v gcc > /dev/null 2>&1 || { fail "gcc not found – cannot rebuild libzrc.so.0"; return 1; }
    bak="${lib}.glibc_$(date +%Y%m%d_%H%M%S)"
    cp -p "$lib" "$bak" || { fail "Backup of libzrc.so.0 failed"; return 1; }
    info "  Backup: $bak"
    tmpd="$(mktemp -d "${ORACLE_BASE:-/tmp}/tmp/libzrc.XXXXXX" 2>/dev/null || mktemp -d)"
    if ( cd "$tmpd" && ar x "$ORACLE_HOME/lib/libzrc.a" \
         && gcc -shared -Wl,-G,-hlibzrc.so.0 -L"$ORACLE_HOME/lib/stubs" \
                -o libzrc.so.0 ./*.o -ldl ) >> "$LOG_FILE" 2>&1 \
       && install -m 755 "$tmpd/libzrc.so.0" "$lib"; then
        rm -rf "$tmpd"
        bad="$(_libzrc_bad_versions)"
        if [ -z "$bad" ]; then
            ok "libzrc.so.0 rebuilt against lib/stubs (dlsym@GLIBC_2.2.5)"
            return 0
        fi
        fail "libzrc.so.0 still needs ${bad% } after rebuild"
    else
        rm -rf "$tmpd"
        fail "Rebuild of libzrc.so.0 failed – see $LOG_FILE"
    fi
    cp -p "$bak" "$lib" && info "  Original libzrc.so.0 restored from backup"
    return 1
}

# =============================================================================
# Banner
# =============================================================================

printLine
printf "\n\033[1m  IHateWeblogic – Forms & Reports 14.1.2 Patch Apply\033[0m\n" | tee -a "$LOG_FILE"
printf "  Host        : %s\n" "$(_get_hostname)"              | tee -a "$LOG_FILE"
printf "  Date        : %s\n" "$(date '+%Y-%m-%d %H:%M:%S')"  | tee -a "$LOG_FILE"
printf "  Apply       : %s\n" "$APPLY"                         | tee -a "$LOG_FILE"
printf "  Check-only  : %s\n" "$CHECK_ONLY"                    | tee -a "$LOG_FILE"
printf "  Log         : %s\n" "$LOG_FILE"                      | tee -a "$LOG_FILE"
printLine

# =============================================================================
# Pre-checks
# =============================================================================

section "Pre-checks"

# --- ORACLE_HOME + F&R install ------------------------------------------------
[ -n "$ORACLE_HOME" ] \
    && ok "ORACLE_HOME = $ORACLE_HOME" \
    || { fail "ORACLE_HOME not set in environment.conf"; EXIT_CODE=2; print_summary; exit $EXIT_CODE; }

# Component detection: this project supports Reports-only installs, so
# neither forms/ nor reports/ is individually mandatory – but at least one
# of them must exist (06-oracle_install_forms_reports.sh must have run).
HAS_FORMS=false
[ -d "$ORACLE_HOME/forms" ] && HAS_FORMS=true
HAS_REPORTS=false
[ -d "$ORACLE_HOME/reports" ] && HAS_REPORTS=true

if ! $HAS_FORMS && ! $HAS_REPORTS; then
    fail "Neither forms/ nor reports/ found under $ORACLE_HOME"
    fail "  Run 06-oracle_install_forms_reports.sh --apply first"
    EXIT_CODE=2; print_summary; exit $EXIT_CODE
fi

$HAS_FORMS   && ok "Forms installed: $ORACLE_HOME/forms"   || info "Forms not installed – Forms-specific patches will be skipped"
$HAS_REPORTS && ok "Reports installed: $ORACLE_HOME/reports" || info "Reports not installed – Reports-specific patches will be skipped"

# Cross-check against the declared intent (informational only – the
# directory check above is the authoritative source of truth)
case "${INSTALL_COMPONENTS:-}" in
    FORMS_ONLY)
        $HAS_REPORTS && warn "INSTALL_COMPONENTS=FORMS_ONLY but reports/ exists in ORACLE_HOME" ;;
    REPORTS_ONLY)
        $HAS_FORMS && warn "INSTALL_COMPONENTS=REPORTS_ONLY but forms/ exists in ORACLE_HOME" ;;
esac

# --- OPatch binary -----------------------------------------------------------
OPATCH="$ORACLE_HOME/OPatch/opatch"
[ -x "$OPATCH" ] \
    && ok "OPatch found: $OPATCH" \
    || { fail "OPatch not executable: $OPATCH"; EXIT_CODE=2; print_summary; exit $EXIT_CODE; }

OPATCH_VER="$("$OPATCH" version 2>/dev/null | grep 'OPatch Version' | awk '{print $NF}')"
ok "$(printf "%-28s %s" "OPatch version:" "${OPATCH_VER:-unknown}")"

# --- Java + PATCH_STORAGE ----------------------------------------------------
[ -x "$JDK_HOME/bin/java" ] \
    && ok "JDK_HOME = $JDK_HOME" \
    || { fail "java not executable: $JDK_HOME/bin/java"; EXIT_CODE=2; print_summary; exit $EXIT_CODE; }

[ -n "$PATCH_STORAGE" ] \
    && ok "PATCH_STORAGE = $PATCH_STORAGE" \
    || { fail "PATCH_STORAGE not set in environment.conf"; EXIT_CODE=2; print_summary; exit $EXIT_CODE; }

# --- oraInst.loc (system-wide pointer, created by root in 03-root_user_oracle.sh) ---
ORA_INST_LOC="/etc/oraInst.loc"
INVPTR_ARGS=()
[ -f "$ORA_INST_LOC" ] \
    && { ok "oraInst.loc found: $ORA_INST_LOC"; INVPTR_ARGS=(-invPtrLoc "$ORA_INST_LOC"); } \
    || warn "oraInst.loc not found – opatch will use system default"

# --- libzrc.so.0 vs. lib/stubs glibc (Forms relink, OL9) ---------------------
_fix_libzrc_glibc || { EXIT_CODE=2; print_summary; exit $EXIT_CODE; }

# --- Compose the wanted patch list from component detection -------------------
# INSTALL_PATCHES_FR_COMMON applies if forms/ or reports/ exists,
# INSTALL_PATCHES_REPORTS if reports/ exists; FORMS and the
# bidi one-off only apply when their precondition is met.
PATCHES_WANTED=""
# Patches for components that only the Forms & Reports installer brings
# (e.g. FMW PERL oracle.perlint) – applied if Forms or Reports is installed
{ $HAS_REPORTS || $HAS_FORMS; } && PATCHES_WANTED="$PATCHES_WANTED ${INSTALL_PATCHES_FR_COMMON:-}"
# Forms before Reports: a Reports QPR rebuilds libzrc.so.0 against the
# system glibc, which breaks a following Forms relink (see _fix_libzrc_glibc)
$HAS_FORMS   && PATCHES_WANTED="$PATCHES_WANTED ${INSTALL_PATCHES_FORMS:-}"
$HAS_REPORTS && PATCHES_WANTED="$PATCHES_WANTED ${INSTALL_PATCHES_REPORTS:-}"
[ "${REPORTS_BIDIPARENTHESIS:-}" = "YES" ] && PATCHES_WANTED="$PATCHES_WANTED ${INSTALL_PATCHES_FR_OPTIONAL:-}"
# Bundled JDK oracle_common/jdk last: nothing of the home runs on it during the
# other patches anyway (stop gate), and a JDK problem does not block the QPRs
{ $HAS_REPORTS || $HAS_FORMS; } && PATCHES_WANTED="$PATCHES_WANTED ${FMW_JDK_PATCH_NR:-}"
PATCHES_WANTED="$(printf "%s" "$PATCHES_WANTED" | xargs)"   # normalize whitespace

printList "INSTALL_PATCHES_FR_COMMON" 28 "${INSTALL_PATCHES_FR_COMMON:-(empty)}"
printList "INSTALL_PATCHES_REPORTS" 28 "${INSTALL_PATCHES_REPORTS:-(empty)}"
printList "INSTALL_PATCHES_FORMS"   28 "${INSTALL_PATCHES_FORMS:-(empty)}"
printList "FMW_JDK_PATCH_NR"        28 "${FMW_JDK_PATCH_NR:-(empty)}"
printList "Wanted (this host)"      28 "${PATCHES_WANTED:-(none)}"

if [ -z "$PATCHES_WANTED" ]; then
    printf "\n" | tee -a "$LOG_FILE"
    ok "No Forms/Reports-specific patches apply to this host – nothing to do."
    info "  WLS patches (INSTALL_PATCHES) already cover the shared ORACLE_HOME."
    print_summary
    exit $EXIT_CODE
fi

# =============================================================================
# Current patch inventory
# =============================================================================

section "Installed Patch Inventory"

CURRENT_PATCHES="$("$OPATCH" lspatches "${INVPTR_ARGS[@]}" 2>/dev/null)"
printf "%s\n" "$CURRENT_PATCHES" | tee -a "$LOG_FILE"

# --- Automatic rollback of superseded QPRs -------------------------------------
# A newer QPR supersedes (and conflicts with) the one it replaces – roll the
# old one back first, same idiom as the 23335292 pre-check in
# 05-oracle_patch_weblogic.sh.
declare -A SUPERSEDES=(
    [39600348]=38827528   # Reports QPR Aug 2026 supersedes Jan 2026
    [39842516]=38874285   # Forms QPR Sep 2026 supersedes Jan 2026
    [40313904]=39842516   # Forms QPR Dec 2026 supersedes Sep 2026 (OPatch: subset, live 2026-12-16)
    [39951765]=38590500   # PERL SPU Sep 2026 (CPU Oct) supersedes Jan 2026 – same oracle.perlint
)
for _new in $PATCHES_WANTED; do
    _old="${SUPERSEDES[$_new]:-}"
    [ -z "$_old" ] && continue
    if echo "$CURRENT_PATCHES" | grep -q "^${_old};"; then
        warn "Patch $_old is superseded by $_new – rolling back $_old first"
        if $APPLY; then
            "$OPATCH" rollback -silent -id "$_old" "${INVPTR_ARGS[@]}" 2>&1 | tee -a "$LOG_FILE"
            ROLLBACK_RC=${PIPESTATUS[0]}
            if [ "$ROLLBACK_RC" -ne 0 ]; then
                fail "Rollback of superseded patch $_old failed (rc=$ROLLBACK_RC)"
                EXIT_CODE=2; print_summary; exit $EXIT_CODE
            fi
            ok "Patch $_old rolled back"
            CURRENT_PATCHES="$("$OPATCH" lspatches "${INVPTR_ARGS[@]}" 2>/dev/null)"
        else
            info "Would roll back patch $_old before applying $_new (use --apply)"
        fi
    fi
done
unset _new _old

PATCHES_TO_APPLY=""
for _p in $PATCHES_WANTED; do
    if echo "$CURRENT_PATCHES" | grep -q "^${_p};"; then
        ok "$(printf "Patch %-12s already installed – skip" "$_p")"
    else
        PATCHES_TO_APPLY="$PATCHES_TO_APPLY $_p"
        info "$(printf "Patch %-12s not installed – will check/apply" "$_p")"
    fi
done
unset _p
PATCHES_TO_APPLY="${PATCHES_TO_APPLY# }"

if [ -z "$PATCHES_TO_APPLY" ]; then
    ok "All applicable Forms/Reports patches already installed – nothing to do"
    print_summary
    exit $EXIT_CODE
fi

# --- FMW JDK patch (bundled oracle_common/jdk): OPatch + process gate --------
# README of 40348873: OPatch >= 13.9.4.2.20, "opatch apply -jre <custom JDK>",
# never the bundled JDK itself; no process may run on it (Reports engines/tools).
FMW_JDK_DIR="$ORACLE_HOME/oracle_common/jdk"
_is_fmw_jdk() { [ -n "${FMW_JDK_PATCH_NR:-}" ] && [ "$1" = "$FMW_JDK_PATCH_NR" ]; }
if [ -n "${FMW_JDK_PATCH_NR:-}" ] && [[ " $PATCHES_TO_APPLY " == *" $FMW_JDK_PATCH_NR "* ]]; then
    info "$(printf "Bundled JDK %-12s %s" "before:" "$("$FMW_JDK_DIR/bin/java" -version 2>&1 | head -1)")"
    if [ "$(printf '%s\n%s\n' "${OPATCH_VER:-0}" "13.9.4.2.20" | sort -V | head -1)" != "13.9.4.2.20" ]; then
        fail "Patch $FMW_JDK_PATCH_NR needs OPatch >= 13.9.4.2.20 (installed: ${OPATCH_VER:-unknown}) – 05-oracle_patch_weblogic.sh first"
        EXIT_CODE=2; print_summary; exit $EXIT_CODE
    fi
    _jpids="$(pgrep -f "$FMW_JDK_DIR/bin/java" 2>/dev/null | tr '\n' ' ')"
    if [ -n "$_jpids" ]; then
        if $APPLY; then
            fail "Processes still run on the bundled JDK ($FMW_JDK_DIR): PIDs $_jpids – stop the domain (01-Run/startStop.sh stop-all --apply)"
            EXIT_CODE=2; print_summary; exit $EXIT_CODE
        fi
        warn "Processes run on the bundled JDK ($FMW_JDK_DIR): PIDs $_jpids – must be stopped before --apply"
    else
        ok "No process runs on the bundled JDK ($FMW_JDK_DIR)"
    fi
    unset _jpids
fi

# =============================================================================
# Dry-run exit
# =============================================================================

if ! $APPLY && ! $CHECK_ONLY; then
    printf "\n" | tee -a "$LOG_FILE"
    warn "Dry-run – pass --apply to apply patches, --check-only for conflict check."
    info "Would apply patches (in order):"
    for _p in $PATCHES_TO_APPLY; do
        info "  Patch $_p  →  $PATCH_STORAGE/patches/$_p/"
    done
    unset _p
    print_summary
    exit $EXIT_CODE
fi

# =============================================================================
# Extract + Conflict check
# =============================================================================

section "Conflict Check"

STAGING_BASE="$ORACLE_BASE/tmp/fr_patches_$$"
mkdir -p "$STAGING_BASE" || {
    fail "Cannot create patch staging directory: $STAGING_BASE"
    EXIT_CODE=2; print_summary; exit $EXIT_CODE
}

for _p in $PATCHES_TO_APPLY; do
    PATCH_ZIP="$(_select_patch_zip "$PATCH_STORAGE/patches/$_p" "$_p")"
    SELECT_RC=$?
    if [ "$SELECT_RC" -eq 1 ]; then
        fail "Patch ZIP not found for patch $_p in: $PATCH_STORAGE/patches/$_p/"
        fail "  Expected: p${_p}_*.zip"
        info "  Download first: 04-oracle_pre_download.sh --apply --mos"
        archive_pull_hint
        rm -rf "$STAGING_BASE"
        EXIT_CODE=2; print_summary; exit $EXIT_CODE
    elif [ "$SELECT_RC" -eq 2 ]; then
        fail "Patch $_p has multiple product-version variants – cannot pick automatically:"
        for _f in "$PATCH_STORAGE/patches/$_p"/p${_p}_*.zip; do
            fail "  $(basename "$_f")"
        done
        unset _f
        fail "  None or more than one matches 14.1.2 – remove the unwanted variant(s) and re-run"
        rm -rf "$STAGING_BASE"
        EXIT_CODE=2; print_summary; exit $EXIT_CODE
    fi
    ok "Patch $_p ZIP: $(basename "$PATCH_ZIP")"
    patch_zip_sha_check "$PATCH_ZIP" "$_p"

    check_patch_zip "$PATCH_ZIP" "$_p" "$FMW_PRODUCT_RELEASE" || {
        fail "Patch $_p failed ZIP validation - aborting before extraction (see check_patch_zip message above)"
        rm -rf "$STAGING_BASE"
        EXIT_CODE=2; print_summary; exit $EXIT_CODE
    }

    info "Extracting patch $_p to staging..."
    unzip -q "$PATCH_ZIP" -d "$STAGING_BASE" || {
        fail "unzip failed: $PATCH_ZIP"
        rm -rf "$STAGING_BASE"
        EXIT_CODE=2; print_summary; exit $EXIT_CODE
    }
    ok "Patch $_p extracted"
done
unset _p

CONFLICT_FOUND=false
for _p in $PATCHES_TO_APPLY; do
    PATCH_EXTRACT_DIR="$STAGING_BASE/$_p"
    [ -d "$PATCH_EXTRACT_DIR" ] || { warn "Patch dir not found after extract: $PATCH_EXTRACT_DIR – skip"; continue; }

    info "Conflict check: patch $_p"
    JRE_ARGS=(); _is_fmw_jdk "$_p" && JRE_ARGS=(-jre "$JDK_HOME")
    pushd "$PATCH_EXTRACT_DIR" > /dev/null || { fail "Cannot change to $PATCH_EXTRACT_DIR"; CONFLICT_FOUND=true; continue; }
    PREREQ_OUT="$("$OPATCH" prereq CheckConflictAgainstOHWithDetail \
        -ph . "${INVPTR_ARGS[@]}" "${JRE_ARGS[@]}" 2>&1)"
    PREREQ_RC=$?
    popd > /dev/null || true
    printf '%s\n' "$PREREQ_OUT" | tee -a "$LOG_FILE"

    # OPatch prints "OPatch succeeded" (rc=0) even when the prereq itself
    # failed (conflict or missing prerequisite) – evaluate the output too.
    if [ "$PREREQ_RC" -ne 0 ]; then
        fail "Conflict check failed for patch $_p (rc=$PREREQ_RC)"
        CONFLICT_FOUND=true
    elif printf '%s' "$PREREQ_OUT" | grep -q 'Prereq "checkConflictAgainstOHWithDetail" failed'; then
        _missing="$(printf '%s' "$PREREQ_OUT" \
            | sed -n 's/.*requires prerequisite patch(es) \[\([0-9, ]*\)\].*/\1/p' | tr ',' ' ' | xargs)"
        if [ -n "$_missing" ]; then
            fail "Patch $_p needs prerequisite patch(es) not present: $_missing"
            info "  Apply the WebLogic patches first: 05-oracle_patch_weblogic.sh --apply"
        else
            fail "Conflict check for patch $_p failed – see output above"
        fi
        CONFLICT_FOUND=true
        unset _missing
    else
        ok "No conflicts for patch $_p"
    fi
done
unset _p PREREQ_OUT

if $CONFLICT_FOUND; then
    fail "Conflicts detected – aborting. Resolve conflicts before applying."
    rm -rf "$STAGING_BASE"
    EXIT_CODE=2; print_summary; exit $EXIT_CODE
fi

if $CHECK_ONLY; then
    ok "Check-only mode – conflict check passed for all patches, none applied"
    rm -rf "$STAGING_BASE"
    print_summary; exit $EXIT_CODE
fi

# =============================================================================
# Apply Patches
# =============================================================================

section "Apply Patches"

PATCHES_APPLIED=""
for _p in $PATCHES_TO_APPLY; do
    PATCH_EXTRACT_DIR="$STAGING_BASE/$_p"

    printf "\n" | tee -a "$LOG_FILE"
    info "$(printf "Applying patch %-12s ..." "$_p")"
    printLine
    # A Reports patch applied earlier in this run may have rebuilt libzrc.so.0
    case " ${INSTALL_PATCHES_FORMS:-} " in
        *" $_p "*) _fix_libzrc_glibc || { rm -rf "$STAGING_BASE"; EXIT_CODE=2; print_summary; exit $EXIT_CODE; } ;;
    esac
    printf "  Apply started: %s\n" "$(date '+%Y-%m-%d %H:%M:%S')" | tee -a "$LOG_FILE"

    pushd "$PATCH_EXTRACT_DIR" > /dev/null || { fail "Cannot change to $PATCH_EXTRACT_DIR – patch $_p not applied"; rm -rf "$STAGING_BASE"; EXIT_CODE=2; print_summary; exit $EXIT_CODE; }
    # Capture first, then log: PIPESTATUS of a pipe inside $( ) is not visible
    # here – it would report tee's status instead of opatch's.
    # FMW JDK patch: README demands -jre <external JDK>; all others: -jdk JDK_HOME
    JAVA_ARG=(-jdk "$JDK_HOME"); _is_fmw_jdk "$_p" && JAVA_ARG=(-jre "$JDK_HOME")
    APPLY_OUTPUT="$("$OPATCH" apply \
        -silent \
        "${JAVA_ARG[@]}" \
        "${INVPTR_ARGS[@]}" 2>&1)"
    APPLY_RC=$?
    popd > /dev/null || true
    printf '%s\n' "$APPLY_OUTPUT" | tee -a "$LOG_FILE"

    printf "  Apply finished: %s  (rc=%s)\n" \
        "$(date '+%Y-%m-%d %H:%M:%S')" "$APPLY_RC" | tee -a "$LOG_FILE"

    if [ "$APPLY_RC" -ne 0 ]; then
        fail "opatch apply failed for patch $_p (rc=$APPLY_RC)"
        fail "  Check: $ORACLE_HOME/cfgtoollogs/opatch/"
        rm -rf "$STAGING_BASE"
        EXIT_CODE=2; print_summary; exit $EXIT_CODE
    fi

    # rc=0 + "completed with warnings" also happens when OPatch SKIPS the patch
    # because none of its components is installed in this home
    if printf '%s' "$APPLY_OUTPUT" | grep -q "none of the components from patch are present"; then
        warn "Patch $_p skipped by OPatch – its component is not installed in this ORACLE_HOME"
        PATCHES_SKIPPED="${PATCHES_SKIPPED:-} $_p"
        continue
    fi

    # opatch apply succeeded (rc=0) but may still print "OPatch Session
    # completed with warnings" when the internal relink (make/ld) step
    # emits non-fatal linker notices. This does NOT mean the patch failed -
    # surface it explicitly instead of letting it scroll by silently.
    # See docs/06-oracle_patch_forms_reports.md for the known patterns
    # (confirmed harmless for patch 39600348, 2026-10-14).
    if printf '%s' "$APPLY_OUTPUT" | grep -qi 'completed with warnings'; then
        warn "Patch $_p: OPatch reported \"completed with warnings\" (patch itself applied OK, rc=0)"
        printf '%s' "$APPLY_OUTPUT" | grep -qE "use of .mktemp. is dangerous" \
            && warn "  Known-harmless: glibc mktemp() linker notice from Oracle's own relink code"
        printf '%s' "$APPLY_OUTPUT" | grep -qE "use of .tempnam. is dangerous" \
            && warn "  Known-harmless: glibc tempnam() linker notice from Oracle's own relink code (Forms)"
        printf '%s' "$APPLY_OUTPUT" | grep -qE "warning: -z lazyload ignored" \
            && warn "  Known-harmless: Solaris-only linker option -z lazyload ignored by GNU ld"
        printf '%s' "$APPLY_OUTPUT" | grep -qE "size of symbol .* changed from .* to" \
            && warn "  Known-harmless: linker symbol-size notice (common symbol resolved against the patched library)"
        warn "  Full output: $LOG_FILE"
    fi

    ok "Patch $_p applied successfully"
    PATCHES_APPLIED="$PATCHES_APPLIED $_p"

    if _is_fmw_jdk "$_p"; then
        info "$(printf "Bundled JDK %-12s %s" "after:" "$("$FMW_JDK_DIR/bin/java" -version 2>&1 | head -1)")"
        # every new Oracle JDK ships securerandom.source=file:/dev/random – the
        # library sets file:/dev/./urandom (same as 02b-/80- for JDK_HOME)
        _js="$FMW_JDK_DIR/conf/security/java.security"
        if grep -q '^securerandom.source=file:/dev/random$' "$_js" 2>/dev/null; then
            cp -p "$_js" "$_js.bak_$(date +%Y%m%d_%H%M%S)" \
                && sed -i 's|^securerandom.source=file:/dev/random$|securerandom.source=file:/dev/./urandom|' "$_js" \
                && ok "Bundled JDK: securerandom.source=file:/dev/./urandom (backup $(basename "$_js").bak_*)" \
                || warn "Bundled JDK: could not set securerandom.source in $_js"
        fi
        unset _js
    fi
done
unset _p
# A new Forms QPR ships a new frmsal.jar (CSPU Dec 2026) – FSAL clients need it
for _p in $PATCHES_APPLIED; do
    case " ${INSTALL_PATCHES_FORMS:-} " in
        *" $_p "*) [ "${FORMS_CLIENT_DIST:-false}" = "true" ] \
            && info "Forms QPR $_p applied – rebuild the client bundle: 09-Install/40-oracle_forms_client_bundle.sh --apply (new frmsal.jar)" \
            || info "Forms QPR $_p applied – distribute \$ORACLE_HOME/forms/java/frmsal.jar to the FSAL clients (KA204)" ;;
    esac
done
unset _p

rm -rf "$STAGING_BASE"
info "Patch staging directory removed"

# Leave the home ready for later Forms relinks (next Forms QPR, relink_all)
_fix_libzrc_glibc

# =============================================================================
# Verification
# =============================================================================

section "Verification"

printf "\n" | tee -a "$LOG_FILE"
info "Running: opatch lspatches"
"$OPATCH" lspatches "${INVPTR_ARGS[@]}" 2>&1 | tee -a "$LOG_FILE"

FINAL_INVENTORY="$("$OPATCH" lspatches "${INVPTR_ARGS[@]}" 2>/dev/null)"
for _p in $PATCHES_APPLIED; do
    if echo "$FINAL_INVENTORY" | grep -q "^${_p};"; then
        PATCH_DESC="$(echo "$FINAL_INVENTORY" | grep "^${_p};" | cut -d';' -f2)"
        ok "$(printf "Patch %-12s confirmed: %s" "$_p" "$PATCH_DESC")"
    else
        fail "$(printf "Patch %-12s NOT found after apply!" "$_p")"
    fi
done
unset _p
for _p in ${PATCHES_SKIPPED:-}; do
    warn "$(printf "Patch %-12s SKIPPED – component not installed in this home" "$_p")"
done
unset _p

printf "\n" | tee -a "$LOG_FILE"
if [ -f "${DOMAIN_HOME:-/nonexistent}/config/config.xml" ]; then
    # existing domain = maintenance run (07-Maintenance/82-)
    info "Next step: 01-Run/startStop.sh start-all --apply, then smoke test 09-Install/15-"
else
    info "Next step: create FMW repository schemas"
    info "  00-Setup/database_rcu_sec.sh --apply  (if not already done)"
    info "  09-Install/07-oracle_setup_repository.sh --apply"
fi

# =============================================================================
print_summary
exit $EXIT_CODE
