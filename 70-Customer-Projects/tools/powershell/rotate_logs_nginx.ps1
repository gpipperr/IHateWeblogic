#Requires -Version 5.1
#==============================================================================
# Script   : rotate_logs_nginx.ps1
# Purpose  : Rotate the log files of Nginx on Windows. Nginx never rotates
#            access.log / error.log itself, Windows has no logrotate, and a
#            service wrapper (NSSM) only rotates its own stdout / stderr
#            files - without a job the logs grow until the volume is full.
#              1. checks: Nginx directory (a link is followed), log directory,
#                 running Nginx, SAME ACCOUNT as the Nginx master process
#                 (only that account may signal "reopen" - otherwise
#                 OpenEvent("Global\ngx_reopen_<pid>") failed (5: Access is
#                 denied))
#              2. rename every *.log of the log directory to
#                 <name>-<yyyyMMdd_HHmmss>.log, "nginx -s reopen" (Nginx
#                 creates new files), wait until the old files are released
#              3. pack the renamed files into nginx-logs-<stamp>.zip, delete
#                 the plain copies
#              4. delete rotated files / zips older than -RetentionDays
#              5. with -Apply: append the output to rotate_logs_nginx.txt in the
#                 log directory (a scheduled task has no console)
#            READ-ONLY without -Apply: shows what would be rotated and deleted.
#            To be run as a scheduled task under the account of the Nginx
#            service (see tools/powershell/README.md).
#            Needs ihw_tools_lib.ps1 next to it. Linux: use logrotate of the
#            OS package instead (runs with pwsh on Linux only for tests).
# Author   : Gunther Pipperr | https://pipperr.de
# License  : Apache 2.0
#==============================================================================

<#
.SYNOPSIS
  Rotate, zip and expire the Nginx log files on Windows (read-only without -Apply).
.PARAMETER NginxDir
  Nginx directory (prefix). Default: AppDirectory of the NSSM service -Service,
  else C:\srv\nginx. A link (C:\srv\nginx -> nginx-<version>) is followed.
.PARAMETER LogDir
  Log directory. Our standard on Windows is C:\srv\logs\nginx. Default: the directory of the
  absolute access_log / error_log paths in conf\nginx.conf when it is exactly one,
  else <NginxDir>\logs. Files named by include are not read.
.PARAMETER RetentionDays
  Rotated files / zips older than this are deleted (default 180).
.PARAMETER Service
  Name of the Windows service of Nginx (default nginx) - only used to find
  the directory and the service account.
.PARAMETER NginxExe
  nginx.exe to signal (default <NginxDir>\nginx.exe).
.PARAMETER Apply
  Rotate and delete. Without it only the plan is shown. The output is also appended to
  rotate_logs_nginx.txt in the log directory (.txt: it is not rotated itself; the last
  2000 lines are kept).
.EXAMPLE
  .\rotate_logs_nginx.ps1
.EXAMPLE
  .\rotate_logs_nginx.ps1 -LogDir C:\srv\logs\nginx -RetentionDays 90 -Apply
.NOTES
  Exit 0 = ok / nothing to do, 1 = warnings, 2 = failed (nothing rotated).
  Doc: 70-Customer-Projects/tools/powershell/README.md,
       80-FMW-Architecture/nginx_windows.md
#>
[CmdletBinding()]
param(
    [string] $NginxDir = "",
    [string] $LogDir = "",
    [int] $RetentionDays = 180,
    [string] $Service = "nginx",
    [string] $NginxExe = "",
    [switch] $Apply,
    [switch] $Version,
    [Alias("h")] [switch] $Help
)
Set-StrictMode -Version 2
$SCRIPT_VERSION = "2026-12-14.4"   # bump on every change
if ($Help) { Get-Help $PSCommandPath -Detailed; exit 0 }
if ($Version) { Write-Output $SCRIPT_VERSION; exit 0 }
$lib = Join-Path $PSScriptRoot "ihw_tools_lib.ps1"
if (-not (Test-Path -LiteralPath $lib)) { Write-Host "ihw_tools_lib.ps1 missing next to $PSCommandPath" -ForegroundColor Red; exit 2 }
. $lib

