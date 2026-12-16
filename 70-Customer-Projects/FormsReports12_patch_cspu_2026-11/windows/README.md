---
nav_title: "F&R 12 – CSPU Nov 2026 (Windows)"
title: "Oracle Forms & Reports 12.2.1.19 – CSPU November 2026 on Windows Server"
description: "Patch a Windows Server with Oracle Forms & Reports 12.2.1.19, nginx, ORDS / APEX (standalone) and Tomcat to the CSPU November 2026: five steps, each with an English guide and a German cookbook, from two live runs."
permalink: /70-Customer-Projects/FormsReports12_patch_cspu_2026-11/windows/
---

# Forms & Reports 12.2.1.19 on Windows Server: CSPU November 2026

> **Frozen – do not edit.** State of the CSPU November 2026 cycle. Current
> cycle: [FormsReports12_patch_cspu_2026-12/windows](../../FormsReports12_patch_cspu_2026-12/windows/README.md)
> (CSPU December 2026: step 05 new; steps 01 to 04 of this folder stay valid).

A Windows server with Forms & Reports 12.2.1.19 is patched in five steps:
the server JDK first, then the web stack (nginx, ORDS and APEX, Tomcat), and
the Forms & Reports home last in its own maintenance window. Each step has an
English guide that explains what changes and why, and a German cookbook
(plain text, one command per line, expected output) to type along with.

Only a **full run** exists for Windows. It works on any older patch level,
because OPatch and SPBAT skip what is already in the home.

## Where the content comes from

Three customer runs, written down without names:

| Run | Host | What ran | Date |
|---|---|---|---|
| **run A** | Windows Server 2022, Forms & Reports in the domain, ORDS in Tomcat 9 | FMW patch run (SPBAT; Reports QPR 38787322 handed over for afterwards, applied state not reported yet), ORDS 26.2.3 -> 26.3.2, APEX 24.2 -> 26.2.2, Tomcat 9.0.121 -> 9.0.124, nginx 1.30.8 | 2026-12-02 to 2026-12-04 |
| **run B** | Windows Server 2025, Forms-only domain (Reports binaries in the home), QS host | JDK 8u513 via link, 16 patches incl. SPB via SPBAT, Reports QPR 38787322, WebGate; nginx and Tomcat only read | 2026-12-08 |
| **run C** | Windows Server 2022, production host | web stack only: nginx 1.30.9 with the link and `C:\srv\logs\nginx`, log rotation task, ORDS 26.3.2 (still in Tomcat), Tomcat 9.0.124, APEX 24.2 to 26.2.2; no Java or FMW patch | 2026-12-14 |

The guides mark each statement with its evidence: **confirmed (live, run A)**,
**confirmed (live, run B)**, **confirmed (live, run C)**, **documented**,
**assumption** or **open**. A
cookbook step that did not run on any host carries `PRUEFEN:`.

## The five steps

| Step | Guide (English) | Cookbook (German) | Downtime |
|---|---|---|---|
| 01 Server JDK 8u513 via a link | [01-java_jdk8u513_link_windows.md](01-java_jdk8u513_link_windows.md) | [01-Java_JDK8u513_Link_CSPU_Nov2026_Windows_Kochbuch_de.txt](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/FormsReports12_patch_cspu_2026-11/windows/01-Java_JDK8u513_Link_CSPU_Nov2026_Windows_Kochbuch_de.txt) | domain stopped |
| 02 nginx 1.30.8 via a link | [02-nginx_update_link_windows.md](02-nginx_update_link_windows.md) | [02-nginx_Update_1.30.8_Link_Dez2026_Windows_Kochbuch_de.txt](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/FormsReports12_patch_cspu_2026-11/windows/02-nginx_Update_1.30.8_Link_Dez2026_Windows_Kochbuch_de.txt) | seconds (service restart) |
| 03 ORDS + APEX | [03-ords_apex_update_windows.md](03-ords_apex_update_windows.md) | [03-ORDS_APEX_Update_CSPU_Nov2026_Windows_Kochbuch_de.txt](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/FormsReports12_patch_cspu_2026-11/windows/03-ORDS_APEX_Update_CSPU_Nov2026_Windows_Kochbuch_de.txt) | ORDS / APEX down, Forms not affected |
| 04 Tomcat 9.0.124 + OpenJDK 21 (only if own apps remain) | [04-tomcat_update_jdk21_windows.md](04-tomcat_update_jdk21_windows.md) | [04-Tomcat_Update_9.0.124_JDK21_Link_Dez2026_Windows_Kochbuch_de.txt](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/FormsReports12_patch_cspu_2026-11/windows/04-Tomcat_Update_9.0.124_JDK21_Link_Dez2026_Windows_Kochbuch_de.txt) | ORDS down for the switch |
| 05 Forms & Reports patch, full run | [05-forms_reports_patch_full_windows.md](05-forms_reports_patch_full_windows.md) | [05-Forms_Reports_Patch_CSPU_Nov2026_full_Windows_Kochbuch_de.txt](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/FormsReports12_patch_cspu_2026-11/windows/05-Forms_Reports_Patch_CSPU_Nov2026_full_Windows_Kochbuch_de.txt) | domain stopped |

