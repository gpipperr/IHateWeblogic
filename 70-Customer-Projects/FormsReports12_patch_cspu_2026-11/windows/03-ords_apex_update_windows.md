---
nav_title: "03 ORDS + APEX (Windows)"
title: "Step 03 on Windows: ORDS 26.3.2 standalone on Oracle JDK 21 and APEX 24.2 to 26.2.2, CSPU November 2026"
description: "How ORDS on a Windows Forms & Reports 12.2.1.19 server is updated to 26.3.2 and moved from Tomcat 9 to standalone Jetty on Oracle JDK 21 as an NSSM service behind nginx, and how APEX is upgraded from 24.2 to 26.2.2, with the facts of the live run and the way back."
permalink: /70-Customer-Projects/FormsReports12_patch_cspu_2026-11/windows/03-ords_apex_update_windows/
---

# Step 03 on Windows: ORDS standalone and APEX upgrade (CSPU November 2026)

On a Windows server with Forms & Reports 12.2.1.19, step 03 brings ORDS
(Oracle REST Data Services) to 26.3.2 and runs it **standalone**: the
embedded Jetty started with `ords serve`, on Oracle JDK 21, as the Windows
service `ords` (wrapped by NSSM), bound to `127.0.0.1:8081` behind nginx. If
ORDS is deployed as `ords.war` in Apache Tomcat 9 today, as in the live run,
the step moves it out of Tomcat. It then upgrades the ORDS repository
`ORDS_METADATA`, upgrades APEX from 24.2 to 26.2 with `apexins.sql` and
applies the APEX Patch Set Bundle 40040466 (26.2.2).

The standalone layout is decided by the maintainer (2026-12-09) and replaces
the earlier blueprint version "ORDS in Tomcat":

- **ORDS runs standalone on Oracle JDK 21.** ORDS is an Oracle product, so
  the Oracle JDK falls under the licence exception for Java used only to run
  Oracle products (MOS Doc ID 1557737.1, **documented** as quoted in the
  repository). The ORDS 26.3 installation checklist names only Oracle Java 17,
  21 or 25 and Oracle GraalVM (**documented**). The JDK is MOS patch 35702194,
  Windows ZIP `p35702194_2100_MSWIN-x86-64.zip` (21.0.13.1), unpacked to
  `E:\Java\jdk-21.0.13.1` with the link `E:\Java\jdk-21`. `E:\Java` holds
  Oracle JDKs only.
- **Tomcat is history for new environments.** It stays only for the
  customer's own applications, on OpenJDK 21 (Temurin, step 04). ORDS does not
  go to Tomcat 10 either: one product less. If Tomcat ran nothing but ORDS, it
  is stopped and removed after acceptance (step 04).
- **Outlook.** From ORDS 26.4 Tomcat 9 is not supported any more; the next
  move for ORDS is Java LTS 25.

The same pattern runs on Linux with systemd on the test host since
2026-10-23 ([12-APEX-Ords/README.md](../../../12-APEX-Ords/README.md),
**confirmed (live)**). On Windows, nothing of the standalone part has run on
either customer host yet.

The German cookbook (Kochbuch) is the procedure to type along with, one
command per line, with the expected output of the live run where there is
one:
[03-ORDS_APEX_Update_CSPU_Nov2026_Windows_Kochbuch_de.txt](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/FormsReports12_patch_cspu_2026-11/windows/03-ORDS_APEX_Update_CSPU_Nov2026_Windows_Kochbuch_de.txt).
The download list for steps 03 and 04 is
[downloads_ords_apex_tomcat_jdk21_nov2026_windows.csv](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/FormsReports12_patch_cspu_2026-11/windows/downloads_ords_apex_tomcat_jdk21_nov2026_windows.csv),
read by the customer tool `mos_patch_download.ps1` (MOS rows 40040466 and
35702194) and by hand (the `# manual:` lines).