$script:N_WARN = 0; $script:N_FAIL = 0
$script:REPORT = New-Object System.Collections.Generic.List[string]
function say  { param([string] $t = "") $script:REPORT.Add($t); Write-Host $t }
function _tag { param([string] $Tag, [string] $Color, [string] $t) $script:REPORT.Add("$Tag$t"); Write-Host $Tag -ForegroundColor $Color -NoNewline; Write-Host $t }
function ok   { param([string] $t) _tag "  OK   " Green $t }
function warn { param([string] $t) $script:N_WARN++; _tag " WARN  " Yellow $t }
function fail { param([string] $t) $script:N_FAIL++; _tag " FAIL  " Red $t }
function info { param([string] $t) say "       $t" }
function _mb  { param([long] $b) return ("{0:N1} MB" -f ($b / 1MB)) }
function _done {
    say
    say ("Result: {0} FAIL, {1} WARN{2}" -f $script:N_FAIL, $script:N_WARN, $(if (-not $Apply) { " - plan only, nothing changed (use -Apply)" } else { "" }))
    # only with -Apply: keep the output - a scheduled task has no console
    if ($Apply -and $LogDir -and (Test-Path -LiteralPath $LogDir)) {
        $rep = Join-Path $LogDir "rotate_logs_nginx.txt"
        try {
            $keep = @(); if (Test-Path -LiteralPath $rep) { $keep = @([IO.File]::ReadAllLines($rep) | Select-Object -Last 2000) }
            [IO.File]::WriteAllLines($rep, [string[]]@($keep + $script:REPORT.ToArray() + ("-" * 72)), (New-Object Text.UTF8Encoding($false)))
        } catch { Write-Host " WARN  cannot write ${rep}: $($_.Exception.Message)" -ForegroundColor Yellow }
    }
    if ($script:N_FAIL) { exit 2 } elseif ($script:N_WARN) { exit 1 } else { exit 0 }
}

# an unexpected error must end up in the report as well, not only in a closed console
trap { fail "unexpected error, line $($_.InvocationInfo.ScriptLineNumber): $($_.Exception.Message)"; _done }

say ("rotate_logs_nginx.ps1 {0} - {1} - {2}" -f $SCRIPT_VERSION, (Get-Date -Format "yyyy-MM-dd HH:mm:ss"), $(if ($Apply) { "APPLY" } else { "plan (read-only)" }))

