---
title: "Nginx on Windows – Service with NSSM, Log Rotation, Layout"
description: "Operating Nginx on Windows in front of WebLogic: directory layout with a link, autostart as a service with NSSM, where the service parameters are stored, why the log files need a rotation job and under which account it has to run."
---

# Nginx on Windows – service with NSSM, log rotation, layout

Nginx for Windows is a zip file. It has no installer, no service, no log
rotation and no update mechanism. What the operating system does for the Linux
package has to be set up by hand here. This page describes that part: where
the files go, how Nginx starts after a reboot, and who rotates the log files.

Not on this page, because they are in
[nginx_architecture.md](nginx_architecture.md): the comparison with Linux
(section 3), the update steps (section 4) and the security advisories
(section 5).

**How to read the markers.** Every statement that is not plain Nginx
configuration carries one of the markers of this folder ([README.md](README.md)):

| Marker | Meaning on this page |
|---|---|
| **confirmed (live)** | seen on a Windows host, with the date |
| **documented** | the named source says it itself |
| **assumption** | our conclusion, or known behaviour we did not test |
| **open** | not known yet, with what is needed to close it |

**Where the live facts come from.** This library has no Windows test host of
its own. The live facts come from three Windows Server hosts of two customers
that run Oracle Forms & Reports 12.2.1.19 behind Nginx. They were read with
the *collector*: `collect_fmw_env.ps1`, a read-only script of this library
that writes the state of a host into text files
([tools/powershell/README.md](../70-Customer-Projects/tools/powershell/README.md)).
The collections are of 2026-12-03 (one host) and 2026-12-06 (two hosts).

---

## 1. Layout – a versioned directory and a link

```
 C:\srv\
   nginx            link  ->  nginx-1.30.8        the service points HERE
   nginx-1.30.8\    conf\  logs\  temp\  html\  nginx.exe
   nginx-1.28.2\    the previous version, kept as the way back
   cert\            certificates and keys          outside the Nginx directory
   logs\nginx\      access.log, error.log          outside, see below (option)
   <web root>\      own static pages               outside the Nginx directory
```

