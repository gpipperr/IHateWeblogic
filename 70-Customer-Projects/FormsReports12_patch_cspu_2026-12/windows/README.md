---
nav_title: "F&R 12: CSPU Dec 2026 (Windows)"
title: "Oracle Forms & Reports 12.2.1.19: CSPU December 2026 on Windows Server"
description: "Patch a Windows Server with Oracle Forms & Reports 12.2.1.19 to the CSPU December 2026: steps 01 to 04 (JDK, nginx, ORDS / APEX, Tomcat) unchanged from November, step 05 with a full and, for the first time, a cumulative cookbook."
permalink: /70-Customer-Projects/FormsReports12_patch_cspu_2026-12/windows/
---

# Forms & Reports 12.2.1.19 on Windows Server: CSPU December 2026

A Windows server with Forms & Reports 12.2.1.19 is patched in five steps:
the server JDK first, then the web stack (nginx, ORDS and APEX, Tomcat), and
the Forms & Reports home last in its own maintenance window. For the CSPU
December 2026 (released 2026-12-15) only step 05 changes. Steps 01 to 04
hold unchanged and stay in the November folder.

State: **CSPU December 2026**, first version 2026-12-16, written from KA1182
(the Oracle patch advisor note for Fusion Middleware) and the patch pages
and READMEs of all new patches, read online on 2026-12-16. Nothing of the
December set has run on Windows yet; every new cookbook step whose output
still needs a run carries `PRUEFEN:` ("check").

## Full or cumulative

For the first time there is a **cumulative** Windows cookbook for step 05.
In November only a full run existed, because no Windows host had a known
patch state. Runs A and B (below) brought hosts to the November state, so
for those the December window needs only the seven new patch numbers.
The cumulative cookbook checks the November state with `opatch lspatches`
first and stops with a pointer to the full cookbook if something is
missing. The full cookbook works from any older level.

## Where the content comes from

The December material is new from the Oracle sources. Every step that did
not change since November rests on three customer runs, written down
without names:

| Run | Host | What ran | Date |
|---|---|---|---|
| **run A** | Windows Server 2022, Forms & Reports in the domain, ORDS in Tomcat 9 | FMW patch run (SPBAT; Reports QPR 38787322 handed over for afterwards), ORDS 26.2.3 -> 26.3.2, APEX 24.2 -> 26.2.2, Tomcat 9.0.121 -> 9.0.124, nginx 1.30.8 | 2026-12-02 to 2026-12-04 |
| **run B** | Windows Server 2025, Forms-only domain (Reports binaries in the home), QS host | JDK 8u513 via link, 16 patches incl. SPB via SPBAT, Reports QPR 38787322, WebGate; nginx and Tomcat only read | 2026-12-08 |
| **run C** | Windows Server 2022, production host | web stack only: nginx 1.30.9, ORDS 26.3.2, Tomcat 9.0.124, APEX 24.2 to 26.2.2; no Java or FMW patch | 2026-12-14 |

The guides mark each statement with its evidence: **confirmed (live, run
A / B / C)**, **documented**, **assumption** or **open**.

## The five steps