Download lists: [patches_cspu_forms_reports_12c_nov2026_windows.csv](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/FormsReports12_patch_cspu_2026-11/windows/patches_cspu_forms_reports_12c_nov2026_windows.csv)
(steps 01 and 05, MOS),
[downloads_ords_apex_tomcat_jdk21_nov2026_windows.csv](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/FormsReports12_patch_cspu_2026-11/windows/downloads_ords_apex_tomcat_jdk21_nov2026_windows.csv)
(steps 03 and 04, MOS and Oracle / Apache downloads). Both are read by
`mos_patch_download.ps1` of the customer tools
([tools/README.md](../../tools/README.md)) on a PC with MOS access; the
servers themselves usually have no route to Oracle.

Steps 01 and 05 can share one window: the JDK switch is then the first part
of the Forms & Reports window, and the domain starts only after LibOVD
39726402 is in (run A, see guide 05). The order of the web steps follows
run A: the web stack is clean before the FMW window.

The architecture picture with the step at each part and the client-side
checks (jars before a client Java patch) are on the folder's landing page:
[../README.md](../README.md).

## Java on the server: Oracle JDK for Oracle products, OpenJDK for Tomcat

Oracle JDK 21 may be used outside Oracle products only with a contract
(Java SE subscription). The licence exception of MOS Doc ID 1557737.1
covers Java that only runs Oracle products (**documented**). The blueprint
follows that line (decision of 2026-12-09):

| Component | Java | Why |
|---|---|---|
| Forms / WebLogic | Oracle JDK 8u513 (step 01) | Oracle product, the JDK KA1182 asks for |
| ORDS | Oracle JDK 21, ORDS **standalone** with its built-in Jetty (step 03) | Oracle product; the ORDS 26.3 installation checklist names Oracle Java 17, 21 and 25 only |
| Tomcat, own applications only | OpenJDK 21, Eclipse Temurin ZIP (step 04) | not an Oracle product |

Tomcat is historic for new environments, and ORDS leaves it completely:
one product less on the host.