- **The service and every job use the link**, never the versioned directory.
  An update then is: unpack the new version next to the old one, copy `conf\`,
  test, switch the link
  ([nginx_architecture.md §4](nginx_architecture.md#4-patching)). No service
  parameter and no scheduled task has to be changed.
- **Certificates and the web root live outside.** What is inside the Nginx
  directory has to be copied at every update.
- **The log files can live outside, too.** Without a directive Nginx writes to
  `logs\` of the version directory, and every update starts a new, empty one.
  With `error_log C:/srv/logs/nginx/error.log;` at the top of `nginx.conf` and
  `access_log C:/srv/logs/nginx/access.log;` in the `http` block they stay in
  one place. Create the directory before, the service account needs write
  rights on it. `logs\` stays for `nginx.pid`. The rotation then needs
  `-LogDir C:\srv\logs\nginx`. **Confirmed (live)** 2026-12-14, Windows
  Server 2022, Nginx 1.30.9 as LocalSystem.
- **Remove a link with `cmd /c rmdir <link>` only.** `Remove-Item -Recurse` on
  a link is reported to delete the content of the target in Windows
  PowerShell 5.1 (**assumption**: known behaviour, not tested by us and no
  source opened for it).
- **State of the three hosts** (**confirmed (live)**): two start Nginx from
  the versioned directory (`C:\srv\nginx-1.28.2\nginx.exe`, 2026-12-06). On
  the third the update to 1.30.8 moved the service to the link
  (`C:\srv\nginx\nginx.exe`, 2026-12-03). For the two others the move is
  planned with their next Nginx update.

## 2. Autostart – Nginx as a service with NSSM

Nginx for Windows "runs as a standard console application (not a service)"
(**documented**, nginx.org "nginx for Windows"; the same page lists "Running
as a service" under possible future enhancements). `start nginx` in a console
therefore does not survive a reboot. A **service wrapper** closes the gap: it
registers a Windows service and starts `nginx.exe` as its child process.

**NSSM** (the "Non-Sucking Service Manager") is the wrapper on all three
hosts (**confirmed (live)**). What nssm.cc says about it (**documented**,
pages "download" and "usage", read 2026-12-07):

- It is public domain. There is one `nssm.exe` per architecture
  (`win64\nssm.exe`) and no installation.
- The latest release is **2.24 of 2014-08-31**. A pre-release 2.24-101 of
  2017-04-26 is recommended there for Windows 10 Creators Update and newer.

What follows from that:

- No newer build is offered on the download page. We conclude that the tool
  is no longer developed (**assumption**: the page does not say so).
- **Known security problems: none in NSSM itself, four in products that
  ship it.** The keyword search "nssm" in the NVD (the US National
  Vulnerability Database) returned 9 entries on 2026-12-07 (**documented**).
  Five are about other things (three Firefox functions whose name contains
  the letters, two an IBM hardware module). Four name `nssm.exe`, and all
  four describe the same mistake of an installer, not a defect of NSSM:

  | CVE | Product | CVSS (who rated) |
  |---|---|---|
  | CVE-2016-8742 | Apache CouchDB 2.0.0, Windows installer | 7.8, v3.0 (NVD) |
  | CVE-2016-20033 | Wowza Streaming Engine 4.5.0 | 8.5, v4.0 (VulnCheck) |
  | CVE-2024-51448 | IBM Robotic Process Automation | 6.7, v3.1 (IBM) |
  | CVE-2025-41686 | Phoenix Contact Device and Update Management before 2025.3.1 | 7.8, v3.1 (CERT@VDE) |

  What can happen: a user who is already logged on to the server with low
  rights may write to `nssm.exe` or its directory, replaces the file, and at
  the next start of the service his program runs with the rights of the
  service. The precondition is a local logon and write rights on the file.
  It is not reachable from the network.
- **What that means for an Nginx service.** The same mistake is possible
  with a hand-made installation: a directory created below `C:\` often
  inherits write rights for all users (**assumption**: depends on how the
  directory was created). Then `nssm.exe`, `nginx.exe` and the
  configuration can all be replaced, and with a service that runs as
  `LocalSystem` the gain is the whole machine. Check on a host:

  ```powershell
  icacls C:\srv\nssm-2.24\win64\nssm.exe

  icacls C:\srv\nginx
  ```

  Expected: write rights (`F`, `M` or `W`) only for `SYSTEM`,
  `Administrators` and the service account. An entry such as
  `BUILTIN\Users:(M)` or `Authenticated Users:(M)` is the finding. The fix
  is to remove that entry (`icacls <path> /remove:g "<group>"`, after
  `icacls <path> /save <file>` as the way back). Not run by us on Windows.
  For the Nginx directory the collector reads who may write (block "Nginx
  patch facts"): on all three hosts only administrators, `SYSTEM` and a
  named service or domain account, no group of ordinary users
  (**confirmed (live)** 2026-12-03 / 2026-12-06).
  For `nssm.exe` and its directory the collector reads it since version
  2026-12-07.5. That version has not run on the three hosts yet, so their
  state is **open**.
- A wrapper with current releases is WinSW (one exe and an XML file next to
  it; latest release 2.14.2 of 2026-11-29, **documented**, GitHub release
  list). We have not used it. The collector recognises both wrappers.

### Setting it up

The dialog way is described step by step, with a screenshot, in the wiki
article
[Oracle Reports / APEX / ORDS / Tomcat 9 / Nginx auf Windows Server, section nginx, "Auto Start einrichten"](https://www.pipperr.de/dokuwiki/doku.php?id=prog:oracle_apex_nginx_tomcat_ords_install_windows_server#nginx)
(German, last changed 2026-03-06): `nssm install nginx`, then the path of
`nginx.exe`, the Nginx directory, "Install service".

The same without a dialog, in an elevated PowerShell. The single commands are
**documented** (nssm.cc "usage"). As a block they have **not** been run by us
on a host.

1. Create the link, if it does not exist yet:

   ```powershell
   cmd /c mklink /D C:\srv\nginx C:\srv\nginx-1.30.8
   ```

2. Test the configuration through the link. Expected: `test is successful`.

   ```powershell
   Set-Location C:\srv\nginx

   .\nginx.exe -t
   ```

3. Register the service and set its working directory:

   ```powershell
   $NSSM = "C:\srv\nssm-2.24\win64\nssm.exe"

   & $NSSM install nginx C:\srv\nginx\nginx.exe

   & $NSSM set nginx AppDirectory C:\srv\nginx

   & $NSSM set nginx Start SERVICE_AUTO_START
   ```

4. Set the account, if the service is not to run as `LocalSystem`: Services
   console (`services.msc`), service `nginx`, tab "Log On". The dialog asks
   for the password. `nssm set nginx ObjectName <account> <password>` does the
   same, but the password is then on the command line and in the history of
   the shell, so do not use it in a script.
5. Start and check:

   ```powershell
   Start-Service nginx

   Get-Service nginx

   & $NSSM get nginx Application

   Get-NetTCPConnection -LocalPort 443 -State Listen
   ```

   Expected: status `Running`, the path through the link, one listener on 443.
   If the service does not start, the reason is in `logs\error.log` or in the
   Windows event log (**documented**, nginx.org).

**The way back:** `Stop-Service nginx`, then `& $NSSM remove nginx confirm`.
This removes the service only. The Nginx directory, the configuration and the
logs stay.

### Where the values are stored

Seen in the registry of one of the hosts (**confirmed (live)** 2026-12-03);
the meaning of the values is **documented** (nssm.cc "usage").

| What | Where |
|---|---|
| the service itself | `HKLM\SYSTEM\CurrentControlSet\Services\<service>`: `ImagePath` = `nssm.exe`, `Start`, `ObjectName` (the account) |
| what NSSM starts | `…\Services\<service>\Parameters`: `Application` (the program), `AppDirectory` (working directory = Nginx directory), `AppParameters` |
| behaviour | `…\Parameters\AppExit` (preset: restart the program when it ends), `AppStdout` / `AppStderr` (redirection of the console output), `AppRotateFiles` / `AppRotateSeconds` / `AppRotateBytes` (rotation of **these two files only**), `AppEnvironmentExtra` |

- **The trap.** `Get-CimInstance Win32_Service` shows `PathName =
  …\nssm.exe` for such a service (**confirmed (live)** 2026-12-03). A search
  for "nginx" in the service paths finds nothing. The program is only in
  `Parameters\Application`. Read it with
  `Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\nginx\Parameters'`
  or `nssm get nginx Application`.
