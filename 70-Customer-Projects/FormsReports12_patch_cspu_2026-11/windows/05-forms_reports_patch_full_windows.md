---
nav_title: "Win 05: F&R patch, full run"
title: "Windows step 05: Forms & Reports 12.2.1.19 patch run, CSPU November 2026 (full)"
description: "Bring a Windows Forms & Reports 12.2.1.19 home to the CSPU November 2026 in one maintenance window: OPatch, SPB via SPBAT, FMW bundles, DB client, PERL, the Windows QPRs and OHS / WebGate, with check and way back."
permalink: /70-Customer-Projects/FormsReports12_patch_cspu_2026-11/windows/05-forms_reports_patch_full_windows/
---

# Windows step 05: Forms & Reports patch run, CSPU November 2026

Step 05 brings the Oracle Home of a Windows Forms & Reports 12.2.1.19 server
to the CSPU November 2026 in one maintenance window. It is the last of the
five Windows steps: the server JDK (step 01) and the web stack (02 to 04)
are done before, so this window only touches the Oracle Home. There is only
a full run on Windows: it works from any older patch level, because OPatch
and SPBAT skip or supersede what is already in the home.

The page explains what changes and why. The commands to type along with are
in the German cookbook beside it:

| File | What |
|---|---|
| [05-Forms_Reports_Patch_CSPU_Nov2026_full_Windows_Kochbuch_de.txt](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/FormsReports12_patch_cspu_2026-11/windows/05-Forms_Reports_Patch_CSPU_Nov2026_full_Windows_Kochbuch_de.txt) | German cookbook (PowerShell 5.1), steps 0 to 12, expected output from run B |
| [patches_cspu_forms_reports_12c_nov2026_windows.csv](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/FormsReports12_patch_cspu_2026-11/windows/patches_cspu_forms_reports_12c_nov2026_windows.csv) | patch list for `mos_patch_download.ps1` (Windows file names, required / optional / no) |
| [../linux/README.md](../linux/README.md) | the patch analysis of the cycle: numbers, READMEs, CVEs (sections 3.1 to 3.5) |

The page and the cookbook come from two customer runs, written down without
names: **run A** (Windows Server 2022, 2026-12-02), a domain with Forms and
Reports, patched by the customer's administrator with our cookbook, and
**run B** (Windows Server 2025, 2026-12-08), a Forms-only domain with the
Reports binaries in the home, where all patches of this page went in during
one window and the 43 log files came back to us.

## What changes

| Component | Before (typical) | After | Cookbook step |
|---|---|---|---|
| OPatch | 13.9.4.2.22 (run B), .24 (run A) | 13.9.4.2.25 (28186730) | 5 |
| WLS Stack Patch Bundle | 12.2.1.4.260106 (run B), .260703 (run A) | 40213323 = 12.2.1.4.261027, WLS PSU 40205342 | 6 |
| FMW infrastructure bundles | none (run B) or older bundles (run A) | ADF 40081766 + 34809489, WebCenter Core 40022647, OWSM 40047683, FMW Control 39995014, OAMCLIENT 40059055, OPSS 40154178, UMS 40132160, LibOVD 39726402 | 7 |
| DB client in the home | 19.14 with one-offs (run B) | 19.31 (39425385) | 8 |
| PERL | 5.36 / 5.40 | 5.42.2 (39951739) | 8 |
| Forms QPR | 38744525 | 38744525 (Windows replacement, applied only if missing) | 8 |
| Reports QPR | none | 38787322 (Windows replacement) | 8 |
| OHS / WebGate binaries | older bundles | 40176880 / 39114058, only if the components are in the home | 9 |
| Bundled JDK `oracle_common\jdk` | 1.8.0_341 | unchanged, KA1182 names no patch | none |

