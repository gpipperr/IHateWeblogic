---
nav_title: "04 Tomcat + JDK 21 (Windows)"
title: "Windows step 04: Tomcat 9.0.124 and OpenJDK 21 through links, only for the customer's own applications"
description: "Update Apache Tomcat 9 (Procrun service Tomcat9) to 9.0.124 and move its Java from Oracle JDK 21 to OpenJDK 21 (Eclipse Temurin ZIP) on a Windows Forms & Reports 12.2.1.19 server, only where the customer's own applications still need Tomcat; otherwise stop and remove Tomcat after ORDS moved to standalone."
permalink: /70-Customer-Projects/FormsReports12_patch_cspu_2026-11/windows/04-tomcat_update_jdk21_windows/
---

# Windows step 04: Tomcat 9.0.124 and OpenJDK 21, only for own applications

After step 03 ORDS (Oracle REST Data Services) no longer runs in Tomcat: it
runs standalone on Oracle JDK 21 as the service `ords`
([03-ords_apex_update_windows.md](03-ords_apex_update_windows.md)). Tomcat is
history for new environments (decision of the maintainer, 2026-12-09) and
stays only for the customer's own applications. Step 04 of the Windows
blueprint for the CSPU November 2026 (Critical Security Patch Update) on an
Oracle Forms & Reports 12.2.1.19 server therefore starts with a decision:

- **Own applications remain in Tomcat:** move Tomcat 9 to 9.0.124 and replace
  the Oracle JDK 21 inside it with OpenJDK 21 (Eclipse Temurin from Adoptium,
  the Windows x64 JDK as a ZIP, newest 21.0.x GA). Both end up behind a link,
  so the next update of either is one link switch.
- **Tomcat ran nothing but ORDS:** stop the service, set it to disabled, keep
  the files until acceptance, then remove the service and the folder
  (appendix C of the cookbook).
- **`ords.war` is still in `webapps\`:** stop, run step 03 first.

Tomcat on Windows is a ZIP unpacked by hand, so its version is its patch
level, and nobody updates it unless a cycle plans it.

The reason for the Java change is the licence. Oracle JDK 21 may be used
outside Oracle products only with a contract (Java SE subscription); the
licence exception in MOS Doc ID 1557737.1 covers Java used only to run Oracle
products. Tomcat is not an Oracle product, therefore Tomcat moves to OpenJDK
21 (decision of the maintainer, 2026-12-09). Oracle JDK stays on this server
for Oracle products only: JDK 8 for Forms / WebLogic (step 01) and JDK 21 for
ORDS standalone (`E:\Java\jdk-21`, step 03). The old Oracle JDK 21 folder of
the Tomcat service stays until acceptance as the way back and is removed
afterwards (appendix B of the cookbook), never the JDK of ORDS. The steps to
type are in the German cookbook (Kochbuch) beside this page:
[04-Tomcat_Update_9.0.124_JDK21_Link_Dez2026_Windows_Kochbuch_de.txt](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/FormsReports12_patch_cspu_2026-11/windows/04-Tomcat_Update_9.0.124_JDK21_Link_Dez2026_Windows_Kochbuch_de.txt).
The downloads for steps 03 and 04 are listed in
`downloads_ords_apex_tomcat_jdk21_nov2026_windows.csv` in the same folder;
step 04 uses only its manual Tomcat and Temurin lines.

Order of the Windows blueprint: 01 server JDK 8, 02 nginx, 03 ORDS (standalone)
+ APEX, 04 Tomcat + OpenJDK 21 (this page), 05 Forms & Reports patch. Step 04
comes after 03 on purpose: afterwards ORDS is out of Tomcat, and this step
only touches the customer's own applications. The Linux analysis of the same
cycle ([../linux/README.md](../linux/README.md)) does not cover Tomcat or
JDK 21 at all; this page is Windows only.

## Tomcat 9 has an end date

Apache ends the support of Tomcat 9.0.x on 31 March 2027; the 9.0.x download
links are removed after 30 June 2027. A 9.1.x branch is maintained until
31 December 2030, and Apache recommends moving to a newer Tomcat, with the
Jakarta EE migration tool for the application (**documented**, Apache "Tomcat
9.0.x end of support" page dated 2026-02-11, content passed on by the
maintainer on 2026-12-09). For a server that keeps Tomcat for own
applications this means a plan before March 2027: Tomcat 9.1.x, or Tomcat
10.1 with the application moved from `javax.*` to `jakarta.*`. That is a
decision for the customer and the vendor of the application (**open**). This
step stays at 9.0.124.

## What changes

When Tomcat stays for own applications:

| Item | Before (example) | After |
|---|---|---|
| Java of the service | Oracle JDK 21 in any folder, e.g. `E:\Java\jdk-21.0.10`, path written directly into the service | OpenJDK 21 (Temurin): `C:\srv\java\openjdk-21` (link) -> `C:\srv\java\jdk-21.0.x+y` (folder name taken from the ZIP) |
| Procrun value `Jvm` | `E:\Java\jdk-21.0.10\bin\server\jvm.dll` | `C:\srv\java\openjdk-21\bin\server\jvm.dll` |
| Old Oracle JDK 21 folder of the Tomcat service | in use | unused, removed after acceptance (appendix B) |
| `E:\Java` | Oracle JDK 8 (WebLogic), Oracle JDK 21 (Tomcat), Oracle JDK 21 (ORDS, since step 03) | Oracle JDKs for Oracle products only: JDK 8 (WebLogic), JDK 21 (ORDS) |
| Tomcat | 9.0.115 (run A: 9.0.121) | `C:\srv\tomcat` (link) -> `C:\srv\tomcat-9.0.124` |
| `conf\` | old directory | copied 1:1 into the new Tomcat, original kept as `conf_default` |
| `webapps\` | ROOT, docs, examples, manager, host-manager, own applications | ROOT and own applications; docs, examples, manager, host-manager removed |
| Port 8080 | all addresses (`::`) | unchanged; binding to 127.0.0.1 is a recommended separate change (appendix A) |

When Tomcat ran only ORDS: service `Tomcat9` stopped and `Disabled` right
after step 03; after acceptance the service is removed with
`Tomcat9.exe //DS//Tomcat9`, the link and the Tomcat folder are deleted, and
appendix B removes the old Oracle JDK 21 of the service.

