---
title: "Oracle Forms & Reports Customer Projects – Cookbooks, Real Installs"
description: "Real Oracle Forms & Reports 12c and 14c projects: German step-by-step cookbooks for install, CPU patching, cloning and a localhost-only domain."
permalink: /70-Customer-Projects/
---

# 70-Customer-Projects

Practical, real-world installation examples collected from actual customer
projects and installations — independent of the IHateWeblogic scripts in the
numbered folders above. One subfolder per customer/scenario, each a
self-contained, copy-paste-able walkthrough rather than generated script
output.

## First steps at a customer – the road map

→ [Start_beim_Kunden_kochbuch_de.txt](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/Start_beim_Kunden_kochbuch_de.txt) (German, step by step)

→ Windows Server: [Start_beim_Kunden_Windows_Kochbuch_de.txt](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/Start_beim_Kunden_Windows_Kochbuch_de.txt)
(German: Windows ZIP, Java check, collector, export, ORDS collector, test
points of the first Windows run)

Every customer engagement on Linux starts the same way, whatever the folder:

1. **Tools:** one link – [`tools/ihw_customer_tools_linux.zip`](tools/ihw_customer_tools_linux.zip) (Windows:
   `…_windows.zip`), unpacked into `$ORACLE_BASE` = `$ORACLE_BASE/tools`; no
   git clone at the customer. Built with `tools/make_customer_zip.sh --apply`
   before every commit that touches the tools.
2. **setdb:** [`tools/bash/ihw_shell_env.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/tools/bash/ihw_shell_env.sh) → `~/.bashrc.d/ihw_env.sh`
   (installed by `update_tools_from_git.sh --zip <ZIP> --apply`, which then
   removes the template from the tools directory), new shell – one menu for
   the FMW home / domains and DB homes, PATH on the tools, `wlst`, `domain`.
   Later updates of the tools: `update_tools_from_git.sh` (show) / `--apply`.
3. **One ini:** the [`patch_install.ini`](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/Reports14_linux_manual_install/patch_install.ini) of the customer folder (template:
   [Reports14_linux_manual_install/patch_install.ini](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/Reports14_linux_manual_install/patch_install.ini))
   to `$ORACLE_BASE/tools` (600), plus the `patches_cpu_*.csv` when patching.
4. **Existing environment?**
   - yes → analysis with [`collect_fmw_env.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/tools/bash/collect_fmw_env.sh), fill / check the ini from its
     `00_summary.txt`;
   - no → fill the ini from the installation cookbooks.
5. **In both cases** `. $ORACLE_BASE/tools/set_script_env.sh` in every new
   session – then the cookbooks of the customer folder; [`status.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/tools/bash/status.sh) /
   [`show_log.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/tools/bash/show_log.sh) / [`show_errors.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/tools/bash/show_errors.sh) read the same ini.

So a customer folder holds only **one ini, one csv and the cookbooks**; all
scripts are shared in `tools/bash/`.

**Moving to 14c:** export the old environment at the first visit
([`export_forms_reports_conf.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/tools/bash/export_forms_reports_conf.sh), next to `collect_fmw_env.sh`). The whole
process – analysis, build with the customer's data, check again – is in
[09-Install/docs/00-transfer_customer_settings.md](../09-Install/docs/00-transfer_customer_settings.md).

## Writing a cookbook

→ [cookbook-Skill.md](cookbook-Skill.md) – style rules for every customer
cookbook (any language, bash / PowerShell / cmd): one command per line with
blank lines around it, no nesting (intermediate variables instead), derived
paths, "Expected" output under each command, rollback in every step.

## Available Walkthroughs

### Oracle Reports 14.1.2 – Manual Install (German cookbooks)

→ [Reports14_linux_manual_install/README.md](Reports14_linux_manual_install/README.md)

A manual, step-by-step guide for a Reports-only FMW 14.1.2 environment
(WebLogic 14.1.2, Oracle Linux 9), README in English — twelve self-contained
German "Kochbuch" text files a customer can follow without using any of the
IHateWeblogic scripts: OS, FMW, SSL, Reports, fonts, start / stop,
autostart, security, operations tools, patching an existing environment,
completing its security and scheduled reports, with all values in one
[patch_install.ini](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/Reports14_linux_manual_install/patch_install.ini).

### Oracle Reports Builder 14.1.2 on Windows – moved to 14-ReportsBuilder

→ [14-ReportsBuilder](../14-ReportsBuilder/README.md)

Started here as a customer project (builder-only Windows Server, live
2026-10-27; Git check-in and GitLab deployment, live 2026-11-13). Since
2026-11-13 it is a main folder of the library: installation, Git check-in
with PowerShell scripts and the GitLab deployment to DEV and PROD.

### Oracle Forms & Reports 12.2.1.19 – Patch Analysis CSPU December 2026 (English, Linux and Windows)

