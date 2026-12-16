---
nav_title: "PowerShell tools"
title: "Forms & Reports Customer Tools for Windows (PowerShell)"
description: "Windows PowerShell versions of the IHateWeblogic customer tools: state collection, configuration export, patch cookbook variables and MOS patch download (FMW 12.2.1 / 14.1.2)."
permalink: /70-Customer-Projects/tools/powershell/
---

# tools/powershell – Windows versions of the customer tools

PowerShell versions of the tools from [../bash/](../README.md), for Forms
& Reports installations on **MS Windows Server**. They run on **Windows
PowerShell 5.1** (built into every Windows Server 2016 or newer) and
PowerShell 7, and cover FMW **12.2.1.x and 14.1.2**. The output and the CSV
format match the bash versions, so the analysis is the same for Linux and
Windows hosts. `collect_fmw_env.ps1` and `export_forms_reports_conf.ps1` need the shared
[`ihw_tools_lib.ps1`](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/tools/powershell/ihw_tools_lib.ps1) next to it (the twin of
`bash/ihw_tools_lib.sh`: masking, encryption, web tier, Nginx, load profile);
copy the whole folder / the Windows ZIP.

| Script | Purpose | bash version |
|---|---|---|
| [collect_fmw_env.ps1](#collect_fmw_envps1) | read-only collection of the **state** (OS + pending Windows updates, services, Java, OPatch / components / other homes, domain facts, processes and memory, web tier with Nginx in detail, HTTPS certificates, load profile, logs), secrets masked → encrypted ZIP | [collect_fmw_env.sh](../README.md#collect_fmw_envsh) |
| [export_forms_reports_conf.ps1](#export_forms_reports_confps1) | read-only export of the **configuration** for the 14c rebuild (Forms, Reports, domain, JDBC, Oracle Net, web tier incl. IIS, fonts, source inventory, Oracle registry environment, Windows → Linux path map), same archive layout as bash → encrypted ZIP | [export_forms_reports_conf.sh](../README.md#export_forms_reports_confsh) |
| [ihw_tools_lib.ps1](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/tools/powershell/ihw_tools_lib.ps1) | shared helpers, dot-sourced (must lie next to the tools) | [ihw_tools_lib.sh](../README.md#ihw_tools_libsh) |
| [collect_ords_apex.ps1](#collect_ords_apexps1) | read-only collection of **ORDS / APEX** (third collector): every ORDS installation (standalone `java -jar ords.war` / `ords.cmd`, Windows service through NSSM / WinSW, Tomcat Procrun service, WebLogic deployment, stopped / unpacked), version, Java, pools + features, APEX images (`/i/`), web routes, security (listen address, Windows Firewall rules, SQL features, fixed auth headers, AJP), aggregated logs → encrypted ZIP | [collect_ords_apex.sh](../README.md#collect_ords_apexsh) |
| [reports_network_scan_fmw.ps1](#reports_network_scan_fmwps1) | Reports server discovery (UDP multicast): every `rwnetwork.conf`, Windows Firewall rule for the UDP port, self-test (UdpClient), scan of the Reports servers per port (`DiagServerLocator` with the environment of `reports.cmd`), REP-56040 in the logs; `-SetPort N -Apply` = own port per environment with backup | [reports_network_scan_fmw.sh](../README.md#reports_network_scan_fmwsh) |
| [java_check_fmw.ps1](#java_check_fmwps1) | read-only: which Java do WebLogic / Node Manager (Windows service) / Reports / frmweb really use, is `oracle_common\jdk` intact or replaced by a junction, which files pin a missing or versioned JDK path | [java_check_fmw.sh](../README.md#java_check_fmwsh) |
| [rotate_logs_nginx.ps1](#rotate_logs_nginxps1) | rotate, zip and expire the **Nginx log files** on Windows (Nginx never rotates itself, Windows has no logrotate): follows the link of the Nginx directory, stops when the session is not the account of the Nginx master (`nginx -s reopen` is refused then), read-only without `-Apply` – to be run as a scheduled task | – (Linux: logrotate of the OS package) |
| [fmw_patch_env.ps1](#fmw_patch_envps1) | detect and set the variables of the patch cookbooks (`ORACLE_HOME`, `DOMAIN_HOME`, `INV_PTR`, `JDK_LINK`, `PATCH_DIR`, `STAGE`, `BACKUP` …) | [fmw_patch_env.sh](../README.md#fmw_patch_envsh) |
| [mos_patch_download.ps1](#mos_patch_downloadps1) + [GetMOSPatchRunner.java](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/tools/powershell/GetMOSPatchRunner.java) | CSV-driven download from My Oracle Support with getMOSPatch, ZIP check (CRC) and SHA-256 | [mos_patch_download.sh](../README.md#mos_patch_downloadsh) |
| [update_tools_from_git.ps1](#update_tools_from_gitps1) | update the tools of this directory from the repository: Windows ZIP (`-Zip` offline, `-Proxy`, `-SkipCertCheck`), installed → repository per file, `-Apply` replaces / unpacks with backup | [update_tools_from_git.sh](../README.md#update_tools_from_gitsh) |

## Starting a script (ExecutionPolicy)

Scripts copied from a share or downloaded from the internet are blocked by
the default policy (`RemoteSigned` on servers). The machine policy is **not**
changed. Use either of these:

```powershell
# only for this one process
powershell.exe -ExecutionPolicy Bypass -File .\collect_fmw_env.ps1
# or remove the "downloaded" mark once
Get-ChildItem .\*.ps1, .\*.java | Unblock-File
```

`Get-Help .\collect_fmw_env.ps1 -Full` shows the help of each script. Every
script has a `-Version` switch.

The scripts contain only ASCII characters, so Windows PowerShell 5.1 reads
them correctly without a BOM. Git checks out `*.ps1` with CRLF line endings
(`.gitattributes`).

## update_tools_from_git.ps1

Keeps the tools directory current – the twin of
[update_tools_from_git.sh](../README.md#update_tools_from_gitsh) (2026-11-19), without the
`setdb` part (no shell switcher on Windows).

```powershell
.\update_tools_from_git.ps1                     # show: installed -> repository (exit 1 = updates)
.\update_tools_from_git.ps1 -Apply              # replace / unpack (backup first)
.\update_tools_from_git.ps1 -Zip C:\temp\ihw_customer_tools_windows.zip -Apply   # offline
.\update_tools_from_git.ps1 -Proxy http://proxy:8080                             # proxy with the logged-on user
```

- Download of `ihw_customer_tools_windows.zip` + `.sha256` (branch `main`;
  `-Url` / `IHW_TOOLS_URL` for a mirror). The certificate is checked against the
  Windows store (since 2026-12-14.1); the CA of a TLS interception is normally
  there. `-SkipCertCheck` switches the check off, the SHA-256 then proves a
  complete transfer, not the origin. Until 2026-11-30.1 the check was always off
  and failed on Windows PowerShell 5.1 with "An unexpected error occurred on a
  send" (seen 2026-12-14): use `-Zip` once to get the new version.
- Compare per file of `VERSIONS.txt` (since 2026-11-19 with the `.ps1`
  versions – `make_customer_zip.sh` reads `$SCRIPT_VERSION = "…"` too):
  `changed`, `new`, `local newer` (kept – never a downgrade); files not in the
  ZIP (`patch_env.ps1`, own scripts) stay ("local only").
- `-Apply`: backup to `backup\tools_<ts>\` (newest 3 kept), temp file +
  move per file. PowerShell parses the whole script before it runs, so the
  script can update itself. Files unpacked by .NET carry no "downloaded" mark;
  if the policy still blocks: `Get-ChildItem .\*.ps1 | Unblock-File`.
- Exit 0 = up to date / applied, 1 = updates available, 2 = error.

Tested 2026-11-19 with pwsh 7.7 on the Linux test host (old tools state →
read-only exit 1 → `-Apply` incl. self-update → "nothing to do"; download from
GitHub; local newer kept; wrong `.sha256` → exit 2, nothing changed). Not yet
on a Windows host (Windows PowerShell 5.1 path).

## collect_fmw_env.ps1

Since 2026-12-07.1 a call **without parameters** collects everything: inventory details and log errors are on by default (`-Full` / `-Logs` are accepted and ignored), the export only lists fonts (`-Fonts` copies them, `-NoFonts` ignored), and with a running Reports server the collector asks for the monitor user - Enter skips, the web commands are then tested without login and the result is recorded (`load/reports_access.txt`, fact "Reports rwservlet access").

```powershell
.\collect_fmw_env.ps1                                  # STANDARD CALL: auto-detect, collects everything (2026-12-07.1)
.\collect_fmw_env.ps1 -OracleHome D:\Oracle\Middleware\Oracle_Home -DomainHome D:\Oracle\user_projects\domains\fr_domain
.\collect_fmw_env.ps1 -Quick                           # without opatch lsinventory -details / -bugs_fixed
.\collect_fmw_env.ps1 -NoLogs                          # without error lines of the server logs + Windows event log
.\collect_fmw_env.ps1 -OutBase D:\temp                 # default: out\ next to the script
.\collect_fmw_env.ps1 -NoEncrypt                       # plain ZIP (still masked)
.\collect_fmw_env.ps1 -RwAuth rwadmin                  # Reports monitor user: password asked hidden
.\collect_fmw_env.ps1 -NoRwAuth                        # never ask - test the web commands without login
.\collect_fmw_env.ps1 -NoLoad                          # no load profile (default: last 90 days, -LoadDays N)
```

**Where the output goes** (tools since 2026-12-07.6, all scripts with `-OutBase`:
`collect_fmw_env.ps1`, `export_forms_reports_conf.ps1`, `collect_ords_apex.ps1`,
`java_check_fmw.ps1`, `reports_network_scan_fmw.ps1`):

| Call | Output directory |
|---|---|
| without `-OutBase` | `out\` next to the script, created when it does not exist |
| without `-OutBase`, the script lies in a git work tree or `out\` cannot be written | the `%TEMP%` of the user |
| `-OutBase DIR` | `DIR`, created when it does not exist; exit 2 when it cannot be created or written |

Every script prints the line `Output directory: <path> (<why>)` at the start. Reason
for the change: in a remote desktop session `%TEMP%` is a numbered sub directory
(`...\AppData\Local\Temp\2`) that is hard to find and is emptied at logoff, and a
directory given with `-OutBase` that did not exist ended the run (reported from a
customer run on 2026-12-07). The new behaviour has run with PowerShell 7 on Linux
only, not yet on Windows.

Since 2026-11-16.3 the collector collects the **state** only; the
configuration files are in the export (the PowerShell export follows). The
output goes to `<OutBase>\fmw_collect_<host>_<timestamp>\`, packed as
**`.zip.enc`** (passphrase asked twice at the start, `-NoEncrypt` = plain
`.zip`) with a `.sha256`. The encryption is the one of the bash tools
(AES-256-CBC, PBKDF2-HMAC-SHA256 200 000, salt) done by .NET – no
`openssl.exe` needed on the customer host; decrypt on our side:
`openssl enc -d -aes-256-cbc -pbkdf2 -iter 200000 -md sha256 -in <file>.zip.enc -out <file>.zip`.
Every file is UTF-8 without BOM with LF line ends, the ZIP entries use `/`
(Windows PowerShell 5.1 `Compress-Archive` writes `\`) – so the Linux tools
of the analysis read it like a bash collection. It uses the same file names
as the bash version (`00_summary.txt`, `10_os.txt` … `71_log_errors.txt`,
plus `72_eventlog.txt`).

**Detection on Windows:**
- **`ORACLE_HOME`**, in this order:
  1. `-OracleHome` / `$env:ORACLE_HOME`;
  2. the command line of a running WebLogic (`-Dweblogic.home`);
  3. the registry `HKLM\SOFTWARE\Oracle\KEY_*` (value `ORACLE_HOME`);
  4. the default paths `C:|D:|E:\Oracle\Middleware\Oracle_Home`, `\Oracle\Oracle_Home`, `\Oracle\fmw`, `\app\oracle\fmw`.
- **`DOMAIN_HOME`**: `domain-registry.xml` or `-Dweblogic.RootDirectory`.
- **Inventory**: the registry value `HKLM\SOFTWARE\Oracle` `inst_loc`, otherwise `oraInst.loc` in the home.
- **JDK**: `JAVA_HOME` of `oui\.globalEnv.properties`, with the properties escaping `C\:\\…` resolved. A junction is reported as such (cookbook variant a).

**What differs from Linux:**

| Area | Windows source |
|---|---|
| OS | `Win32_OperatingSystem`, hotfixes (last 30), volumes, pagefile, time zone / culture / code page, firewall profiles, listening ports with process name, scheduled tasks with an Oracle / WebLogic reference, machine environment |
| Services | `Win32_Service` (Oracle / WebLogic / Node Manager / Forms / Reports / OHS / IIS): state, start mode, account, path |
| Processes | `Win32_Process` with start time, working set, `ExecutablePath`, `CommandLine` (masked) |
| OS updates | updates **not installed** from the Windows Update Agent cache of the last scan (`Microsoft.Update.Session`, offline search, 180 s timeout – no network forced), `MsrcSeverity` Critical / Important counted; build with `UBR` |
| Oracle Net | `TNS_ADMIN` from the session, the machine environment and `HKLM\SOFTWARE\Oracle\KEY_*` (file list only) |
| Web tier | owner of the ports 80 / 443 / 7777 / 4443 / 8080 / 8443, IIS (`W3SVC`, sites / bindings, WebLogic `iisproxy.ini`), OHS instances, Apache, **Nginx** (below) – routing and rated directives in the format of the bash version |
| Load profile | Forms / Reports access logs aggregated like bash, `getserverinfo` / `showjobs` per POST; no `sar` on Windows (CPU / memory history "not collected") |
| Logs (default, off with `-NoLogs`) | also the event log `Application` / `System`, level Critical / Error, last 7 days (max 300) |
| Java4Shell (2026-11-18.1) | `20_java.txt` `java4shell;…` lines + fact `Java4Shell CVE-2026-114938`, same format as bash (`ihwt-java4shell`). CPU features: Windows has no API for AVX-512 BW / VBMI, so the **bundled JVM** is asked (`java -Xlog:os+cpu -version`, Java 11+ – the features the OS really enables), else .NET 8 (`System.Runtime.Intrinsics.X86`, PowerShell 7.4+), else `IsProcessorFeaturePresent` (AVX-512 F only, the rest `?` → `vulnerable=unknown`); extra column `source=jvm|dotnet|win32`. `reports.bat` (or `.cmd`) and a machine variable `REPORTS_JVM_OPTIONS` are checked; the environment of the native `rwserver.exe` is not readable on Windows → `flag=unknown` (engines: command line) |
| Security facts (2026-11-19.1) | `46_security.txt` `security;…` lines + facts like bash (`ihwt-security`; identical lines on the test host with pwsh). Windows: the mode field is `acl` (readers beyond owner / SYSTEM / Administrators in field 7) or `acl-world` (Users / Authenticated Users / Everyone may read = world-readable); owner groups = local Administrators / `ORA_*DBA` of the account, database = a running `OracleService*`; `umask` n/a; ORDS version from the `ords.war` entries (.NET `ZipFile`) |
| Forms runtime crashes (2026-11-24.1) | `72_forms_crashes.txt` + `dumps\` + facts like bash (`ihwt-frmweb-dump`, identical lines to `ihwt_frmweb_dump` on the test host with pwsh): library paths of the Forms env files – on Windows the `PATH` entries (frmweb finds `jvm.dll` of the Java importer through `PATH`; a missing JDK directory = WARN in the analysis), `LD_*` for a Linux env file; crashes / preload errors per day from `formsapp-diagnostic*.log`; `frmweb_dump_*` in the instance trace directories and `FORMS_TRACE_DIR` – summary per dump, newest 10 copied (1 MB cap, masked). Not yet confirmed on a real Windows host whether `frmweb.exe` writes `frmweb_dump_<pid>` with the same name / format |

**Nginx on Windows** (installed by hand – no package manager, OpenSSL linked
statically into `nginx.exe`):
- found through the running `nginx.exe` (`-p` / `-c` of the command line),
  Windows services also behind a wrapper (**NSSM**: `Parameters\Application` /
  `AppDirectory`; **WinSW**: the `<id>.xml` next to the wrapper; srvany),
  scheduled tasks and the usual directories (`C:|D:|E:\nginx*`,
  `C:\tools\nginx*`, `C:\opt\nginx*`, `%ProgramFiles%\nginx*`); several
  installations are all listed;
- `nginx.exe -V`: version, OpenSSL it was built with, stable / mainline
  (even / odd minor version); date and file version of `nginx.exe`; master
  start time against the file date (`restart pending`); how it is started
  (service / wrapper / task / by hand, start type, account);
- who may write into the nginx directory (ACL entries with write rights;
  `Users` / `Authenticated Users` / `Everyone` = security finding of the
  environment analysis).

**Licence indicators** (2026-11-16.5, `45_licence.txt`, the same lines as
bash - tested on the test host): WebLogic Server Basic restrictions visible in
the domain configuration, every application / library with "source in
ORACLE_HOME", CPU (`Win32_Processor`), virtualization (`Win32_ComputerSystem`
manufacturer / model), public cloud (`Win32_SystemEnclosure` asset tag,
`Win32_BIOS`; on Linux the DMI files as in bash), running `OracleService*` database services with the
edition of their home (`oracle_install_db_InstallEdition`) and ORDS
processes. No licence statement - see
[fmw_forms_reports_licence.md](../../../80-FMW-Architecture/fmw_forms_reports_licence.md).

**Other WebLogic domains and WebGate** (2026-11-16.7, the same lines as bash -
tested on the test host with a second domain): `41_other_domains.txt` with the
top level of every other domain (inventory homes from `inst_loc` in the
registry, `domain-registry.xml`, `nodemanager.domains`, the
`-Dweblogic.RootDirectory` / `-Ddomain.home` of the running servers, sibling
directories of the Forms domain; `setDomainEnv.cmd` / `.sh`), and the
`webgate` lines in `43_ohs.txt` (agent certificate expiry read with .NET
`X509Certificate2`).

**Architecture data** (2026-11-16.8, the same lines as bash): normalised
listening ports (`Get-NetTCPConnection`, every process visible on Windows),
`Domain summary (top level)` in `40_domain.txt` with the WebLogic plug-in flag,
certificate columns SAN / key / signature / chain (`SslStream`, chain from the
certificates the server sends), the Apache / OHS route inheritance of global
`<Location>` blocks.

**Masking:** the rules are the same as `mask()` of the bash version and
cover `<…password…>` elements, `{AES}` values, `userid=` / `authid=` /
`password=` / `pwd=`, `-D…Password=` and `user/password@`. They were tested
on the same input lines and give identical output (2026-11-03).

Runs as the software owner or as an administrator. Some service and registry
values are only readable for an administrator, and the summary says whether
the run had admin rights.

## export_forms_reports_conf.ps1

```powershell
.\export_forms_reports_conf.ps1                     # auto-detect, encrypted archive (passphrase asked twice)
.\export_forms_reports_conf.ps1 -OracleHome D:\Oracle\Middleware\Oracle_Home -DomainHome D:\Oracle\user_projects\domains\fr_domain
.\export_forms_reports_conf.ps1 -Masked             # passwords masked, not encrypted - for an analysis
.\export_forms_reports_conf.ps1 -Fonts -Keep        # also COPY the customer fonts (default: listed only), keep staging
.\export_forms_reports_conf.ps1 -JarDir D:\web\app   # jars of archive=/app/x.jar (URL path outside /forms/java) - only when not
                                                    # below a DocumentRoot / Alias / Nginx root of the host (searched first)
```

The Windows version of [export_forms_reports_conf.sh](../README.md#export_forms_reports_confsh):
the **configuration** of the host for the rebuild with the 14c library on
Linux. The state (patch level, Java, memory, load profile, HTTPS
certificates) is [collect_fmw_env.ps1](#collect_fmw_envps1) - an analysis
always needs both runs.

**Same archive as bash:** `00_report.txt`, `raw/` (1:1 copies below
`domain/`, `oracle_home/`, `other/<drive>/...`, `other/UNC/<server>/...`),
`ihw_import/` (proposals), `sources_*`, `manifest.csv`,
`secrets_locations.txt`. Every path in the derived files is written with
`/` (`D:/Oracle/...`), so the environment analysis reads Windows exports with
the same rules. On the Linux test host the PowerShell and the bash export of
the same domain give the same files (2026-11-16).

Windows specifics:
- `ihw_import/registry_env.txt` - the values of `HKLM\SOFTWARE\Oracle\KEY_*`
  (`FORMS_PATH`, `REPORTS_PATH`, `NLS_LANG`, `TNS_ADMIN` ...) and the machine
  environment variables Oracle reads, with "in an env file yes / no" - Windows
  Forms / Reports read them from the registry, Linux has none;
- `ihw_import/path_map.txt` - every Windows path of the configuration
  (sources, fonts, `TNS_ADMIN`) with a proposal for the Linux path of the 14c
  host (`$ORACLE_BASE/...`; network shares: `/mnt/<server>/<share>` + mount);
- web tier: IIS (`applicationHost.config` + the `iisproxy.ini` of the
  WebLogic plug-in next to the `iisproxy.dll`), Nginx installed by hand,
  Apache, OHS;
- fonts: the Reports font directories plus `C:\Windows\Fonts` - fonts an
  administrator installed (barcode, corporate) are customer fonts and are
  copied; Microsoft fonts are only listed, never copied (licence); the fonts of
  Windows itself (owner `TrustedInstaller`) only when the name is known;
- source directories on network shares (UNC) are checked with a timeout and
  listed as "not reachable" instead of hanging;
- domain scripts `setUserOverrides.cmd` / `setDomainEnv.cmd`,
  `reports.cmd` / `reports.bat`.

The options of the load profile (`-NoLoad`, `-LoadDays`, `-RwAuth`) belong to
`collect_fmw_env.ps1` - here they are accepted and ignored with a note.

## java_check_fmw.ps1

Windows version of [java_check_fmw.sh](../README.md#java_check_fmwsh)
(2026-11-26) – same five sections, same rules, read-only:

```powershell
powershell.exe -ExecutionPolicy Bypass -File .\java_check_fmw.ps1
.\java_check_fmw.ps1 -OracleHome D:\Oracle\Middleware\Oracle_Home -DomainHome D:\Oracle\user_projects\domains\fr_domain
```

- **Windows specifics:** links are junctions / symbolic links
  (`LinkType`); the files are `setDomainEnv.cmd`, `setNMJavaHome.cmd`,
  `reports.cmd` / `reports.bat`; the Node Manager / WebLogic **Windows
  services** are read from the registry
  (`HKLM:\SYSTEM\CurrentControlSet\Services\<service>\Parameters`, `JavaHome`
  or the `java.exe` / `jvm.dll` path of the command line); the JVM of the
  running `rwserver.exe` / `frmweb.exe` comes from its loaded `jvm.dll`
  (`Get-Process .Modules`).
- Exit 0 = ok, 1 = warnings, 2 = failures; log in `out\` next to the script
  (`-OutBase`).
- **Tested** with pwsh 7 on the Linux test host (same result as the bash
  tool, also against a broken setup in a scratch copy); on Windows Server:
  open (TODO).

## rotate_logs_nginx.ps1

Nginx on Windows writes `access.log` / `error.log` (our standard directory:
`C:\srv\logs\nginx`) and never rotates them; a service wrapper (NSSM) only rotates its own stdout / stderr files.
Without a job the files grow until the volume is full. Background, the account
trap and the scheduled task:
[nginx_windows.md §3](../../../80-FMW-Architecture/nginx_windows.md#3-log-files--nobody-rotates-them).

```powershell
.\rotate_logs_nginx.ps1                                   # plan: what would be rotated / deleted (read-only)
.\rotate_logs_nginx.ps1 -Apply                            # rotate, zip, delete zips older than 180 days
.\rotate_logs_nginx.ps1 -LogDir C:\srv\logs\nginx -RetentionDays 90 -Apply
```

| Option | Meaning |
|---|---|
| `-NginxDir` | Nginx directory; default: `AppDirectory` of the NSSM service `-Service`, else `C:\srv\nginx`. A link is followed – use the link, not the versioned directory, so the task survives an update |
| `-LogDir` | log directory. Default (since 2026-12-14.4): the directory of the absolute `access_log` / `error_log` paths in `conf\nginx.conf` when it is exactly one, else `<NginxDir>\logs`. Several directories: WARN, one run per directory |
| `-RetentionDays` | rotated files / zips older than this are deleted (default 180) |
| `-Service` | name of the Windows service (default `nginx`) – to find directory and account |
| `-NginxExe` | the executable to signal (default `<NginxDir>\nginx.exe`) |
| `-Apply` | do it; without it only the plan |

What it does with `-Apply`: (1) checks the directory, the running Nginx and
that the session runs under the **account of the Nginx master** – with another
account it stops before anything is renamed (else: `OpenEvent("Global\ngx_reopen_<pid>")
failed (5: Access is denied)`, Nginx would keep writing into the renamed file);
(2) renames every `*.log` with content to `<name>-<yyyyMMdd_HHmmss>.log`;
(3) `nginx -s reopen`, waits up to 120 s until the files are released;
(4) packs them into `nginx-logs-<stamp>.zip` and deletes the plain copies only
when they are in the zip; (5) deletes rotated files and zips older than the
retention; (6) appends its output to `rotate_logs_nginx.txt` in the log
directory. Needs `ihw_tools_lib.ps1` 2026-12-14.2 or newer next to it. Exit 0 = ok / nothing to do, 1 = warnings, 2 = failed.

Scheduled task (elevated PowerShell; the principal = the account of the Nginx
service – `SYSTEM` for a service that runs as `LocalSystem`):

```powershell
$ARG = "-NoProfile -ExecutionPolicy Bypass -File C:\tools\fmw_tools\tools\rotate_logs_nginx.ps1"
$ARG = "$ARG -Service nginx -LogDir C:\srv\logs\nginx -RetentionDays 180 -Apply"
$A = New-ScheduledTaskAction -Execute powershell.exe -Argument $ARG
$A | Format-List Execute, Arguments                        # Arguments must not be empty
$T = New-ScheduledTaskTrigger -Weekly -DaysOfWeek Sunday -At 03:00
$P = New-ScheduledTaskPrincipal -UserId "SYSTEM" -LogonType ServiceAccount -RunLevel Highest
Register-ScheduledTask -TaskName "nginx log rotation" -Action $A -Trigger $T -Principal $P
```

Tested 2026-12-07 with `pwsh` on Linux against sample files and a stand-in for
the reopen signal (plan, rename, zip, retention, second run). Since 2026-12-14
also run on Windows Server 2022: account check, real reopen event and the task
as SYSTEM. Open: retention and a large log file there.

Check `$A.Arguments` before `Register-ScheduledTask`: when the line was cut
while pasting, the task starts an empty PowerShell that never ends
(`LastTaskResult` stays 267009, seen 2026-12-14).

## collect_ords_apex.ps1

Windows version of [collect_ords_apex.sh](../README.md#collect_ords_apexsh)
(2026-11-27) – the same eight files and line formats, so
`customer-analyse/analyse_ords_apex.sh` reads Linux and Windows collections
alike. Read-only; runs as the ORDS owner or an administrator (the service
parameters are in `HKLM`).

```powershell
powershell.exe -ExecutionPolicy Bypass -File .\collect_ords_apex.ps1
.\collect_ords_apex.ps1 -NoExec -NoEncrypt -Keep           # files only, no ORDS program call
.\collect_ords_apex.ps1 -Ords D:\ords\config -LogDays 14
```

| Parameter | Meaning |
|---|---|
| `-OutBase DIR` | base directory of the output (default `out\` next to the script, see "Where the output goes") |
| `-NoExec` | do not run the ORDS program (`ords.cmd` / `java -jar ords.war`: `--version`, `config list --include-defaults`, `config user list`, timeout 90 s, skipped below 512 MB free memory) |
| `-LogDays N` | days of logs to aggregate (default 7) |
| `-Ords DIR` | more ORDS homes / config directories (repeatable) |
| `-NoEncrypt` / `-Keep` | as `collect_fmw_env.ps1` |

**Windows discovery** (`ihwt-ords-find` in `ihw_tools_lib.ps1`):
- processes from `Win32_Process`: only a JVM (`java.exe`) or a Tomcat Procrun
  exe (`Tomcat9.exe //RS//…`); `--config`, `-Dconfig.url`,
  `-Doracle.dbtools.cmdline.home`, `-jar …ords.war`, quoted paths with blanks;
- the **Windows service** of the process or of one of its parents (NSSM →
  `cmd` → `java`): its text = `PathName` + NSSM parameters (`Application`,
  `AppParameters`, `AppEnvironmentExtra`, `AppStdout` / `AppStderr` below
  `HKLM:\SYSTEM\CurrentControlSet\Services\<svc>\Parameters`) + Procrun
  (`HKLM:\SOFTWARE\[WOW6432Node\]Apache Software Foundation\Procrun 2.0\<svc>\Parameters\Java|Start|Log`)
  + WinSW (`<exe>.xml`);
- services that do not run (name / path `*ords*`, or a Tomcat service with
  an ORDS web application);
- a bounded search (90 s) for `global\settings.xml`, `ords*.war`,
  `defaults.xml` below the Oracle / ORDS / APEX / Tomcat / Apache
  directories of every fixed drive and `Program Files\Apache Software
  Foundation`;
- Windows Firewall: profiles + enabled inbound allow rules for the ORDS
  ports (`firewalld;…` lines, the key name of the Linux version).

`collect_fmw_env.ps1` (2026-11-27.1) shows the fact `ORDS / APEX` and points
to this collector.

**Tested** 2026-11-27 with pwsh 7.7 on the Linux test host: the same facts
and lines as the bash collector on the same host (standalone ORDS 26.3.1
behind Nginx, plus a fake Tomcat with an AJP connector and an old
`pool.xml` with a clear-text password); the ORDS analysis reads the PS
collection. On Windows Server: open (services, Procrun / NSSM registry,
firewall rules).

## reports_network_scan_fmw.ps1

Windows version of [reports_network_scan_fmw.sh](../README.md#reports_network_scan_fmwsh)
(2026-11-27) – the same six steps; read-only unless `-SetPort N -Apply`.

```powershell
powershell.exe -ExecutionPolicy Bypass -File .\reports_network_scan_fmw.ps1
.\reports_network_scan_fmw.ps1 -Ports 14021-14040 -Timeout 5
.\reports_network_scan_fmw.ps1 -SetPort 14028            # show the change
.\reports_network_scan_fmw.ps1 -SetPort 14028 -Apply     # .bak_<ts> + change, then restart Reports
```

- **Windows specifics:**
  - route `224.0.0.0/4` (`Get-NetRoute`);
  - Windows Firewall: enabled inbound allow rule for the UDP port (a program rule for `rwserver.exe` / `java.exe` may allow it too - WARN only);
  - self-test with `System.Net.Sockets.UdpClient` (skipped while `rwserver.exe` runs);
  - scan: the environment of `DOMAIN_HOME\reports\bin\reports.cmd` (or `.bat`), read once through a small temporary `.cmd` (`call reports.cmd` + `set`), then `oracle_common\jdk\bin\java.exe … DiagServerLocator -findAll` per port with `COMPONENT_CONFIG_PATH` = temp dir;
  - `-Apply` keeps the line ends of every file.
- Parameters: `-OracleHome`, `-DomainHome`, `-OutBase`, `-Ports`, `-Port`, `-Timeout`, `-Listen`, `-NoScan`, `-LogDays`, `-SetPort`, `-Apply`, `-Force`.
- Exit 0 / 1 / 2, log in `out\` next to the script.
- **Tested** 2026-11-27 with pwsh 7.7 on the Linux test host (`reports.sh` instead of `reports.cmd`): the same file list, scan and log result as the bash tool; `-Apply` in a scratch copy (CRLF kept). On Windows Server: open (`reports.cmd` environment, firewall rules, UdpClient).

## fmw_patch_env.ps1

```powershell
cd D:\install\cpu_okt2026
.\fmw_patch_env.ps1                    # show only (a script cannot set variables of its caller)
. .\fmw_patch_env.ps1                  # DOT-SOURCED: sets the variables in this session
. .\fmw_patch_env.ps1 -Apply           # + creates zip\ stage\ stage\logs\ ..\..\backup\cpu_okt2026\, writes patch_env.ps1
. D:\install\cpu_okt2026\patch_env.ps1 # in a 2nd window: the same variables again
```

Each variable is set twice: as an environment variable (`$env:ORACLE_HOME`,
also seen by `opatch.bat` / `cmd.exe` started from this window) and as a
PowerShell variable (`$ORACLE_HOME`). The variables are the same as in the
bash version. `-Base` (default: current directory) and `-Backup` work like
`-b` / `-k` there.

**Windows facts:**
- running WebLogic / Node Manager / Forms / Reports processes;
- the **running Windows services** that must be stopped before OPatch, with their start mode (set them to *Manual* for the patch run);
- `JDK_LINK` as junction or real directory (variant b: make it a junction once with `mklink /J`);
- `BACKUP` on the same drive as `ORACLE_HOME` → WARN.

The glibc / libzrc line of the bash version does not apply on Windows.

Dot-sourcing leaves no helper function and no helper variable in the
session, and the script never calls `exit` when dot-sourced, so the window
stays open.

## mos_patch_download.ps1

```powershell
# getMOSPatch.jar placed here by hand (see ../README.md "Place getMOSPatch on the host")
.\mos_patch_download.ps1 -Csv patches_cpu_reports_14c_oct2026.csv -Dir D:\install\cpu_okt2026\zip -All              # plan only
.\mos_patch_download.ps1 -Csv patches_cpu_reports_14c_oct2026.csv -Dir D:\install\cpu_okt2026\zip -All -Apply       # download
.\mos_patch_download.ps1 -Csv patches_cpu_reports_14c_oct2026.csv -Dir D:\install\cpu_okt2026\zip -Only 28186730,39600348 -Apply
.\mos_patch_download.ps1 ... -Apply -Java D:\Oracle\jdk-21\bin\java.exe -Proxy proxy.pipperr.local:8080
```

| Option | bash | Meaning |
|---|---|---|
| `-Csv` / `-Dir` | `-c` / `-d` | patch list / target directory (one sub-directory per patch) |
| `-Jar` | `-j` | getMOSPatch.jar (default `.\`, `<Dir>\`, script directory) |
| `-User` | `-u` | MOS user (default `$env:MOS_USER`, else asked) |
| `-All`, `-Only`, `-Steps` | `--all`, `--only`, `--steps` | selection as in bash |
| `-Java` | `--java` | full path of `java.exe`: JDK directory + `\bin\java.exe`, e.g. `E:\Java\jdk-21\bin\java.exe` (default `$env:JAVA_HOME`, `java` in `PATH`); a JDK directory is taken with a WARN, a wrong path stops with the expected form |
| `-Proxy` | `--proxy` | `host:port` (default `$env:HTTPS_PROXY`) |
| `-PasswordStdin` | `--password-stdin` | password from stdin, first line |
| `-Apply` | `--apply` | download (default: plan only) |

**The MOS password – [`GetMOSPatchRunner.java`](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/tools/powershell/GetMOSPatchRunner.java).** getMOSPatch reads user and
password only through `System.console()`. On Linux the bash version feeds
them through a pseudo terminal; Windows has no such terminal, and with
redirected streams `System.console()` is null. Passing `MOSPass=` on the
command line would show the password in the process list
(`Win32_Process.CommandLine`). The small Java runner next to the script
solves this:
1. It reads user and password from stdin.
2. It hands them to `getMOSPatch.main()` **inside the same JVM**.
3. The OS command line of the process contains neither of them.

The password is asked once (hidden, `Read-Host -AsSecureString`) for all
patches. In the 2026-11-03 test it was in neither the process list nor the
log.

The runner is started as a single-file source program (`java -cp
getMOSPatch.jar GetMOSPatchRunner.java …`) and needs **Java 11 or newer**,
e.g. the bundled JDK 17 of FMW 14.1.2 or `JDK_HOME` 21. FMW 12c ships JDK 8:
point `-Java` to any JDK 11+. Without one, getMOSPatch is started directly
and asks for user and password itself, once per patch – in the same console
window (`Start-Process -NoNewWindow`, since 2026-11-18.1). Up to 2026-11-17.1
that path piped the output (`| Out-Host`); `System.console()` of getMOSPatch was
then `null` and it stopped with a `NullPointerException` in
`setAuthentication` before asking anything (customer run with Java 8,
2026-11-18; reproduced with a pseudo terminal: pipe → console `null`,
`Start-Process` → console present). A JDK 11+ for Windows is in the patch
storage of a library host: `client/jdk/35702194/p35702194_2100_MSWIN-x86-64.zip`.

**ZIP check:** `GetMOSPatchRunner.java --zipcheck` reads every entry with
`ZipInputStream`, which checks the CRC of each entry like `unzip -t`. Tested
2026-11-03: a ZIP with 4 overwritten bytes is rejected with "invalid entry
CRC". With a Java older than 11 only the ZIP structure is checked (.NET),
which the output says. SHA-256 comes from `Get-FileHash`. Output files as in
bash: `patches_sha256.txt`, `patches_sha256.csv`, `mos_patch_download_<ts>.log`.

**Platform codes for Windows.** The patch lists of our Linux customers use
`226P` (Linux x86-64). On a Windows host the native patches (e.g. Forms / Reports
QPR, OHS, WebGate, JDK) are **`233P` = Microsoft Windows x64 (64-bit)**,
file names `p<nr>_<ver>_MSWIN-x86-64.zip`. Generic patches (SPB, infra
bundles, OPatch, `2000P`) are the same. A Windows CSV therefore needs its
own `platform` / `file_regexp` columns – check the file names on MOS once.
`233P|2000P` tries both platforms in that order.

## Tested – and what is not

Tested 2026-11-16 with PowerShell 7.7.0 on the Linux test host (not on
Windows), `export_forms_reports_conf.ps1` 2026-11-16.1 / `ihw_tools_lib.ps1`
2026-11-16.2:
- all files of the archive equal to the bash export of the same domain
  (only the order of a few sorted lists differs); the environment analysis
  gives the same report for both;
- a Windows export simulated from it (drive paths, CRLF in `raw/`, registry
  values, UNC and blank paths) runs through the Windows branch of the
  environment analysis (section 13.4, Windows findings);
- the masking now works line by line like `sed` (before, a value could run
  over the line end and mask the next line too - also in the collector).

Tested 2026-11-16 with PowerShell 7.7.0 on the Linux test host (not on
Windows), `collect_fmw_env.ps1` 2026-11-16.3 / `ihw_tools_lib.ps1`:
- encryption both ways against openssl (also with umlauts in the
  passphrase), the manual PBKDF2 of .NET 4.6.2 equal to the built-in one;
- web tier find / flatten / routes / settings and the certificate lines
  identical to the bash functions; load profile files identical (except
  `host_sar.csv` – no sar);
- both analyses read the collection (patch analysis, environment analysis
  with the bash export).

Tested 2026-11-03 with PowerShell 7.4.6 on the Linux test host (not on
Windows):
- all scripts parse without errors and use only ASCII and 5.1-compatible
  syntax;
- [`mos_patch_download.ps1`](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/tools/powershell/mos_patch_download.ps1):
  - the plan for `Reports14_linux_manual_install/patches_cpu_reports_14c_oct2026.csv` is identical to the bash version (18 patches);
  - `-Apply -Only 28186730,39100536`: real MOS download through the runner (Java 21), CRC and SHA-256 OK, SHA-256 equal to the CSV;
  - the password was never in `ps` and never in the log;
- [`fmw_patch_env.ps1`](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/tools/powershell/fmw_patch_env.ps1):
  - dot-sourced with `-Apply`, it gives the same values as the bash version;
  - `patch_env.ps1` is written and the backup path is derived from `…\install\<name>`;
  - no leftovers in the session;
- [`collect_fmw_env.ps1`](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/tools/powershell/collect_fmw_env.ps1):
  - Java, OPatch, inventory, domain, Forms / Reports configuration, processes, Oracle Net and logs ran on the 14.1.2 test host;
  - the masking is identical to bash;
  - no `{AES}` value and no known password in the output.

**Not tested** because no Windows host was available:
- the Windows-only parts: CIM (`Win32_*`), registry (`KEY_*` of the export), services, firewall, event log, IIS / `iisproxy.ini`, ACLs (fonts, source directories), UNC paths;
- Nginx on Windows (NSSM / WinSW / task detection, ACL), the Windows Update Agent search;
- `opatch.bat` started through `cmd.exe`;
- `Read-Host -AsSecureString`;
- junction detection;
- Windows PowerShell 5.1 itself.

The first run at the customer is the real test. Look at `00_summary.txt`
and the console for red error lines. The German cookbook
[Start_beim_Kunden_Windows_Kochbuch_de.txt](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/Start_beim_Kunden_Windows_Kochbuch_de.txt)
(also in `doc\` of the Windows ZIP) is the procedure for that first run,
with the test points to write down (services, junctions, how Windows logs a
`frmweb` crash, ORDS service).

Review 2026-11-27 of the whole Windows part (all eight scripts with pwsh 7.7
on the Linux test host, each against the result of the bash tool):
- static check of every `.ps1` with the PowerShell parser (AST): no PS 7-only
  syntax (`??`, `?.`, ternary, `&&`), no `Join-Path` with more than two parts,
  no `-AsByteStream` / `utf8NoBOM`, no `$IsWindows`, no assignment to an
  automatic variable (`$home`, `$pid` …), ASCII only;
- **fixed:** without `ORACLE_HOME` in the environment (the normal case on a
  customer host) `Join-Path ""` threw and skipped the whole home search -
  `java_check_fmw.ps1` stopped with "ORACLE_HOME not found"; every
  `Join-Path` on a possibly empty value is guarded now, `ihwt-jp` returns ""
  for an empty first part;
- **fixed:** the key derivation of the encryption on .NET before 4.7.2
  (Windows Server 2016 ships 4.6.2) ran 200 000 rounds in PowerShell (about
  a minute, twice per run) - now a small C# routine through `Add-Type`
  (0.4 s, equal to the .NET result), the PowerShell loop only when
  `Add-Type` is blocked;
- **fixed:** `java_check_fmw.ps1` reads `@REM` lines of `.cmd` files as
  comments and strips the `\??\` prefix of a junction target (PS 5.1);
- encryption both ways against openssl again; the Windows ZIP holds every
  script with its version (`fmw_patch_env.ps1` version now readable).