- **Changing it.** Stop the service first, then
  `nssm set nginx Application C:\srv\nginx\nginx.exe` and
  `nssm set nginx AppDirectory C:\srv\nginx`, then start it. Check with
  `nssm get nginx Application`. The way back is the same two commands with
  the old path. With the link in place this change is needed once.
- **Stopping.** `Stop-Service nginx`. NSSM ends the program it started: first
  a Control-C event, then `WM_CLOSE` to its windows, at last
  `TerminateProcess()`. The wait times are the values `AppStopMethod*`
  (**documented**). `nginx.exe -s stop` and `-s reload` by hand work only for
  the account that runs Nginx (section 3).
- **Account.** A service runs as `LocalSystem` unless another account is set
  (nssm.cc lists `ObjectName LocalSystem` among the preset values,
  **documented**). That is more than a reverse proxy needs. An own account
  needs read rights on the Nginx directory and the certificates, write rights
  on `logs\` and `temp\`, and the right "Log on as a service"
  (**assumption**: derived from what Nginx reads and writes, not tested with
  a minimal account). Of the three hosts two run Nginx as `LocalSystem` and
  one under a domain account (**confirmed (live)** 2026-12-03 / 2026-12-06).
- **Restart after a crash.** NSSM restarts the *program* (`AppExit`,
  **documented**). Whether Windows restarts the *service* when NSSM itself
  ends is set on the "Recovery" tab of the service. `sc.exe qfailure nginx`
  shows it. The state on the three hosts is **open**: the collector reads it
  only since version 2026-12-07.3 (the date and counter in the header of each
  script), and that version has not run there yet.

## 3. Log files – nobody rotates them

A rotation job is needed on Windows. Three facts lead to that:

- Nginx does not rotate `access.log` and `error.log` itself. It writes into
  the files it has open and opens them again when it is told to
  (**documented**, nginx.org "Controlling nginx").
- On Linux the operating system package brings `/etc/logrotate.d/nginx`, and
  a timer runs it (**confirmed (live)** on the Linux test host of this
  library, 2026-12-07). Windows has no counterpart.
- NSSM can rotate, but only the two files of its own redirection (`AppStdout`
  / `AppStderr`), not the files Nginx writes (**documented**, nssm.cc
  "usage").

Without a job the files grow until the volume is full. Each of the three
hosts has one volume `C:` of 99 GB for Windows, the Oracle software and the
logs, with 11, 20 and 35 GB free (**confirmed (live)** 2026-12-03 /
2026-12-06). A full `C:` therefore also stops WebLogic and the Forms sessions.

How large the Nginx logs are on these hosts, and whether a rotation job
exists there, is **open**. The collector reads both only since version
2026-12-07.3. Until it has run, two commands answer it on a host (taken from
the customer step lists, **not** run by us on Windows):

```powershell
Get-ChildItem C:\srv\nginx\logs | Sort-Object Length -Descending | Select-Object Name, Length, LastWriteTime

