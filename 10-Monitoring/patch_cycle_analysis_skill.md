---
title: "Oracle CPU Patch-Cycle Analysis with Claude Code – Forms & Reports 14c"
description: "Analyse Oracle Critical Patch Updates, CSPU and Security Alerts for Forms & Reports 14.1.2 with a Claude Code skill: from advisories and READMEs to an update plan."
---

# Skill: Oracle patch-cycle analysis (Forms & Reports 14.1.2 / customer homes)

How a patch cycle (CPU quarterly, CSPU in the months between, Security Alerts)
is analysed and documented with Claude. Written from the CPU October 2026 run
(2026-10-22 … 26), extended with the CSPU November 2026 run (2026-11-17 … 18:
first complete cycle prepare → analyse → live run → library switch) and the
out-of-scope rule of the CSPU December 2026 run (2026-12-16). Started by
[`patch_cycle_analysis.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/10-Monitoring/patch_cycle_analysis.sh) or directly with the
Claude Code skill `/patch-cycle-analysis` (`.claude/skills/patch-cycle-analysis/`,
local – `.claude/` is not in Git; template
[`claude/skills/patch-cycle-analysis/SKILL.md`](claude/skills/patch-cycle-analysis/SKILL.md),
install: `mkdir -p .claude/skills && cp -r 10-Monitoring/claude/skills/patch-cycle-analysis .claude/skills/`).

Precondition: Claude Code set up as in [setup_claude.md](setup_claude.md)
([`claude_setup_check.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/10-Monitoring/claude_setup_check.sh) OK, never on a host with `IHW_ENV_TYPE=prod`).

## 1. One cycle = three stages, two use cases

```
1 ANALYSE   prepare: public sources            -> readme_list.md (what to download)
            analyse: READMEs + environment     -> analysis README + manual guide
2 MANUAL    patches applied by hand (manual guide) or with the released lib
            (07-Maintenance/80-82); live results turn [Doku] into [live]
3 UPDATE    maintainer only: docs/update_lib_to_act_cpu.md (fixed procedure) +
            update_plan.md (facts of the cycle) -> one commit, release v1.0.<yyyymm>
```

| | **customer** (uses the lib, default) | **maintainer** (develops the lib) |
|---|---|---|
| analysis output | `Patch-Doku/<cycle>/result/` – nothing in the repo is touched | archive `00-patch-references_<month>_<yyyy>.md` (the month it describes) + new [`09-Install/docs/00-patch-references.md`](../09-Install/docs/00-patch-references.md), new `70-Customer-Projects/FormsReports14_patch_<cpu|cspu>_<yyyy>-<mm>/` with README + **two** guides (full / cumulative from the previous cycle) |
| `update_plan.md` | not created | created **locally** in `Patch-Doku/<cycle>/` (not in Git – a working list, the public facts are in the 70 folder) |
| end of the cycle | patches by hand; for automation pull the current release of the lib | session with [`docs/update_lib_to_act_cpu.md`](../docs/update_lib_to_act_cpu.md) + `update_plan.md` → lib switched in **one** commit, release tag `v1.0.<yyyymm>` → the customer's next pull closes the loop |

`Patch-Doku/` lives in `10-Monitoring/Patch-Doku/<yyyy-mm>_<cycle>/` and is
**not** in Git (`.gitignore`): it holds Oracle documents (READMEs, KA1182 PDF)
and customer data. Layout:

```
10-Monitoring/Patch-Doku/2026-11_cspunov2026/
  cycle.info        cycle id, advisory URL, release date, configured cycle, mode
  readme_list.md    phase 1 result: checklist of documents to download
  readmes/          the user drops every README / KA1182 PDF / MOS note here
  update_plan.md    maintainer: facts + change list of the lib switch (local only, since 2026-12)
  env/              collector archive(s) (70-Customer-Projects/tools/bash/collect_fmw_env.sh --full);
                    an encrypted .zip.enc is decrypted + unpacked by patch_cycle_analysis.sh --env
  result/           customer mode: analysis README + manual guide
```

## 2. Phase 1 – prepare (public sources only)