- ORDS 26.4, the release after 26.3.x, "planned for Winter 2026", runs
  only on Tomcat 10 and WebLogic 15, no longer on older versions; ORDS
  standalone is not affected (**documented**: ORDS 26.1.0 release notes as
  quoted by [oracle-base.com, 2026-04-13](https://oracle-base.com/blog/2026/04/13/oracle-rest-data-services-ords-26-1-0-released/);
  the Oracle page itself answered 403 on 2026-12-09).
- Apache ends support for Tomcat 9.0.x on 31 March 2027; a 9.1.x branch
  runs until 31 December 2030 (**documented**:
  [Tomcat 9.0.x end of support](https://tomcat.apache.org/tomcat-9.0.x-eos.html),
  read 2026-12-09).

So step 03 moves an ORDS found in Tomcat (start state of run A) out to
standalone behind nginx instead of moving it to Tomcat 10. Tomcat stays
only where the customer runs own applications in it; those need a plan
before March 2027 (Tomcat 9.1.x, or Tomcat 10.1 with the Jakarta migration
of the application). With no application left, Tomcat is stopped and
removed after acceptance. The next move for ORDS is the Java LTS 25.

## Default paths of the cookbooks

The cookbooks use one set of paths. Step 0 of every cookbook sets them; a
customer host gets its real paths there and nowhere else.

| What | Default |
|---|---|
| `ORACLE_BASE` / `ORACLE_HOME` | `E:\oracle` / `E:\oracle\fmw` |
| `DOMAIN_HOME` | `E:\oracle\user_projects\domains\fr_domain` |
| Central inventory | `C:\Program Files\Oracle\Inventory` |
| Server JDK 8 (WebLogic) | link `E:\Java\jdk-1.8` -> `E:\Java\jdk1.8.0_513` |
| `E:\Java` | Oracle JDKs only (Forms / WebLogic, ORDS) |
| Oracle JDK 21 (ORDS standalone) | link `E:\Java\jdk-21` -> `E:\Java\jdk-21.0.13.1` |
| OpenJDK 21 (Tomcat, Eclipse Temurin ZIP) | link `C:\srv\java\openjdk-21` -> `C:\srv\java\jdk-21.0.x+y` |
| Work directory per cycle | `E:\oracle\patch\cspu_nov2026\` with `zip\`, `stage\` (short path, 260-character limit), `stage\logs\` |
| Unpacked SPB (SPBAT needs a short path) | `E:\SPB` |
| Backup | `E:\oracle\backup\cspu_nov2026` |
| nginx / NSSM | link `C:\srv\nginx` -> `C:\srv\nginx-1.30.8`, `C:\srv\nssm-2.24` |
| Tomcat | link `C:\srv\tomcat` -> `C:\srv\tomcat-9.0.124`, service `Tomcat9` |
| ORDS standalone | `C:\srv\ords` (software link), `C:\srv\ords_config` (configuration), service `ords` (NSSM), listens on 127.0.0.1 only |
| Customer tools | `C:\tools\fmw_tools\tools` |

The same layout as the Reports Builder installation on Windows
([14-ReportsBuilder](../../../14-ReportsBuilder/README.md): Oracle on `E:`)
and the nginx page
([nginx_windows.md](../../../80-FMW-Architecture/nginx_windows.md): web
tier under `C:\srv`). Every version sits in its own directory beside the old
one, and a link points to the active one, so the way back is one link
switch.

## What differs from the Linux section

| Topic | Linux | Windows |
|---|---|---|
| Forms / Reports QPR | 39888613 / 39600813 | no Windows build (MOS KB933265): Forms 38744525, Reports 38787322 |
| WLS SPB 40213323 | `opatch napply` (SPB README: SPBAT not for this distribution) | SPBAT ran on both homes without objection (**confirmed (live, run A and B)**) |
| Relink after Forms / Reports patches | `make` / `ld` by OPatch, glibc order (KB873815) | none |
| LIBDMS2 38098858 / LIBIAU 38832179 | yes | Linux only |
| Path length | no limit in practice | 260 characters: short stage path, `robocopy` to delete deep trees |
| Shell and logs | bash, `tee` | PowerShell 5.1, `Tee-Object` writes UTF-16 |
| JDK link | `ln -sfn` | `mklink /D` (symbolic link) or `mklink /J` (junction), both seen live |

Findings of the Windows runs that hold for Linux as well (conflict check
ZOP-47 with the one-offs 35522383 and 35702029, "sub-set patch ... inactive",
no domain start before LibOVD) went into
[linux/README.md section 8](../linux/README.md#8-findings-after-2026-11-18-14c-run-and-two-windows-runs).

## Open points

| # | Question |
|---|---|
| 1 | Steps that ran on neither host carry `PRUEFEN:` in the cookbooks; the list is at the end of each guide |
| 2 | Release date of ORDS 26.4 and its final Tomcat / Java requirements: check the release notes when it ships |
| 3 | Oracle documents no Windows service for ORDS standalone (only a systemd / System V server manager for Linux, ORDS 26.3 guide, read 2026-12-09); the service via NSSM in step 03 is our pattern and has not run yet |