Get-ScheduledTask | Where-Object { "$($_.Actions.Execute) $($_.Actions.Arguments)" -match 'nginx' }
```

One large `access.log` with an old creation date and no task in the second
output means: nothing rotates.

### How a rotation works

1. Rename the log files. Nginx keeps writing into the renamed file, because
   it holds the file open.
2. Tell Nginx to open its log files again. Nginx creates new files under the
   old names and releases the renamed ones.
3. Pack or move the renamed files.

nginx.org describes this order for Unix, with the signal `USR1`
(**documented**, "Controlling nginx"). On Windows the signal is
`nginx.exe -s reopen` (**documented**, "nginx for Windows"). That renaming an
open log file works on Windows is taken from the script in the wiki article
(**documented** there; not yet repeated by us on a Windows host).

### The account trap

On Windows a rotation job under a different account than Nginx fails with

```
OpenEvent("Global\ngx_reopen_<pid>") failed (5: Access is denied)
```

(**documented**, wiki article, section "Log Files rotieren"). The message
names an event object of the running Nginx process. We conclude that only the
account that runs Nginx may open it (**assumption**: the wiki article states
the rule "run the job under the same user as Nginx", not the mechanism).

What happens in that case: the files are already renamed, Nginx keeps writing
into the renamed file, and no new `access.log` appears. The rotation job
therefore runs under the account of the service. For a service that runs as
`LocalSystem` this is a task that runs as `SYSTEM`.

**Repair after such a run:** start `nginx.exe -s reopen` once under the right
account, or restart the service. Nginx then creates the missing files. The
renamed file keeps its content.

### The tool: `rotate_logs_nginx.ps1`

[`70-Customer-Projects/tools/powershell/rotate_logs_nginx.ps1`](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/tools/powershell/rotate_logs_nginx.ps1)
is the reworked script of the wiki article. It is part of the *customer tools
zip*, the package of read-only scripts of this library that is copied to a
customer host
([tools/README.md](../70-Customer-Projects/tools/README.md)). What it does,
in this order:

1. It finds the Nginx directory from the service (`AppDirectory`) and follows
   the link. No version number is in the call.
2. It checks: the log directory exists, Nginx runs, and the session has the
   **same account as the Nginx master process**. With another account and
   `-Apply` it stops before it renames anything.
3. It renames every `*.log` that has content to
   `<name>-<yyyyMMdd_HHmmss>.log` and calls `nginx -s reopen`.
4. It waits up to 120 seconds until Nginx has released the renamed files and
   packs them into `nginx-logs-<stamp>.zip`. A plain file is deleted only
   when it is in the closed zip.
5. It deletes rotated files and zips older than `-RetentionDays` (default
   180).

**Without `-Apply` it changes nothing.** It then shows what it would rotate
and delete.

```powershell
& C:\tools\fmw_tools\tools\rotate_logs_nginx.ps1                       # plan only