Inputs: `cycle.info` (cycle id, URL), the current
[`09-Install/docs/00-patch-references.md`](../09-Install/docs/00-patch-references.md) and
[`09-Install/oracle_software_version.conf`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/oracle_software_version.conf) (what is installed / configured).

1. **Fetch** with `curl -sfL -m 30 -A "Mozilla/5.0" <url>` – oracle.com
   answers WebFetch-style clients with **403**. Save to `Patch-Doku/<cycle>/src/`
   and extract text with a small Python/regex step.
   - index `https://www.oracle.com/security-alerts/`
   - the advisory of the cycle (`cpu<mon><yyyy>.html` / `cspu<mon><yyyy>.html`)
     and its **text risk matrix** / CSAF JSON (links on the advisory page)
   - every **Security Alert** released since the configured cycle
     (`alert-cve-…html`) and the Java SE matrix of the cycle
2. **Filter** the risk-matrix rows: affected versions incl. **14.1.2.0.0** (and
   the customer's release, e.g. 12.2.1.4.0) and products that are part of a
   Forms & Reports home (WebLogic, FMW Infrastructure components – OPSS, OWSM,
   ADF/JDeveloper runtime, EM/FMW Control, UMS (matrix name "Service Delivery
   Platform"), LibOVD, OAM client – OHS,
   WebGate, Forms, Reports, Perl, Coherence, third-party components). Java SE
   rows for the JDK at `JDK_HOME` and the client JRE. Database / Instant
   Client / SQLcl / APEX / ORDS rows separately (own release cycles).
   Second filter group **out of scope, shown only**: products that customers
   run next to Forms & Reports in their own homes or domains, today the
   **Oracle Access Manager** server and **BI Publisher** (part of Oracle
   Analytics Server / BI EE; the matrix of December 2026 has no own BI
   Publisher row, it is in the "Oracle Analytics" matrix). Their rows go into
   the risk-matrix table with the marker "outside scope, recommendation only".
3. **Compare** with the patch list of the current 00-patch-references: which
   areas get a new patch, which stay.
4. **Write `readme_list.md`** – a checklist for the user, one line per
   document, grouped:
   - MOS KA1182 "FMW CPU Patch Advisor" (PDF of the cycle) – always first;
     the patch numbers come from there (tabs WebLogic Server 14.1.2.0, FMW
     Infrastructure 14.1.2.0, Forms and Reports 14.1.2.0, Proxy Plug-In)
   - Java: CPU patch-availability document of the cycle, JDK patch numbers
   - **Nginx** (not an Oracle product, no KA1182 line – since Dec 2026):
     <https://nginx.org/en/security_advisories.html> – new fixed version since
     the last cycle? Then `NGINX_VERSION_MIN_STABLE` / `_MAINLINE` in
     `oracle_software_version.conf`, the advisory rule list of the customer
     patch analysis (`rules/nginx_advisories.txt`: cve;vulnerable;fixed
     in;feature;severity;topic) and the tables of
     [nginx_architecture.md](../80-FMW-Architecture/nginx_architecture.md);
     Linux packages: the OS advisories decide, the version number does not
   - expected patches: area, product, platform (**Generic** or Linux x86-64 /
     Microsoft Windows x64), number if already known (else "from KA1182"),
     why (CVE / superseding the current one)
   - MOS notes named in READMEs of the last cycle that may have changed
     (KB694158 WLS PSU post-install, KB559857 OHS post-install, PNEWS2138 ADF)
   - for each patch: "README from the **ZIP**" when the portal text was a
     placeholder before (e.g. 39988381 in Sep 2026)
   - **platform availability per patch** (since CSPU Dec 2026, after the
     Nov 2026 gap): for every platform patch one line per platform in use
     (Linux x86-64 226P, Microsoft Windows x64 233P) – "file on MOS: yes / no
     / not yet"; search MOS for a KB "... not available for Windows" naming
     a fallback patch; re-check every entry of the Windows exception list
     (below) – drop it once the Windows file exists
   - **patch recommendation outside the lib** (own block at the end): for
     every out-of-scope product with a row, the KA1182 tab or PAD part, the
     bundle number and its README. No patch guide, no cookbook step, no
     `patches_fmw.csv` row.
   Ask the user before writing when the cycle has no FMW rows at all
   (possible for a CSPU) – then the result is a short "nothing to do" note.

## 3. Phase 2 – analyse

Inputs: `readmes/`, `env/` (optional), `readme_list.md`, the current
00-patch-references and the previous cycle folder as template.

1. **Completeness:** compare `readmes/` with `readme_list.md`, list what is
   missing, ask whether to continue.
2. **Read every README** and record per patch (table "3a" of the October
   folder): method (`opatch apply` / `napply`), prerequisites (OPatch
   minimum, other patches, DB client), post-install (MOS note, command or
   none), rollback, notes / CVEs confirmed.
3. **Environment:** unpack the collector archive (read-only), take OS /
   glibc, OPatch version, `lspatches`, JDKs, components (Reports? Forms?
   OHS instance?), web tier. Without an archive (maintainer, 14c stack) use
   the test host directly (`opatch lspatches`, conf).
4. **Ask** the open questions interactively (one block, numbered) – e.g.
   superseded one-offs, platform variants, components present or not.
   For a **Windows** home always ask for the MOS platform list of every
   platform patch (screenshot of the patch search is enough) before the
   patch table is final – the KA1182 table does not say whether a Windows
   file exists.
5. **Write the results:**
   - analysis README: header (cycle, sources, roles), 1 check / 1a
     inventory, 2 patch list, 3a README facts, 6 order of work, 7 open
     points, 8 runtimes (empty until stage 2)
   - **two** manual guides: `install_14c_patch_set_<month>_<year>_manual_full.md`
     (complete current KA1182 set, any older level) and
     `install_14c_patch_set_<month>_<year>_manual_cumulativ_from_<cpu|cspu><mm><yyyy>.md`
     (only the patches newer than the directly previous cycle); steps 0
     prerequisites … known problems, each step names the script that
     automates it; markers **documented** / **confirmed (live)** /
     **assumption**
   - out-of-scope products: the analysis README lists them in a section
     "Recommendation, not processed" (bundle, README facts, prerequisites);
     the manual guides and `update_plan.md` leave them out
   - customer mode: both into `Patch-Doku/<cycle>/result/` (German cookbook
     style if the customer wants German – ask)
   - maintainer mode:
     1. freeze [`00-patch-references.md`](../09-Install/docs/00-patch-references.md) → `00-patch-references_<month>_<year>.md`
        – the month the file **describes** (rule "Rule for every new cycle"
        in that file), new row in the cycle table, rework the file for the
        new cycle
     2. new folder `70-Customer-Projects/FormsReports14_patch_<cpu|cspu>_<yyyy>-<mm>/`;
        the previous folder stays as it is (only the header "Frozen – do
        not edit", set at the switch)
     3. **`update_plan.md`** in `Patch-Doku/<cycle>/` – local, not in Git (section 5)
6. **No** conf / script change and **no** commit in this phase.

## 4. Rules learned (CPU October 2026, CSPU November / December 2026)

- Fetch oracle.com with `curl -A "Mozilla/5.0"`; `ops.java` pages can be down
  – note it, do not guess their content.
- The README **inside the ZIP** is authoritative; MOS portal texts can be
  placeholders (E-Business-Suite AutoPatch text for 39988381).
- MOS patch titles can be misleading ("MERGE REQUEST … FOR BUGS a b c" while
  the README lists 31 bugs); the **Linux README can list fewer bugs** than the
  Windows/Solaris README – compare with `opatch lsinventory -bugs_fixed`.
- `opatch napply -report` shows supersets (old SPU replaced by the new PSU) –
  record them; an overlay on an old PSU cannot stay.
- KA1182: the Forms & Reports tab points to the FMW Infrastructure tab – the
  infrastructure bundles are required whenever only the WLS SPB is applied.
- Platform: Generic vs Linux x86-64 vs Microsoft Windows x64 – check every
  platform patch for each platform in use (Windows Reports Builder).
- **An Nginx update step in a cookbook ends with the log-rotation check** (2026-12-07): Linux –
  `systemctl is-active logrotate.timer`, `logrotate -d /etc/logrotate.d/nginx`; Windows – is there
  a scheduled task, does it run under the account of the Nginx service, does it follow the link
  (`rotate_logs_nginx.ps1`, [nginx_windows.md](../80-FMW-Architecture/nginx_windows.md)). A new
  version directory starts with empty `logs\` – say where the old logs stay.
- **The download part of a cookbook names the outgoing proxy** (2026-12-07): the collector block
  `Outgoing proxy` (`60_net.txt`, tools 2026-12-07.4 and newer) says what is configured on the
  server. When the download runs on another machine (a desktop with MOS access), the cookbook
  reads the proxy there first (`netsh winhttp show proxy`, Internet Settings, environment) and
  asks to report it back.
- **Windows lags behind or never comes (CSPU Nov 2026):** the Forms /
  Reports 12.2.1.19 QPRs 39888613 / 39600813 existed only for AIX / Solaris /
  Linux; MOS KB933265 tells Windows homes to install the previous stable QPRs
  (Forms 38744525, Reports 38787322) until the Windows build is out. LIBDMS2
  38098858 / LIBIAU 38832179 are Linux only. A Windows customer cookbook built
  from the Linux list silently drops such rows and the fallback is forgotten
  (seen live: Reports fallback missing after the run). Rules: per platform
  patch record Linux and Windows availability separately; a missing Windows
  file is **not** "not needed" – name the fallback patch and check it with
  `opatch lspatches`; the fallback can supersede an installed one-off (38787322
  rolls back 36733905 – same CVE fix), say so in the cookbook; keep the
  Windows exception list of the customer patch analysis
  (`rules/patch_windows_na.txt`: patch;fallback;reason with date) in step with
  the cycle.
- Java: the target is the **alert** build when an alert follows the CPU; the
  ZIP name of "JDK latest" patches never changes – check the version inside.
- Bundled JDK (`oracle_common/jdk`) and FMW DBCLIENT are only updated by
  Oracle's FMW patches – never by hand / with a regular DB client RU.
- No verbatim MOS / KA text in the repo – own words, facts, numbers.
- Customer data never in committed files – run the scan pattern of the
  project memory before every commit; `Patch-Doku/` stays local.
- Customer cookbooks are German and pure ASCII (`*.txt`); repo docs English.
- Never edit a script while the user runs it (bash reads incrementally).
- **KA1182 is cumulative:** in a CSPU month the list still contains the
  patches of the last CPU (release column) – the full guide / `patches_fmw.csv`
  is always the complete set, a never patched home needs **one** run; never
  drop an unchanged row. Two layers only outside KA1182: the repository DB
  (RU of the CPU + **MRP** of the month, in-place) and APEX (release + patch
  set bundle). Overlay case: a CSPU patch on top of the CPU's PSU = `spb` +
  `wls` row.
- Product names of the risk matrix ≠ KA1182 names: **"Service Delivery
  Platform" = UMS** (CSPU Nov 2026: 9.8, missed in phase 1) – keep it in the
  phase-1 filter.
- The **pre-release** announcement can differ from the final advisory (Nov
  2026: ORDS 26.3.0 moved into the affected range) – always re-read the final
  page (`cspu<mon><yyyy>.html` + `…verbose.html`) before the analysis.
- Matrix vs. Patch Availability Document (CPU450) can differ (Nov 2026: two
  ADF CVEs listed for 14.1.2 but mapped to the 12.2.1.4 patch only) – follow
  the PAD, note the difference.
- MOS README text can carry template errors (DB MRP 40196156 named RU 19.32
  as its base) – the `inventory.xml` of the (sub-)patches and the conflict
  check decide.
- A **manual** JDK switch misses the SecureRandom fix (`02b-` / `80-` do it):
  every new Oracle JDK ships `securerandom.source=file:/dev/random`.
- CVEs from the news (Nov 2026: "Java4Shell") – check them against the
  matrix of the cycle and document them in `00-patch-references.md` with the
  stack assessment per JVM (JDK_HOME, bundled JDK, client).
- **Products outside the scope are named, never guided** (CSPU Dec 2026):
  OAM server and BI Publisher run at customers next to Forms & Reports, so
  their matrix rows and the bundle number belong into the analysis as a
  recommendation. The lib has no tests for them, so there is no patch guide.
  Naming trap like UMS: BI Publisher is listed as **"Oracle Business
  Intelligence Enterprise Edition"** in the Oracle Analytics matrix, with the
  versions 12.2.1.4.0 (BI 12c) and 26.01.0.0.0 / 8.2.0.0.0 (Oracle Analytics
  Server); the collector shows the release of the BI home ("OAS BUNDLE
  PATCH 26.01...").
- **Same patch number ≠ same content** (CSPU Dec 2026): Oracle re-released the
  APEX bundle 40040466 under the same number and file name (PATCH_VERSION 1 =
  26.2.1 → 2 = 26.2.2). Every cycle: compare "Last Updated" of the MOS page
  with our download date for 40040466 and the "latest" Java patches
  (35702194, 33181589, 18143322); new Java builds with an own number are in
  KA961. Scripts must not identify a patch by its number alone.
- **The PADs are linked from the advisory** – CPU491 of December 2026 is the
  Enterprise-Manager-only PAD; FMW / DB / Analytics were CPU471 / CPU465 /
  CPU472. Take the numbers from the links on the advisory page, never guess.
- **README read online ≠ README from the ZIP** – when the analysis had only the
  portal texts, say so and check the ZIPs at the download (Dec 2026: the ZIP
  also answered `frmsal.jar` changed yes / no and the bundled-JDK version).
- **A new patch type needs a script change before the switch** (Dec 2026: FMW
  JDK SPU with `opatch apply -jre <external JDK>`; DB MRP that replaces a
  one-off of the previous MRP – rollback first, ZOP-40 otherwise). Run the
  conflict checks of all patches **before** the stop: read-only, saves
  downtime (live 2026-12-16: ~4 min).
- **A KA1182 row is not yet a download** (Dec 2026: Reports QPR 40357873 in
  KA1182 and the PAD, patch search empty) – start without it, addendum later.
- Never read secret files (`*.des3`, `boot.properties`, wallets, keys) – the
  deny rules / sandbox of setup_claude.md block them; do not work around a
  block, ask the user.

## 5. `update_plan.md` – the prompt for stage 3 (maintainer)

Written at the end of phase 2 and completed with the live results of stage
2. It holds the **facts** of the cycle; the **procedure** (gates, change
areas A–K, sweep, checks, one commit, release `v1.0.<yyyymm>`) is the fixed
page [`docs/update_lib_to_act_cpu.md`](../docs/update_lib_to_act_cpu.md).
Started after the live run with

```bash
claude "Follow docs/update_lib_to_act_cpu.md with the facts of 10-Monitoring/Patch-Doku/<yyyy-mm>_<cycle>/update_plan.md"
```

Structure:

1. **Role + goal** – "Switch the IHateWeblogic lib from cycle A to cycle B;
   the live run on the test host is done (date)."
2. **Facts** – patch table (number, title, platform, Generic/OS, supersedes,
   OPatch minimum, SPB marker, superset findings), live results and runtimes
   of stage 2 (from section 8 of the analysis README).
3. **Change list** – one checkbox per file from the registry below, with the
   concrete old → new values and the sections / text blocks to touch.
4. **Rules** – section 4 of this skill (doc-as-master, ASCII cookbooks,
   no MOS text, customer-data scan, no edit of running scripts).
5. **Checks** – `bash -n` of changed scripts, dry-runs of 04/05/06,
   link check of changed Markdown, customer-data scan, ASCII check of the
   `*.txt` cookbooks, [`cve_inventory.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/10-Monitoring/cve_inventory.sh) shows the new cycle.
6. **Finish** – status "lib switched" in the 70 folder and the cycle row of
   00-patch-references; ask before commit / push / `git tag v1.0.<yyyymm>` /
   GitHub release.

## 6. Registry – where the cycle lives in the lib

Template for every change list (built from the October 2026 switch: commits
7fbc79c, 2412d70, 1f8e0cd, 90c970c, 539b22b, f48ff46). The complete,
maintained step list is [`docs/update_lib_to_act_cpu.md`](../docs/update_lib_to_act_cpu.md) §5 – this table is
the short overview:

| Area | Places |
|---|---|
| patch list | [`09-Install/download/patches_fmw.csv`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/download/patches_fmw.csv): one row per patch file (number, platform, exact file regexp, role, `dir`, sha256 from the README / MOS digest, `aru` = Unique Patch ID from `patches_sha256.csv` of the download run – empty for SPB / OPatch / JDK / CVU) – the conf derives `WLS_SPB_PATCH_NR`, `INSTALL_PATCHES*`, `JDK_PATCH_NR`, `CLIENT_JDK_*`, `DB_CVU_*`, `APEX_PATCH_NR` from it; `download/patches_db.csv` for the 19c repository (offline route). Same file is used by [`70-Customer-Projects/tools/bash/mos_patch_download.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/tools/bash/mos_patch_download.sh) on a host without the library |
| conf | [`09-Install/oracle_software_version.conf`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/oracle_software_version.conf): `PATCH_CYCLE`, `PATCH_CYCLE_DATE`, `PATCH_CYCLE_ADVISORY`, `OPATCH_VERSION_MIN/_INSTALL`, `OPATCH_PATCHES_MIN`, `WLS_SPB_VERSION/_MARKER_PATCH`, `WLS_SPB_CHECK_BUGS`, `JDK_VERSION_MIN`, the comment blocks and the "Superseded" list |
| scripts | [`09-Install/06-oracle_patch_forms_reports.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/06-oracle_patch_forms_reports.sh) `SUPERSEDES` map; `04-`/`05-`/`06-` and `07-Maintenance/80-82` only if the patch model changed (new mechanism, new pre-check) |
| install docs | [`09-Install/docs/00-patch-references.md`](../09-Install/docs/00-patch-references.md) (cycle row → "lib switched"), [`04-oracle_pre_download.md`](../09-Install/docs/04-oracle_pre_download.md) (conf table, manual download block, storage tree), [`05-oracle_patch_weblogic.md`](../09-Install/docs/05-oracle_patch_weblogic.md) (current set, SPB section), [`06-oracle_patch_forms_reports.md`](../09-Install/docs/06-oracle_patch_forms_reports.md) (current state, `SUPERSEDES`) |
| cycle folder | `70-Customer-Projects/FormsReports14_patch_<cpu|cspu>_<yyyy>-<mm>/` (e.g. `FormsReports14_patch_cspu_2026-11`): status, "Automated" lines of the guide; previous folder frozen |
| 12c blueprint | `70-Customer-Projects/FormsReports12_patch_<cpu|cspu>_<yyyy>-<mm>/` (`linux/` full + cumulative cookbook + CSV, `windows/` changed steps full + cumulative) from the 12c KA1182 notes of the cycle – part of every switch since CSPU Dec 2026 (`docs/update_lib_to_act_cpu.md` §5 E); `OrdsApex_Patch_*` only renamed when ORDS / APEX did not change |
| customer cookbooks | `70-Customer-Projects/Reports14_linux_manual_install/`: [`FMW_Kochbuch_de.txt`](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/Reports14_linux_manual_install/FMW_Kochbuch_de.txt) step 3, [`Reports_kochbuch_de.txt`](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/Reports14_linux_manual_install/Reports_kochbuch_de.txt) step 2, [`OS_Kochbuch_de.txt`](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/Reports14_linux_manual_install/OS_Kochbuch_de.txt) JDK example + Java note, [`Reports_security.txt`](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/Reports14_linux_manual_install/Reports_security.txt) step 12, `README.md` download checklist + "Patchstand"; `14-ReportsBuilder/`: download checklist + step 4 of the cookbook (Windows variants) |
| overview | [`80-FMW-Architecture/security_overview.md`](../80-FMW-Architecture/security_overview.md#2-current-patch-cycle) §2 (current cycle), [`docs/project_status.md`](../docs/project_status.md), root `README.md` (Project Status, Security & Patch Status), [`CHANGELOG.md`](../CHANGELOG.md), `TODO.md`, `70-Customer-Projects/README.md` |
| monitoring | [`10-Monitoring/cve_inventory.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/10-Monitoring/cve_inventory.sh) follows the conf – check its output; new alert types → this skill |
| follow-ups | `04-oracle_pre_download.sh --apply --fresh-patches --mos` (archives the previous ZIPs), Java / OS alerts after the cycle, SR drafts (`SR/`, local), memory of the session |