→ [FormsReports12_patch_cspu_2026-12/README.md](FormsReports12_patch_cspu_2026-12/README.md)

Current cycle for the Forms & Reports 12.2.1.19 home (FMW 12.2.1.4), written
2026-12-16 from KA1182 / CPU471, no run yet. Seven new patches: Forms QPR
40384992 (CVE up to 9.9, now also for Windows x64), WLS SPB 40360171, OWSM,
UMS, OHS and the first FMW JDK SPU (40350247) for `oracle_common/jdk`; the
Reports QPR 40357906 is not on MOS yet. **Linux**
([linux/README.md](FormsReports12_patch_cspu_2026-12/linux/README.md)): full
run and cumulative on top of CSPU November 2026, list
[patches_cspu_forms_reports_12c_dec2026.csv](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/FormsReports12_patch_cspu_2026-12/linux/patches_cspu_forms_reports_12c_dec2026.csv).
**Windows Server** ([windows/README.md](FormsReports12_patch_cspu_2026-12/windows/README.md)):
step 05 full and cumulative; steps 01 to 04 stay those of November.

### Oracle Forms & Reports 12.2.1.19 – Patch Analysis CSPU November 2026 (English, Linux and Windows, frozen)

→ [FormsReports12_patch_cspu_2026-11/README.md](FormsReports12_patch_cspu_2026-11/README.md)

Previous cycle, frozen 2026-12-16 (the Windows steps 01 to 04 are still the
current ones), split since 2026-12-09 into two sections. **Linux**
([linux/README.md](FormsReports12_patch_cspu_2026-11/linux/README.md)): delta to
CPU October 2026 (JDK / JRE 8u513, WLS SPB 40213323, ADF, OPSS, UMS and OHS
bundles), CVE → patch mapping from MOS CPU450, the new JAX-WS gate of the
November PSU (default on) – two German cookbooks: `Patch_Kochbuch_CSPU_Nov2026_full_de.txt`
(full run) and `Patch_Kochbuch_CSPU_Nov2026_kumulativ_auf_cpu102026_de.txt` (only the
new patches on top of the October state). Download
list [patches_cspu_forms_reports_12c_nov2026.csv](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/FormsReports12_patch_cspu_2026-11/linux/patches_cspu_forms_reports_12c_nov2026.csv).
**Windows Server** ([windows/README.md](FormsReports12_patch_cspu_2026-11/windows/README.md)):
the blueprint from two live runs, five English guides with a German cookbook
each (Java 8u513 via link, nginx, ORDS + APEX, Tomcat 9 + JDK 21, Forms &
Reports full run), architecture picture and client-side checks on the
folder's landing page.

### Oracle Forms & Reports 12.2.1.19 – Patch Analysis CPU October 2026 (English, frozen)

→ [FormsReports12_patch_cpu_2026-10/README.md](FormsReports12_patch_cpu_2026-10/README.md)