#------------------------------------------------------------------------------
# 1. where is Nginx
#------------------------------------------------------------------------------
$svc = $null; $svc_account = ""
if ($IHWT_ON_WINDOWS) {
    $svc = Get-CimInstance Win32_Service -Filter "Name='$($Service -replace "'", "''")'" -ErrorAction SilentlyContinue
    if ($svc) { $svc_account = "$($svc.StartName)" }
    if (-not $NginxDir) {
        $par = "HKLM:\SYSTEM\CurrentControlSet\Services\$Service\Parameters"
        $ad = (Get-ItemProperty -LiteralPath $par -Name AppDirectory -ErrorAction SilentlyContinue)
        if ($ad -and $ad.AppDirectory) { $NginxDir = "$($ad.AppDirectory)" }
    }
    if (-not $NginxDir) { $NginxDir = "C:\srv\nginx" }
}
if (-not $NginxDir) { fail "no Nginx directory - use -NginxDir"; _done }
if (-not (Test-Path -LiteralPath $NginxDir)) { fail "Nginx directory not found: $NginxDir"; _done }
$item = Get-Item -LiteralPath $NginxDir -Force
$real = $NginxDir
if ($item.PSObject.Properties['LinkType'] -and $item.LinkType) {
    $tg = @($item.Target)[0]
    if ($tg) { $real = $(if ([IO.Path]::IsPathRooted($tg)) { $tg } else { Join-Path (Split-Path -Parent $NginxDir) $tg }) }
    ok "Nginx directory $NginxDir -> $real (link)"
} else {
    ok "Nginx directory $NginxDir"
    if ($NginxDir -match '(?i)nginx-\d') { info "versioned directory - a task with this path must be changed at the next update; use a link (nginx_windows.md)" }
}
$log_src = ""
if (-not $LogDir) {
    $LogDir = Join-Path $NginxDir "logs"
    $conf = Join-Path (Join-Path $NginxDir "conf") "nginx.conf"
    if (Test-Path -LiteralPath $conf) {
        $dirs = @([regex]::Matches([IO.File]::ReadAllText($conf), '(?m)^\s*(?:access_log|error_log)\s+(?:"([^"]+)"|([^\s;"]+))') |
            ForEach-Object { "$($_.Groups[1].Value)$($_.Groups[2].Value)" } |
            Where-Object { $_ -match '^([A-Za-z]:)?[\\/].*[\\/]' -and $_ -notmatch '^/dev/' } |
            ForEach-Object { $d = $_ -replace '[\\/][^\\/]*$', ''; if ($IHWT_ON_WINDOWS) { $d -replace '/', '\' } else { $d } } | Sort-Object -Unique)
        if ($dirs.Count -eq 1) { $LogDir = $dirs[0]; $log_src = " (from nginx.conf)" }
        elseif ($dirs.Count -gt 1) { warn "nginx.conf names several log directories: $($dirs -join ', ') - run the tool for each one with -LogDir" }
    }
}
if (-not (Test-Path -LiteralPath $LogDir)) { fail "log directory not found: $LogDir"; _done }
if (-not $NginxExe) { $NginxExe = Join-Path $NginxDir $(if ($IHWT_ON_WINDOWS) { "nginx.exe" } else { "nginx" }) }
ok "log directory   $LogDir$log_src"
if (-not (Get-Command ihwt-file-len -ErrorAction SilentlyContinue)) {
    fail "ihw_tools_lib.ps1 next to this script is too old ($(ihwt-lib-version)) - 2026-12-14.2 or newer is needed"
    info "copy both files, or run update_tools_from_git.ps1 -Apply"; _done
}

#------------------------------------------------------------------------------
# 2. running Nginx and its account
#------------------------------------------------------------------------------
$running = $false; $owner = ""; $me = ""
if ($IHWT_ON_WINDOWS) {
    $me = [Security.Principal.WindowsIdentity]::GetCurrent().Name
    $np = @(Get-CimInstance Win32_Process -Filter "Name='nginx.exe'" -ErrorAction SilentlyContinue)
    if ($np.Count) {
        $running = $true
        # master = the nginx.exe whose parent is not nginx.exe
        $ids = @($np | ForEach-Object { $_.ProcessId })
        $master = @($np | Where-Object { $ids -notcontains $_.ParentProcessId } | Select-Object -First 1)
        if (-not $master.Count) { $master = @($np[0]) }
        try { $o = Invoke-CimMethod -InputObject $master[0] -MethodName GetOwner -ErrorAction Stop; if ($o.User) { $owner = "$($o.Domain)\$($o.User)" } } catch { }
        ok ("Nginx running   {0} process(es), master pid {1}, account {2}" -f $np.Count, $master[0].ProcessId, $(if ($owner) { $owner } else { "not readable" }))
        # the same account? SYSTEM is "NT AUTHORITY\SYSTEM" / "NT-AUTORITAET\SYSTEM" - compare the user part
        $u1 = ($owner -split '\\')[-1]; $u2 = ($me -split '\\')[-1]
        if ($owner -and $u1 -ine $u2) {
            fail "this session runs as $me, Nginx as $owner - 'nginx -s reopen' needs the SAME account (else: OpenEvent ... Access is denied)"
            info "run the script as a scheduled task under $owner$(if ($svc_account) { " (service account: $svc_account)" })"
            if ($Apply) { _done }
        } elseif (-not $owner) {
            warn "account of the Nginx master not readable - 'nginx -s reopen' fails when it is another account"
        }
    } else {
        warn "Nginx is not running - the files are rotated without a reopen signal"
    }
} else {
    $running = [bool](Get-Process -Name nginx -ErrorAction SilentlyContinue)
    info "not Windows - test mode (Linux: use logrotate of the OS package)"
}
if ($running -and -not (Test-Path -LiteralPath $NginxExe)) { fail "nginx executable not found: $NginxExe (use -NginxExe)"; if ($Apply) { _done } }

#------------------------------------------------------------------------------
# 3. what to rotate / what to delete
#------------------------------------------------------------------------------
$rot_re = '-\d{8}(_\d{6})?\.log$'      # an already rotated file: access-20261207_231500.log (or the old access-20261207.log)
# size through a file handle: for a log that Nginx holds open the directory entry can show 0 bytes
$live = @(Get-ChildItem -LiteralPath $LogDir -File -Filter "*.log" -ErrorAction SilentlyContinue | Where-Object { $_.Name -notmatch $rot_re } |
    ForEach-Object { [pscustomobject]@{ Name = $_.Name; FullName = $_.FullName; LastWriteTime = $_.LastWriteTime; Length = (ihwt-file-len $_.FullName $_.Length) } } |
    Where-Object { $_.Length -gt 0 } | Sort-Object Name)
$cut = (Get-Date).AddDays(-$RetentionDays)
$old = @(Get-ChildItem -LiteralPath $LogDir -File -ErrorAction SilentlyContinue | Where-Object { ($_.Name -match $rot_re -or $_.Name -match '^nginx-logs-.*\.zip$') -and $_.LastWriteTime -lt $cut } | Sort-Object Name)
$all = @(Get-ChildItem -LiteralPath $LogDir -File -ErrorAction SilentlyContinue)
say
$sum = [long] 0; foreach ($f in $live) { $sum += $f.Length }
say ("Log directory: {0} file(s), {1} in live logs" -f $all.Count, (_mb $sum))
if ($live.Count) { foreach ($f in $live) { info ("rotate  {0,-28} {1,12}  last write {2}" -f $f.Name, (_mb $f.Length), $f.LastWriteTime.ToString("yyyy-MM-dd HH:mm")) } }
else { info "rotate  nothing (no *.log with content)" }
if ($old.Count) { foreach ($f in $old) { info ("delete  {0,-28} {1,12}  older than {2} days" -f $f.Name, (_mb $f.Length), $RetentionDays) } }
else { info "delete  nothing older than $RetentionDays days" }
if (-not $Apply) { _done }

#------------------------------------------------------------------------------
# 4. rotate
#------------------------------------------------------------------------------
$stamp = Get-Date -Format "yyyyMMdd_HHmmss"
$renamed = New-Object System.Collections.Generic.List[string]
foreach ($f in $live) {
    $new = Join-Path $LogDir ("{0}-{1}.log" -f [IO.Path]::GetFileNameWithoutExtension($f.Name), $stamp)
    try { Rename-Item -LiteralPath $f.FullName -NewName (Split-Path -Leaf $new) -ErrorAction Stop; $renamed.Add($new) }
    catch { fail "cannot rename $($f.Name): $($_.Exception.Message)" }
}
if ($renamed.Count -and $running) {
    Push-Location -LiteralPath $NginxDir
    try {
        $out = & $NginxExe -s reopen 2>&1
        if ($LASTEXITCODE -ne 0 -or "$out" -match '(?i)denied|failed|error') { fail "nginx -s reopen: $out" } else { ok "nginx -s reopen" }
    } catch { fail "nginx -s reopen: $($_.Exception.Message)" }
    finally { Pop-Location }
    # wait until Nginx wrote the new files and released the old ones (max 120 s)
    $t0 = Get-Date
    foreach ($r in $renamed) {
        while ($true) {
            try { $s = [IO.File]::Open($r, 'Open', 'ReadWrite', 'None'); $s.Close(); break }
            catch { if (((Get-Date) - $t0).TotalSeconds -gt 120) { warn "still open after 120 s: $(Split-Path -Leaf $r) - not packed, stays as a plain file"; break }; Start-Sleep -Seconds 2 }
        }
    }
}
if ($renamed.Count) {
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $zipf = Join-Path $LogDir "nginx-logs-$stamp.zip"
    $packed = 0; $bytes = 0
    # Create streams to disk - Update keeps every file in memory and fails above 2 GB
    $zip = [System.IO.Compression.ZipFile]::Open($zipf, 'Create')
    try {
        foreach ($r in $renamed) {
            if (-not (Test-Path -LiteralPath $r)) { continue }
            try {
                $len = (Get-Item -LiteralPath $r).Length
                [void][System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $r, [IO.Path]::GetFileName($r))
                $packed++; $bytes += $len
            } catch { warn "not packed: $(Split-Path -Leaf $r) ($($_.Exception.Message))" }
        }
    } finally { $zip.Dispose() }
    # delete the plain copies only after the zip is closed and holds them
    $inzip = @([System.IO.Compression.ZipFile]::OpenRead($zipf)); $names = @($inzip[0].Entries | ForEach-Object { $_.Name }); $inzip[0].Dispose()
    foreach ($r in $renamed) { if ($names -contains [IO.Path]::GetFileName($r)) { Remove-Item -LiteralPath $r -Force -ErrorAction SilentlyContinue } }
    ok ("packed  {0} file(s), {1} -> {2} ({3})" -f $packed, (_mb $bytes), (Split-Path -Leaf $zipf), (_mb (Get-Item -LiteralPath $zipf).Length))
}

#------------------------------------------------------------------------------
# 5. retention
#------------------------------------------------------------------------------
$freed = 0
foreach ($f in $old) { try { $l = $f.Length; Remove-Item -LiteralPath $f.FullName -Force -ErrorAction Stop; $freed += $l } catch { warn "cannot delete $($f.Name): $($_.Exception.Message)" } }
if ($old.Count) { ok ("deleted {0} file(s) older than {1} days, {2} freed" -f $old.Count, $RetentionDays, (_mb $freed)) }
_done
