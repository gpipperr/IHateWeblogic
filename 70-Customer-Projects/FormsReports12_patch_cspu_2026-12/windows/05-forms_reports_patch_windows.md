---
nav_title: "Win 05: F&R patch, full and cumulative"
title: "Windows step 05: Forms & Reports 12.2.1.19 patch run, CSPU December 2026 (full and cumulative)"
description: "Bring a Windows Forms & Reports 12.2.1.19 home to the CSPU December 2026: a full run from any older level and, for the first time, a cumulative run for homes on the November state. New Forms QPR with a Windows file, SPB, OWSM, UMS, OHS and the first patch for the bundled JDK, with check and way back."
permalink: /70-Customer-Projects/FormsReports12_patch_cspu_2026-12/windows/05-forms_reports_patch_windows/
---

# Windows step 05: Forms & Reports patch run, CSPU December 2026

Step 05 brings the Oracle Home of a Windows Forms & Reports 12.2.1.19 server
to the CSPU December 2026 (Critical Security Patch Update, released
2026-12-15) in one maintenance window. Steps 01 to 04 (server JDK, nginx,
ORDS / APEX, Tomcat) are unchanged in December and stay in the
[November folder](../../FormsReports12_patch_cspu_2026-11/windows/README.md).

Two German cookbooks (plain text, PowerShell 5.1, one command per line with
the expected output) carry the commands. This page explains what changes,
why the steps are in this order, and what is still open:

| File | What |
|---|---|
| [05-Forms_Reports_Patch_CSPU_Dec2026_full_Windows_Kochbuch_de.txt](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/FormsReports12_patch_cspu_2026-12/windows/05-Forms_Reports_Patch_CSPU_Dec2026_full_Windows_Kochbuch_de.txt) | full run, steps 0 to 12, from any older patch level |
| [05-Forms_Reports_Patch_CSPU_Dec2026_kumulativ_auf_cspu112026_Windows_Kochbuch_de.txt](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/FormsReports12_patch_cspu_2026-12/windows/05-Forms_Reports_Patch_CSPU_Dec2026_kumulativ_auf_cspu112026_Windows_Kochbuch_de.txt) | cumulative run, only the December patches, for a home that ran the November full cookbook |
| [patches_cspu_forms_reports_12c_dec2026_windows.csv](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/FormsReports12_patch_cspu_2026-12/windows/patches_cspu_forms_reports_12c_dec2026_windows.csv) | patch list for `mos_patch_download.ps1`; rows new since November carry `[delta]` |
| [November guide 05](../../FormsReports12_patch_cspu_2026-11/windows/05-forms_reports_patch_full_windows.md) | the November run: facts from the two Windows runs, Windows specifics, known problems |

**State of this page:** first version 2026-12-16, written from KA1182 (the
Oracle patch advisor note for Fusion Middleware), CPU471 (the patch to CVE
table of the cycle) and the READMEs that were readable on that day.
Nothing of the December set has run on Windows yet. Every new cookbook step
carries `PRUEFEN:` ("check"), and its expected output is an expectation,
not a copy of a log.

## Which cookbook

The **cumulative** cookbook is new for Windows. In November only a full run
existed, because no Windows host had a known patch state. Runs A and B
(below) brought hosts to the November state, so for those the December
window shrinks to seven patch numbers.

| Start state of the home | Cookbook |
|---|---|
| The November full cookbook ran completely | cumulative; its step 0.4 checks the November state with `opatch lspatches` and stops if something is missing |
| Anything else (older CPU, a partial November run, unknown) | full |

The cumulative check compares 23 patch numbers: the ten parts of the
November SPB, the nine FMW bundle patches, DB client 39425385, PERL
39951739, Forms QPR 38744525 and Reports QPR 38787322. Three gaps are
tolerated and named in the cookbook: 38744525 missing (the December Forms
QPR replaces it anyway), 38787322 missing when Reports is not in the home,
and 39726402 missing when OPatch called it "not required" in November.

## Where the facts come from

| Source | What it gives | Read |
|---|---|---|
| MOS KA1182, state "LATEST for DECEMBER 2026" (document history 2026-12-15) | the patch numbers, the delta to November | 2026-12-16 |
| MOS CPU471 (FMW, release date 2026-12-15) | which CVE each patch closes | 2026-12-16 |
| Patch pages and READMEs of 40384992 (Forms QPR) and 40300672 (UMS) | platforms, method, OPatch minimum, CVEs | 2026-12-16 |
| MOS KA204 (Forms / Reports QPR note), KB933265 (Windows QPR note) | QPR availability, `frmsal.jar` rule | 2026-12-16 |
| 14c counterpart of the FMW JDK patch, 40348873, run on the Linux test host | method of a bundled JDK patch | 2026-12-16 |
| November Windows runs **run A** (Windows Server 2022, Forms and Reports in the domain, 2026-12-02) and **run B** (Windows Server 2025, Forms-only domain with the Reports binaries in the home, 2026-12-08) | every step that did not change since November | 2026-12-09 |