Order of the Windows blueprint: 01 server JDK 8, 02 nginx, **03 ORDS +
APEX**, 04 Tomcat 9.0.124 + OpenJDK 21 (only for own applications), 05 Forms
& Reports patch. The web stack comes first, the FMW window last. Step 02
leaves NSSM in `C:\srv\nssm-2.24\win64\`, which step 03 reuses. The Linux
analysis of the same cycle ([../linux/README.md](../linux/README.md)) covers
only the FMW home; ORDS and APEX on Linux are in
[OrdsApex_Patch_cspu_202611](../../OrdsApex_Patch_cspu_202611/README.md)
(ORDS standalone, no Tomcat, APEX already 26.2).

## What changes

| Component | Before (run A) | After | Cookbook step |
|---|---|---|---|
| Java of ORDS | the Oracle JDK 21 of the Tomcat service, any folder | Oracle JDK 21.0.13.1: `E:\Java\jdk-21` (link) -> `E:\Java\jdk-21.0.13.1` | 5.1-5.4 |
| ORDS software | `ords-26.2.3.237.1104` (folder) | `C:\srv\ords-26.3.2.329.1616`, link `C:\srv\ords` -> it | 5.5, 5.6, 7.6 |
| `ORDS_METADATA` in the database | 26.2.3.r2371104 | 26.3.2.r3291616 | 7.2 |
| How ORDS runs | `ords.war` in Tomcat 9 (Procrun service `Tomcat9`, port 8080) | `ords serve`, service `ords` (NSSM), `127.0.0.1:8081`, context `/ords`, automatic start | 6, 7.4, 7.7, 7.10 |
| ORDS configuration `C:\srv\ords_config` | used through `-Dconfig.url` of the Tomcat service | same folder, given as `--config`; plus `standalone.binds`, `standalone.http.port`, `standalone.context.path`, `standalone.access.log`, `security.httpsHeaderCheck` | 7.4 |
| ORDS logs | Tomcat `logs\` | `C:\srv\ords_logs` (service console, Jetty access log per day) | 6.3, 6.4, 7.4 |
| nginx `location /ords/` | `proxy_pass http://localhost:8080/ords` | `proxy_pass http://127.0.0.1:8081/ords/` with `Host`, `X-Forwarded-*` | 7.8 |
| `ords.war`, `webapps\ords`, work cache in Tomcat | deployed | moved to the backup folder, not deleted | 7.5 |
| Tomcat service | runs ORDS | runs on only if own applications remain; otherwise stays stopped for step 04 | 7.9 |
| APEX in the database | 24.2.x, schema `APEX_240200` | 26.2.0 in `APEX_260200`, then 26.2.2 | 10, 11 |
| APEX language pack | German loaded | German loaded again (`load_de.sql`) | 10.6 |
| APEX images (`/i/`) | real folder `C:\srv\apex\images` (24.2.20), served by nginx | junction `images` -> `images_26.2.2`, still served by nginx; no `standalone.static.path` | 8.4, 12 |

Paths are the defaults of this blueprint. Run A had other paths (ORDS software
in versioned folders without a link, configuration under another name); the
cookbook reads the real values in step 1 and writes them into its variable
file `03_ords_env.ps1`. Step 1.1 also decides the start state: **T** = ORDS in
Tomcat (run A), **S** = the service `ords` exists from an earlier cycle (only
software, schema and link change then).

## Facts from the runs and the sources

Run A (Windows Server 2022, 2026-12-02; the ORDS/APEX part ran on
2026-12-03) had ORDS and APEX when this page was written, and there ORDS still
ran in Tomcat. Run B (Windows Server 2025, 2026-12-08) had no ORDS. **Run C**
(Windows Server 2022, production, 2026-12-14; database 19.28 Enterprise Edition,
non-CDB) took ORDS 25.3.1 to 26.3.2 and APEX 24.2 to 26.2.2, also with ORDS in
Tomcat. The standalone part is still without a Windows run.

