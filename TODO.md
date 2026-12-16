# IHateWeblogic – Open Items / TODO

Only what is still open (state 2026-12-16). Everything finished is described
in the folder READMEs, in [CHANGELOG.md](CHANGELOG.md) and in `git log`; the
review of 2026-10-19/20 is summarised in each README ("Review 2026-10-19").
Overview and status: [docs/project_status.md](docs/project_status.md#project-status).

## Oracle ACE submission – publication readiness (assessment 2026-11-10)

Assessment: idea very good, implementation and quality good (three customer
environments live), visuals good since the SVG diagrams, completion good for a
1.0. Points 0 to 5, 7 and 9 of the list are done (2026-11-10 / 11,
[CHANGELOG.md](CHANGELOG.md)). Open:

- [ ] **6. Showcase** (`status.sh`, `clone_check`, analysis PDF page, smoke
  test) + blog article on pipperr.de linked both ways.
  - [ ] **Blog idea (2026-12-02): "APEX 26.2 – REST Workshop gone, SQL
    Developer Web all or nothing"** (German, pipperr.de): desupport (Release
    Notes, Oracle blog), the five switches measured on the test host, the
    customer pitfalls (APEX user, alias 404, "service disabled", orphaned
    workspace schemas, pop-up blocker, session exchange = SSO), security
    assessment REST Workshop vs. SQL Developer Web, flat list instead of the
    tree + tree query; angle "looks modern ≠ built for use": only the
    handler editor is better, everything else (flat list, three page levels,
    pop-up, one session per schema, tours, five switches, weaker security)
    is worse – one gets used to it; REST modules belong in scripts in git,
    the GUI for looking only – material in
    [ords_rest_interface.md §3](80-FMW-Architecture/ords_rest_interface.md#3-maintenance).
    Part 2 "Where is APEX going?": timeline of the documented steps 26.1 →
    26.2 (APEXlang, VS Code extension 26.3, SQLcl Projects,
    `APEX_APPLICATION_ADMIN` working copy / lock APIs "for CI/CD and
    AI-assisted development", REST authoring moved to ORDS) – own assessment
    (look & feel, builder vs. VS Code) clearly marked as opinion.
- [ ] **8. Reviewer-visible test gaps:** the entries "Fresh domain with the
  new `08-` template", "`clone_check.sh --apply` file places" and "Full
  Reports-only domain creation" in the section below.

## Cookbooks – still to check on a fresh run / at the customer

The findings of the cookbook style rewrite (2026-11-04) are fixed (`git log`).
Still open:

- [ ] **Patch cookbooks – findings of the first Windows 12.2.1.19 run (CSPU Nov 2026, feedback 2026-12-04)**,
  to carry into the Linux / Windows cookbook templates and the cookbook skill (2026-12-09: in the 12c
  `linux/` and `windows/` cookbooks of the CSPU Nov 2026 blueprint; still open: the cookbook skill and
  the 14c cookbooks of the next cycle):
  - JDK step: say **there** "do not start the domain after the JDK switch before the LibOVD bundle is in"
    (JDK >= 8u331 without it: console / EM fail) – the hint in the LibOVD step alone came too late;
  - unpack loop: filter `*.zip` (not `p*.zip` – some ZIPs were skipped), files only, check the exit code of
    `tar` / `unzip` per file, compare the number of directories with the number of ZIPs;
  - Windows: unpack the WLS SPB into a short path (e.g. `C:\OracleSoftware`) from the start, keep it until the
    acceptance (SPB rollback needs it); the path-length check (> 240 characters) gives false alarms – information
    only, no stop;
  - Windows JDK link: `mklink /D` (symbolic link) works as well as a junction – accept both, read the new JDK
    path again from the log file before the link is set (window may have changed);
  - create the backup directory before the first `Copy-Item` (else a FILE of that name is created); all
    `opatch prereq` calls with `2>&1`; download an ADF conflict-fix one-off in advance (no internet in the window);
  - a WebGate bundle supersedes older WebGate one-offs – expected "will be rolled back", not a conflict;
  - Node Manager without SSL: `startComponent` / `stopComponent` can fail to connect – fallback WLST
    `nmConnect(..., nmType='plain')` + `nmStart` / `nmKill(serverType='ReportsServerComponent')`; cause to verify
    (the domain export showed `nm-type` Plain).
- [ ] `cmdkey` / `userid=` report runs as POST (Reports cookbook 9.8 / 9.11,
  Font step 7 test PDF via `destype=cache`) on a customer host.
- [ ] Windows Builder: German `mklink` / `setx` messages, `rwconverter
  cmdfile=`, PowerShell 5.1 POST against the internal CA.
- [ ] Autostart / start-stop: generated `report_env.sh` (values from step 0)
  and `start_wls_all.sh` reading `patch_install.ini` – first real run.

## Patch cycle CSPU December 2026 – remaining

Applied on the test host 2026-12-16 (FMW home incl. Forms QPR 40313904 and the
first bundled-JDK patch 40348873, DB MRP 40384939, APEX 26.2.2) and the library
switched (release `v1.0.202612`) – details, runtimes, open points:
[`70-Customer-Projects/FormsReports14_patch_cspu_2026-12/`](70-Customer-Projects/FormsReports14_patch_cspu_2026-12/README.md)
(November: [frozen folder](70-Customer-Projects/FormsReports14_patch_cspu_2026-11/README.md)).
Customer cookbooks stay at the November state in this cycle (decision 2026-12-16).
Next cycle: **CPU January 2027** (2027-01-19, also the Java CPU) – `patch_cycle_analysis.sh prepare`.

- [ ] **Reports QPR 40357873 (14c) / 40357906 (12c) – addendum** when on MOS (KA1182 lists
  them, patch search empty 2026-12-16): CSV row, `SUPERSEDES [40357873]=39600348`, guides;
  CVE-2026-127483 (4.7, local) stays open until then.
- [ ] **OHS = Apache 2.4.62** after the December bundle – the Apache 2.4.72 CVEs (mod_http2 /
  mod_ssl 9.8) are open in OHS; watch the next OHS bundle (relevant only with an OHS instance).
- [ ] **`09-db_patch_rcu.sh --mrp` rollback step** (`rollback=` in `patches_db.csv`, 2026-12-16):
  dry-run and the conflict parsing tested; the `--apply` path runs with the next MRP that
  replaces a one-off (the December MRP was applied by hand).
- [ ] **`06-` FMW JDK path** (`-jre`, process gate, SecureRandom fix): the test host already had
  40348873 (applied by hand) – first `--apply` at the next bundled-JDK patch or on a fresh home.
- [ ] **CVE-2026-127467 (Forms 12c)** mapped to no 12c patch in CPU471, **CVE-2026-127566 /
  -127511 / -144304 (Oracle Analytics)** to no patch in CPU472 – ask Oracle (SR) before telling a
  customer they are closed.
- [ ] **12c blueprint December 2026** – folder written 2026-12-16
  ([FormsReports12_patch_cspu_2026-12/](70-Customer-Projects/FormsReports12_patch_cspu_2026-12/README.md)),
  READMEs read online 2026-12-16 and worked in; FMW JDK SPU 40350247 ZIPs read (1.8.0_513-b04,
  replaces the whole `oracle_common/jdk` incl. `cacerts` / `java.security`, steps rewritten); open: Reports 40357906 addendum (registered, not released; SR text in the local Patch-Doku),
  first run (Linux / Windows); `rules/patch_windows_na.txt`:
  Forms fallback 38744525 can go once 40384992 is the target.
- [ ] **`40-` frmsal freshness check** (read-only: bundle `frmsal` ≠ home `frmsal.jar` → WARN) –
  the December Forms QPR showed the need.

- [ ] **Forms & Reports 12.2.1.19 CSPU Nov 2026 – blueprint, open after 2026-12-09**
  ([FormsReports12_patch_cspu_2026-11/](70-Customer-Projects/FormsReports12_patch_cspu_2026-11/README.md),
  `linux/` + `windows/`):
  - Windows steps marked `PRUEFEN:` have run on no host yet: ORDS standalone as an NSSM service
    on Oracle JDK 21 (step 03, incl. moving ORDS out of Tomcat and nginx `/ords/` ->
    `127.0.0.1:8081`), Tomcat on Temurin 21 (step 04: Procrun `//US// --Jvm=`, `cacerts`
    comparison, appendices B / C), nginx log rotation under a service account (step 02, 9.4b –
    the SYSTEM variant ran 2026-12-14), robocopy clean-up of
    `stage\` and the ORA-02298 SQL pattern; take `Erwartet:` from the first real run;
  - ORDS standalone on Windows: Oracle documents no Windows service (ORDS 26.3 guide) – does
    Oracle Support accept NSSM, does NSSM stop the JVM cleanly, does `collect_ords_apex.ps1`
    recognise an NSSM ORDS service (see "PowerShell tools on Windows – rest");
  - SHA-256 of `ords-latest` 26.3.2 into the download CSV of step 03;
  - Linux: no 12.2.1.19 run of the November set reported yet; whether SPBAT works on a Linux 12c
    home as on both Windows homes (Linux README still says `napply`);
  - ORDS 26.4 (announced for winter 2026, Tomcat 10 / WebLogic 15 only, standalone unaffected):
    check the release notes when it ships, then the Java line (next LTS Java 25) for ORDS
    standalone; Apache Tomcat 9.0.x support ends 2027-03-31 – customers with own Tomcat apps
    need a plan for 9.1 / 10.1;
  - carry the findings of the Windows runs into `70-Customer-Projects/cookbook-Skill.md` (entry
    "Patch cookbooks – findings of the first Windows 12.2.1.19 run" below: most are in the
    `windows/` cookbooks since 2026-12-09, the skill text is not updated yet).
- [ ] **Reports Builder on Windows: step 1.5 SecureRandom** changed to "check, do not change"
  on 2026-12-09 (`14-ReportsBuilder/ReportBuilder_Windows_Kochbuch_de.txt` / `_en.txt`) – not run
  as written yet; Builder hosts set up with the old step carry `file:/dev/./urandom`: reset to
  `file:/dev/random` at the next visit.

- [ ] **`09-db_patch_rcu.sh --mrp --apply`** – first real run with the next
  MRP (dry-run tested 2026-11-18 / 2026-12-16; the November and December MRPs
  were applied by hand) – [09-db_patch_rcu.md](60-RCU-DB-19c/docs/09-db_patch_rcu.md#monthly-mrp-in-place-cspu-months----mrp);
  plus: does AutoUpgrade `recommended` deliver the MRP for a new home?
- [ ] **OpenSSL CVE-2026-72897** (DB 19.32–19.33, Oracle's own crypto):
  no 19c fix named in CPU431 – check the next MRP / RU.

- [ ] **Data Pump Bundle Patch on Windows:** 40057600 (19.33, delivered only
  as `…_Generic.zip`, platform id 0) is refused by OPatch on a Windows DB
  home as "wrong platform" (customer 2026-11, no SR). Re-test with the Data
  Pump bundle of the next RU (January 2027); if it still fails: SR or
  document as "Linux only" –
  [oracle_patch_basics.md](80-FMW-Architecture/oracle_patch_basics.md) §3.
- [ ] **Unique Patch ID (ARU) – rest** (column `aru` in the patch CSVs and
  the check in the download / apply scripts and the customer patch analysis
  done 2026-11-17): the same in `cve_inventory.sh`; the ARU of ZIPs without an
  OPatch inventory (SPB, JDK, OPatch) only from the MOS download link
  (`…?aru=<ARU>&patch_file=…`) – getMOSPatch does not print it.
  Background: [oracle_patch_basics.md](80-FMW-Architecture/oracle_patch_basics.md) §4.
- [ ] **Client JREs** (Java Web Start / FSAL) of the Forms users: CSPU Nov
  2026 JRE 8u513-b04 (Patch 40239650; the October target 40186686 /
  8u511-b26 is affected by the November Java CVEs) via the customer's
  software distribution, same bitness as the WebUtil DLLs, test the
  code-signing trust after the update – JSSE runs on the client, see
  [forms_runtime_architecture.md §1.2](80-FMW-Architecture/forms_runtime_architecture.md#12-threat-model-of-a-client-side-tls-jsse-flaw).
## Tests that need a client or a fresh install

- [ ] **Forms client distribution via URL** – rest of the Windows test plan
  ([concept 40 §8 / §12](09-Install/docs/40-forms_client_distribution.md))
  – install + FSAL start since 2026-10-23, update and self-update round since
  2026-12-15 (setup 1.0.2 → 1.0.3, old `jre-*.zip` → the 27 MB runtime, Forms
  runs). Open: offline start, `-Rollback`, JACOB / Excel, `AllSigned` +
  Authenticode signature of the script, German date / number formats with the
  `de,en` runtime
  ([java_jlink_forms_env.md §3.1](80-FMW-Architecture/java_jlink_forms_env.md#31-size-of-the-download--what-still-helps));
  FSAL tests 12 / 13 see "FSAL client" under Scripts.
  - [ ] customer with own client jars (2026-11-24): two look-and-feel /
    table beans use `sun.misc.BASE64*` (removed since Java 9) – ask whether
    those features work under FSAL, rebuild with `java.util.Base64` or newer
    library version; `40-` now warns and adds modules found by `jdeps`
    (`java.sql` default) – [java_jlink_forms_env.md §3.2](80-FMW-Architecture/java_jlink_forms_env.md#32-own-jars-of-the-application-javabeans-pjcs)
- [ ] **Windows client**: Java Web Start start of the test form (FSAL done
  2026-10-23), signed vs. unsigned `jacob.jar`, revocation check
  of Java Web Start with a CA without CRL/OCSP, real OLE call (Excel);
  Forms **pool vs. session** criterion and RSS of a real session
  (`06-FormsDiag/forms_perf_analyse.sh`).
- [ ] `01-setup-interview.sh` interactively (questions `REPORTS_SECURITY`,
  embedded LDAP password, Reports server admin, `FORMS_TMP`).
- [ ] **Fresh domain with the new `08-` template** (2026-11-03): Node Manager
  credentials and embedded-LDAP `cn=Admin` password set at `writeDomain` –
  then the first `11-` start and `13-` must run without "Access denied" /
  `error 49` and without the `13-` restart path (bind fails →
  `setCredential` → restart, still in place for older domains).
- [ ] `startStop.sh`: the "Node Manager running without autostart" path
  (`start-all` / `stop-all` through `fmw_ctl.sh` incl. ORDS ran live
  2026-10-24/26).
- [ ] `09-Install/07-` on a fresh database: `-databaseType EBR` with
  `-createRepository`, profile assignment right after RCU, FAIL path of the
  `db_securefile=FORCE` pre-check.
- [ ] Full Reports-only domain creation (`INSTALL_COMPONENTS=REPORTS_ONLY`,
  so far verified with WLST offline only).
- [ ] `08-SSL` modes `EASYRSA` and `REQUEST` end-to-end.
- [ ] `08-` loopback block (SSL off, Coherence unicast) in a **new** domain –
  tested offline on a domain copy and online on the existing domain only.
- [ ] **Clone test – rest**: way 3 (VM clone, new RCU prefix,
  `reassociateSecurityStore`) ran on the test host (same DB, prefix `CLN`) and
  at a customer (Reports only, other DB) on 2026-11-10. Still open: the full
  golden-image recipe of
  [clone_golden_image.md §6](80-FMW-Architecture/clone_golden_image.md) with
  `13-` / `40- --apply` on the clone, a clone of a domain **with Forms**, way 2
  (re-bind to a copied repository).
- [ ] **`02-Checks/clone_check.sh --apply` file places** (2026-11-10:
  `startup.properties` `AdminURL`, `bin/*.sh` `ADMIN_URL`, emoms 3 files,
  engine `jvmOptions`): tested only in an isolated copy – first run on a real
  domain with these findings, then restart and re-check.
- [ ] **Public knowledge-base cookbooks** (2026-11-10,
  [localhost](70-Customer-Projects/FormsReports14_linux_localhost/README.md),
  [clone](70-Customer-Projects/FormsReports14_linux_clone/README.md)): the
  write steps come from the customer runs; untested as written: the WLS_FORMS
  WLST steps (listen / SSL / Coherence) of the localhost cookbook, `curl -K -`
  for `showjobs` in the clone cookbook (stdin form checked, not against
  `showjobs`), the manual stop/start path without autostart.
- [ ] **HTML parameter form – test plan 1–5**
  ([§9](04-ReportsFonts/HTML_ParameterForm_Fonts.md)): font names with a
  space via PPD key (1) and via PostScript name (2), HTML report body
  (`desformat=html` / `htmlcss`) on the same screen-printer path (3),
  `--encoding` for `AL32UTF8` umlauts / `€` (4) and `WE8ISO8859P15` (5).
- [ ] **Reports fonts – open points**
  ([reports_fonts_architecture.md §8](80-FMW-Architecture/reports_fonts_architecture.md)):
  does the engine respect the `fsType` embedding flag of bought fonts; Windows
  server: `REPORTS_FONT_DIRECTORY` = `C:\Windows\Fonts` without a copy (test at
  the Windows customer); Cambria → Caladea (not in the OL 9 base repos);
  fonts per report from the report XML for the export tooling.
- [ ] **PRTG REST Custom v2 sensor** for `getserverinfo`
  ([reports_monitoring_getserverinfo.md §7.3.1 / §8](80-FMW-Architecture/reports_monitoring_getserverinfo.md)):
  live test – URL-encoding of `%restpassword` in the POST body, sensor state
  when an XPath finds no value, mapping of the `count()` result.
- [ ] **RCU DB (`60-RCU-DB-19c`) after the review of 2026-11-02** (audit
  trail growth checked 2026-11-10 – OK): `06-` / `09-Install/07-` on a
  PDB **before** RCU (registry missing – checked read-only in `CDB$ROOT`
  only); first customer run of the new `01-` "patch first, then install"
  route (live on the test host with `--target-home`); research why
  `runInstaller -applyRU` fails with "Invalid Home" on FMW hosts
  (AttachHome log, inventory permissions).

## Security hardening

- [ ] **Own Forms / Reports hardening document + collector / analysis security section** (noted
  2026-12-16 after the `restrictedURLparams=ALL` test,
  [forms_runtime_architecture.md §2.2](80-FMW-Architecture/forms_runtime_architecture.md#22-url-parameters--restrictedurlparams)):
  - Draft one hardening page for the Forms & Reports application layer (today spread over
    `security_overview.md` §3, `stig_weblogic_forms_reports.md`, `09-Install/docs/80-oracle_security.md`,
    `14-forms-detail-settings.md`, the local CVE mitigation notes of the December cycle): `formsweb.cfg`
    (`restrictedURLparams`, `allow_debug`, test form in `[default]`, `userid=`), `default.env`
    (`FORMS_RESTRICT_ENTER_QUERY` – FALSE on the test host, `14-` does not set it), WebUtil
    `accessControl`, Reports web commands / `cgicmd.dat`, Nginx `/forms/` allow list, loopback ports.
    Each with Oracle default, our value, test, way back.
  - `restrictedURLparams=ALL` usable only when the form stands in the section: `14-` writes `form=` into
    `FORMS_CLIENT_CONFIG`, `40-` builds the start URL without `form=` (new switch, e.g.
    `FORMS_URLPARAMS_ALL=true`), then test on the test host incl. the Windows client. Test config kept:
    `formsweb.cfg.test_restrictedURLparams_ALL_20261216` (test host, not in Git).
  - Collector `collect_fmw_env.sh` (security section `46_security.txt`) + the analysis: read
    `restrictedURLparams`, `allow_debug`, `form=` / `userid=` in `[default]` and per section,
    `FORMS_RESTRICT_ENTER_QUERY`, WebUtil `accessControl`; rate them against the hardening page (WARN /
    INFO) and show them in the "Security" part of both reports. Run `make_customer_zip.sh --apply` after.
- [ ] **Library secrets (`.des3`) weaker than needed** (found 2026-11-19 with
  the wlsmon concept): key = disk UUID / `machine-id`, readable by every local
  user; `openssl -pass pass:…` puts it into the process list for a moment;
  decryption writes a clear-text file next to the `.des3` file; `ls
  /dev/disk/by-uuid | tail -1` can return another key after a disk is added (all
  secrets unreadable). Check `-pass stdin` / `fd:`, decrypt to a pipe, a stable
  key source; systemd credentials as in wlsmon section 3b as an option.
- [ ] **Remaining non-loopback sockets** (2026-10-23 everything else is on
  `127.0.0.1`, SSL ports with the demo certificate are off – `08-`,
  `13-`, `02-Checks/clone_check.sh`): `frmweb` (no bind option – SR
  question to Oracle) and the Coherence cluster port + one port on the host
  IP (MOS 2420434.1 not read yet); the firewall closes them
  ([clone_golden_image.md](80-FMW-Architecture/clone_golden_image.md)).
- [ ] **EM "Add Principal" finds no users** – libOVD config overwritten by the
  Reports server; SR draft local (`SR/`) – the LibOVD BP 39726399 of CPU Oct
  2026 does not fix it (README read 2026-10-24). Workaround: "Advanced Option" /
  WLST `grantAppRole`
  ([em_principal_search_libovd.md](80-FMW-Architecture/em_principal_search_libovd.md)).
- [ ] **Idea: configuration security scanner** for WebLogic / Forms / Reports
  (T3/IIOP, debug configs, web commands, demo certificates …) –
  [10-Monitoring/README.md](10-Monitoring/README.md). Slice 1 done 2026-11-18:
  [`02-Checks/domain_secret_check.sh`](02-Checks/domain_secret_check.sh)
  (domain key, file-read paths, admin locations, lockout, blast radius);
  live `--apply` + restart on the test host OK (NM keeps 600); open:
  collector facts for customer hosts.
- [ ] **Test host: admin password (`webadmin`) does not meet the new realm
  password rule** (12 characters, upper / lower case, digit, special
  character – `07-Maintenance/wls_password_rule.sh` 2026-11-18: fails
  length, upper case, special character). It keeps working; change it to a
  rule-conform one: realm (WLST / EM) → `security/boot.properties` of every
  server → Node Manager cache → stored WLST credentials / autostart key files
  (`30-configure_autostart.sh --apply`) → `weblogic_sec.conf.des3`
  (`00-Setup/weblogic_sec.sh --apply`) – order in
  [fmw_pwd_handling.md §5](80-FMW-Architecture/fmw_pwd_handling.md#5-what-to-observe-for-security)
  / [80-oracle_security.md §5](09-Install/docs/80-oracle_security.md#5--password-recovery).
- [ ] **Security hardening 2026-11-18 – still open** (entry page:
  [security_overview.md](80-FMW-Architecture/security_overview.md); the
  three DISA STIG changes – audit, password rule 12, lockout 3 / 30 / 15 –
  are live on the test host,
  [stig_weblogic_forms_reports.md §5](80-FMW-Architecture/stig_weblogic_forms_reports.md#5-order-of-the-open-changes)):
  - [ ] **Reports `authid` guessing not slowed down** (LDAP bind of the
    standalone server, not covered by the realm lockout –
    [reports_user_local_ldap.md §8](80-FMW-Architecture/reports_user_local_ldap.md#8-account-lockout-does-not-cover-authid-test-host-2026-11-18)):
    Nginx `limit_req` for `/reports/rwservlet` (template + `04-root_nginx.sh`)
    and monitoring of `REP-50171` / `LDAP error code 49` in
    `rwserver_diagnostic.log` (e.g. `10-Monitoring`).
  - [ ] `--undo --apply` live for `07-Maintenance/wls_audit_config.sh`,
    `wls_password_rule.sh`, `wls_lockout_config.sh` (then `--apply` again).
  - [ ] The three STIG steps for **new installations**: after `08-` / in
    `09-` (audit, password rule, lockout) – a new domain starts with the
    template values (8 / 1, no audit, 5 / 30 / 5).
  - [ ] OPSS audit (`filterPreset` Low): the loader wrote nothing into
    `DEV_IAU` (0 rows in every `E$` table) – events only in
    `servers/<srv>/logs/auditlogs/JPS/`; find out why.
  - [ ] `DefaultAuditRecorder.log` volume over some days (rotation daily,
    50 files) – add to the log housekeeping if needed.
  - [ ] WLST read-only check: service users (`RepRunner`, `monUser`,
    Reports users) not in `Administrators` / `Deployers` (STIG V-235956–60).
  - [ ] `umask` 027 for the files of our scripts without breaking files
    Nginx must read (Forms client bundle `/formsWeb`).
- [ ] **Check `opatch util deleteinactivepatches`** for FMW 14.1.2 / OPatch
  13.9.4.2.25: removes the rollback copies of superseded patches in
  `$ORACLE_HOME/.patch_storage` (scanners report old jars there) – supported
  for FMW? Test on a home copy / with the domain stopped and a snapshot; then
  add it to `07-Maintenance/patch_storage.sh` / `check_disk_space.sh` beside
  `opatch util cleanup`.

## Scripts

- [ ] **FSAL client – tests and a freshness check** (2026-12-15, [forms_fsal.md §9](80-FMW-Architecture/forms_fsal.md#9-open-points)):
  Windows client tests 12 (14c self-update of `frmsal.jar` after a Forms patch without `40- --apply`) and 13
  (proxy via `FORMS_CLIENT_JAVA_OPTIONS`) of [40-forms_client_distribution.md §8](09-Install/docs/40-forms_client_distribution.md#8-test-plan-windows-client);
  `Windows-ROOT` with `-cert_truststore forms` / `java`; `fsalJavaVersion` with a four-part value.
  Check in `90-oracle_validate.sh` (or `06-FormsDiag/forms_settings.sh`): SHA-256 of the bundle's `frmsal-*.jar`
  = `$ORACLE_HOME/forms/java/frmsal.jar`, else WARN "run 40- --apply after the Forms patch".

- [ ] **Later: database scanner `dbqa` (database quality analyser)** (idea 2026-12-15, not started).
  Own folder `70-Customer-Projects/tools/dbqa/` beside `tools/sql`, read-only, for Linux and Windows,
  goes into the customer ZIPs. Writes one report on the database behind a Forms / Reports / ORDS
  installation:
  - version, edition, OS / platform, CDB / PDB, character set
  - patch state from `sys.opatch_xml_inv` (DBMS_QOPATCH), cross-checked with `dba_registry_sqlpatch`;
    **on Windows that query can take about 9 minutes** (preprocessor pipe, measured 2026-12-15) –
    ask first or run it with a time limit, fall back to `dba_registry_sqlpatch`
  - archivelog mode, FRA usage, restore points; the last 10 backups (`v$rman_backup_job_details`)
  - init.ora parameters that are not default (`v$parameter where isdefault = 'FALSE'`)
  - audit mode (unified / mixed / traditional), active audit policies
  - health: invalid objects, `dba_registry` component state, tablespace usage, alert log errors if
    readable
  - APEX version and state (`dba_registry`, `apex_release`), ORDS schema / version
    (`ords_metadata`), the IG / orphan checks of `tools/sql`
  Connection: the scanner offers a selection at the start, read from the ORDS pool configuration
  (`databases/*/pool.xml`), the Forms configuration (`tnsnames.ora` of the FMW `TNS_ADMIN`,
  `default.env` / `formsweb.cfg`) and the Reports connections; the customer enters at least the
  `SYSTEM` password at the prompt (never on the command line, never stored). Design first (what needs
  `SYSTEM`, what needs `SYSDBA`, what a read-only account with `SELECT_CATALOG_ROLE` can do), then
  implement.

- [ ] **Collectors: jars in `DOMAIN_HOME/lib` + EM logging failure** (customer case 2026-12-04: a foreign
  `log4j-1.2.17.jar` in `DOMAIN_HOME/lib` – on the class path of **every** server – broke FMW Control:
  `/em` answers "Service is not fully initialized yet", AdminServer log "Exception while initialilizing logging
  system ... EMLoggingService.initLoggingSystem", MOS Doc ID 2874016.1; neither collector saw it):
  `collect_fmw_env.sh` / `.ps1` list `DOMAIN_HOME/lib` (name, size, date) and count the EM pattern in the
  AdminServer log; environment analysis: WARN for any jar there (class path of all servers, not patched by
  OPatch), stronger for log4j 1.x (unsupported, known CVEs), WARN "EM not usable" for the log pattern;
  `02-Checks/` check for library domains; one paragraph in the architecture doc (§7, what `DOMAIN_HOME/lib` does).

- [ ] **Audit temp jars `component_event.xlf*.jar` in `java.io.tmpdir`** (found 2026-12-03 on a
  Windows customer host, `%TEMP%`, a few per domain restart; cause and cleanup in
  [weblogic_middleware_architecture.md §7](80-FMW-Architecture/weblogic_middleware_architecture.md#temporary-files-outside-the-domain-javaiotmpdir)):
  collectors (`collect_fmw_env.sh` / `.ps1`) record count, size and oldest date of these files in the
  temp directory of the domain user -> INFO in the environment analysis above a threshold (e.g. 100 files);
  `clean_domain_tmp.sh` (and a Windows variant) optionally deletes them with the domain stopped; check on
  12.2.1.4 that the same class writes them.

- [ ] **Reports multicast scan – open points** (done 2026-11-27:
  `02-Checks/reports_network_scan.sh` extended – every `rwnetwork.conf` via
  `find`, REP-56040 / REP-50600 in the server logs, `--set-port N --apply`;
  customer tools `reports_network_scan_fmw.sh` / `.ps1`): the
  "port used by another host" refusal (`--force`) only checked by reading the
  code - first real test in a network with two environments (the customer case
  of 2026-11-26: QS / production on one port); the Windows `.ps1` on a real Windows Server
  (`reports.cmd` environment, firewall rule, UdpClient self-test); the
  UdpClient receive path not yet run (test host firewall opens 14027 only).
- [ ] **PowerShell tools on Windows – rest** (first customer run 2026-11-30
  on Windows Server 2022 / F&R 12.2.1.19: collector, export and ORDS collector
  without and with administrator rights, fixes pushed – `lspatches` needs
  administrator rights (central inventory lock), Procrun Tomcat + junctions
  found; procedure + test points in
  [Start_beim_Kunden_Windows_Kochbuch_de.txt](70-Customer-Projects/Start_beim_Kunden_Windows_Kochbuch_de.txt)).
  Still open, only a matching Windows Server shows:
  - Windows PowerShell 5.1 itself, `Read-Host -AsSecureString`, the
    `Add-Type` PBKDF2 path on .NET 4.6.2 (Server 2016);
  - `java_check_fmw.ps1`: Node Manager service parameters in the registry,
    junction detection, `jvm.dll` of `rwserver.exe`, `reports.cmd` vs.
    `reports.bat`;
  - Forms crashes: does `frmweb.exe` write `frmweb_dump_<pid>` on Windows, and
    which text does `formsapp-diagnostic*.log` show for a crashed runtime (no
    signals on Windows - the collector counts "is terminating due to signal")?
    Then extend the pattern; also the `PATH` check (jvm.dll);
  - `collect_ords_apex.ps1`: ORDS as NSSM / WinSW service (parent chain
    java -> cmd -> nssm), Windows Firewall rules; for an ORDS / Tomcat
    service behind NSSM report the service account and resolve links in the
    application path as the Nginx block does since 2026-12-07.3;
  - `fmw_patch_env.ps1`: 8.3 short names (`MIDDLE~1`) resolved to the long
    path (tested on Linux only);
  - CIM / registry / event log / IIS / ACL parts of collector and export.
  Also open: MOS search pattern for the top frames (`ifz*` / `kgh*` + call
  stack signature) in the analysis text.
- [ ] **Outgoing proxy in the collectors – rest** (block `Outgoing proxy` in `60_net.txt` done
  2026-12-07.4 for `collect_fmw_env.sh` / `.ps1`, patch report line done; settings only): first run of
  the Windows sources (WinHTTP, WinINET, Java processes) on a Windows server; a proxy that comes from an
  auto-config (PAC) file is reported as its URL only, not resolved (the customer case of 2026-12-03:
  browser through PAC, PowerShell and `curl.exe` fail) – decide whether the collector may resolve it
  (`GetSystemWebProxy().GetProxy(...)` fetches the PAC file = a connection); the same block in
  `collect_ords_apex.sh` / `.ps1`; hint in the report that getMOSPatch passes host:port only (a proxy
  with Windows authentication needs the browser download).
- [ ] **ORDS / APEX collector – open points** (`collect_ords_apex.sh` /
  `.ps1` 2026-11-27.1, tested on the test host standalone ORDS 26.3.1 +
  fakes; a Windows Tomcat 9 / Procrun ORDS at a customer 2026-11-30): a
WebLogic-deployed ORDS at a customer; verify
  against the ORDS support matrix in which release AJP / Tomcat 9 support
  ends (the analysis says "newer setups do not offer AJP" until then);
  client addresses behind the proxy come only from the web server log (ORDS
  sees the proxy) – maybe aggregate the `/ords/` lines of the Nginx / Apache
  access log too.
- [ ] **Java4Shell (CVE-2026-114938) on the bundled JDK 17.0.12** – the
  mitigation `-XX:-UseBASE64Intrinsics` is in `13-` / `engine_perf_settings.sh`
  and checked by `java_check.sh` (2026-11-18, every bundled JDK 11+, no CPU
  check; live on the test host 2026-11-18: engines start, smoke test OK).
  Open: test on an **AVX-512 VBMI host** (engines start, report OK,
  `UseBASE64Intrinsics=false` at runtime); roll out at the 14c customers
  (`13- --apply` + Reports server restart); on Windows see "PowerShell tools
  on Windows – rest" above (CPU source `jvm`, `reports.bat`).
- [ ] **Java4Shell: remove `-XX:-UseBASE64Intrinsics` again** – Oracle ships
  the patch since CSPU Dec 2026 (FMW JDK SPU 40348873 = 17.0.21.1, applied on
  the test host 2026-12-16, `java_check.sh` rates it "not affected"). Open:
  `13-` must tell "bundled JDK fixed" from "Java 8" (today `reports_b64_opt`
  returns "" for both and `13-` would FAIL on a set flag) before the flag can
  go; take the flag out of `13-oracle_setup_reports.sh` (reports.sh
  + engine `jvmOptions`, also strip it from existing lines) and
  `engine_perf_settings.sh`; `java_check.sh` / collectors already rate a
  fixed JDK as "not affected" (`java4shell_affected`) – the check stays;
  update `13-reports-detail-settings.md`, `00-patch-references.md`
  "Java4Shell" and `80-FMW-Architecture/security_overview.md`; at the customers
  `13- --apply` + Reports server restart.
- [ ] **FMW-bundled JDK – customers**: the patch exists since CSPU Dec 2026
  (FMW JDK SPU 40348873, 17.0.12 → 17.0.21.1, role `fmw_jdk`, `06-` with
  `opatch apply -jre $JDK_HOME`, live on the test host 2026-12-16). Open: the
  14c customers at their next patch window; the SR draft
  `SR/sr_bundled_jdk17.txt` (local) is obsolete for the JDK part – keep only
  the FMW DBCLIENT question.
- [ ] **Trust-store check / sync script** (`08-SSL/`): central trust-anchor
  directory (customer root + intermediates, interception CA, local CA) →
  OS `anchors/` + `update-ca-trust`, server JDK `cacerts` as symlink to the
  OS-generated store (re-link after JDK updates) or `keytool` import,
  `NODE_EXTRA_CA_CERTS`; read-only check of presence, links, expiry, quality
  (SHA-1 / MD5) and interception – concept in
  [certificates_trust_stores.md §7 / §8](80-FMW-Architecture/certificates_trust_stores.md#7-centralising-the-java-trust-stores--options).
- [ ] **`maxRuntimeProcesses` / `engineResponseTimeOut` with real load**:
  both are proposals today (½ RAM / 64 MB per session; 360 min safety net since
  2026-11-10 (before 30), measured
  longest job 1 s on the test host) – re-check with
  `06-FormsDiag/forms_perf_analyse.sh` and
  `05-ReportsPerformance/engine_perf_analyse.sh` at the first customer.
- [ ] **Load test – Reports first** (concept 2026-11-20,
  [fmw_load_test.md](80-FMW-Architecture/fmw_load_test.md) §9):
  - [ ] `rwrun` baseline (`test_dual.rdf` + one larger report) on the test host
  - [ ] verify rwservlet POST run (`destype=cache`, `authid` in the body) and `rwclient` flags
  - [ ] `05-ReportsPerformance/reports_load_test.sh` – dry run, then step profile
  - [ ] Nginx `limit_req` for rwservlet vs. load test (path B or generator allow-list)
  - [ ] measured RAM per engine / per `frmweb` into `docs/forms_reports_sizing.md`
  - [ ] Forms: OATS / protocol tools status for 14.1.2
- [ ] **Reports job queue in the DB – script side** (page
  [reports_job_queue_monitoring.md](80-FMW-Architecture/reports_job_queue_monitoring.md),
  live-tested 2026-11-17; scripts deliberately not changed yet):
  - `13-oracle_setup_reports.sh` / `13-reports-detail-settings.md`: replace
    the commented `...` template by a link to the page, optionally an
    `--apply` path (schema with the six minimal rights, `rw_server.sql`, csf
    key via WLST, element after `log` / before `connection`);
  - collector / env analysis: detect `<jobStatusRepository>` (active or
    commented), report `dbconn`, a clear-text `dbpassword` instead of `csf:`,
    `maxQueueSize`; hint when the repository schema lives in the RCU prefix;
  - optional check script: row count / orphans per `server` vs. `showjobs`.

## APEX / ORDS beside Forms

- [ ] **Hardening: ORDS landing page and the static files of ORDS** (2026-12-08, facts and a first
  Nginx sketch in [apex_architecture.md §5c](80-FMW-Architecture/apex_architecture.md)). To test on
  the test host, **together with the switches of SQL Developer Web** from
  [ords_rest_interface.md §3.1a](80-FMW-Architecture/ords_rest_interface.md) (all three ORDS
  switches on, as it had to be done on a customer development system):
  - close `/ords/_/` in Nginx except for the internal network (switch `ORDS_N_INTERNAL_PATHS`
    since 2026-12-09, default false), answer `/ords/` with the application; walk through APEX
    Builder and one application, access log for 403;
  - `misc.defaultPage` (pool, default `landing`): what another value does;
  - which URL prefixes serve the script libraries that are inside `ords.war`
    (`ords-landing-page`, `ords-static-shared-libs`, `ords-common-ui`, `ords-jet-resources`,
    `ords-sdw-client`) with SQL Developer Web off and on, and which library versions they are
    (they do not come from `/i/` and are patched only with ORDS) - list for `cve_inventory`;
  - the same rule for `/ords/sql-developer`, `/ords/*/_sdw/`, `/ords/*/_/sql`, `/ords/*/_/db-api/`
    (they are not below `/_/`); the Nginx `geo` block for "private addresses only" of
    [nginx_as_secure_proxy.md §4.2](80-FMW-Architecture/nginx_as_secure_proxy.md) (moved there from
    ords_architecture.md §6.2 on 2026-12-09), also behind a load
    balancer (`real_ip_header`); where `/_/graphiql` redirects to with `feature.graphql` on;
  - result into `12-APEX-Ords/templates/nginx-ords.conf.template` (switch per instance) and into
    the planned `07-check-ords-apex-security.sh`; then replace the sketch on the page by the
    tested rule.
- [ ] **Nginx as the secure proxy: open paths and configuration split** (2026-12-09, concept page
  [nginx_as_secure_proxy.md](80-FMW-Architecture/nginx_as_secure_proxy.md), section 10):
  - Forms: which paths below `/forms/` (files of `forms/html`, further servlets) are test or
    diagnostic pages only and can go to the class admin;
  - APEX Builder (`/ords/r/apex/...`, `f?p=4550`) on the admin network on production without
    hurting the applications (shared `/i/`);
  - wlsmon `/wlsmon/`: address rule yes or no;
  - configuration split **built 2026-12-09** (`04-root_nginx.sh`: product files in `oracle-wls.d/`,
    `ihw.d/allow_admin.inc` / `allow_admin_cmds.inc` / `allow_internal.inc`; `05-setup-nginx.sh`
    switch `ORDS_N_INTERNAL_PATHS`; readers `domain_secret_check.sh`, `wlsmon.py`, export tool):
    live on the test host 2026-12-09 (`04- --render-only` + `--apply` migrated the one-file
    layout, `05-setup-nginx.sh --apply`, all paths answer as before, `domain_secret_check.sh` OK);
    open: first run at a customer;
  - see the own entry "Test `ORDS_1_INTERNAL_PATHS=true`" below;
  - `authid` request limit (`limit_req`) for the Reports server.
- [ ] **Test `ORDS_1_INTERNAL_PATHS=true` on the test host** (switch since 2026-12-09, default
  `false`; [12-APEX-Ords/README.md §5.7](12-APEX-Ords/README.md),
  [nginx_as_secure_proxy.md §4.2](80-FMW-Architecture/nginx_as_secure_proxy.md)):
  1. `ORDS_1_INTERNAL_PATHS=true` in `environment.conf`, `12-APEX-Ords/05-setup-nginx.sh` (dry run:
     the `/ords/_/` location appears) then `--apply` (`nginx -t`, reload; check "landing from the
     host -> 200");
  2. APEX Builder from the admin network: sign-in, App Builder, SQL Workshop, page designer,
     one page run; one application (`/ords/r/<ws>/<app>/`) from a client outside the private
     ranges or with a simulated address; Nginx access log: no 403 on paths the Builder or the
     application need (watch `/ords/_/` requests from `apex` pages, e.g. ORDS static files);
  3. from a public address: `/ords/_/landing`, `/ords/_/sql`, `/ords/_/instance-api/` -> 403;
  4. result: default `true` or `false` in `fmw_prod.conf.template` / the interview, note in
     `12-APEX-Ords/README.md` §5.7 and `nginx_as_secure_proxy.md` §3; way back: switch `false` +
     `05-setup-nginx.sh --apply` (backup `.ords_1.conf.bak_<ts>`).
- [ ] **Open points of the 12-APEX-Ords review** (2026-12-09, commit `3297e31`; dry runs of
  `01-` … `06-` on the test host: 0 WARN, 0 FAIL, read-back of the risky ORDS settings 8 x OK):
  - the new `--apply` paths never ran: `02-` (pair check, `not ok` / DISABLED / INVALID after
    `apexins`, language pack errors), `03-` (APEXlang vs. ORDS compiler, `apex_version.js` vs.
    patch level, sign-in page 200), `06-` (loopback + read-back after the upgrade) - with the
    next APEX patch set / ORDS release; `06- --rollback` and the failed `--db-only` branch also
    never ran;
  - SQL that finds orphaned Interactive Grid report rows before an upgrade (cause of ORA-02298
    at the customer, registry stays VALID with disabled constraints) - into `02-` as a pre-check;
  - does APEX 26.2 lock `APEX_PUBLIC_USER` (test host: OPEN)? Then `01-` / README §5.3;
  - must the language packs be reloaded after `catpatch.sql`? (`03-` today: no reload);
  - `SESSIONS_PER_USER` of the profile `APEX_USER` vs. the pool size of `APEX_PUBLIC_ROUTER`;
  - test host clean-up when the Nginx split is accepted: `/etc/nginx/conf.d/oracle-wls.conf.bak_20261209_175858`
    and `/etc/nginx/oracle-wls.d/.ords_1.conf.bak_20261209_175917` (root).
- [ ] APEX / ORDS follow-ups: `12-APEX-Ords/07-check-ords-apex-security.sh`
  (what applications bring in: open REST catalogs `auto_rest_auth`, workspace
  schema profile / tablespace, public REST modules, feature drift – see the
  12-APEX-Ords README §9); (first real run of `03-patch-apex.sh` /
  `06-patch-ords.sh` done 2026-11-18 – APEX 26.2.1, ORDS 26.3.1); `clone_check` / `backup_config` (ORDS config +
  wallet) / `cve_inventory` for IC / SQLcl / ORDS / APEX; move `rcu_repository_check` etc. to `ihw_sqlplus`;
  the 8 `_run_root` copies in `09-Install` to the lib `ihw_run_root`.
- [ ] **ORDS / APEX security check – REST exposure + pool wallet** (idea
  2026-12-02; facts read from the ORDS 26.3.1 installer SQL):
  - **Not via the pool user:** `ords config get --secret db.password` would
    give the `ORDS_PUBLIC_USER` password, but `USER_ORDS_*` filter on
    `CURRENT_USER` (the pool user owns no modules → always 0 rows = false
    "all protected"), `ALL_ORDS_*` need `SELECT_CATALOG_ROLE`, `DBA_ORDS_*`
    are not granted to the runtime user; and a collector must not handle that
    secret (proxy into every REST-enabled schema). Live check on the test host
    what `ORDS_PUBLIC_USER` really sees (`ORDS_RUNTIME_ROLE` grants are dynamic).
  - **Step 1:** SQL file for the DBA, output into the collection, evaluated by
    the ORDS / APEX analysis: published modules without a privilege and
    without a matching privilege pattern (`DBA_ORDS_MODULES` /
    `DBA_ORDS_PRIVILEGE_MODULES` / `DBA_ORDS_PRIVILEGE_MAPPINGS`, pattern match
    only approximate → WARN with list, some modules are public on purpose);
    AutoREST schemas with `auto_rest_auth = 'N'` (`DBA_ORDS_SCHEMAS`, open
    `metadata-catalog`); AutoREST objects with `auto_rest_auth = 'N'`
    (`DBA_ORDS_ENABLED_OBJECTS`); `proxy_users` of `ORDS_PUBLIC_USER` /
    `APEX_PUBLIC_USER`; logon hosts of both users from `unified_audit_trail`;
    APEX version from `apex_release` / `apex_patches` (granted to PUBLIC) vs.
    the `/i/` images version.
  - **Step 2:** own read-only DB user (`create session` + `select` on the five
    `ORDS_METADATA.DBA_ORDS_*` views) – together with the DB monitor user of
    11-wlsmon.
  - **Wallet file rights** (`databases/<pool>/wallet/cwallet.sso` = auto-login
    wallet, only obfuscated – whoever reads it has the pool password): collector
    `namei -l` / `icacls` of the whole path, FAIL when "other" / `Users` can
    read (test host: file `644`, protected only by the `700` config
    directory; Tomcat setups with umask 022 typically readable by every local
    user). DB side as recommendation: logons of the pool users only from the
    application server (`tcp.invited_nodes`, logon trigger, audit).
  - Fits `12-APEX-Ords/07-check-ords-apex-security.sh` (item above).
- [ ] **ORDS follow-ups from the Oracle Skills comparison (2026-11-17,
  [ords_architecture.md](80-FMW-Architecture/ords_architecture.md) §8 / §11):**
  - Nginx rate limit for `/ords/` (`limit_req_zone` / `limit_req`, status
    429): test the values with a real APEX application (pages load many
    requests in a burst), then as an option in
    `12-APEX-Ords/templates/nginx-ords.conf.template`; at least for public
    REST modules and the OAuth token endpoint.
  - `ords --config <dir> pool --pid <PID> list` as a cheap liveness check
    (no HTTP, no admin user) in `01-Run/startStop.sh` status and in the
    collector; health checks / monitors must accept 302 on `/ords/` or use
    `/ords/_/landing` (200).
  - Test `ords pool --pid … destroy` (does ORDS rebuild the pool on the next
    request?) – documented as an assumption.

## Monitoring (phase 9)

- [ ] **ORDS Instance API in the checks** (2026-12-08, facts in
  [ords_monitoring.md](80-FMW-Architecture/ords_monitoring.md)): a read-only check script
  (status + pools, login from a `600` file) and the pool values as a tile in `11-wlsmon`;
  before that close the open points of the page: why the access token
  (`instance.api.token` / `instance.api.header`) answers 401, which other paths the role
  `System Administrator` opens, whether the switch needs a restart, limits under load.

- [ ] **First run of the SQL checks** (2026-12-14, [tools/sql](70-Customer-Projects/tools/sql/README.md)):
  `apex_db_status.sql`, `apex_space_check.sql`, `apex_acl_mail_check.sql` once on the test database, and
  `update_tools_from_git.ps1` 2026-12-14.1 (download with certificate check) on Windows PowerShell 5.1.
- [ ] **Nginx on Windows – rest of the first run** (2026-12-14, Windows Server 2022: the collector blocks and
  `rotate_logs_nginx.ps1` as a task under SYSTEM work): still open are the task under a named account, the first
  run started by the schedule (Sunday 2026-12-20, 03:00), a large log file, the retention, the recovery row of
  the service (2026-12-14.4) and the collector rows `unused_link` / `link;` (2026-12-14.1). The open points
  of the page are in section 6 of [nginx_windows.md](80-FMW-Architecture/nginx_windows.md).
  Tool gap: a renamed log that is still open after 120 seconds stays unpacked, later runs do not pack it.
- [ ] **Nginx version / directive check for library hosts and wlsmon** (background and the advisory tables:
  [nginx_architecture.md](80-FMW-Architecture/nginx_architecture.md); done 2026-12-07 for customer hosts: collector block
  "Nginx feature directives", patch report with the advisory list of nginx.org): a check under `02-Checks/`
  (Linux package: open OS advisories for nginx / openssl + restart pending; own build: version against
  `NGINX_VERSION_MIN_STABLE` / `_MAINLINE` of `oracle_software_version.conf`; directives per advisory via
  `nginx -T`), the same as a status field of the wlsmon JSON (11-wlsmon is paused).
- [ ] **11-wlsmon – lightweight runtime monitor** (concept:
  [11-wlsmon/docs/01-wlsmon_concept.md](11-wlsmon/docs/01-wlsmon_concept.md);
  operations: [11-wlsmon/docs/04-wlsmon_operations.md](11-wlsmon/docs/04-wlsmon_operations.md)).
  State 2026-11-23: P1 done – live on the test host and at the first customer
  (one host, both roles); backup category `wlsmon`, `--remove` + reinstall
  tested live; the step plan is local, not in git. Paused here, open:
  - [ ] rest of the 24-h evaluation (done: restart after the suspend gap,
    curl matrix without login, security headers, customer ran the days
    through):
    - [ ] 200 with login and the browser console without CSP violations
    - [ ] memory per round with `systemd-cgtop` during a round (`MemoryPeak`
      of the unit is not accounted) vs. `MemoryMax=200M`
    - [ ] default thresholds vs. the customer's 24-h values
      (`03-set-thresholds.sh` overview, without host names)
  - [ ] customer host: `git pull` + `01 --apply` for the fixes since
    2026-11-20 (tile texts, knockout, favicon / own probes), `SWAP_MB` /
    `MEM_USED_PCT` set from the real values
  - [ ] test host: remove the old
    `/etc/systemd/system/wlsmon-collect.service.bak_20261120_120223` (root);
    `01 --apply` for d6b055c
  - [ ] table view per chart (interface design §4 – promised, not built)
  - [ ] RCU check live on the test host only after the DB monitor user is agreed
  - [ ] P2: GUI host with `wlsmon.py pull` (stub today), data role on further
    hosts, TLS against the internal CA
  - [ ] P3: the three scripts in the customer tools ZIP; notes for PRTG /
    Nagios reading `now.json`

- [ ] **Claude sandbox rollout on the test host:** `IHW_ENV_TYPE=test`,
  `claude_setup_check.sh --profile maintainer --apply` → root: bubblewrap +
  socat, `/etc/claude-code/`; verify `/status`, guard ask/deny, `.des3`
  denied, curl `www.oracle.com` in the sandbox, `localhost` entries
  ([setup_claude.md](10-Monitoring/setup_claude.md)).
- [ ] **Proactive log analysis** on that sandbox (headless `claude -p`,
  read-only inputs, only the unusual entries – normal checks stay with
  Nagios / Prometheus); open: read-only mount of the production log dirs on
  the analysis host – to decide.
- [ ] **`cve_watch.sh` in daily operation:** `--cron --apply` on the test
  host; assess the open library findings of the baseline (jackson-databind /
  -core 2.16.1 in `jlib/` + `sqlcl/lib/`, jackson-core 2.21.5 in
  `oracle_common` – current Oracle copy –, httpcore5, OpenJPA 1.1.1, jline
  telnet in SQLcl) → `cve_accepted.txt` or SR / next CPU; at the customer:
  inventory on the server, watch on the share host (`--inventory`,
  `--state-dir`).
- [ ] CVE watch steps 3–4: notification, Claude assessment, uniform
  machine-readable output of the 01–07 scripts –
  [10-Monitoring/README.md](10-Monitoring/README.md).
- [ ] Notification for the cron checks (`cert_expiry_check.sh` writes to
  the journal `ihw-cert` today; mail / monitoring hook with the monitoring
  concept).

## Documentation

- [ ] **Review of all documentation pages after the patches of the current cycle are through** (decided
  2026-12-07): do the findings in the pages still fit; apply the documentation rules first used for
  [nginx_windows.md](80-FMW-Architecture/nginx_windows.md) (markers strict, gaps as **open**, procedures with
  check and way back); source footers "All links checked (HTTP 200, title matches)" of eight older pages;
  pages that still name Oracle Linux 8 as tested (`09-Install/docs/01-root_install_packages.md`,
  `04-ReportsFonts/README.md`) – the library supports Oracle Linux 9 only for 14c.

## Watch / generic follow-ups

Customer-specific follow-ups (customer hosts, customer runs, customer
feedback) are kept locally per customer (not in the repository).

- [ ] **Next customer installation:** run `09-Install/04-oracle_pre_checks.sh`
  (check 10: does a blocked request fail fast or hang?) and
  `02-Checks/egress_check.sh --capture 300` during the first start – which
  components fetch external DTDs there
  ([weblogic_outbound_connections.md](80-FMW-Architecture/weblogic_outbound_connections.md)).
- [ ] **Patch once, transfer the FMW home** (concept 2026-11-23:
  [docs/forms_reports_patch_transfer_fmw_home.md](docs/forms_reports_patch_transfer_fmw_home.md)):
  - [ ] result of the 12c customer test (central inventory not overwritten?
    OS level of master vs. targets)
  - [ ] live test 14c on the test host: pack, unpack to `fmw.new`, switch,
    `lspatches` = manifest, way back; first real domain start after
    `clean_domain_tmp.sh --apply`
  - [ ] read KB694158 (WLS PSU post-install)
  - [ ] first real `writeDomain` with the full template and the applications
    directory outside the home (`APPLICATIONS_HOME`, done 2026-11-24 – only
    an offline WLST mini domain tested so far)
  - [ ] migration of existing domains (test host, customers): move the
    applications directory + `source-path` in `config.xml`, domain stopped
  - [ ] **`em.ear` is never patched** (finding 2026-11-24, architecture §1a):
    the cookie fix of FMW Control BP 39995927 (Bug 39638518, `/em` cookie
    path) is not active on the test host – MOS research (Oracle's refresh
    way?), read-only check (domain `em.ear` vs.
    `em/archives/applications/em_fmwconsole.ear`, live `Set-Cookie` path),
    refresh procedure (isolated test first), per-cycle `actions.xml` grep in
    the patch-cycle analysis
  - [ ] script `07-Maintenance/fmw_home_transfer.sh` (`pack`, `check`,
    `stage`, `switch`, `rollback`) – after the live test
- [ ] **Reports mail** ([reports_mail_handling.md](80-FMW-Architecture/reports_mail_handling.md),
  own article since 2026-11-11): notifications **live-tested 2026-11-11** with a
  local SMTP sink (`notifyfailure` / `notifysuccess`, sender, own note files,
  `notifyfailure` in `cgicmd.dat` keys for a ticket system – key wins, `retry="3"`
  = 4 mails). Open with a real relay: `destype=mail` (report as attachment) and
  its success page, login / STARTTLS / SMTPS, does `TRACE:32` show the mail
  values, is `mailPassword` encrypted at the restart, umlauts in an own note
  file. (`retry` / `JOBRETRY` and `reloadkeymap` live-tested 2026-11-11 –
  [reports_rwservlet_properties.md](80-FMW-Architecture/reports_rwservlet_properties.md).)
- [ ] **`status.sh --store-nm-key`**: first real run with the Node Manager
  password (only the error paths are tested). Open question left over: where
  `startComponent.sh … storeUserConfig` writes its files, which
  `Autostart_linux_middleware.txt` step 1c, `WLS_Report_start_stop_kochbuch.txt`
  and `Reports_kochbuch_de.txt` 9.10 describe as `~/oracle-WebLogic*.properties` –
  check once live. Seen 2026-11-10 at the Reports-only customer: `status.sh`
  read the keys from `~/.wlst/nm-cfg-<domain>.props` – set there as
  `WLST_CONFIG_FILE` in `patch_install.ini`, so not yet proof of Oracle's
  default path.
- [ ] **Library template:** `09-Install/forms_templates/default.env.template`
  sets `FORMS_RESTRICT_ENTER_QUERY=FALSE` – Oracle's 14c template has TRUE
  (FALSE allows own SQL in Enter Query mode). Found by the analysis rule on the
  test host – decide and change.
- [ ] **Customer cookbook check**: does the graphical Configuration Wizard
  also create random Node Manager credentials? If yes,
  `Reports_kochbuch_de.txt` / `Autostart_linux_middleware.txt` need the same
  fix as `11-oracle_nodemanager.sh`.
- [ ] **Watch MOS KB873815 / Bug 38892485** (Forms relink fails after a
  Reports QPR on OL9, `libzrc.so` vs. glibc 2.34): workaround in
  `06-oracle_patch_forms_reports.sh` stays until Oracle ships a fix.
  Customer tool `check_fix_libzrc_glibc.sh`: the Forms QPR on the customer
  home repaired with it on 2026-12-01 is still to be applied.
- [ ] **Watch Bug 39868225 / MOS KB924687** (REP-50125 NullPointerException
  in `Utility.getOrbProperties` after Reports QPR 39600348): our
  `-DORBWaitForResponseTimeout` in `REPORTS_JVM_OPTIONS` (`13-`, since
  2026-10-15) is the documented workaround – keep it until a Reports QPR
  README lists 39868225 ([doc 13](09-Install/docs/13-reports-detail-settings.md)).
  KB text read 2026-11-10: it advises removing the option from `jvmOptions`
  "to avoid conflicts" – we keep it there with the same value (engine
  `jvmOptions` since 2026-11-10, running at the customer); drop it from
  `jvmOptions` if a later QPR shows a conflict
  ([reports_engine_architecture.md §6](80-FMW-Architecture/reports_engine_architecture.md)).