Not read yet: the README of the SPB 40360171 and of the FMW JDK patch
40350247. Both are **open** and must be read from the ZIP before the window.

## What changes

KA1182 lists seven new patch numbers for 12c against November
(**documented**, KA1182 2026-12-16). Six of them can be loaded; the Reports
QPR cannot.

| Component | November | December | Full step | Cumulative step |
|---|---|---|---|---|
| WLS Stack Patch Bundle (SPB) | 40213323 (12.2.1.4.261027) | 40360171 (12.2.1.4.261125), README ARU 29614328 | 6 | 4 |
| Third-Party bundle inside the SPB | 39988961 | 40330187 (.261119) | 6 | 4 |
| WLS PSU inside the SPB | 40205342 | 40205342, unchanged | 6 | 4 |
| OWSM bundle | 40047683 | 40357395 (.261124) | 7.3 | 5 |
| UMS bundle (release 12.2.1.3 is right for a 12.2.1.4 home) | 40132160 | 40300672 (12.2.1.3.261113) | 7.7 | 6 |
| Forms QPR 12.2.1.19 | Windows fallback 38744525 | 40384992 | 8.4 | 7 |
| OHS DB19c bundle (only with OHS in the home) | 40176880 | 40307479 (.261116) | 9.1 | 8 |
| Bundled JDK `oracle_common\jdk` | no patch (1.8.0_341 per the November guide) | FMW JDK SPU 40350247 (12.2.1.4.261130) | 9.4 to 9.7 | 9 |
| Reports QPR 12.2.1.19 | Windows fallback 38787322 | 40357906 listed, not on MOS; 38787322 stays | 8.5 | none |

Unchanged since November (**documented**, KA1182): server JDK 8u513
(18143322 / 40239638), OPatch 13.9.4.2.25, ADF 40081766 + 34809489, OPSS
40154178, WebCenter Core 40022647, FMW Control 39995014, OAMCLIENT 40059055,
LibOVD 39726402, DB client 19.31 39425385, PERL 39951739, WebGate 39114058
and the other parts of the SPB (Coherence, RDA, OSS, JDBC). The client JRE
stays 8u513: Oracle published no new Java build for 8, 17 or 21 in
December, only a bundled patch release of 8u513 (b31) that is not a
security release (**documented**, KA961 and the Java patch pages, read
2026-12-16).

## What is new in December, in detail

### Forms QPR 40384992: the first 2026 Forms QPR with a Windows file

Until November the Forms QPRs of 2026 had no Windows build (MOS KB933265),
so Windows stayed on 38744525. The patch page of 40384992 lists Windows x64,
available since 2026-12-14 (**documented**, patch page read 2026-12-16).
KB933265 (updated 2026-11-19) still names only the old QPRs. So on Windows
40384992 replaces 38744525; that OPatch treats 38744525 as a subset and
rolls it back is an **assumption** (the README does not say it; the
cookbooks check the conflict output).

40384992 is a merge of the QPR 40313968 (2026-11-25) and 39375251. CPU471
maps CVE-2026-127468 (rated 9.8 in Oracle's risk matrix: takeover of
Oracle Forms over HTTP without a login), CVE-2026-127469 (8.1, needs the
same network segment) and CVE-2026-127470 (9.9, needs a low-privileged
login) to it (**documented**, CPU471). CVE-2026-127467 (7.5, read access
without login) is listed for 12.2.1.19 in the advisory, but CPU471 maps it
only to the 14c patch; whether 40384992 closes it is **open** (service
request).

The README mentions neither a relink nor `frmsal.jar`. KA204 says that after
a Forms QPR the new `frmsal.jar` must go to every client that starts Forms
with the standalone launcher (FSAL) (**documented**, KA204). A PC with an
old local `frmsal.jar` fails with "signer information does not match"
(**confirmed (live)** on a Linux customer 2026-11-02, not on Windows).
Whether 40384992 really changes `frmsal.jar` is **open**: the cookbook
records the hash before and after.