| Fact | Evidence |
|---|---|
| ORDS 26.2.3 upgraded to 26.3.2.r3291616 with `ords.exe --config <config> install --db-only --admin-user "SYS AS SYSDBA"`; it used the existing pool and asked only for the SYS password. The output named the target "in NON_CDB" | **confirmed (live, run A)**, with the Java of the Tomcat service; with `E:\Java\jdk-21` **open** |
| `bin\ords.exe` of the ORDS ZIP works on Windows for `--version`, `config list` and `install` | **confirmed (live, run A)** |
| The Procrun parameters of the 64-bit service `Tomcat9` are under `HKLM:\SOFTWARE\WOW6432Node\Apache Software Foundation\Procrun 2.0\Tomcat9\Parameters\Java` (`Jvm`, `Options` with `-Dconfig.url=...`, `JvmMs` / `JvmMx` 512 / 2024) | **confirmed (live, run A)** |
| `apexins.sql APEX APEX TEMP /i/` upgraded APEX 24.2 to 26.2.0 VALID; the install log showed `not ok 129 - Enabling Constraints and Triggers` with ORA-02298 on `IG_RPT_GRID_FK` and `IG_RPT_COL_COLUMN_FK` | **confirmed (live, run A)** |
| Run C: ORDS repository 25.3.1 to 26.3.2 in 12 seconds, `apexins.sql` in 5 minutes with three times "0 actions failed", `catpatch.sql` in less than 1 minute | **confirmed (live, run C)** |
| Orphaned Interactive Grid rows do not always stop the upgrade: run C had one orphaned report before the upgrade and no ORA-02298. Only the install log decides | **confirmed (live, run C)** |
| The install directory can hold a foreign `install*.log` when the unpacked zip was copied from another server. Its errors look like own ones; read only the newest log | **confirmed (live, run C)** |
| 32 objects of an application schema were invalid after the upgrade, 0 before. `utl_recomp.recomp_serial('<SCHEMA>')` repaired all | **confirmed (live, run C)** |
| `apexins.sql` copies the host and wallet ACLs to the new schema (`coreins3.sql`, log section "Upgrading Host ACL", every line ends with `done`). `apex_instance_admin.validate_email_config` then reached the mail server; it sends no mail | **confirmed (live, run C)** |
| SHA-256 of `ords-latest.zip` with 26.3.2.329.1616 (199924548 bytes): `f111ff0351b22d583361f852b76553b088d04bcd4bf22227584478e371ac49c1` | **confirmed (live, run C)** |
| Cause of the ORA-02298: saved Interactive Grid reports whose grid, application or region column was deleted long before; the same orphans were in `APEX_240200`. 3 reports and 57 columns were saved into `system.ihw_bak_ig_*_<date>` tables, deleted, and the failed `alter table ... enable all triggers enable constraint ...` statements were run again | **confirmed (live, run A)** |
| After the fix 18 objects in `APEX_260200` were invalid; `utl_recomp.recomp_serial()` brought it to 0 | **confirmed (live, run A)** |
| `catpatch.sql` of 40040466 took APEX to 26.2.2 VALID; the session ends by itself, possibly with "ORA-20001: Stop further processing. This error can be ignored." | **confirmed (live, run A)**; message also in the patch README |
| German was loaded again with `alter session set current_schema = APEX_260200` and `@load_de.sql` from `builder\de` | **confirmed (live, run A)**; procedure from the APEX 26.2 installation guide, "Installing Translated Versions" (**documented**) |
| Images: full 26.2 images copied into a new folder, the patch images copied over them with `robocopy /IS /IT`, then a junction switched; nginx needed no change | **confirmed (live, run A)** |
| `APEX_LISTENER` was still OPEN after the upgrade; the account does not exist in 26.2 any more. An old schema `APEX_190100` (328 MB) was still in the APEX tablespace | **confirmed (live, run A)**; account list of 26.2 in [apex_architecture.md §2a](../../../80-FMW-Architecture/apex_architecture.md#2a-apex-database-accounts-in-262--what-changed) (**documented**) |
| `Add-Content` to the variable file glued its line to the last line when Notepad saved without a final line break; the cookbook writes an empty line first | **confirmed (live, run A)** |
| Standalone: `ords --config <dir> serve` reads the standalone settings from `global/settings.xml`; options `--port` (default 8080), `--context-path` (default `/ords`), `--ip-addresses` (default 0.0.0.0); APEX images through `standalone.static.path` | **documented** (ORDS 26.3 guide, "Serve Commands for Running in Standalone Mode", read 2026-12-09) |
| The ORDS 26.3 guide describes a server manager for systemd and System V on Linux (`linux-support/README.md`) and **no Windows service**. To stop ORDS on Windows it names `taskkill` / `Stop-Process` with the ORDS PID **and** the JVM PID | **documented** (same page) |
| `standalone.binds` is the key for the listen address in ORDS 26; `standalone.http.host` from old guides is accepted by `config set` without error and ignored by Jetty | **confirmed (live)** on the Linux test host 2026-10-23 ([ords_architecture.md §1b](../../../80-FMW-Architecture/ords_architecture.md)) |
| Without `security.httpsHeaderCheck` ORDS behind a TLS proxy builds `http://` links | **confirmed (live)** on the Linux test host ([ords_architecture.md §6](../../../80-FMW-Architecture/ords_architecture.md)) |
| `GET /ords/` on standalone ORDS answers 302 (to `/ords/_/landing`), the landing page 200 | **confirmed (live)** on the Linux test host |
| NSSM commands `install`, `set ... AppDirectory / AppParameters / AppEnvironmentExtra / AppStdout / AppStderr / AppRotate* / Start`, `remove ... confirm`; the service `PathName` is `nssm.exe`, the program is in `Parameters\Application`; NSSM rotates only its own two console files | **documented** (nssm.cc "usage", as quoted in [nginx_windows.md §2](../../../80-FMW-Architecture/nginx_windows.md#2-autostart--nginx-as-a-service-with-nssm)); the trap with `PathName` **confirmed (live)** for nginx |
| `p35702194_2100_MSWIN-x86-64.zip` holds `jdk-21.0.13.1_windows-x64_bin.zip`, `.exe`, `.msi` and `SHA256_VALUES`; the inner ZIP has the top folder `jdk-21.0.13.1` | **confirmed (live)** on the test host for the download of 2026-10-22 ([40-forms_client_distribution.md](../../../09-Install/docs/40-forms_client_distribution.md)); SHA-256 of the outer ZIP `1bdefe79...58f0c7` from the maintainer's download list |
| ORDS 26.4 supports Tomcat 10 and WebLogic 15 and no older Tomcat / WebLogic, so it does not run on Tomcat 9; standalone is not affected | **documented**, ORDS 26.1.0 release notes as quoted by oracle-base.com (2026-04-13); the Oracle release notes page answered 403 on 2026-12-09 |

What the cookbook uses but no host has run (all marked PRUEFEN there):

- Oracle JDK 21 unpacked from the inner ZIP, link `E:\Java\jdk-21`, ORDS
  command line and service on it (steps 5.2-5.4, 7.2). **assumption** that it
  behaves like the JDK of the Tomcat service.
- The service `ords` through NSSM (step 6.4): program `C:\srv\ords\bin\ords.exe`
  through the software link, parameters `--config C:\srv\ords_config serve`,
  working directory `C:\srv\ords_logs`, `JAVA_HOME` and `_JAVA_OPTIONS` (heap,
  logging file) in `AppEnvironmentExtra`. This is **our pattern** (as for
  nginx), not an Oracle procedure.
- Service account `NT AUTHORITY\LocalService` instead of `LocalSystem`, set with
  `sc.exe config` (step 6.5). The rights it needs (read software, JDK, config
  with wallet, `TNS_ADMIN`; write logs) are an **assumption** derived from what
  ORDS reads and writes.
- Whether NSSM ends the JVM that `ords.exe` starts as a second process when the
  service stops (**open**; the cookbook checks for a left-over `java.exe`).
- Moving `ords.war`, `webapps\ords` and the work cache out of Tomcat
  (step 7.5), the nginx switch (7.8) and the way back to Tomcat.
- The switch of a software link `C:\srv\ords` and the naming of the new folder
  from the jar name inside the war (5.6, 7.6). Run A had versioned folders
  without a link.
- The check `ords_metadata.dba_ords_schemas` for `APEX_PUBLIC_ROUTER` (step
  11.3) comes from the test host on 2026-12-08 (**confirmed (live)** there, see
  [apex_architecture.md §2a](../../../80-FMW-Architecture/apex_architecture.md#2a-apex-database-accounts-in-262--what-changed)).

## Procedure overview

The numbers match the cookbook steps. Every command with its expected output
is in the cookbook.

1. **Step 0, variables and tools.** Elevated PowerShell 5.1, work folders
   `E:\oracle\patch\cspu_nov2026\zip_web`, `stage_web`, `stage\logs`, backup
   `E:\oracle\backup\cspu_nov2026\03_ords_apex`. The variable file
   `03_ords_env.ps1` also holds `ORDS_SVC=ords`, `ORDS_PORT=8081`,
   `ORDS_LOGS`, `J21_LNK=E:\Java\jdk-21` and the NSSM path. The customer tools
   are brought to the repository state with `update_tools_from_git.ps1`.
2. **Step 1, current state.** Start state T or S. For T: service `Tomcat9`,
   its Procrun `Jvm`, `-Dconfig.url` and heap, the real Tomcat folder, the
   applications in `webapps\` (anything besides ORDS and the Tomcat defaults
   decides 7.9), the hash of the running `ords.war` and the ORDS software it
   came from. `ords config list` (pool, TNS alias, `TNS_ADMIN`), listening
   ports (8081 must be free), nginx routes, version of the served images, HTTP
   code of `/ords/`.
3. **Step 2, downloads.** `ords-latest.zip` and `apex_26.2.zip` from OTN
   without login; 40040466 and 35702194 from MOS with `mos_patch_download.ps1`,
   run with the Java the server has today; all hashes into the log.
4. **Step 3, database state (read only, SYS password typed by the DBA).**
   Container, APEX release and schema, ORDS repository version, invalid
   objects, apexins parameters, free space in the APEX tablespaces, proxy
   users, languages on the sign-in page.
5. **Step 4, backup.** Backup folder for administrators and SYSTEM only (it
   carries the pool wallet), copy and ACL of the ORDS configuration, copy of
   Tomcat `conf\`, of the running `ords.war` and a `reg export` of the
   Procrun key (state S: of the service `ords`).
6. **Step 5, Oracle JDK 21 and new ORDS software beside the old.** Unpack the
   outer MOS ZIP, compare the SHA-256 of the inner ZIP with `SHA256_VALUES`,
   read the top folder with `tar -tf` (never typed), unpack to `E:\Java`,
   `java -version` must say `Java(TM) SE Runtime Environment` 21.0.13.1,
   `securerandom.source` is checked and not changed (Windows rule of step 01),
   `mklink /D E:\Java\jdk-21`, `JAVA_HOME` in the variable file switched to it.
   Then the ORDS ZIP into a neutral folder, version read, folder renamed.
7. **Step 6, prepare the service `ords` (system still on Tomcat).** Port free,
   what the Tomcat service passed to ORDS (config path, heap, other `-D`
   options), log folder with modify right for LocalService, `nssm install`
   plus the `set` commands, start type manual, account LocalService, read
   rights on `TNS_ADMIN`.
8. **Step 7, switch (ORDS and APEX are down from here).** Stop Tomcat9,
   upgrade `ORDS_METADATA` with the new software on Oracle JDK 21, compare the
   config ACL, check every key with `config info` and set the standalone keys,
   look for `*.bak` files in the config folder, move ORDS out of Tomcat
   (`ords.war`, `webapps\ords`, work cache, a possible `ords.xml` context
   file), set the software link, start the service, check `netstat` (only
   `127.0.0.1:8081`), HTTP 302 / 200 directly, the service log and the JVM
   path, switch nginx (`nginx -t`, service restart), HTTP through nginx, APEX
   sign-in (still 24.2). Decide on Tomcat: own applications, start it again;
   none, leave it stopped for step 04. Set the service to automatic.
9. **Step 8, unpack APEX 26.2 and the patch,** build `images_26.2.2`.
10. **Step 9, restore point or backup by the DBA,** then stop the service
    `ords` and check that no ORDS JVM is left.
11. **Step 10, `apexins.sql`** (20 to 60 minutes), the ORA-02298 case (10.3),
    the abort case (10.4), result and recompile (10.5), language pack (10.6).
12. **Step 11, `catpatch.sql`** of 40040466 and the result in the database.
13. **Step 12, switch the images junction,** start the service `ords`, test
    APEX in the browser, check the network ACL and the connection to the mail
    server (12.5).
14. **Step 13, final state** (versions, services, Java of the ORDS process)
    and a new collector run with `collect_ords_apex.ps1`.

Appendix C (clean-up) runs only after the acceptance. Binding Tomcat to
127.0.0.1 moved to step 04 (appendix A there), because ORDS no longer runs in
Tomcat.

## Check

Database checks for before and after the upgrade are in
[tools/sql](../../tools/sql/README.md). The customer ZIP puts them on the server.

The run is done when all of these hold:

| Check | Expected | Step |
|---|---|---|
| `java -version` of `E:\Java\jdk-21` | `21.0.13.1`, `Java(TM) SE Runtime Environment` | 5.4 |
| `ords.exe --config <config> --version` of the new software | `26.3.2.r3291616` | 13.1 |
| `select version from ords_metadata.ords_version` | `26.3.2.r3291616` | 11.3 |
| `config list`, standalone keys | `standalone.binds 127.0.0.1`, `standalone.http.port 8081`, `standalone.context.path /ords` | 7.4 |
| `netstat -ano \| findstr :8081` | only `127.0.0.1:8081 ... LISTENING` | 7.7, 12.4 |
| `/ords/` direct on `127.0.0.1:8081` and through nginx | 302 | 7.7, 7.8, 12.4 |
| `/ords/_/landing` direct | 200 | 7.7 |
| ORDS service log (`ords_stderr.log` / `ords_stdout.log`) | version 26.3.2, no SEVERE / Exception | 7.7 |
| `java.exe` of ORDS | from `E:\Java\jdk-21` | 7.7, 13.1 |
| service `ords` | Running, Automatic, account LocalService | 7.10, 12.4 |
| `webapps\` of Tomcat | no `ords.war`, no `ords` folder | 7.5 |
| `select version, status, schema from dba_registry where comp_id = 'APEX'` | `26.2.2 VALID APEX_260200` | 11.3 |
| `apex_260200.apex_patches` for 40040466 | one row, today | 11.3 |
| invalid objects in `APEX_260200` | 0 | 11.3 |
| invalid objects per application schema | not more than before the upgrade | 3.2, 11.3 |
| network ACL in the install log, `validate_email_config` | every line `done`; completed without an error | 12.5 |
| `dba_ords_schemas` for `APEX_PUBLIC_ROUTER` | pattern `r`, `ENABLED` | 11.3 |
| `/i/apex_version.js` through nginx | `26.2.2` | 12.4 |
| APEX sign-in page, About page | version 26.2.2, patch time today | 12.4 |

A test that is **not** covered: whether the applications behave the same
under 26.2 (functional acceptance by the customer, Interactive Grid pages in
front), and whether the service comes back after a reboot of the server
(start type is checked, a reboot is not part of the window).

## Way back

The database steps are one-way. `install --db-only`, `apexins.sql` and
`catpatch.sql` cannot be undone; the only way back is the restore point or
backup the DBA takes in step 9.1. That restore point lies after the ORDS
upgrade, so a flashback brings back APEX 24.2 but keeps `ORDS_METADATA` at
26.3.2, which still serves APEX 24.2. On a non-CDB the flashback also resets
every application schema, so no business work should run on that database
during part C.

The move from Tomcat to standalone is reversible, because nothing is deleted.

| What | How | Valid until |
|---|---|---|
| Oracle JDK 21 link | `cmd /c rmdir E:\Java\jdk-21`, `mklink /D` to the previous JDK 21 (only if one existed), restart `ords` | any time |
| Standalone before 7.2 | start Tomcat9 again (ORDS in it is unchanged) | 7.2 has run |
| Standalone after 7.2 (state T) | stop `ords`, set it to disabled, copy the **new** `ords.war` into Tomcat `webapps\`, nginx configuration back from `nginx.conf.vor_03`, `nginx -t`, restart nginx, start Tomcat9, check 302 on `localhost:8080/ords/` (**assumption**: the standalone keys do not disturb ORDS in Tomcat; not run) | any time |
| Service `ords` | `Stop-Service ords`, `nssm remove ords confirm` (software, config, logs stay) | together with the line above |
| nginx | copy `nginx.conf.vor_03` back, `nginx -t`, restart nginx | any time |
| ORDS software link | stop `ords`, `cmd /c rmdir C:\srv\ords`, `cmd /c mklink /J C:\srv\ords <old folder>`, start | sensible only before 7.2 |
| ORDS configuration | restore the copy and the ACL (`icacls C:\srv /restore ords_config_acl.txt`); also removes the standalone keys | any time |
| APEX images | `cmd /c rmdir C:\srv\apex\images` (removes only the junction), rename `images_24.2.20` back to `images` | only together with the database way back |
| APEX in the database | flashback to the restore point or RMAN restore, by the DBA | until the restore point is dropped (appendix C) |
| A half-done `apexins.sql`, old APEX still VALID | `apxremov.sql` of the **new** release removes only `APEX_260200` and its SYS wrappers ([apex_architecture.md §5b](../../../80-FMW-Architecture/apex_architecture.md#remove-a-release-only-with-the-remove-script-of-the-same-release), **assumption** from the scripts, not run) | before a second `apexins.sql` |

Never use `Remove-Item -Recurse` on a link or junction: PowerShell 5.1
deletes the content of the target. The cookbook checks `LinkType` before
every delete and moves instead of deleting where a way back depends on it.

## Known problems

**Problem:** the service `ords` stops a few seconds after the start, or NSSM
restarts it again and again.
**Cause:** `ords.exe` finds no Java (`JAVA_HOME` in `AppEnvironmentExtra`
wrong, link missing), the service account cannot read software, JDK, config
or `TNS_ADMIN`, or the port is taken.
**Solution:** read the copied `ords_stderr.log` / `ords_stdout.log`, the
service parameters in the registry, the rights of step 6.5; start
`ords.exe --config C:\srv\ords_config serve` once in an elevated window to see
the error directly.

**Problem:** `netstat` shows `0.0.0.0:8081`.
**Cause:** `standalone.binds` is missing, or the old key `standalone.http.host`
was set; `config set` accepts it silently.
**Solution:** stop the service, check the key with `config info`, set
`standalone.binds 127.0.0.1`, start.

**Problem:** nginx answers 502 for `/ords/`.
**Cause:** ORDS does not listen on `127.0.0.1:8081`, or `proxy_pass` still
points to Tomcat or to `localhost` (which can resolve to `::1` first on
Windows).
**Solution:** check the listener and the direct HTTP code (7.7), the
`proxy_pass` line, nginx `error.log`.

**Problem:** a `java.exe` with ORDS in its command line stays after the
service was stopped, port 8081 stays taken.
**Cause:** `ords.exe` runs the JVM as a second process (the ORDS guide names
both PIDs); whether NSSM ends the whole tree has not been seen on Windows.
**Solution:** `Stop-Process -Id <PID> -Force` as the ORDS guide says for
Windows, then report it (NSSM setting `AppKillProcessTree`).

**Problem:** REST catalog, OpenAPI or redirects show `http://` links.
**Cause:** `security.httpsHeaderCheck` missing or nginx does not send
`X-Forwarded-Proto`.
**Solution:** cookbook 7.4 and 7.8, restart the service.

**Problem:** Tomcat deploys ORDS again after the move.
**Cause:** a context file `conf\Catalina\localhost\ords.xml` or a second war
was left in Tomcat.
**Solution:** finish 7.5 (the last `Select-String` finds the context file),
restart Tomcat9.

**Problem:** `apexins.sql` ends with `not ok ... Enabling Constraints and
Triggers` and ORA-02298, but APEX shows 26.2.0 VALID.
**Cause:** orphaned saved Interactive Grid reports from the old release. The
failed statement is one `alter table ... enable all triggers enable
constraint ...`, so all constraints and both triggers of the IG tables stay
disabled.
**Solution:** cookbook step 10.3. Find the foreign key columns, count the
orphans, save them into backup tables, delete reports first and orphaned
columns after, then repeat the statements from the install log. The exact
statements of run A are not part of the blueprint (**open**).

**Problem:** the ORDS upgrade asks for tablespace, proxy user or features.
**Cause:** the command did not find the existing installation (wrong
`--config` or pool).
**Solution:** Ctrl+C, install nothing, check `--config` against
`-Dconfig.url` of the Tomcat service (state T) or the `AppParameters` of the
service `ords` (state S).

**Problem:** APEX sign-in answers 404 or 503, or the App Builder does not
start while `f?p=` pages still work.
**Cause:** proxy rights of `ORDS_PUBLIC_USER` or the REST definition of
`APEX_PUBLIC_ROUTER` are missing ([apex_architecture.md §2a](../../../80-FMW-Architecture/apex_architecture.md#2a-apex-database-accounts-in-262--what-changed)).
**Solution:** stop the service `ords`, `ords.exe --config <config> install
repair --admin-user "SYS AS SYSDBA"`, check `proxy_users` and
`dba_ords_schemas` again. Not needed in run A (**assumption** that it
repairs this case).

## Where this differs from the Linux pages

- **Service wrapper.** Linux uses a systemd template unit `ords@.service`
  with `JAVA_HOME` and `_JAVA_OPTIONS` in `Environment=` and stdout / stderr
  into `/var/log/ords_N` ([12-APEX-Ords/README.md §5.6](../../../12-APEX-Ords/README.md)).
  Windows uses NSSM with the same values in `AppEnvironmentExtra`,
  `AppStdout` and `AppStderr`. ORDS itself documents only the Linux service
  manager.
- **Java.** Linux uses the library's `JDK_HOME` (Oracle JDK 21). Windows gets
  its own Oracle JDK 21 from the Windows ZIP of 35702194 under `E:\Java\jdk-21`;
  the server JDK 8 of WebLogic stays separate (step 01).
- **Start state.** The Linux ORDS cookbook of this cycle
  ([OrdsApex_Patch_cspu_202611](../../OrdsApex_Patch_cspu_202611/README.md))
  started from standalone. Run A on Windows started from Tomcat, so Windows
  carries the migration (state T) as well as the plain update (state S).
- **APEX release upgrade.** The Linux run started from APEX 26.2 and needed
  only `catpatch.sql`. Run A started from 24.2 and needed `apexins.sql`, the
  language pack, the ORA-02298 fix and a full new images folder.
- **ORDS version.** The README of OrdsApex_Patch_cspu_202611 names 26.3.1
  as the fix of the CSPU. `ords-latest.zip` was 26.3.2 on 2026-12-03; 26.3.1
  or newer is enough.
- **`APEX_PUBLIC_ROUTER` in `proxy_users`.** The run A cookbook said the
  account is not a proxy client of `ORDS_PUBLIC_USER`. On the test host on
  2026-12-08 it was (**confirmed (live)**). The blueprint accepts both and
  checks `dba_ords_schemas` instead.

ORDS monitoring through the Instance API is described in
[ords_monitoring.md](../../../80-FMW-Architecture/ords_monitoring.md) and is
not part of this step.

## Open points

1. **Standalone on Windows has not run on any host.** Steps 5.2-5.4
   (Oracle JDK 21 from the MOS ZIP), 6 (NSSM service, account), 7.4-7.10
   (standalone keys, move out of Tomcat, link, start, nginx switch, Tomcat
   decision) and the way back to Tomcat carry PRUEFEN in the cookbook. Closes
   with the first Windows run.
2. **No Oracle-documented Windows service for ORDS.** The ORDS 26.3 guide
   names only a Linux server manager. The NSSM service is our pattern; whether
   Oracle Support accepts it without asking is **open**.
3. **JVM process at service stop.** Whether NSSM ends the JVM started by
   `ords.exe` (NSSM `AppKillProcessTree`) is **open**.
4. **Minimal rights of the service account.** LocalService with the rights
   listed in step 6.5 is an **assumption**; a test with exactly these rights is
   needed. Whether ORDS writes anything below the config folder at run time
   (it should not) is not checked on Windows.
5. **Where ORDS standalone writes its start messages** (stdout or stderr of
   the service) on Windows is not seen; the cookbook reads both files.
6. **Collector.** Whether `collect_ords_apex.ps1` detects an NSSM-wrapped
   standalone ORDS as an instance is **open**.
7. The new step 12.5 has run only as single queries (run C), not in this form;
   granting a missing ACL by hand was not needed and is not tested.
8. The exact SQL of the ORA-02298 clean-up of run A is not in the blueprint.
9. Appendix C (drop restore point, `APEX_240200` / `APEX_190100`, backup
   tables, lock `APEX_LISTENER`, old images, the moved Tomcat files, stage)
   has not run; it waits for the functional acceptance. The "drop user plus
   two SYS packages" way for an old APEX schema is an **assumption** from the
   26.2 scripts.
10. `security.requestValidationFunction` still points to
    `wwv_flow_epg_include_modules.authorize`; APEX 26.2 recommends
    `ords_util.authorize_plsql_gateway`. Left for a hardening date.
11. The runtime of `apexins.sql` depends on the database: 5 minutes in run C,
    not recorded in run A. The cookbook keeps the range 20 to 60 minutes for
    planning.
12. **Java LTS 25 for ORDS** is the next move (ORDS 26.3 names Java 25 as
    supported); not planned in this cycle.

## Sources

- Run C, the three customer cookbooks with their logs and the collections before
  and after (2026-12-14); local customer data, not in the repository.
- Run A, ORDS/APEX cookbook corrected during the live run (2026-12-03), its
  download list and the collector analysis after the run (2026-12-03); local
  customer data, read 2026-12-09, not in the repository.
- [12-APEX-Ords/README.md](../../../12-APEX-Ords/README.md) §2, §5.5-§5.8, §6
  (read 2026-12-09).
- [80-FMW-Architecture/ords_architecture.md](../../../80-FMW-Architecture/ords_architecture.md)
  §1, §1b, §2, §6 (read 2026-12-09).
- [80-FMW-Architecture/nginx_windows.md](../../../80-FMW-Architecture/nginx_windows.md)
  §2 (read 2026-12-09).
- [80-FMW-Architecture/apex_architecture.md](../../../80-FMW-Architecture/apex_architecture.md)
  §2a, §2b, §5b (read 2026-12-09).
- [09-Install/docs/40-forms_client_distribution.md](../../../09-Install/docs/40-forms_client_distribution.md)
  (content of the Windows ZIP of 35702194, read 2026-12-09).
- [OrdsApex_Patch_cspu_202611/README.md](../../OrdsApex_Patch_cspu_202611/README.md)
  and its German cookbook (read 2026-12-09).
- Oracle REST Data Services 26.3 Installation and Configuration Guide, table
  of contents and "Deploying and Monitoring Oracle REST Data Services"
  (standalone serve commands, ending an ORDS process, APEX images), opened
  2026-12-09:
  <https://docs.oracle.com/en/database/oracle/oracle-rest-data-services/26.3/ordig/deploying-and-monitoring-oracle-rest-data-services.html>
- ORDS 26.3 Installation Checklist, System Requirements (as read for step 04
  on 2026-12-09):
  <https://docs.oracle.com/en/database/oracle/oracle-rest-data-services/26.3/ordig/installing-REST-data-services.html>
- ORDS 26.1.0 release notes on Tomcat / WebLogic support from 26.4, as quoted
  by Tim Hall, oracle-base.com, 2026-04-13 (quote passed on by the maintainer
  on 2026-12-09; the Oracle page
  <https://www.oracle.com/tools/ords/ords-relnotes-26.1.0.html> answered 403):
  <https://oracle-base.com/blog/2026/04/13/oracle-rest-data-services-ords-26-1-0-released/>
- README.txt of patch 40040466, sections III and V, as quoted in the run A
  cookbook (README read 2026-11-30).