Default paths of the page (adapt them in step 0 of the cookbook):
`ORACLE_HOME` `E:\oracle\fmw`, `DOMAIN_HOME`
`E:\oracle\user_projects\domains\fr_domain`, central inventory
`C:\Program Files\Oracle\Inventory`, server JDK link `E:\Java\jdk-1.8`, work
directory `E:\oracle\patch\cspu_nov2026\` with `zip\`, `stage\` and
`stage\logs\`, SPB unpacked to `E:\SPB\`, backup
`E:\oracle\backup\cspu_nov2026\`.

## Two domain variants

The domain decides only the stop and start steps. The patch list does not
depend on it.

| Variant | Domain | Model | Differs in |
|---|---|---|---|
| FR | AdminServer, WLS_FORMS, WLS_REPORTS, Reports server (`repserver01`) | run A | stop (4.2), start and `getserverinfo` (10.3, 10.4) |
| F | AdminServer, WLS_FORMS; Reports software only in the home | run B | the Reports parts of 4.2 and 10 fall away |

The Reports QPR 38787322 goes in whenever Reports is in the home inventory,
also for a Forms-only domain: `rwserver.exe` and `rwrun.exe` are files of the
home and the scanners report them. Run B applied it that way, OPatch patched
`oracle.reports.core`, `oracle.reports.server`, `oracle.zrc` and others.
**confirmed (live, run B)**. OHS and WebGate are patched only when the
components `oracle.ohs2` and `oracle.oamclient.webgate.ohs` are in the home;
in both runs they were, without an OHS instance and without an OAM agent.

## Facts from the runs

| Fact | Evidence |
|---|---|
| SPBAT accepted the Forms & Reports home: "Middleware Home is present", precheck 0 failures / 0 warnings in about 6 minutes, apply about 22 minutes, 10 lines "SUCCESSFUL - SPB PATCH ... IS #APPLIED#" | **confirmed (live, run B)**; run A used SPBAT too (and in two earlier cycles on that host), no error reported back |
| SPBAT checks the JDK: "The Installed JDK version 1.8.0_513 is higher than or same as the recommended JDK version 1.8.0_513", so step 01 must be done first | **confirmed (live, run B)** |
| "PATCH 36426672 APPLY WILL BE SKIPPED AS IT IS NOT APPLICABLE FOR THIS ENVIRONMENT" is harmless (WebLogic Samples SPU, no samples in the home) | **confirmed (live, run B)** |
| With OPatch already on .25, SPBAT logs "SKIPPING - OPatch Upgrade task" | **confirmed (live, run B)** |
| Coherence CP33 shows as `1221433` in `lspatches` after the SPB | **confirmed (live, run B)**; the Linux README first said 1221426, corrected 2026-12-09 |
| The conflict check over all single patches fails with ZOP-47: DB client 39425385 conflicts with one-off 35522383 (`orapls19.dll`), WebGate 39114058 with one-off 35702029 (five files under `webgate\ohs`). Same result with OPatch .22 and .25 | **confirmed (live, run B)** |
| After rolling back 35522383 and 35037811 the DB client prereq passed; after rolling back 35702029 the WebGate prereq passed | **confirmed (live, run B)** |
| "Sub-set patch [...] has become inactive ... Doc ID 2161861.1" is a note: 30613424 (FMW Control), 33903365 (LibOVD), 35005164 / 35005177 (DB client), 38590502 (PERL), 39073998 (OHS), 34955202 (WebGate). One-off 34290481 stayed | **confirmed (live, run B)** |
| End state run B: 22 patches before, 21 new, 17 gone, 26 after | **confirmed (live, run B)**, counted from `02_lspatches_before.txt` / `11_lspatches_after.txt` of the run |
| Run B: stop to last patch about 2.5 hours, 43 log files without an error | **confirmed (live, run B)** |
| Do not start the domain between the JDK switch and LibOVD 39726402: with a JDK from 8u331 on the FMW consoles fail without the LibOVD fix | **confirmed (live, run A)** as a lesson of the window; background in [README 3.3a](../linux/README.md) |
| SPB unpacked to a short path (`C:\OracleSoftware` in both runs, `E:\SPB` here), because SPBAT creates deep directories | **confirmed (live, run A, run B)** |
| The 240-character path check gave hits, no patch failed | **confirmed (live, run A)** |
| The first unpack loop (filter `p*.zip`, no exit code check) left some ZIPs out; the loop now takes `*.zip`, files only, and prints `rc` per ZIP | **confirmed (live, run A)** |
| EM answered "Service is not fully initialized yet" because of a foreign `log4j-1.2.17.jar` in `DOMAIN_HOME\lib`; the error existed before the patch run | **confirmed (live, run A)**; cause per MOS Doc ID 2874016.1, **documented** |
| `startComponent.cmd` for the Reports server found no Node Manager: listener plain (`SecureListener=false`), domain machine configured as SSL; WLST `nmConnect(..., nmType='plain')` worked | **confirmed (live, run A)** |
| Forms QPR 39888613 and Reports QPR 39600813 have no Windows build; Windows uses Forms 38744525 and Reports 38787322 | **documented** (MOS KB933265) |
| Forms QPR 38744525 replaces `frmsal.jar` and `frmall.jar` on the server (host of run A: `frmsal.jar` 326895 to 328279 bytes). An own copy with the version in its name (`frmsal12.2.1.19.jar`) stayed old | **confirmed (live, run A)**, read from the inventory and the file list |
| 38744525 contains all 28 fixes of 38474455 (October 2025) and one more: bug 37464441, FSAL certificate check through a proxy | **confirmed (live, run A)**, bug lists of both inventories compared 2026-12-14 |
| A PC that keeps its old local `frmsal.jar` can fail with "signer information does not match". `fsalcheck=true` did not catch the old file | **confirmed (live)** on a Linux customer 2026-11-02, not on Windows |
| Whether run A applied 38787322 afterwards | **open**: the cookbook was handed over 2026-12-03, no log of the apply came back to us |

## Windows differs from Linux

The Linux material of the cycle ([../linux/README.md](../linux/README.md) and
the Linux cookbooks) holds for the patch numbers. Five things are different
on Windows.

| Topic | Linux | Windows | Evidence |
|---|---|---|---|
| Forms / Reports QPR | 39888613 / 39600813 | no Windows build; 38744525 / 38787322 (the previous stable QPRs) until Oracle publishes Windows files | **documented** (KB933265); check every cycle |
| SPB | `opatch napply` with `linux64_patchlist.txt`, because the SPB README names SPBAT only for the FMW Infrastructure / WebLogic distributions ([README 3.2a](../linux/README.md#32a-from-the-spb-readme-40213323-dated-27-oct-26-read-2026-11-18)) | SPBAT ran on both Forms & Reports homes; `napply` with `windows64_patchlist.txt` stays as fallback (cookbook appendix 6.A, never run on Windows) | **confirmed (live, run B)**; fallback **open** |
| Relink | QPRs and DB client relink `frmweb` and the Reports binaries with `make`; Forms before Reports because of KB873815 | no relink: OPatch replaces `.exe` and `.dll`, so every process of the home must be stopped, and an open file gives "Copy failed" at once. The order Forms before Reports is kept, it does no harm | **documented** (patch READMEs, see [ReportsBuilder_install_windows.md](../../../14-ReportsBuilder/ReportsBuilder_install_windows.md)); order **assumption** |
| LIBDMS2 38098858 / LIBIAU 38832179 | part of the OHS set | Linux only, rows `required=no` in the CSV | **documented** (KA1182 / README 3.5) |
| Path length | no limit in practice | 260 characters: SPB to a short path, keep `stage\` short; `Remove-Item -Recurse` fails with "The directory is not empty", so the cookbook empties `stage\` with `robocopy /MIR` from an empty folder; the patch READMEs also name `jar -xvf` for "path too long" | **confirmed (live, run B)** for `Remove-Item`; robocopy step **open** (not run yet) |
| Logs | `tee` writes plain text | `Tee-Object` in PowerShell 5.1 writes UTF-16: editors show spaces between the letters, `Select-String` and Notepad read them correctly | **confirmed (live, run B)** |

Two smaller Windows habits show up in the cookbook: `opatch lspatches` prints
no "OPatch succeeded." at the end (**confirmed (live, run B)**), and
`getProperty.cmd JAVA_HOME` printed nothing although the value was set, so
the cookbook reads `oui\.globalEnv.properties` directly (**confirmed (live,
run B)**).

## Procedure overview

The steps match the cookbook. Steps 0 to 3 run before the window with the
system up, 4 to 12 inside the window.

0. **Variables.** `fmw_patch_env.ps1` from the customer tools
   ([../../tools/powershell/README.md](../../tools/powershell/README.md))
   sets `ORACLE_HOME`, `DOMAIN_HOME`, `INVENTORY`, `JDK_LINK`, `PATCH_DIR`,
   `STAGE`, `LOGDIR` and `BACKUP` and writes `patch_env.ps1` for every
   further window. Hand-set `$env:` lines are in the cookbook for a server
   without the tools. Step 0 also checks that step 01 is done (link on
   1.8.0_513, `.globalEnv.properties`).
1. **State and decisions.** `lspatches` and `lsinventory -bugs_fixed`
   before, `lsinventory -details` for the components (Reports, OHS,
   WebGate), the domain variant, the one-offs that must go first (23335292,
   32720458, 35037811, 34976606, 35522383, 35702029), free space and the
   inventory lock.
2. **Download and unpack.** `mos_patch_download.ps1` on the server (way A,
   run A) or on a download PC with transfer and SHA-256 check (way B, run
   B). Optional rows only with `-Only`, never `-All`. The list of single
   patches of this server is written to `01_nrs.txt`, so every window uses
   the same one. SPB to `E:\SPB`, the rest to `stage\`, `rc` per ZIP.
3. **Conflict check over all.** `opatch prereq
   CheckConflictAgainstOHWithDetail -phBaseFile`. Decision rule: "Conflict
   with 35522383" and "Conflict with 35702029" are expected, "Bug Superset
   of" is no conflict, any other "Conflict with" or "Inter-conflict" stops
   the run.
4. **Stop, back up, snapshot.** Reports server, WLS_REPORTS, WLS_FORMS,
   OHS instance if any, AdminServer, Node Manager; process check on the
   home and the server JDK (Derby, `frmweb.exe`, `rwserver.exe`). Backup of
   `.globalEnv.properties`, `HKLM\SOFTWARE\Oracle` and the inventory always,
   the domain as ZIP (it is outside the home in the default layout), the
   home as ZIP only with 25 GB free. Then the VM snapshot; the cookbook does
   not go on without it.
5. **OPatch 13.9.4.2.25** with `opatch_generic.jar`, then the conflict check
   again with the new OPatch.
6. **SPB 40213323 via SPBAT**, precheck first, then apply, then `lspatches`.
7. **FMW bundles**, one `opatch apply` each after a prereq. 34809489 is
   applied after the ADF bundle when it is not in the home.
8. **DB client, PERL, QPRs.** Roll back 35522383 / 35037811 (34976606),
   DB client 39425385 (skipped when it is already there, as in run A),
   PERL 39951739, Forms 38744525 if missing, Reports 38787322.
   **Before 38744525:** find out whether users start Forms with the standalone
   launcher (FSAL) and how `frmsal.jar` gets to their PCs. The patch replaces
   this file on the server, and a PC with the old one may not start Forms any
   more. Not clear, then leave the patch out and do it later together with the
   distribution of the new file (warning in step 8.4).
9. **OHS and WebGate**, only for components in the home: OHS 40176880,
   then roll back 35702029 and apply WebGate 39114058.
10. **Start and smoke test**: Node Manager, AdminServer, managed servers,
    Reports server; Forms servlet, `rwservlet/getserverinfo` by POST, EM and
    console, server logs, JAX-WS faults.
11. **State after**: the target list check, the gone list against the rule,
    the count derived from the start state.
12. **Clean-up**: logs to `logs_05_forms_reports_patch\`, `stage\` emptied
    with robocopy, SPB and ZIPs kept until acceptance.

## Check

The run is good when all of this holds:

- Every target patch is in `11_lspatches_after.txt`: the ten SPB parts
  (40213450, 40205342, 39988961, 39646867, 1221433, 39567777, 39487427,
  37056593, 36789759, 35965629), the nine FMW bundle patches, 39425385,
  39951739, 38744525, 38787322, and 40176880 / 39114058 where the
  components are in the home. The cookbook loops over this list (11.1).
- Every patch that is gone belongs to one of three groups: an older SPB
  part, an older bundle of the same component, or one of the one-offs the
  bundles supersede (35522383, 35037811, 34976606, 35005177, 35005164,
  35702029, 33903365, 30613424; 36733905 through the Reports QPR and a
  LibOVD one-off such as 39465265 are **assumption** from run A's
  preparation). Anything else is reported.
- The count after is the count before, minus the gone, plus the new. The
  page gives no fixed number, because it depends on the start state: run B
  was 22 before and 26 after.
- `opatch version` shows 13.9.4.2.25.
- Console and `/forms/frmservlet` answer 200 on localhost, EM shows its
  login page, the Java processes run from the JDK link, and the server logs
  written after the start have no `<Error>` and no "Invalid operation" from
  the JAX-WS gate of the PSU
  ([README 3.2c](../linux/README.md#32c-psu-40205342-and-the-new-jax-ws-gate-kb694158-nov-2026)).
- Variant FR: `getserverinfo` returns `<serverInfo` with engines in
  `status="1"`. A REP-50001 "The server is initializing" in the first
  seconds is normal; repeat after a minute.

The check does not cover the application itself (a Forms login with a real
module, a report as PDF) and not the clients: the client JRE 8u513
(40239650) is a separate rollout after a jar compatibility test, see
[README 5](../linux/README.md#5-client-side-the-jre-of-the-forms-users).

## Way back

| What broke | Way back |
|---|---|
| Home or inventory damaged, or anything after the OPatch upgrade | VM snapshot. The OPatch README knows no way to go back to an older OPatch other than restoring home and inventory. Without a snapshot: `oracle_home.zip` and `inventory.zip` (only if step 4.6 ran) |
| Domain configuration | `domain_home.zip` from step 4.5 |
| SPB as a whole | `spbat.bat -phase rollback` (syntax **open**, not run), or `opatch nrollback -idFile rollback_patchlist.txt` on the `napply` way; keep `E:\SPB\WLS_SPB_12.2.1.4.261027` until acceptance |
| Single bundle of steps 7 to 9 | `opatch rollback -id <nr> -silent`, in reverse order; after ADF empty the servers' `tmp`, after OPSS restart all servers |
| LibOVD 39726402 | rolling it back breaks the consoles with JDK 8u513; use the snapshot |
| DB client 39425385 | the one-offs rolled back in 8.1 do not come back by themselves |

Superseded patches never come back with the rollback of the new bundle. This
is why the snapshot is the way back the cookbook relies on, and why the
SPB directory, the ZIPs and the backup stay until the run is accepted.

## Known problems

| Problem | Cause | Solution |
|---|---|---|
| "Unable to lock Central Inventory", OPatch error 73 | PowerShell not started "as administrator", or another OPatch holds the lock | new window as administrator; check `Inventory\locks` |
| ZOP-47, prereq "failed", "rebuild the superset patch [39114058]" | one-offs 35522383 / 35702029 against DB client / WebGate | expected; steps 8.1 and 9.2 roll them back first |
| "Sub-set patch [...] has become inactive" | the old patch is part of the new bundle | a note, the old patch leaves `lspatches` |
| "Copy failed", "Access is denied", CheckActiveFilesAndExecutables | a process of the home still runs, or the virus scanner holds a file | process check of step 4.3, `resmon.exe` for the handle, apply again |
| Path too long, `Remove-Item` "The directory is not empty" | 260-character limit | short paths; robocopy from an empty folder (12.2) |
| `Set-ExecutionPolicy` "overridden by a policy defined at a more specific scope" | a group policy sets RemoteSigned | harmless while `Get-ExecutionPolicy` shows RemoteSigned or Bypass; tools with `powershell -ExecutionPolicy Bypass -File` |
| `getProperty.cmd JAVA_HOME` prints nothing | not known (run B) | read `oui\.globalEnv.properties` with `Select-String` |
| `Get-MpComputerStatus` not found | no Defender module on the server | ask with `Get-Command` first; ask the security team which scanner runs |
| `opatch lspatches` without "OPatch succeeded." | Windows behaviour of OPatch | not an error |
| Log files look "spaced out" | `Tee-Object` writes UTF-16 | read with Notepad or `Get-Content` |
| EM "Service is not fully initialized yet" | foreign log4j 1.x jar in `DOMAIN_HOME\lib` (run A), MOS Doc ID 2874016.1 | find out who put it there, stop all servers, move it aside (not delete), start; log4j 1.2.17 is also a security finding |
| `startComponent.cmd` / `stopComponent.cmd` find no Node Manager | Node Manager listens plain, domain machine says SSL (run A) | WLST `nmConnect(..., nmType='plain')`, `nmStart` / `nmKill`; or set the machine type to Plain when the Node Manager listens on localhost only |
| Forms does not start on the PC (FSAL), SecurityException "signer information does not match" | old local `frmsal.jar` with the new `frmall.jar` of the Forms QPR | replace the local `frmsal*.jar` with the one of the server |
| REP-50001 right after the start | Reports server still initializing | wait a minute, check again |
| Download FAIL for 39888613 / 39600813 / 38098858 / 38832179 | no Windows file; `-All` selects them | download without `-All`, optional rows with `-Only` |

## Open points

- The robocopy clean-up of `stage\` (12.2) has not run in this form yet.
- `spbat.bat -phase rollback` and the `napply` fallback (appendix 6.A) never
  ran on Windows.
- Forms QPR 38744525 was already installed on both hosts. On the host of run A
  it had been applied on 2026-08-26 over 38474455 without an error; step 8.4 in
  this cookbook is unrun.
- What exactly `fsalcheck=true` does with an old `frmsal.jar` on the PC.
- The component search in `lsinventory -details` and the test for
  `ReportsServerComponent` in the domain (1.3) did not run in this form; the
  `CheckApplicable` prereq stays the deciding test.
- The domain ZIP (4.5) and the home ZIP (4.6) did not run: in both runs the
  domain lay inside the home and run B had no space for a home ZIP.
- Node Manager or AdminServer as a Windows service: neither run had one.
- An OHS instance in the domain: neither run had one, so the KB187736
  post-install steps ([README 3.5b](../linux/README.md)) were never needed on
  Windows.
- 36733905 (superseded by the Reports QPR) and a LibOVD one-off such as
  39465265 (superseded by 39726402): prepared in run A's cookbook, result
  not reported back.
- Whether run A applied 38787322 after 2026-12-03 is not confirmed by a log.
- The JAX-WS log check (10.7) and the `opatch util` query of disabled
  security fixes were not evaluated in either run.
- Every cycle: does KB933265 still apply, or are Windows builds of the QPRs
  39888613 / 39600813 out? Then they supersede 38744525 / 38787322.
- The download count "15 patch(es) selected" in the cookbook is counted from
  the CSV, not taken from a run.

## Sources

| Source | Read |
|---|---|
| [../linux/README.md](../linux/README.md) sections 3.1 to 3.5, 3.2c, 5, 8 | 2026-12-09 |
| [../linux/Patch_Kochbuch_CSPU_Nov2026_full_de.txt](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/FormsReports12_patch_cspu_2026-11/linux/Patch_Kochbuch_CSPU_Nov2026_full_de.txt) (Linux structure, REP-50001 note) | 2026-12-09 |
| [../../tools/powershell/fmw_patch_env.ps1](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/tools/powershell/fmw_patch_env.ps1) (parameters, version 2026-11-30.2) and `mos_patch_download.ps1` (handling of `required`) | 2026-12-09 |
| [../../../14-ReportsBuilder/ReportsBuilder_install_windows.md](../../../14-ReportsBuilder/ReportsBuilder_install_windows.md) (Windows notes of the patch READMEs) | 2026-12-09 |
| [../../cookbook-Skill.md](../../cookbook-Skill.md), [../../../80-FMW-Architecture/documentation_style.md](https://github.com/gpipperr/IHateWeblogic/blob/main/80-FMW-Architecture/documentation_style.md) | 2026-12-09 |
| Run A: corrected cookbook of 2026-12-04, the diff against our original, the Reports QPR cookbook of 2026-12-03, the open-points list (local customer data, not in the repository) | 2026-12-09 |
| Run B: cookbook as run, production cookbook with the lessons, logs `02_*` to `11_*` of 2026-12-08 (local customer data, not in the repository) | 2026-12-09 |
| MOS KB933265, KA1182, KB694158, KB187736, Doc ID 2161861.1, Doc ID 2874016.1 | as quoted in the run documents and the Linux README; not reopened for this page |