| Step | Guide (English) | Cookbook (German) | December | Downtime |
|---|---|---|---|---|
| 01 Server JDK 8u513 via a link | [01-java_jdk8u513_link_windows.md](../../FormsReports12_patch_cspu_2026-11/windows/01-java_jdk8u513_link_windows.md) | [01-Java_JDK8u513_Link_CSPU_Nov2026_Windows_Kochbuch_de.txt](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/FormsReports12_patch_cspu_2026-11/windows/01-Java_JDK8u513_Link_CSPU_Nov2026_Windows_Kochbuch_de.txt) | unchanged: 8u513 stays the target, no Java matrix in December | domain stopped |
| 02 nginx 1.30.8 via a link | [02-nginx_update_link_windows.md](../../FormsReports12_patch_cspu_2026-11/windows/02-nginx_update_link_windows.md) | [02-nginx_Update_1.30.8_Link_Dez2026_Windows_Kochbuch_de.txt](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/FormsReports12_patch_cspu_2026-11/windows/02-nginx_Update_1.30.8_Link_Dez2026_Windows_Kochbuch_de.txt) | unchanged | seconds (service restart) |
| 03 ORDS + APEX | [03-ords_apex_update_windows.md](../../FormsReports12_patch_cspu_2026-11/windows/03-ords_apex_update_windows.md) | [03-ORDS_APEX_Update_CSPU_Nov2026_Windows_Kochbuch_de.txt](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/FormsReports12_patch_cspu_2026-11/windows/03-ORDS_APEX_Update_CSPU_Nov2026_Windows_Kochbuch_de.txt) | unchanged: the cookbook already targets ORDS 26.3.2 and APEX 26.2.2 | ORDS / APEX down, Forms not affected |
| 04 Tomcat 9.0.124 + OpenJDK 21 (only if own apps remain) | [04-tomcat_update_jdk21_windows.md](../../FormsReports12_patch_cspu_2026-11/windows/04-tomcat_update_jdk21_windows.md) | [04-Tomcat_Update_9.0.124_JDK21_Link_Dez2026_Windows_Kochbuch_de.txt](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/FormsReports12_patch_cspu_2026-11/windows/04-Tomcat_Update_9.0.124_JDK21_Link_Dez2026_Windows_Kochbuch_de.txt) | unchanged | ORDS down for the switch |
| 05 Forms & Reports patch | [05-forms_reports_patch_windows.md](05-forms_reports_patch_windows.md) | full: [05-Forms_Reports_Patch_CSPU_Dec2026_full_Windows_Kochbuch_de.txt](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/FormsReports12_patch_cspu_2026-12/windows/05-Forms_Reports_Patch_CSPU_Dec2026_full_Windows_Kochbuch_de.txt); cumulative on November: [05-Forms_Reports_Patch_CSPU_Dec2026_kumulativ_auf_cspu112026_Windows_Kochbuch_de.txt](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/FormsReports12_patch_cspu_2026-12/windows/05-Forms_Reports_Patch_CSPU_Dec2026_kumulativ_auf_cspu112026_Windows_Kochbuch_de.txt) | new | domain stopped |

"Unchanged" for steps 01 to 04 means: a host that ran them in November has
nothing to do there in December, and a host that did not runs the November
cookbooks as they are. For ORDS and APEX this rests on the check of
2026-12-16 (download pages, ORDS changelog, MOS patch page of 40040466):
ORDS 26.3.2 and APEX 26.2.2 are the current versions and the December
advisory has no security row for either (**documented**). The APEX patch
40040466 was re-released as 26.2.2 under the same number; cookbook 03
already names 26.2.2.

Download lists: [patches_cspu_forms_reports_12c_dec2026_windows.csv](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/FormsReports12_patch_cspu_2026-12/windows/patches_cspu_forms_reports_12c_dec2026_windows.csv)
(steps 01 and 05, MOS; rows new since November carry `[delta]`) and, for
steps 03 and 04, the November list
[downloads_ords_apex_tomcat_jdk21_nov2026_windows.csv](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/FormsReports12_patch_cspu_2026-11/windows/downloads_ords_apex_tomcat_jdk21_nov2026_windows.csv).
Both are read by `mos_patch_download.ps1` of the customer tools
([tools/README.md](../../tools/README.md)) on a PC with MOS access; the
servers themselves usually have no route to Oracle.

## What is new in step 05

| Patch | December | Replaces | Note |
|---|---|---|---|
| WLS SPB | 40360171 (12.2.1.4.261125) | 40213323 | Generic ZIP, same for Windows; only marker 40360263 and Third-Party bundle 40330187 are new, WLS PSU 40205342 unchanged |
| OWSM bundle | 40357395 | 40047683 | Generic, CVE-2026-91776, no post-install |
| UMS bundle | 40300672 (12.2.1.3.261113) | 40132160 | four UMS CVEs; check whether the domain has a UMS server |
| Forms QPR | 40384992 | 38744525 | first 2026 Forms QPR with a Windows file; CVEs up to 9.9, 127468 (9.8) without login; FSAL clients need the new `frmsal.jar` |
| OHS bundle | 40307479 | 40176880 | Windows file `p40307479_122140_MSWIN-x86-64.zip`; only with OHS in the home and DB client 19c; CVE-2026-45447 |
| FMW JDK SPU | 40350247 (12.2.1.4.261130) | nothing | first patch for the bundled `oracle_common\jdk` of a 12c home; Windows file exists; `opatch apply -jre <server JDK>`, OPatch 13.9.4.2.20; README names no target Java version and wrongly says 14.1.2.0.0 in its title; the ZIP brings 1.8.0_513-b04 and replaces the whole directory including `cacerts` and `java.security` |
| Reports QPR | 40357906 | (38787322) | number confirmed (39600813 is marked "Superseded" by it), but not released on MOS on 2026-12-16; not planned, Windows keeps 38787322 |