& C:\tools\fmw_tools\tools\rotate_logs_nginx.ps1 -RetentionDays 180 -Apply
```

Exit code 0 = done or nothing to do, 1 = warnings, 2 = failed.

**What has been tested, and what not.** Tested with PowerShell 7 on Linux
against sample files and a stand-in for the reopen signal: plan, rename,
pack, retention, second run on the same day. The Windows parts (service
parameters, account comparison, real `nginx -s reopen`) ran for the first time
on 2026-12-14, see "The log of the tool" below. **Open:** retention and a
large log file on Windows. Start on a new server without `-Apply`.

**Known limits:**

- A renamed file that could not be packed (still open after 120 seconds)
  stays as a plain file. Later runs do not pack it. They delete it when it is
  older than the retention.
- When the account of the Nginx process cannot be read, the tool warns and
  goes on. The reopen signal can then still fail as described above.

### The job

A scheduled task, weekly or daily, **under the account of the Nginx service**.
The commands are standard PowerShell cmdlets. As a block they have **not**
been run by us on Windows.

1. Run the tool once by hand without `-Apply` and read the plan.
2. Register the task. Example for a service that runs as `LocalSystem`:

   ```powershell
   $A = New-ScheduledTaskAction -Execute "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -Argument '-NoProfile -ExecutionPolicy Bypass -File C:\tools\fmw_tools\tools\rotate_logs_nginx.ps1 -RetentionDays 180 -Apply' -WorkingDirectory C:\tools\fmw_tools\tools

   $T = New-ScheduledTaskTrigger -Weekly -DaysOfWeek Sunday -At 03:00

   $P = New-ScheduledTaskPrincipal -UserId "SYSTEM" -LogonType ServiceAccount -RunLevel Highest

   Register-ScheduledTask -TaskName "nginx log rotation" -Action $A -Trigger $T -Principal $P
   ```

   For a service under a named account, create the task in the Task Scheduler
   console with "Run whether user is logged on or not". The dialog asks for
   the password, so it does not appear on a command line.
3. Start it once and check:

   ```powershell
   Start-ScheduledTask -TaskName "nginx log rotation"

   Get-ScheduledTaskInfo -TaskName "nginx log rotation"

   Get-ChildItem C:\srv\nginx\logs
   ```

   Expected: `LastTaskResult` 0, a new `nginx-logs-<stamp>.zip`, and small,
   fresh `access.log` and `error.log`.

**The log of the tool:** with `-Apply` every run appends its output to
`rotate_logs_nginx.txt` in the log directory (since 2026-12-14.2, the last
2000 lines are kept). The ending is `.txt`, so the file is not rotated itself.

**Confirmed (live)** 2026-12-14, Windows Server 2022, Nginx 1.30.9 as
LocalSystem: the scheduled task as SYSTEM rotated the access log, Nginx took the
"reopen" signal, and the zip was written. The log was small, so a large one
is still **open**.

**The way back:** `Unregister-ScheduledTask -TaskName "nginx log rotation"`.
Zips that were already written stay. A missing `access.log` after a failed
run is repaired as described under "The account trap".

Further points:

- **After an update** the new version directory starts with an empty `logs\`.
  The logs up to the switch stay in the old directory. The task follows the
  link and needs no change. Save the old `logs\` before the old directory is
  deleted, because the tool only sees the directory behind the link.
- **Retention deletes.** Zips older than `-RetentionDays` are gone. How long
  the logs have to be kept is a decision of the customer (audit, data
  protection: the access log holds client addresses).
- `access_log off;` in locations nobody evaluates (health checks, static
  icons) keeps the file small.

## 4. Update, hardening, checks

| Topic | Where |
|---|---|
| Update (side by side, test with the new binary, switch the link, way back) | [nginx_architecture.md §4](nginx_architecture.md#4-patching) |
| Which version is safe, which directive makes an advisory relevant | [nginx_architecture.md §5](nginx_architecture.md#5-security) |
| Service account, rights, no second copy, `server_tokens off` | [nginx_architecture.md §5.3](nginx_architecture.md#53-windows-extras) |

**What the collector reads.** `collect_fmw_env.ps1` writes the web server
facts into the file `61_webserver.txt` of its output directory. The blocks
that belong to this page:

| Block | Content | Since |
|---|---|---|
| Nginx patch facts | version, OpenSSL, date of the binary, who may write the directory | earlier versions |
| Nginx feature directives | which directives are set that make an advisory relevant | 2026-12-07.2 |
| Nginx service parameters | wrapper and its version, `Application`, `AppDirectory`, `AppParameters`, redirection of the console output, account, start mode, recovery, "points to a link". Values of environment variables are not printed. Since 2026-12-07.5 also who may write the wrapper program and its directory. | 2026-12-07.3 |
| Nginx log files | size per log directory, live logs, rotated files, scheduled tasks with nginx in the action and whether they run under the service account. One summary line: `rotation;task`, `rotation;rotated files only` or `rotation;none`. Since 2026-12-07.7 also the error log of the last 14 days: lines per level (`errors;...`) and the ten most frequent messages as patterns (`errtop;...`), without client address, request and file names. Not yet run on Windows | 2026-12-07.3 |

The two blocks of 2026-12-07.3 and the addition of 2026-12-07.5 have been run
with PowerShell 7 on Linux only, where the service block is empty. Their
first run on Windows is **open**.

On Linux the bash collector `collect_fmw_env.sh` reports in the same block
the logrotate configuration and whether a timer runs it
([04-root_nginx.md](../09-Install/docs/04-root_nginx.md)).

**What a report makes of it.** The collections are evaluated into a patch
report per host. The scripts for that are not part of this repository. The
report words these points as follows (WARN, HINT and INFO are the severities of the report, in
this order):

- HINT: the service starts from a versioned directory.
- HINT: the service runs as `LocalSystem`.
- HINT: no log rotation found. WARN instead when one live log file is larger
  than 1 GB.
- WARN: a rotation task runs under another account than the service.
- WARN: the wrapper program or the Nginx directory is writable for users who
  are not administrators.

## 5. Sources

All links were opened on 2026-12-07 and the quoted statements read there.

- nginx.org, "nginx for Windows" (console application, beta status, `-s reopen`): <https://nginx.org/en/docs/windows.html>
- nginx.org, "Controlling nginx", section "Rotating Log-files": <https://nginx.org/en/docs/control.html>
- nssm.cc, download and release dates: <https://nssm.cc/download>
- nssm.cc, usage (parameters, registry, stop methods): <https://nssm.cc/usage>
- NVD, keyword search "nssm" (9 entries on 2026-12-07): <https://services.nvd.nist.gov/rest/json/cves/2.0?keywordSearch=nssm>
- CVE-2025-41686, record of cve.org: <https://www.cve.org/CVERecord?id=CVE-2025-41686>, advisory of CERT@VDE (VDE-2025-063): <https://certvde.com/de/advisories/VDE-2025-063>
- WinSW, release list: <https://github.com/winsw/winsw/releases>
- Wiki article (German, last changed 2026-03-06), Oracle Reports / APEX / ORDS / Tomcat 9 with Java 21 / Nginx on Windows Server, sections "Auto Start einrichten" and "Log Files rotieren":
  <https://www.pipperr.de/dokuwiki/doku.php?id=prog:oracle_apex_nginx_tomcat_ords_install_windows_server#nginx>

**Related documents in this repository**

- [nginx_architecture.md](nginx_architecture.md): role, Linux vs Windows, patching, advisories
- [`70-Customer-Projects/tools/powershell/README.md`](../70-Customer-Projects/tools/powershell/README.md): the Windows tools
- [ords_architecture.md](ords_architecture.md): ORDS / APEX behind the same Nginx

## 6. Open points

| Point | What closes it |
|---|---|
| Size of the Nginx logs and rotation job on the three hosts | collector 2026-12-07.3 or the two commands in section 3 |
| Recovery setting of the service on the three hosts | `sc.exe qfailure nginx` or collector 2026-12-07.3 |
| Who may write `nssm.exe` and its directory on the three hosts | collector 2026-12-07.5 or the two `icacls` commands in section 2 |
| `Remove-Item -Recurse` on a link in Windows PowerShell 5.1 | test on a scratch directory, or a Microsoft source |
| Rights an own service account needs at minimum | test with a new account on a test host |
| The setup block and the task block as a whole | run them once on a Windows host |