Procrun is the service wrapper of Tomcat on Windows (`Tomcat9.exe`). It keeps
its settings in the registry under
`HKLM\SOFTWARE\WOW6432Node\Apache Software Foundation\Procrun 2.0\Tomcat9`.

## Facts from the two runs

Two Windows runs feed this blueprint: run A (Windows Server 2022, 2026-12-02)
did the Tomcat update on 2026-12-03, at that time still with ORDS inside
Tomcat; run B (Windows Server 2025, 2026-12-08) only read the state of its
Tomcat. The JDK switch inside the service ran on neither, and neither run
stopped or removed a Tomcat.

| Fact | Evidence |
|---|---|
| Tomcat 9.0.121 -> 9.0.124 by a new directory beside the old one and re-pointing the existing link `C:\srv\tomcat` with `cmd /c rmdir` + `cmd /c mklink /D`; Procrun and the service were not touched | **confirmed (live, run A)** |
| The same way (new directory, link, `conf\` and the war copied) took Tomcat 9.0.111 to 9.0.124 on a third host, a production server whose service has an own name | **confirmed (live)** 2026-12-14 |
| A service with an own name can have a renamed copy of `tomcat9w.exe` in `bin\` (the configuration window finds its service by the file name). Make it again from the new `tomcat9w.exe` | **confirmed (live)** 2026-12-14 |
| 9.0.124 (2026-11-13) is the newest released 9.0.x. It closes ten CVEs. CVE-2026-133325 affects 9.0.124 and is fixed in 9.0.125, which the page marks "not yet released". It concerns only a Tomcat **cluster** with TLS-PSK on TLS 1.3 | **documented** (tomcat.apache.org "security-9", read 2026-12-14) |
| The old `conf\` was copied completely into the new Tomcat; `server.xml` and `tomcat-users.xml` were the originals (Compare-Object without output) | **confirmed (live, run A)** |
| `tomcat-users.xml` original: the `<user>` lines are inside a comment, so there is no Tomcat user and manager / host-manager were removed without loss | **confirmed (live, run A)** |
| Only the war was copied (then `ords.war`), not the unpacked folder; Tomcat unpacked it again at start | **confirmed (live, run A)**; the cookbook applies the same rule to own applications |
| Ports after the switch unchanged: `:: 8080`, `127.0.0.1 8005` | **confirmed (live, run A)** |
| Procrun stores its parameters under `WOW6432Node` also for the 64-bit service; no fixed `tomcat-9.0.x` path in the registry | **confirmed (live, run A)**, **confirmed (live, run B)** for the key |
| Service account: run A `NT Authority\LocalService` (file rights matter, all inherited in run A); run B a domain account with administrator rights | **confirmed (live, run A / run B)** |
| Run B: `C:\srv\tomcat9` is a real directory, Tomcat 9.0.115 (line in `RELEASE-NOTES`), `Jvm` points directly to `jdk-21.0.10\bin\server\jvm.dll` | **confirmed (live, run B)** |
| A JDK directory name is no proof of the version: run A's service used a folder named `jdk-21.0.9`, the collector after the run reported Java 21.0.12 for the same Tomcat | **confirmed (live, run A)**; why the two differ is **open** |
| `Tomcat9.exe //US//Tomcat9 --Jvm=...` changes only the `Jvm` value; `//DS//Tomcat9` removes the service | **documented** (Apache Tomcat "Windows Service How-To", cited from the run cookbooks); not run on either host, so **open** until a run |
| `java -cp lib\catalina.jar org.apache.catalina.util.ServerInfo` prints Tomcat and JVM version in one output | **assumption** (same class as Tomcat's `version.bat`); not run on either host |
| Oracle JDK used only to run Oracle products falls under the licence exception; Tomcat is not an Oracle product, so Tomcat gets OpenJDK 21 | exception **documented** (MOS Doc ID 1557737.1); the switch is the maintainer's decision of 2026-12-09 |
| Temurin 21 Windows x64 JDK ZIP: name `OpenJDK21U-jdk_x64_windows_hotspot_<ver>.zip`, checksum file `<zip>.sha256.txt` (`<sha256>  <file name>`), signature `<zip>.sig` beside it; newest on 2026-12-09 was `21.0.13.1_2` | **documented** (Adoptium API `v3/assets/latest/21/hotspot`, opened 2026-12-09) |
| `https://api.adoptium.net/v3/binary/latest/21/ga/windows/x64/jdk/hotspot/normal/eclipse` answers HTTP 307 to the same GitHub release file | **documented** (HTTP header of the Adoptium API, read with `curl -sI` on 2026-12-09) |
| The ZIP holds exactly one top folder `jdk-21.0.13.1+2` with `bin\server\jvm.dll`, `lib\security\cacerts` and `release` (`IMPLEMENTOR="Eclipse Adoptium"`, `IMPLEMENTOR_VERSION="Temurin-21.0.13.1+2"`), about 345 MB unpacked | **confirmed (code)**: ZIP index, `release` and `java.security` read from the release file on 2026-12-09 (HTTP range requests, not on a customer host) |
| Temurin `java.security` ships `securerandom.source=file:/dev/random` with the same Windows comment as the Oracle JDK (only `file:/dev/random` or `file:/dev/urandom` switch on the Microsoft CryptoAPI seeding) | **confirmed (code)** (`conf\security\java.security` of the Temurin 21.0.13.1+2 ZIP, read 2026-12-09) |
| OpenJDK in the Tomcat service (`Jvm`, start, own application) | not run on either host, **open** until a run |
| ORDS 26.4 supports Tomcat 10 and WebLogic 15 and no older versions, so ORDS 26.4 does not run on Tomcat 9 | **documented**, ORDS 26.1.0 release notes as quoted by oracle-base.com (2026-04-13); the Oracle page answered 403 on 2026-12-09. The reason why ORDS left Tomcat in step 03 |
| Tomcat 9.0.x support ends 31 March 2027, downloads removed after 30 June 2027, 9.1.x until 31 December 2030 | **documented** (Apache end-of-support page, see section above) |

## Procedure

The numbers match the steps of the cookbook. Steps 1 to 4 change nothing on
the running system.

0. **Decision first.** List `C:\srv\tomcat\webapps` and the context files in
   `conf\Catalina\localhost`. `ords.war`, a folder `ords` or `ords.xml`: stop,
   step 03 first. Only Tomcat's own entries (ROOT, docs, examples, manager,
   host-manager): appendix C, no update. Further entries: the customer's own
   applications, continue with the download. Their context path replaces
   `<app>` in the test URLs of step 0.
1. **Record the state (read-only).** Service from `Win32_Service`, all Procrun
   values with `reg query ... /s`, the old `Jvm` path saved to
   `$LOGDIR\04_jvm_old.txt`. A `-Dconfig.url` option from the ORDS time may
   still be there; it is harmless after step 03. Is `C:\srv\tomcat` a link
   (way B, run A) or a real directory (way A, run B layout)? The decision and
   the old directory go into `04_weg.txt` and `04_tc_old.txt`. Tomcat version
   from `RELEASE-NOTES`, `java -version` (Oracle JDK or OpenJDK), `webapps\`,
   `conf\`, `server.xml` connectors, listening ports and the HTTP reference
   codes of the own application and of the Tomcat root. If the `Jvm` of the
   service already points to `E:\Java\jdk-21`, that link belongs to ORDS now:
   step 5 moves Tomcat away from it, and appendix B does not apply.
2. **OpenJDK beside the old JDK.** The ZIP is checked against Adoptium's
   `.sha256.txt` after the transfer. The top folder of the ZIP
   (`jdk-21.0.x+y`) is read with `tar -tf`, never typed, and saved to
   `$LOGDIR\04_openjdk_new.txt`. `tar -xf` unpacks it to `C:\srv\java\`.
   Checks: `java -version` shows `OpenJDK Runtime Environment
   Temurin-21.0.x+y`, the `release` file names Eclipse Adoptium,
   `bin\server\jvm.dll` exists, the folder inherits the rights of `C:\srv`.
   `securerandom.source=file:/dev/random` is checked and not changed, as in
   step 01. The cacerts of the old Oracle JDK and of the OpenJDK are compared by
   SHA-256 fingerprint; a company CA that only the old cacerts holds is
   imported before step 5 if an application opens TLS connections with it.
   Then the link `C:\srv\java\openjdk-21` is created with `mklink /D`.
3. **New Tomcat beside the old one.** Unpack 9.0.124 to
   `C:\srv\tomcat-9.0.124`, compare `lib\`, `bin\`, `server.xml`,
   `tomcat-users.xml` and the rights with the old Tomcat, rename the new
   `conf` to `conf_default`, copy the old `conf\` over, copy the own
   applications (the war, or the folder if there is no war), remove docs,
   examples, manager and host-manager. An APEX image folder does not belong in
   Tomcat any more; nginx serves `/i/` (step 03).
4. **Backup.** `reg export` of the Procrun key and a ZIP of the old `conf\`
   into `E:\oracle\backup\cspu_nov2026\04_tomcat`. The folder may contain
   passwords and stays on the server.
5. **Switch the Java of the service.** Stop Tomcat9,
   `Tomcat9.exe //US//Tomcat9 --Jvm=C:\srv\java\openjdk-21\bin\server\jvm.dll`,
   check the registry value, start, test (loaded `jvm.dll`, catalina log with
   `JVM Vendor`, ports, HTTP codes, the functional test of the own
   application). Tomcat stays the old version in this step, so a failure
   points to Java. The earlier sub-step 5.5 (ORDS command line to OpenJDK) is
   gone: ORDS stays on Oracle JDK 21.
6. **Switch Tomcat.** Stop, way B: `cmd /c rmdir C:\srv\tomcat` (removes only
   the link) and `cmd /c mklink /D C:\srv\tomcat C:\srv\tomcat-9.0.124`; way A:
   rename the real directory to `tomcat-9.0.115` first, then `mklink /D`.
   Start and test as in step 5.
7. **Way back for Tomcat** (only on error).
8. **Close.** End state of links and `Jvm`, clean-up after acceptance, the
   one-line update pattern for the next Tomcat and the next OpenJDK ZIP.

Appendix A binds port 8080 to 127.0.0.1 and changes the nginx `proxy_pass`
lines of the own applications from `localhost:8080` to `127.0.0.1:8080`; the
ORDS line to `127.0.0.1:8081` from step 03 stays. On Windows `localhost` can
resolve to `::1` first; with Tomcat on 127.0.0.1 only, nginx would then answer
502 (**assumption**, from the run A cookbook; the appendix ran on neither
host). If clients reach the application on 8080 directly, without nginx, the
appendix does not apply.

Appendix B removes the old Oracle JDK 21 folder of the Tomcat service after
acceptance, and only when nothing else uses it: system `JAVA_HOME` and `PATH`,
service program paths, Procrun and service parameters in the registry,
scheduled tasks, running processes and loaded DLLs, scripts of the cycle, and
the uninstall list. It stops when the old path is `E:\Java\jdk-21` or the
folder behind it, or when the service `ords` names it: that is the JDK of
ORDS. Afterwards `E:\Java` holds only Oracle JDKs for Oracle products.

Appendix C retires a Tomcat without own applications: `Stop-Service`,
`Set-Service -StartupType Disabled`, check that no port 8080 / 8005 is open,
that `/ords/` still answers 302 through nginx and that nginx routes nothing
to 8080 any more. After acceptance: `reg export` of the Procrun key,
`Tomcat9.exe //DS//Tomcat9`, remove the link with `cmd /c rmdir` and the real
folder after a `LinkType` check, then appendix B for the old JDK.

Data at the switch: the new Tomcat starts with empty `logs\`, `work\` and
`temp\`. The logs until the switch stay in the old directory. What the test
does not cover: absolute paths to the old directories in files outside Tomcat
(scripts, scheduled tasks). Step 1.1 only searches the Procrun values.

## Check

| What | Command (cookbook step) | Expected |
|---|---|---|
| Decision | `webapps\` and `conf\Catalina\localhost` (decision first) | no `ords.war`, no `ords` folder, no `ords.xml` |
| Java of the service | `reg query "...\Procrun 2.0\Tomcat9\Parameters\Java" /v Jvm` (5.2, 8) | `C:\srv\java\openjdk-21\bin\server\jvm.dll` |
| Loaded JVM | `(Get-Process Tomcat9).Modules` filtered on `jvm.dll` (5.3) | link or its target under `C:\srv\java`, not the old path |
| JVM vendor | `catalina.<date>.log`, `JVM Vendor` / `JVM Version` (5.3) | `Eclipse Adoptium`, `21.0.x+y-LTS` (**assumption** until a run) |
| Tomcat version | `catalina.<date>.log`, pattern `Apache Tomcat/9` (6.3) | `Apache Tomcat/9.0.124` (run A) |
| HTTP | `curl.exe -s -o NUL -w "%{http_code}"` on the own application local and through nginx, and on `/` (6.3) | same codes as in step 1 |
| Ports | `Get-NetTCPConnection -State Listen` (6.3) | as before the switch |
| Links | `Get-Item` on `C:\srv\tomcat` and `C:\srv\java\openjdk-21` (8) | `SymbolicLink` to the new directories |
| ORDS JDK untouched | `Get-ChildItem E:\Java` (8, B.5) | `jdk-21` -> `jdk-21.0.13.1` still there |
| Retired Tomcat (appendix C) | `Get-Service Tomcat9`, listening ports, `/ords/` through nginx | `Stopped` / `Disabled`, no 8080 / 8005, 302 |

## Way back

| What | How |
|---|---|
| Java (step 5) | Stop Tomcat9, `Tomcat9.exe //US//Tomcat9 --Jvm=<old Oracle JDK path from $LOGDIR\04_jvm_old.txt>` or `reg import` of the backup, start; possible until appendix B |
| Old Oracle JDK removed (appendix B) | no quick way back: VM snapshot or backup, or download Oracle JDK 21 from MOS again |
| Tomcat (step 6), way B | Stop, `cmd /c rmdir C:\srv\tomcat`, `cmd /c mklink /D C:\srv\tomcat <old directory>`, start |
| Tomcat (step 6), way A | Stop, `cmd /c rmdir C:\srv\tomcat`, rename `tomcat-9.0.115` back to `tomcat`, start |
| Configuration | Files from `tomcat_conf_vorher.zip`, restart |
| Appendix A | Copy back `server.xml.bak_vor_127` and `nginx.conf.bak_vor_127`, restart both services |
| Tomcat retired (appendix C.1) | `Set-Service Tomcat9 -StartupType Automatic`, `Start-Service Tomcat9` |
| Tomcat removed (appendix C.3) | no quick way back: VM snapshot or backup; register the service again with `Tomcat9.exe //IS//` and `reg import` of the saved Procrun key (**assumption**, not run) |

The Tomcat way back keeps the OpenJDK. Never delete a link with
`Remove-Item -Recurse`: PowerShell 5.1 deletes the content of the target.
Only `cmd /c rmdir`.

## Known problems

| Problem | Cause | Solution |
|---|---|---|
| `ords.war` or a folder `ords` is still in `webapps\` | step 03 did not run, or not up to its sub-step 7.5 | stop, run step 03 first; never copy ORDS into the new Tomcat |
| Service stops right after start (error 1067) after step 5 | wrong `Jvm` path (JDK 21 has `bin\server\jvm.dll`, no `jre\`), link `C:\srv\java\openjdk-21` missing, or the service account cannot read `C:\srv\java` | check the value with `Test-Path`, `icacls`, `commons-daemon.<date>.log`, else way back 5.4 |
| An application logs "PKIX path building failed" after step 5 | Temurin cacerts lacks a CA that only the old Oracle cacerts held | compare and import as in 2.3, restart; else way back 5.4 |
| `Invoke-RestMethod` to the Adoptium API fails with a TLS error | PowerShell 5.1 without TLS 1.2 | set `[Net.ServicePointManager]::SecurityProtocol` to `Tls12` first, or download with the browser |
| `Rename-Item` in way A: "used by another process" | Explorer, editor or console open in `C:\srv\tomcat` | close it, find the handle with `resmon.exe`; nothing is changed until the rename works |
| nginx 502 for the own application, Tomcat answers locally | application still unpacking its war, or `proxy_pass` to `localhost` after appendix A | wait and repeat, then check `proxy_pass` and nginx `error.log` |
| `Select-String` on a Tomcat log: "used by another process" | Procrun keeps the log open (run A: `tomcat9-stderr`) | copy the log first, read the copy |
| Old version of an own application after the switch | unpacked `webapps\<app>` copied and not matching the war | stop, remove `webapps\<app>` and `work\Catalina\localhost\<app>` in the new Tomcat, start |
| `curl -s` fails in PowerShell | `curl` is an alias for `Invoke-WebRequest` in PowerShell 5.1 | always `curl.exe` |

## Open points

- **Licence: decided, no longer open.** Oracle JDK only for Oracle products
  under Doc ID 1557737.1 (JDK 8 for Forms / WebLogic, JDK 21 for ORDS
  standalone); Tomcat runs on OpenJDK, so there is no Oracle licence question
  for it (decision of 2026-12-09). ORDS no longer runs in Tomcat, so the
  earlier question "ORDS on OpenJDK, does Oracle Support accept it" is gone.
- **Tomcat 9.0.x end of support on 31 March 2027.** For the own applications
  the customer has to choose Tomcat 9.1.x (until 31 December 2030) or Tomcat
  10.1 with the application moved to `jakarta.*`, with the vendor of the
  application (**open**).
- **OpenJDK not run on a customer host.** ZIP name, top folder, `release`
  and `java.security` are read from the Temurin 21.0.13.1+2 file; `java
  -version` output, `JVM Vendor` in the catalina log, the cacerts comparison
  (2.3) and appendix B carry PRUEFEN.
- **Retiring Tomcat (appendix C) has not run anywhere.** `//DS//` and the
  removal of link and folder carry PRUEFEN.
- **Signature of the ZIP.** Adoptium publishes `<zip>.sig` beside the ZIP; the
  cookbook only compares SHA-256 with `.sha256.txt`, which proves the
  transfer, not the origin. A GPG check is not described (**open**).
- **Tomcat advisories up to 9.0.124 not rated.** Which of the Tomcat 9 security
  fixes between the old version and 9.0.124 apply to this server is **open**.
  9.0.125 has to be planned when it is released and a cluster is in use.
- **JDK switch in the service not run.** Step 5 (`//US//`, registry value,
  loaded `jvm.dll`, `JVM Version` in the catalina log) carries PRUEFEN in the
  cookbook until a first run.
- **ServerInfo and the derivation of the old directory from the link target**
  (`@($item.Target)[0]`) have not run.
- **Run A folder name vs. version** (`jdk-21.0.9` folder, collector reports
  21.0.12): not cleared.
- **Service account with administrator rights** in run B; LocalService as in
  run A or a dedicated account without admin rights is the better way.
- **Download folder `zip_web\`** for steps 03 and 04 is a blueprint choice
  (keeps `patches_sha256.csv` of the step 05 download).
- **The collector `collect_fmw_env.ps1`** does not read a Tomcat without ORDS
  yet; the files of step 1 have to come back complete.

## Sources

Read on 2026-12-09:

- Run A: ORDS/APEX cookbook as corrected at the run (2026-12-03), steps 1,
  7a, appendix A and B; the customer README and TODO; the ORDS/APEX analysis
  after the run (2026-12-03). Local customer data, not in the repository.
- Run B: `01_tomcat.txt` from cookbook 01, step 1.2 (2026-12-08), and the
  production cookbook 04, version 1 (2026-12-08). Local customer data.
- [03-ords_apex_update_windows.md](03-ords_apex_update_windows.md) (ORDS
  standalone, decision of 2026-12-09).
- [80-FMW-Architecture/ords_architecture.md](../../../80-FMW-Architecture/ords_architecture.md),
  section 1 (Tomcat 9 and ORDS 26.4).
- [../linux/README.md](../linux/README.md) (no Tomcat content, checked).
- [70-Customer-Projects/cookbook-Skill.md](../../cookbook-Skill.md) and
  [80-FMW-Architecture/documentation_style.md](https://github.com/gpipperr/IHateWeblogic/blob/main/80-FMW-Architecture/documentation_style.md).
- Adoptium API, `https://api.adoptium.net/v3/assets/latest/21/hotspot?os=windows&architecture=x64&image_type=jdk`
  (release name, package name, link, checksum link, installer name), and the
  HTTP header of `https://api.adoptium.net/v3/binary/latest/21/ga/windows/x64/jdk/hotspot/normal/eclipse`
  (opened 2026-12-09).
- [Temurin releases page](https://adoptium.net/temurin/releases/?version=21)
  (opened 2026-12-09; the page content is built by script, the fetch showed
  only the version label "JDK 21 - LTS", so file names come from the API).
- The Temurin ZIP `OpenJDK21U-jdk_x64_windows_hotspot_21.0.13.1_2.zip`: its
  `.sha256.txt`, the ZIP index, `release` and `conf\security\java.security`
  (read 2026-12-09).

Passed on by the maintainer on 2026-12-09, not opened for this page:

- Apache Tomcat, "Tomcat 9.0.x end of support" (page dated 2026-02-11):
  <https://tomcat.apache.org/tomcat-9.0.x-eos.html>
- ORDS 26.1.0 release notes on Tomcat 10 / WebLogic 15 from ORDS 26.4, as
  quoted by Tim Hall, oracle-base.com, 2026-04-13:
  <https://oracle-base.com/blog/2026/04/13/oracle-rest-data-services-ords-26-1-0-released/>
  (the Oracle page <https://www.oracle.com/tools/ords/ords-relnotes-26.1.0.html>
  answered 403).

Named but not opened for this page: the Apache Tomcat download page and
"Windows Service How-To" (cited from the run A and run B cookbooks), and MOS
Doc ID 1557737.1 (its content as quoted in the repository and in the
maintainer's decision of 2026-12-09).
