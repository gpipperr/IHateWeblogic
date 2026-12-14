---
nav_title: "02 nginx update (Windows)"
title: "Step 02 on Windows: nginx update to 1.30.8 with a link"
description: "How the nginx zip in front of a Windows Forms & Reports 12.2.1.19 server is renewed to 1.30.8: unpack beside the old version, test the copied configuration, switch a link, set up log rotation, and go back."
permalink: /70-Customer-Projects/FormsReports12_patch_cspu_2026-11/windows/02-nginx_update_link_windows/
---

# Step 02 on Windows: nginx update to 1.30.8 with a link

On Windows the nginx version is the patch level. The zip from nginx.org has
OpenSSL built into `nginx.exe`, no installer and no update mechanism, so
nobody patches it unless an administrator unpacks a new zip. This page is
step 02 of the Windows blueprint for the CSPU November 2026 (order: 01 Java,
02 nginx, 03 ORDS + APEX, 04 Tomcat, 05 Forms & Reports patch). It renews
nginx to **1.30.8**, moves the NSSM service to a link `C:\srv\nginx` so that
the next update is one link switch, and sets up the log rotation that was
missing on both hosts.

The commands are in the German cookbook beside this page:
[02-nginx_Update_1.30.8_Link_Dez2026_Windows_Kochbuch_de.txt](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/FormsReports12_patch_cspu_2026-11/windows/02-nginx_Update_1.30.8_Link_Dez2026_Windows_Kochbuch_de.txt).
How nginx runs on Windows in general (NSSM, registry values, the account
trap of the rotation) is on [nginx_windows.md](../../../80-FMW-Architecture/nginx_windows.md);
release lines, minimum versions and the advisories are on
[nginx_architecture.md](../../../80-FMW-Architecture/nginx_architecture.md#4-patching).
This page does not repeat them.

**Scope.** Windows Server 2022 / 2025, nginx for Windows as a reverse proxy
for `/forms/`, `/reports/`, `/ords/`, `/em` and `/console`, service wrapper
NSSM 2.24. The Linux analysis ([../linux/README.md](../linux/README.md)) has
no nginx step: on Linux nginx is an OS package and the OS advisories decide
([nginx_architecture.md §3](../../../80-FMW-Architecture/nginx_architecture.md#3-linux-and-windows--two-different-products-to-operate)).

## 1. What changes

| Item | Before | After |
|---|---|---|
| `nginx.exe` | 1.28.2 (OpenSSL 3.5.4) or 1.30.x below 1.30.8 | 1.30.8 (OpenSSL 3.5.9) |
| Directory | `C:\srv\nginx-1.28.2` | `C:\srv\nginx-1.30.8`, old directory kept until acceptance |
| Link | none, or pointing to the old version | `C:\srv\nginx` -> `C:\srv\nginx-1.30.8` (`mklink /D`) |
| NSSM `Application` / `AppDirectory` | `C:\srv\nginx-1.28.2\nginx.exe` / `C:\srv\nginx-1.28.2` | `C:\srv\nginx\nginx.exe` / `C:\srv\nginx` (changed once) |
| Log files | `logs\` of the version directory | `C:\srv\logs\nginx`, the same place after every update |
| Log rotation | none | weekly scheduled task with `rotate_logs_nginx.ps1`, under the account of the service |
| Outage | | about one minute for everything behind nginx, at the switch |

**Use 1.30.9 now.** It is of 2026-12-09 and closes six more CVEs, one in TLS 1.3.
The cookbook keeps the version of its runs; set `$NGX_VER = "1.30.9"` in step 0.
SHA-256 of `nginx-1.30.9.zip` (PGP signature checked 2026-12-14):
`db2abd0f1a9fcee92a07ecaeb929a721fe40efe1171ea8cecb3317297791559a`, of its
`nginx.exe`: `74889462ac1791524003f914dcc1a21c6aa257f32879417d556723a100ed0d01`.
**Confirmed (live)** 2026-12-14 on Windows Server 2022, 1.28.0 to 1.30.9.

Why 1.30.8: the 1.28 line gets no fixes any more, and the rule list of the
patch report counted 32 open nginx.org advisories for 1.28.2 on 2026-12-07. Which of them
apply depends on the directives; with `http2 on` the two HTTP/2 CVEs rated
critical (CVE-2026-123007, CVE-2026-123633, fixed in 1.30.7) apply
(**documented**, [nginx_architecture.md §5.1](../../../80-FMW-Architecture/nginx_architecture.md#5-security),
where the rating, its scale and what can happen are given).

## 2. Facts from the two runs

Run A (Windows Server 2022, 2026-12-02): the customer's administrator renewed
nginx 1.30.4 to 1.30.8 himself; we checked the result on 2026-12-03. Run B
(Windows Server 2025, 2026-12-08): only the first step of the cookbook (state
before) ran on the test host, with logs. The switch itself is not documented
on either host with this cookbook.

| Fact | Evidence |
|---|---|
| After the update the NSSM service points to `C:\srv\nginx\nginx.exe`, `AppDirectory` `C:\srv\nginx`, the link is a symbolic link to `nginx-1.30.8`, the old `nginx-1.30.4` stays beside it | **confirmed (live, run A)** |
| `nginx -V` of 1.30.8: built with OpenSSL 3.5.9 | **confirmed (live, run A)** |
| SHA-256 of `nginx.exe` from `nginx-1.30.8.zip`: `4114597A00814C144DE174F7D2A586A0233E9BDA53C5D39CC7A19C26438B5FAD` | **confirmed (live, run A)** 2026-12-03 |
| Service account `LocalSystem` | **confirmed (live, run A)**; run B production host also `LocalSystem` (collector 2026-12-07) |
| Service account a domain account | **confirmed (live, run B)** test host |
| `Win32_Service.PathName` shows only `nssm.exe`; the program is in `HKLM\...\Services\nginx\Parameters\Application` | **confirmed (live, run A and B)** |
| Run B before the update: `Application C:\srv\nginx-1.28.2\nginx.exe`, `AppDirectory C:\srv\nginx-1.28.2`, `AppParameters` empty | **confirmed (live, run B)** |
| Run B: `access.log` 40.9 MB, `error.log` 12.9 MB, no rotation, no scheduled task | **confirmed (live, run B)** |
| Run B: the end of `error.log` is almost only `CreateFile() "C:/srv/<webroot>/<name>" failed (2: The system cannot find the file specified)` for names like `wp-login.php`, `whois.cgi`, `trace.axd`, all from one internal address, request strings with the marker of a vulnerability scanner (Nessus) | **confirmed (live, run B)** |
| Run B: `LastWriteTime` of the open `error.log` was 2026-12-07 13:44, while the file had lines up to 2026-12-08 08:55 | **confirmed (live, run B)**; the reason (Windows does not update the time stamp of an open file on every write) is an **assumption** |
| A version check with an empty variable reported "update needed: True" | **confirmed (live, run A)**; the cookbook checks for empty first |
| Certificates and the web root lie outside the nginx directory, `include mime.types` is relative, no fixed version path in `nginx.conf` | **confirmed (live, run A and B)** |
| `nginx.org` publishes no checksum file, only a PGP signature `.asc` | **documented** ([nginx_architecture.md §4](../../../80-FMW-Architecture/nginx_architecture.md#4-patching)) |
| The rotation task must run under the account of the nginx service, else `OpenEvent("Global\ngx_reopen_<pid>") failed (5: Access is denied)` | **documented** ([nginx_windows.md §3](../../../80-FMW-Architecture/nginx_windows.md#3-log-files--nobody-rotates-them)) |
| `rotate_logs_nginx.ps1` (use 2026-12-14.3 or newer, older versions see 0 bytes for open logs and rotate nothing): finds the directory from NSSM `AppDirectory`, follows the link, stops with `-Apply` when the session account differs from the nginx master process | **confirmed (code)**, `70-Customer-Projects/tools/powershell/rotate_logs_nginx.ps1` |
| `rotate_logs_nginx.ps1` on a Windows host, as a weekly task under `SYSTEM` | **confirmed (live)** 2026-12-14 on another Windows Server 2022 host, started by hand |

## 3. Procedure

The numbers are the steps of the cookbook. Everything up to step 5 leaves the
running nginx untouched.

0. **Variables** in every new window: version, link, new directory, NSSM,
   work directory `E:\oracle\patch\cspu_nov2026\` with `zip\nginx\` and
   `stage\logs\`, tools in `C:\tools\fmw_tools\tools`, the URL of the host.
   Values from step 1 that later steps need are read back from files under
   `stage\logs\`.
1. **State and decision.** Service and account, NSSM parameters into a log
   file, running version (with the empty check), whether the new directory
   name is free, the layout case, the contents of the old directory, paths
   and `http2` in `nginx.conf`, status codes of `/forms/frmservlet`,
   `/reports/rwservlet`, `/ords/` and the HTTP redirect as reference, log
   sizes and the end of `error.log`. The layout case decides step 6:

   | NSSM `Application` | `C:\srv\nginx` is | Case | What step 6 does |
   |---|---|---|---|
   | `C:\srv\nginx-<v>\nginx.exe` | missing | B (run B) | create the link, set NSSM to the link once |
   | `C:\srv\nginx\nginx.exe` | a link | A (run A) | switch the link only |
   | `C:\srv\nginx\nginx.exe` | a real directory | C | rename it to `nginx-<old>`, create the link |

   Already on 1.30.8 or newer: continue with step 9.
2. **Get the zip.** On a workstation with internet: `nginx-1.30.8.zip` and
   `nginx-1.30.8.zip.asc` from nginx.org, `gpg --verify` with the nginx
   signing keys, then note `Get-FileHash` of the zip. On the server compare
   the hash of the copy. The signature is the primary check; the hash only
   proves that the copy equals the verified file.
3. **Unpack beside the old version** with `tar.exe -xf ... -C C:\srv`, check
   the exit code, `nginx -v`, `nginx -V` (OpenSSL), and the hash of
   `nginx.exe` against the value of run A. For a newer 1.30.x that value does
   not apply, the signature counts.
4. **Take over the configuration.** Rename the delivered `conf\` to
   `conf_default`, copy the old `conf\`, own pages from `html\` and own
   directories (not `logs\`, not `temp\`). Look for fixed version paths
   (`nginx-1.`) in the copy. Create `C:\srv\logs\nginx` and set `error_log`
   and `access_log` to it in the copy (step 4.5); it takes effect with the
   switch.
5. **Test with the new binary:** `nginx.exe -t -p C:\srv\nginx-1.30.8\`
   against the copied configuration. Not covered by this test: absolute paths
   `C:/srv/nginx/...` still point to the old directory, because the link is
   not switched yet.
6. **Switch** (outage of about a minute): stop the service, make room for
   the link (case A: `cmd /c rmdir`, case C: rename), `cmd /c mklink /D
   C:\srv\nginx C:\srv\nginx-1.30.8`, case B only: `nssm set nginx
   Application` and `AppDirectory` to the link, start the service.
7. **Check** (section 4).
8. **Way back** if step 6 or 7 fails (section 5).
9. **Log rotation.** Look for an existing task and switch it off, run the tool once without
   `-Apply` (plan, with `-LogDir C:\srv\logs\nginx`), read the account of the service, register the weekly
   task: as `SYSTEM` for a `LocalSystem` service, under the service account
   (password in the `Get-Credential` dialog or in the Task Scheduler
   console) otherwise. Start it once and check that the zip was written.
10. **After the acceptance:** copy the old `logs\` to
    `E:\oracle\backup\cspu_nov2026\`, delete the old directory (after checking
    it is not a link and not the link target), run the collector. The next
    update is case A: unpack, copy `conf\`, test, switch the link.

Two appendices are not part of the main path: **S** switches HTTP/2 off when
the update has to wait (the workaround named in
[nginx_architecture.md §5.1](../../../80-FMW-Architecture/nginx_architecture.md#5-security)),
**H** lists the hardening points that stayed open in both runs (section 7).

## 4. Check

After the switch:

```powershell
& C:\srv\nginx\nginx.exe -v

& C:\srv\nssm-2.24\win64\nssm.exe get nginx Application

Get-Process nginx | Select-Object Id, Path, StartTime

curl.exe -s -o NUL -w "%{http_code}`n" "https://<host>/forms/frmservlet"

Get-Content C:\srv\logs\nginx\error.log -Tail 20
```

Expected: `nginx/1.30.8`, `C:\srv\nginx\nginx.exe`, two processes started
just now from the link, the same status codes as in step 1 (200 for
`/forms/frmservlet`, 301 for the HTTP listener), no `[emerg]`, `[alert]` or
`[crit]` in `error.log`. Then a user starts Forms, opens a form, runs a report
and, where present, opens APEX. New log lines are in
`C:\srv\logs\nginx`; the logs up to the switch stay in the old directory until
step 10 saves them.

After step 9: `Get-ScheduledTaskInfo -TaskName "nginx log rotation"` shows
`LastTaskResult` 0, and `C:\srv\logs\nginx` holds a new
`nginx-logs-<stamp>.zip` and small, fresh `access.log` and `error.log`. The
tool rotates only this directory; the old logs of the
previous version are not touched by it.

## 5. Way back

Switch the link back and restart the service:

```powershell
Stop-Service nginx

cmd /c rmdir C:\srv\nginx

cmd /c mklink /D C:\srv\nginx C:\srv\nginx-1.28.2

Start-Service nginx
```

This works for case A and B, because after step 6 NSSM points to the link in
both. In case C the old directory gets its name back (`Rename-Item
C:\srv\nginx-<old> nginx`) instead of the `mklink`. For case B the cookbook
also shows the full return to the state before (NSSM back to the versioned
path, link removed), with `02_1_nssm_vorher.txt` from step 1 as the
reference. `cmd /c rmdir` removes only the link; never use `Remove-Item` on a
link ([nginx_windows.md §1](../../../80-FMW-Architecture/nginx_windows.md#1-layout--a-versioned-directory-and-a-link)).
The rotation task is removed with `Unregister-ScheduledTask -TaskName "nginx
log rotation"`; zips already written stay.

There is no way back after step 10 deletes the old directory. That is why it
comes after the acceptance.

## 6. Known problems

| Problem | Cause | Solution |
|---|---|---|
| Red `NativeCommandError` line at `nginx -v` / `-t` | nginx writes to stderr, PowerShell 5.1 marks it with `2>&1` | harmless, read the text |
| `error.log` of several MB full of `CreateFile() ... failed (2: ...)` | a vulnerability scanner in the own network asks for hundreds of files that do not exist (run B), and nothing rotates | not an nginx error; have the scan confirmed internally, set up step 9; `log_not_found off;` would silence these lines (**assumption**, not tested on these hosts) |
| `LastWriteTime` of a log file is hours old while it has newer lines | Windows updates the time stamp of an open file late (**assumption**) | judge activity by the last lines (`Get-Content -Tail`), not by the time stamp |
| A search for "nginx" in the service paths finds nothing | `PathName` is `nssm.exe` | read `Parameters\Application` from the registry or `nssm get nginx Application` |
| Version check says "update needed" without a version read | empty variable (run A) | the cookbook checks for empty and stops |
| `nginx -t` cannot find a certificate or include file | an own directory of the old nginx was not copied, or a fixed version path is in the configuration | cookbook 4.3 / 4.4, test again, do not switch before it passes |
| Rotation: `access.log` missing after the run, renamed file beside it, `OpenEvent(...) failed (5: Access is denied)` | task under another account than the service | `Restart-Service nginx` recreates the files; register the task under the service account |
| `rotate_logs_nginx.ps1` plan shows `FAIL this session runs as ..., Nginx as ...` | the admin window runs under another account than nginx | harmless for the plan; with `-Apply` only through the task |

## 7. Open points

| Point | What closes it |
|---|---|
| The switch (steps 5 to 7) with exactly these commands has not been recorded on either host; the `nginx -t` wording and the `mklink` output in the cookbook are not from a log | output of the first run of the cookbook |
| The rotation task under a service account (9.4b) has not run yet; the `SYSTEM` variant has (2026-12-14) | first run, plan first, then the task, output back |
| `gpg --verify` of the zip was not recorded in either run; the hash of the zip itself is not in our notes, only the hash of `nginx.exe` | note both at the next download |
| Hardening that stayed open in both runs: `/console` and `/em` reachable without restriction, no `server_tokens off`, Tomcat on 8080 on all addresses (cookbook 04), nginx as `LocalSystem`, HTTP/2 needed or not | decision of the operator (cookbook appendix H) |
| Retention of the rotated logs (default 180 days); the access log holds client addresses | decision of the customer |
| Whether the scanner traffic of run B is ordered | internal confirmation by the customer |
| Reason for the late `LastWriteTime` | a Microsoft source or a test on a scratch file |

## 8. Sources

Read on 2026-12-09 unless another date is given.

- [80-FMW-Architecture/nginx_windows.md](../../../80-FMW-Architecture/nginx_windows.md): layout, NSSM, registry values, log rotation, account trap, the task block
- [80-FMW-Architecture/nginx_architecture.md](../../../80-FMW-Architecture/nginx_architecture.md): §4 update steps and minimum versions, §5.1 advisories, §5.2 template (admin paths, `server_tokens`), §5.3 Windows extras
- [70-Customer-Projects/tools/powershell/rotate_logs_nginx.ps1](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/tools/powershell/rotate_logs_nginx.ps1), version 2026-12-14.3: parameters `-NginxDir`, `-LogDir`, `-RetentionDays`, `-Service`, `-NginxExe`, `-Apply`, `-Version`; exit codes 0 / 1 / 2
- [70-Customer-Projects/cookbook-Skill.md](../../cookbook-Skill.md): layout of the German cookbook
- Run A: cookbook step "nginx check, update only if older than 1.30.8" (2026-12-03) and the notes of the run (2026-12-02 / 2026-12-03), local customer data, not in the repository
- Run B: cookbook 02 of the test host and of the production host (2026-12-07 / 2026-12-08) and the three log files of the first step (2026-12-08), local customer data, not in the repository
- nginx.org download, PGP keys and "nginx for Windows": not opened for this page; quoted through nginx_windows.md and nginx_architecture.md (read there 2026-12-07)