Details, evidence and open points: [05-forms_reports_patch_windows.md](05-forms_reports_patch_windows.md).

## Java on the server

The Java split of the blueprint (Oracle JDK for Forms / WebLogic and ORDS,
OpenJDK 21 for Tomcat with own applications only) is unchanged; reasons
and dates are in the
[November README](../../FormsReports12_patch_cspu_2026-11/windows/README.md#java-on-the-server-oracle-jdk-for-oracle-products-openjdk-for-tomcat).
New in December is only the patch for the bundled JDK inside the Oracle
Home (step 05). That JDK is not the server JDK of step 01.

## Default paths of the cookbooks

The step 05 cookbooks use the same layout as November, with a new work
directory per cycle. Step 0 of every cookbook sets the paths; a customer
host gets its real paths there and nowhere else.

| What | Default |
|---|---|
| `ORACLE_BASE` / `ORACLE_HOME` | `E:\oracle` / `E:\oracle\fmw` |
| `DOMAIN_HOME` | `E:\oracle\user_projects\domains\fr_domain` |
| Central inventory | `C:\Program Files\Oracle\Inventory` |
| Server JDK 8 (WebLogic) | link `E:\Java\jdk-1.8` -> `E:\Java\jdk1.8.0_513` |
| Bundled JDK of the home | `E:\oracle\fmw\oracle_common\jdk` (patched in step 05) |
| Work directory step 05 | `E:\oracle\patch\cspu_dec2026\` with `zip\`, `stage\` (short path, 260-character limit), `stage\logs\` |
| Unpacked SPB (SPBAT needs a short path) | `E:\SPB\WLS_SPB_12.2.1.4.261125` (name from the naming pattern, checked in the cookbook) |
| Backup step 05 | `E:\oracle\backup\cspu_dec2026` |
| nginx, Tomcat, ORDS, customer tools | as in the [November README](../../FormsReports12_patch_cspu_2026-11/windows/README.md#default-paths-of-the-cookbooks) |

## What differs from the Linux section

| Topic | Linux | Windows |
|---|---|---|
| Forms QPR | 40384992 | 40384992: the Windows file exists since 2026-12-14, so the fallback 38744525 ends |
| Reports QPR | 40357906 not on MOS yet | 40357906 not on MOS yet; 38787322 stays (MOS KB933265) |
| WLS SPB 40360171 | `opatch napply` | SPBAT, as in November (**confirmed (live, run A and B)** for the November SPB; December **open**) |
| Relink after Forms / Reports patches | `make` / `ld` by OPatch | none; the README of 40384992 names no relink on any platform |
| LIBDMS2 38098858 / LIBIAU 38832179 | yes | Linux only |
| Path length | no limit in practice | 260 characters: short stage path, `robocopy` to delete deep trees |
| Shell and logs | bash, `tee` | PowerShell 5.1, `Tee-Object` writes UTF-16 |

## Open points

| # | Question |
|---|---|
| 1 | FMW JDK 40350247: Java version it brings, effect on `cacerts` / `java.security`; SPB 40360171: real SPBAT output and directory name on Windows |
| 2 | Reports QPR 40357906: number confirmed, not released; addendum when it is on MOS |
| 3 | CVE-2026-127467 (Forms): CPU471 maps it only to the 14c patch, 12.2.1.19 listed as affected; service request |
| 4 | Nothing of the December set has run on Windows; the `PRUEFEN:` steps are listed at the end of guide 05 |
| 5 | From November: release date of ORDS 26.4 and its Tomcat / Java requirements; ORDS standalone as a Windows service via NSSM not run yet |