Patch list for an existing Forms & Reports 12.2.1.19 home (FMW
Infrastructure / WebLogic 12.2.1.4) from KA1182 of October 2026 plus the
Java Security Alert CVE-2026-91403 (server JDK 8 and client JRE), with the
CVE background and the questions to clarify with the customer – applied by
hand with the German cookbook `Patch_Kochbuch_CPU_Okt2026_de.txt` (manual run
at the customer 2026-10-29). Download list
[patches_cpu_forms_reports_12c_oct2026.csv](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/FormsReports12_patch_cpu_2026-10/patches_cpu_forms_reports_12c_oct2026.csv)
for [`tools/bash/mos_patch_download.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/tools/bash/mos_patch_download.sh).

### Oracle Forms & Reports 14.1.2 – Patch Set CSPU December 2026 (English)

→ [FormsReports14_patch_cspu_2026-12/README.md](FormsReports14_patch_cspu_2026-12/README.md)

Current cycle of the reference stack (Forms & Reports 14.1.2, OL9, Nginx):
first Oracle Forms rows in a risk matrix (CVE-2026-127467 … -127470, up to
9.9). Analysis with download facts, the live runs on the test host 2026-12-16
(FMW home with Forms QPR 40313904, OWSM, UMS, OHS and the first FMW JDK patch
40348873 for the bundled `oracle_common/jdk`; repository DB MRP 40384939;
APEX 26.2.2) and **two** manual guides –
[full](FormsReports14_patch_cspu_2026-12/install_14c_patch_set_december_2026_manual_full.md)
and [cumulative from CSPU November 2026](FormsReports14_patch_cspu_2026-12/install_14c_patch_set_december_2026_manual_cumulativ_from_cspu112026.md).
Lib switched 2026-12-16 (release `v1.0.202612`) with
[docs/update_lib_to_act_cpu.md](../docs/update_lib_to_act_cpu.md). Customer
cookbooks stay at the November state in this cycle.

### Oracle Forms & Reports 14.1.2 – Patch Set CSPU November 2026 (English, frozen)

→ [FormsReports14_patch_cspu_2026-11/README.md](FormsReports14_patch_cspu_2026-11/README.md)

Previous cycle: analysis with the facts of every patch README (read from the ZIPs), the
live run on the test host 2026-11-18 (FMW home, repository DB MRP, APEX
26.2.1, ORDS 26.3.1) and **two** manual guides –
[full](FormsReports14_patch_cspu_2026-11/install_14c_patch_set_november_2026_manual_full.md)
(any older level, one run – the list contains the October CPU patches) and
[cumulative from CPU October 2026](FormsReports14_patch_cspu_2026-11/install_14c_patch_set_november_2026_manual_cumulativ_from_cpu102026.md)
(JDK 21.0.13.1, SPB 40289362, ADF / OPSS / UMS, OHS). The library switch of
this cycle: `update_plan.md` (local)
with [docs/update_lib_to_act_cpu.md](../docs/update_lib_to_act_cpu.md).

### Oracle Forms & Reports 14.1.2 – Patch Set CPU October 2026 (English, frozen)

→ [FormsReports14_patch_cpu_2026-10/README.md](FormsReports14_patch_cpu_2026-10/README.md)

The reference stack of this library (Forms & Reports 14.1.2, OL9, Nginx):
analysis of the CPU October 2026 patch set with the facts of every patch
README, and a manual step-by-step guide
([install_14c_patch_set_october_2026_manual.md](FormsReports14_patch_cpu_2026-10/install_14c_patch_set_october_2026_manual.md)).
**One folder per patch cycle** – the versioned history of the manual
procedure, while the scripts always follow the current cycle; older folders
are frozen. Cycle table: [09-Install/docs/00-patch-references.md](../09-Install/docs/00-patch-references.md).

### Forms & Reports 14.1.2 – Domain on localhost only (English)

→ [FormsReports14_linux_localhost/README.md](FormsReports14_linux_localhost/README.md)

Hardening an **existing** domain so that every internal socket listens on
`127.0.0.1` and only Nginx carries the host name – safer and the precondition
for a clone. Technical README (every place touched, symptom → cause table)
and an English cookbook; includes the four places found only after a first
hardening at a customer (Node Manager `AdminURL`, engine `jvmOptions`,
`bin/*.sh` `ADMIN_URL`, the EM `emoms.properties` source copy). Anonymised
from a customer run 2026-11-09 / 10. Theory:
[clone_golden_image.md](../80-FMW-Architecture/clone_golden_image.md) §1–§3.

### Forms & Reports 14.1.2 – Clone a domain with its VM, own RCU prefix (English)

→ [FormsReports14_linux_clone/README.md](FormsReports14_linux_clone/README.md)

The next step after the localhost hardening: clone the VM, give the clone a
new RCU prefix (also in another database) and move OPSS with
`reassociateSecurityStore` ("way 3"). Technical README (what Oracle rewrites
and what not, data sources, expected RCU sessions, scheduled jobs) and an
English cookbook – anonymised from a customer run 2026-11-10. Theory:
[clone_golden_image.md](../80-FMW-Architecture/clone_golden_image.md) §5, §6.

### Forms & Reports – new JDK, version-neutral link, domain switched by hand (German cookbook)

→ [FormsReports_change_java/README.md](FormsReports_change_java/README.md)

The installer and WLST write the resolved, versioned JDK directory into the
domain and the Oracle home – a later link switch alone does not reach them.
German cookbook: unpack the new Oracle JDK, carry over `java.security`
(SecureRandom) and own CAs in `cacerts`, create / switch the link, find every
file with the old path (23 on the 14.1.2 test host, incl. `oui/` and
`bin/aqxmlctl`), back them up, change them with vi, check, way back. The
manual twin of
[07-Maintenance/domain_jdk_path.sh](https://github.com/gpipperr/IHateWeblogic/blob/main/07-Maintenance/domain_jdk_path.sh).

### ORDS 26.3 update + APEX 26.2 patch – CSPU November / December 2026 (German cookbook)

→ [OrdsApex_Patch_cspu_202612/README.md](OrdsApex_Patch_cspu_202612/README.md)

The short manual way for an existing standalone ORDS (Jetty, systemd) with
APEX 26.2 in a PDB, done from the application server:
- paths are read from the running process;
- new ORDS next to the old one, path switched in the unit;
- `ords install --db-only` with the existing pool;
- APEX patch 40040466: images copied over `/i/`, `catpatch.sql` as SYS in
  the PDB.

The scripted twin is `12-APEX-Ords/06-` / `03-`.

### tools – standalone helpers for customer hosts (12c and 14c)

→ [tools/README.md](tools/README.md)

No IHateWeblogic library needed – copy the script to the host:

| Script | Purpose |
|---|---|
| [`collect_fmw_env.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/tools/bash/collect_fmw_env.sh) | read-only collection of OS, Java, Oracle Home / patches, domain, Forms / Reports / OHS / web server configuration into one archive for the analysis; secrets masked |
| [`mos_patch_download.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/tools/bash/mos_patch_download.sh) | downloads a patch list (CSV per cycle) from MOS with getMOSPatch in one run, `unzip -t` + SHA-256 (used at the customer 2026-10-29) |
| [`clone_check_fmw.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/tools/bash/clone_check_fmw.sh) | read-only check whether the installation is clone-capable (golden image) – e.g. after the 12c patch run |
| [`fmw_patch_env.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/tools/bash/fmw_patch_env.sh) | detects and sets the variables of the manual patch cookbooks (`ORACLE_HOME`, `DOMAIN_HOME`, `INV_PTR`, `JDK_LINK`, `PATCH_DIR` …) – sourced |
| [`ihw_shell_env.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/tools/bash/ihw_shell_env.sh) | `setdb` / `setfmw`: one menu to switch the shell between FMW home / domains and DB homes / SIDs (`~/.bashrc.d/ihw_env.sh`) |
| [`update_tools_from_git.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/tools/bash/update_tools_from_git.sh) | updates `$ORACLE_BASE/tools` from the repository (Windows: `update_tools_from_git.ps1`; wget `--no-check-certificate` / curl `-k`, or `--zip` offline): shows installed → repository per file, `--apply` replaces / unpacks with backup, installs `setdb` to `~/.bashrc.d/ihw_env.sh` and removes the template ([tools README](tools/README.md#update_tools_from_gitsh)) |
| [`set_script_env.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/tools/bash/set_script_env.sh) | loads the customer's [`patch_install.ini`](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/Reports14_linux_manual_install/patch_install.ini) into the session for the cookbook commands – sourced |
| [`status.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/tools/bash/status.sh), [`show_log.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/tools/bash/show_log.sh), [`show_errors.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/tools/bash/show_errors.sh), [`show_all_logs.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/tools/bash/show_all_logs.sh) | operation: status in three stages (ports / processes / HTTP + Node Manager), logs and error lines – read [`patch_install.ini`](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/Reports14_linux_manual_install/patch_install.ini) next to them |
| [`check_disk_space.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/tools/bash/check_disk_space.sh), [`export_forms_reports_conf.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/tools/bash/export_forms_reports_conf.sh) | disk space before a patch run; read-only export of the Forms / Reports configuration (12c → 14c) |
| [`ihw_tools_lib.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/tools/bash/ihw_tools_lib.sh) | shared helpers of the tools (sourced, always copied with them) |

Linux: `tools/bash/`. Windows Server hosts: `tools/powershell/` –
[`collect_fmw_env.ps1`](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/tools/powershell/collect_fmw_env.ps1), [`fmw_patch_env.ps1`](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/tools/powershell/fmw_patch_env.ps1), [`mos_patch_download.ps1`](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/tools/powershell/mos_patch_download.ps1), same
output / CSV format → [tools/powershell/README.md](tools/powershell/README.md)

## Further Installation Guides (German)

Additional practical installation walkthroughs for other WebLogic-related
topics from real projects, published on the author's blog
([pipperr.de](https://pipperr.de)) — also in German, not part of this
repository.

**Oracle Reports – Windows**
- 14c: <https://pipperr.de/dokuwiki/doku.php?id=forms:oracle_reports_14c_windows64>
- 12c R2: <https://pipperr.de/dokuwiki/doku.php?id=forms:oracle_reports_12c_r2_windows64>
- 11g R2: <https://pipperr.de/dokuwiki/doku.php?id=forms:oracle_reports_11g_r2_windows64>

**Oracle WebLogic Based Products**

*Oracle WebLogic – Linux*
- WebLogic 10.3.5 Install: <https://pipperr.de/dokuwiki/doku.php?id=prod:weblogic_10_3_5_install_linux>

*Oracle BI Publisher – Linux*
- BI Publisher 11g Install: <https://pipperr.de/dokuwiki/doku.php?id=prod:bipublisher_11g_install>

**Enterprise Manager / Cloud Control**
- Cloud Control 12c Install: <https://pipperr.de/dokuwiki/doku.php?id=dba:cloudcontrol_12c_oracle_install>

**Primavera**
- Primavera P6 8 Web Install: <https://pipperr.de/dokuwiki/doku.php?id=prod:primavera_p6_p_8_web_install>
- Primavera P6 15.1 Web Install: <https://pipperr.de/dokuwiki/doku.php?id=prod:primavera_p6_p_15_1_web_install>