The rule for unclear FSAL distribution changed. In November the cookbook
said "unclear, leave the QPR out", because 38744525 brought one FSAL fix
and no CVE. In December the QPR itself is the security fix for a CVE
without login, so the cookbook asks for a decision with the person in
charge, and names the stopgap if the QPR waits: limit `/forms/` on nginx
to known networks and keep the WLS_FORMS port on 127.0.0.1. Oracle names
no setting that closes the CVEs (**documented**, advisory and CPU471).

### Reports QPR 40357906: listed, not downloadable

KA1182 and CPU471 list 40357906 with CVE-2026-127483 (4.7, local), but
the patch search shows no file for any platform on 2026-12-16
(**documented**). Windows keeps 38787322, which is already in the home after
the November run. When 40357906 appears, an addendum follows; the cookbooks
say so in step 8.5 (full).

### SPB 40360171

The SPB replaces 40213323 and carries the new Third-Party bundle 40330187;
the WLS PSU 40205342 stays the same (**documented**, KA1182). The SPB has no
CVE row in CPU471. The Windows method stays SPBAT, which ran on both
Forms & Reports homes in November without an objection (**confirmed (live,
run A and B)** for the November SPB). For December:

- the SPBAT output (version, list of parts, count of "SUCCESSFUL - SPB
  PATCH" lines) is **open**;
- the unpack directory `E:\SPB\WLS_SPB_12.2.1.4.261125` is an
  **assumption** from the naming pattern of earlier SPBs, and the cookbooks
  compare it right after unpacking;
- the number of the SPB marker line in `lspatches` is **open** (November:
  40213450), so the after-check looks for the text
  `WLS STACK PATCH BUNDLE 12.2.1.4.261125`, not for a number.

### OWSM 40357395 and UMS 40300672

OWSM 40357395 closes CVE-2026-91776 (**documented**, CPU471); KA1182 adds
CVE-2026-21992 (KB878741) to the row.

The README of UMS 40300672 names CVE-2026-127430, -127431, -127432 and
-127433, needs OPatch 13.9.4.2.17 or later, is applied with `opatch apply`
on a stopped home and has no post-install step (**documented**, README read
2026-12-16). CPU471 lists only three of the four CVEs for 12c; the README
counts. CVE-2026-127432 (8.6) needs no login, but only over the SOAP
endpoint of a deployed UMS server. A Forms & Reports domain usually holds
only the UMS client libraries: shown on a 14c test host on 2026-11-18,
**not measured** for 12.2.1.19 domains. Step 10.10 of both cookbooks counts
`usermessagingserver` in `config.xml` (read-only). If it is not 0, the UMS
patch is urgent, not routine.

### OHS 40307479

Replaces 40176880 and closes CVE-2026-45447 (OpenSSL) (**documented**,
CPU471). Whether a Windows x64 file exists is **open**. In runs A and B
the OHS binaries were in the home without an OHS instance, which is why
the patch applies at all.

### FMW JDK SPU 40350247: the first patch for the bundled JDK of a 12c home

KA1182 lists 40350247 (12.2.1.4.261130) for the JDK under
`oracle_common\jdk` (**documented**). Until November that JDK had no
patch. Its README is not read, so platform, method, OPatch minimum and the
Java version it brings are **open**.

The cookbooks take the method of the 14c counterpart 40348873, which ran on
the Linux test host on 2026-12-16 (**confirmed (live)** for 14c only):

| 14c fact | Consequence in the Windows cookbooks |
|---|---|
| OPatch must run with an external JDK (`opatch apply -jre <jdk>`), never with `oracle_common/jdk`; the same for the rollback | `-jre $env:JDK_LINK`, the server JDK 8u513 outside the home |
| nothing may run on the bundled JDK during the patch | process check before the patch (step 9.4 full, 9.1 cumulative) |
| OPatch 13.9.4.2.20 or later | the home has .25 |
| the README names no target version | `java -version` before and after, the value is written down |
| the new JDK shipped `securerandom.source=file:/dev/random` | only read and noted; on Windows Java takes this value as the Windows random source according to the comments in `java.security` (**assumption**, to be read in the new file) |

That the 12c patch works the same way is an **assumption**. If the README
says otherwise, the README wins. The patch comes last, after every other
patch of the run: if it fails, the security patches are already in, and the
way back is a ZIP of `oracle_common\jdk` taken just before (step 9.5 full,
9.2 cumulative) or the snapshot. Which processes on Windows use the bundled
JDK (the Reports engine is a candidate) is **open**; step 10.5 lists the
Java processes after the start.

## Order of the cumulative run

```text
stop -> back up -> snapshot -> SPB (SPBAT) -> OWSM -> UMS -> Forms QPR
     -> OHS (only if in the home) -> JDK in the home -> start -> tests
```

- SPB first, as in the full run: the FMW bundles sit on top of the WLS
  layer of the SPB (November analysis, README 3.2a / 3.3 of the
  [November Linux README](../../FormsReports12_patch_cspu_2026-11/linux/README.md)).
- OWSM and UMS before the Forms QPR: infrastructure before the product, the
  same order as steps 7 and 8 of the full run.
- OHS after the Forms QPR, as step 9 after step 8 in the full run.
- The bundled JDK last, for the reason above.

The steps that disappear against the full run: OPatch upgrade, the
one-off rollbacks (35522383, 35037811, 35702029 went in November), the
unchanged bundles, DB client, PERL, Reports QPR and WebGate.

## Procedure overview of the full run

The full cookbook keeps the step numbers of the November full cookbook, so
the two can be read side by side. Changes against November:

| Step | Change |
|---|---|
| 1.2 | decision on 40384992 instead of 38744525 |
| 2.2, 2.4 to 2.6 | 16 required downloads (counted from the CSV); `-Only` for the JDK patch, OHS and WebGate; 40350247 unpacked with the SPB and OPatch, outside the list of single patches |
| 3 | extra decision line for "Conflict with 38744525" (stop) |
| 6 | SPB 40360171, December notes, the November output only as the form |
| 7.3, 7.7 | OWSM 40357395, UMS 40300672 |
| 8.4 | Forms QPR 40384992 always, with the FSAL decision |
| 8.5 | 38787322 stays, note on 40357906 |
| 9.1 | OHS 40307479 |
| 9.4 to 9.7, appendix 9.A | new: JDK in the home with `-jre`, backup ZIP, way back |
| 10.8, 10.10 | FSAL test with the new `frmsal.jar`; UMS read-only check |
| 11.1, 11.2 | December target list, SPB checked by text; the old Forms QPR allowed as gone |

Everything else (variables, stop, backup, OPatch upgrade, conflict rule
ZOP-47, DB client, PERL, WebGate, start, clean-up) is the November text
with the December paths (`E:\oracle\patch\cspu_dec2026\`). Its expected
output comes from run B (**confirmed (live, run B)**).

## Check

The run is good when all of this holds:

- `opatch lspatches` after the run holds the December target list: the SPB
  parts 40205342, 40330187, 39646867, 1221433, 39567777, 39487427,
  37056593, 36789759, 35965629 plus one line
  `WLS STACK PATCH BUNDLE 12.2.1.4.261125`; the FMW bundles with 40357395
  and 40300672; 39425385, 39951739, 40384992, 38787322, 40350247; 40307479
  and 39114058 where the components are in the home. The list of SPB parts
  is put together from KA1182 and the November run B, not seen in a
  December run (**assumption**).
- Gone are only older parts and bundles: in the cumulative run exactly the
  November marker 40213450, Third-Party 39988961, OWSM 40047683, UMS
  40132160, Forms QPR 38744525 and OHS 40176880 (**assumption** from the
  supersede chain). Anything else is reported.
- The count after equals the count before, minus the gone, plus the new.
  For a server like run B the cumulative run gives 26 - 6 + 7 = 27
  (counted, not run).
- `oracle_common\jdk\bin\java.exe -version` shows a newer version than
  before, and the value is written down.
- Console and `/forms/frmservlet` answer 200, EM shows its login page, the
  server logs after the start have no `<Error>`.
- A real PC with the users' start method opens a Forms module. With FSAL it
  uses the `frmsal.jar` of the server after step 8.4 / 7.

The check does not cover CVE-2026-127467 (mapping open), the Reports QPR
(not available) and the client JRE (unchanged, separate rollout).

## Way back

| What broke | Way back |
|---|---|
| Home or inventory damaged | VM snapshot; without one, `oracle_home.zip` and `inventory.zip` if they were taken |
| SPB | `spbat.bat -phase rollback` (syntax **open**, never run); the November SPB does not come back by itself |
| A single bundle or the Forms QPR | `opatch rollback -id <nr> -silent` in reverse order; the superseded November patch does not come back by itself (re-apply from its ZIP or the snapshot) |
| Forms QPR rolled back | the PCs that got the new `frmsal.jar` need the old one again |
| JDK in the home | `opatch rollback -id 40350247 -silent -jre <server JDK>`; if that fails, put `oracle_common\jdk` aside and unpack the ZIP from step 9.5 / 9.2; the inventory then still lists the patch, so the snapshot is the clean way |

## Known problems

The known problems of the
[November guide](../../FormsReports12_patch_cspu_2026-11/windows/05-forms_reports_patch_full_windows.md#known-problems)
hold unchanged. New or changed in December:

| Problem | Cause | Solution |
|---|---|---|
| Download FAIL for 40357906 | Reports QPR not on MOS yet; `-All` selects it | download without `-All` |
| Download FAIL for 40350247 or 40307479 on Windows | Windows file not checked yet | look at the MOS patch page, report; skip that step, the rest of the run holds |
| OPatch for 40350247 fails or finds files of its own Java in use | OPatch ran with the bundled JDK (no `-jre`, or `.globalEnv.properties` points into the home, KB175049), or a process still uses the bundled JDK | repeat with `-jre`, process check; derived from the 14c run, **assumption** for 12c |
| Cumulative step 0.4 reports "FEHLT" (missing) | the home is not on the November state | stop, take the full cookbook |
| Forms does not start on the PC (FSAL), "signer information does not match" | old local `frmsal.jar` with the new `frmall.jar` of the Forms QPR | replace the local `frmsal*.jar` with the one of the server |

## Open points

- README of SPB 40360171 not read: SPBAT version, JDK minimum, list of
  parts, directory name `WLS_SPB_12.2.1.4.261125`, marker number in
  `lspatches`.
- README of FMW JDK 40350247 not read: platform (Windows x64 or Generic),
  method (`-jre`), OPatch minimum, target Java version, rollback. The CSV row
  is `optional` until this is clear.
- Windows x64 file of OHS 40307479 not checked.
- File names of all new patches not seen; the CSV matches them with `.*`.
- Reports QPR 40357906 not on MOS (2026-12-16); addendum when it ships.
  CVE-2026-127483 stays open until then.
- CVE-2026-127467: CPU471 maps it only to the 14c Forms QPR although
  12.2.1.19 is listed as affected; service request.
- Whether 40384992 changes `frmsal.jar`, and whether OPatch rolls back
  38744525 as a subset or reports a conflict.
- UMS server in 12.2.1.19 customer domains: not measured (step 10.10).
- Which Windows processes run on the bundled JDK, and whether its
  `securerandom.source` matters on Windows.
- Nothing of the December set has run on Windows; the step 0.4 list of the
  cumulative cookbook has not run against a real host.
- From November and still open: the robocopy clean-up of `stage\`,
  `spbat.bat -phase rollback`, the napply fallback (appendix 6.A), the domain
  and home ZIPs, Node Manager as a Windows service, an OHS instance
  (KB187736).

## Sources

| Source | Read |
|---|---|
| MOS KA1182 (12c tabs: Forms and Reports 12.2.1.19, FMW Infrastructure 12.2.1.4, WebLogic Server 12.2.1.4) | 2026-12-16 |
| MOS CPU471 (FMW patch availability document, CSPU December 2026) | 2026-12-16 |
| Patch pages of 40384992 and 40357906, README of 40384992, MOS KA204, KB933265 | 2026-12-16 |
| README of 40300672 (UMS) and the advisory text of the UMS CVEs | 2026-12-16 |
| MOS KA961 and the Java patch pages (no new Java build in December) | 2026-12-16 |
| [../../FormsReports14_patch_cspu_2026-12/install_14c_patch_set_december_2026_manual_cumulativ_from_cspu112026.md](../../FormsReports14_patch_cspu_2026-12/install_14c_patch_set_december_2026_manual_cumulativ_from_cspu112026.md) section 9 (FMW JDK 40348873 with `-jre`, live run on the test host) | 2026-12-16 |
| [November guide 05](../../FormsReports12_patch_cspu_2026-11/windows/05-forms_reports_patch_full_windows.md) and the November full cookbook (structure, run A and B facts) | 2026-12-16 |
| [November Linux cumulative cookbook](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/FormsReports12_patch_cspu_2026-11/linux/Patch_Kochbuch_CSPU_Nov2026_kumulativ_auf_cpu102026_de.txt) (model for the check of the previous state, its step 0.2) | 2026-12-16 |
| [../../cookbook-Skill.md](../../cookbook-Skill.md), [documentation_style.md](https://github.com/gpipperr/IHateWeblogic/blob/main/80-FMW-Architecture/documentation_style.md) | 2026-12-16 |
