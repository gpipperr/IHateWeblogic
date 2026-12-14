#==============================================================================
# Script   : ihw_tools_lib.ps1
# Purpose  : Shared helpers of the standalone Windows customer tools in
#            70-Customer-Projects/tools/powershell (collect_fmw_env.ps1,
#            export_forms_reports_conf.ps1) - the PowerShell twin of
#            tools/bash/ihw_tools_lib.sh: masking, output helpers, git guard,
#            passphrase + openssl-compatible encryption, packing, web tier
#            (find / flatten / routes / settings), certificates, Nginx patch
#            facts, Reports server list, load profile, OS update state,
#            homes, ini parsing, font classes, registry environment.
#            Same output formats as the bash versions, so the analyses on our
#            side read Linux and Windows archives alike.
# Use      : . (Join-Path $PSScriptRoot "ihw_tools_lib.ps1")
#            The caller sets $IHWT_OUT (output directory) and $IHWT_SUM
#            (00_summary.txt) before it uses ihwt-append / ihwt-fact.
# Rules    : functions only - no output / exit at load time; prefix ihwt-;
#            Windows PowerShell 5.1 and PowerShell 7; Set-StrictMode 2 safe;
#            also runs on Linux (pwsh) for the test run of the tools.
# Author   : Gunther Pipperr | https://pipperr.de
# License  : Apache 2.0
#==============================================================================

$IHWT_PS_LIB_VERSION = "2026-12-14.4"
$IHWT_ON_WINDOWS = ([Environment]::OSVersion.Platform -eq 'Win32NT')
$IHWT_ENC_OPTS = "-aes-256-cbc -pbkdf2 -iter 200000 -md sha256"
$IHWT_WT_HEAD = "type;conf;listen;server_name;tls;protocols;path;target;access;cert"
function ihwt-lib-version { return $IHWT_PS_LIB_VERSION }
# every file is written as UTF-8 WITHOUT BOM and with LF line ends (Windows
# PowerShell 5.1 writes a BOM with "-Encoding UTF8", Windows writes CRLF -
# both break the awk / sed of the analyses on our side)
$IHWT_UTF8 = New-Object System.Text.UTF8Encoding($false)
function ihwt-write-file  { param([string] $Path, $Lines) [IO.File]::WriteAllText($Path, ((@($Lines) -join "`n") -replace "`r`n", "`n") + "`n", $IHWT_UTF8) }
function ihwt-append-file { param([string] $Path, [string] $Text) [IO.File]::AppendAllText($Path, ($Text -replace "`r`n", "`n") + "`n", $IHWT_UTF8) }

#------------------------------------------------------------------------------
# Masking - the rules of ihwt_mask (bash)
#------------------------------------------------------------------------------
function ihwt-mask {
    param([string] $Text)
    if (-not $Text) { return $Text }
    $t = $Text
    # line by line like the sed of bash: no class may run over a line end
    $t = [regex]::Replace($t, '(<[^>/\r\n]*[Pp]ass[Ww]or[dD][^>\r\n]*>)[^<\r\n]*', '$1***MASKED***')
    $t = [regex]::Replace($t, '(<identifier[^>\r\n]*>)[^<\r\n]*', '$1***MASKED***')
    $t = [regex]::Replace($t, '(name="[^"\r\n]*([Pp]ass[Ww](or)?[dD]|pwd|PWD)[^"\r\n]*"[ \t]+value=")[^"\r\n]*', '$1***MASKED***')
    $t = [regex]::Replace($t, '\{AES(256)?\}[A-Za-z0-9+/=]+', '{AES}***MASKED***')
    $t = [regex]::Replace($t, '(?m)((^|[\s;&?])(userid|USERID|UserId|authid|AUTHID|password|PASSWORD|Password|passwd|pwd|PWD|dbpassword)[ \t]*=[ \t]*)[^\s;&]+', '$1***MASKED***')
    $t = [regex]::Replace($t, '(-D[A-Za-z0-9._]*[Pp]ass[Ww]ord[A-Za-z0-9._]*=)\S+', '$1***MASKED***')
    $t = [regex]::Replace($t, '([A-Za-z0-9_]+)/[^@\s/"]+@', '$1/***MASKED***@')
    return $t
}

#------------------------------------------------------------------------------
# Output helpers ($IHWT_OUT / $IHWT_SUM of the caller)
#------------------------------------------------------------------------------
function ihwt-append { param([string] $File, [string] $Text) ihwt-append-file (Join-Path $IHWT_OUT $File) $Text }
function ihwt-fact   { param([string] $Key, [string] $Value) ihwt-append-file $IHWT_SUM ("{0,-28} {1}" -f $Key, $Value) }
function ihwt-say    { param([string] $Text) Write-Host "  $Text" }
function ihwt-isdir  { param([string] $p) return ($p -and (Test-Path -LiteralPath $p -PathType Container)) }
function ihwt-prop   { param([string] $v) return ($v -replace '\\:', ':' -replace '\\\\', '\') }
# (an empty first part gives "" - Join-Path throws on an empty path, e.g. no DOMAIN_HOME)
function ihwt-jp     { param([string[]] $Parts) if (-not $Parts -or -not $Parts[0]) { return "" }; $p = $Parts[0]; for ($i = 1; $i -lt $Parts.Count; $i++) { $p = Join-Path $p $Parts[$i] }; return $p }

# ihwt-runps FILE TITLE { scriptblock } - PowerShell output, masked
function ihwt-runps {
    param([string] $File, [string] $Title, [scriptblock] $Block)
    $txt = ""; $rc = 0
    try { $txt = (& $Block 2>&1 | Out-String -Width 4096) }
    catch { $txt = "ERROR: $_"; $rc = 1 }
    ihwt-append $File ("### {0}`n### $ {1}`n{2}`n### rc={3}`n" -f $Title, (($Block.ToString().Trim() -split "`r?`n") -join ' '), (ihwt-mask $txt), $rc)
}
# ihwt-block FILE TITLE TEXT - a block in the collector format (### TITLE ...
# ### rc=0) for text built by the script (read by ihwt_block of the analyses)
function ihwt-block { param([string] $File, [string] $Title, [string] $Text) ihwt-append $File ("### {0}`n{1}`n### rc=0`n" -f $Title, (ihwt-mask $Text)) }

# ihwt-objprop OBJ NAME - property value as string, "" when the object does not have
# it (StrictMode-safe: scheduled tasks with a COM handler action have no Execute)
function ihwt-objprop { param($o, [string] $Name) if ($null -eq $o) { return "" }; $p = $o.PSObject.Properties[$Name]; if ($p) { return "$($p.Value)" }; return "" }
# ihwt-task-cmd TASK - "Execute Arguments" of all actions of a scheduled task
function ihwt-task-cmd { param($t) return ((@($t.Actions) | ForEach-Object { "{0} {1}" -f (ihwt-objprop $_ 'Execute'), (ihwt-objprop $_ 'Arguments') }) -join ' ; ') }

# ihwt-exec EXE ARGS... - run an external program (timeout), returns @{Out; Rc}.
# .bat / .cmd run through cmd.exe.
function ihwt-exec {
    param([string] $Exe, [string[]] $Arguments = @(), [hashtable] $EnvVars = @{}, [int] $TimeoutSec = 600)
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $q = @($Arguments | ForEach-Object { if ($_ -match '[\s"]') { '"' + ($_ -replace '"', '\"') + '"' } else { $_ } })
    if ($IHWT_ON_WINDOWS -and $Exe -match '\.(bat|cmd)$') {
        $psi.FileName = $env:ComSpec
        $psi.Arguments = '/d /c ""' + $Exe + '" ' + ($q -join ' ') + '"'
    } else {
        $psi.FileName = $Exe
        $psi.Arguments = ($q -join ' ')
    }
    $psi.UseShellExecute = $false
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.RedirectStandardInput = $true
    foreach ($k in $EnvVars.Keys) { $psi.EnvironmentVariables[$k] = $EnvVars[$k] }
    try {
        $p = [System.Diagnostics.Process]::Start($psi)
        $p.StandardInput.Close()
        $o = $p.StandardOutput.ReadToEndAsync(); $e = $p.StandardError.ReadToEndAsync()
        if (-not $p.WaitForExit($TimeoutSec * 1000)) { try { $p.Kill() } catch { }; return @{ Out = "TIMEOUT after $TimeoutSec s"; Rc = 124 } }
        return @{ Out = ($o.Result + $e.Result); Rc = $p.ExitCode }
    } catch { return @{ Out = "ERROR: $_"; Rc = 127 } }
}
# ihwt-run FILE TITLE EXE ARGS... - external program into a file, masked
function ihwt-run {
    param([string] $File, [string] $Title, [string] $Exe, [string[]] $Arguments = @(), [hashtable] $EnvVars = @{})
    $r = ihwt-exec $Exe $Arguments $EnvVars
    ihwt-append $File ("### {0}`n### $ {1} {2}`n{3}`n### rc={4}`n" -f $Title, $Exe, ($Arguments -join ' '), (ihwt-mask $r.Out), $r.Rc)
}
# ihwt-open-shared / ihwt-read-text / ihwt-read-lines FILE [ENC] - read a file
# that another process holds open for writing (WebLogic / OHS / ORDS logs on
# Windows): FileShare ReadWrite+Delete. [IO.File]::ReadAllText / ReadLines open
# with FileShare.Read and fail with "being used by another process".
function ihwt-open-shared { param([string] $f) return (New-Object IO.FileStream($f, [IO.FileMode]::Open, [IO.FileAccess]::Read, ([IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete))) }
function ihwt-read-text {
    param([string] $f, $Enc = $null)
    $fs = ihwt-open-shared $f
    try { $sr = $(if ($Enc) { New-Object IO.StreamReader($fs, $Enc) } else { New-Object IO.StreamReader($fs) }); return $sr.ReadToEnd() } finally { $fs.Close() }
}
function ihwt-read-lines {
    param([string] $f, $Enc = $null)
    $fs = ihwt-open-shared $f
    try { $sr = $(if ($Enc) { New-Object IO.StreamReader($fs, $Enc) } else { New-Object IO.StreamReader($fs) }); while ($null -ne ($ln = $sr.ReadLine())) { $ln } } finally { $fs.Close() }
}
# ihwt-copy FILE SOURCE - masked copy of a file into an output file
function ihwt-copy {
    param([string] $File, [string] $Src)
    if (-not $Src -or -not (Test-Path -LiteralPath $Src -PathType Leaf)) { return }
    try {
        $fi = Get-Item -LiteralPath $Src -Force
        $txt = ihwt-read-text $fi.FullName
        ihwt-append $File ("### file: {0} ({1} bytes, {2})`n{3}`n" -f $fi.FullName, $fi.Length, $fi.LastWriteTime.ToString("yyyy-MM-dd HH:mm"), (ihwt-mask $txt))
    } catch { ihwt-append $File "### not readable: $Src ($_)" }
}

# ihwt-procs - running processes: Win32_Process on Windows, ps for the test run
# on Linux (same properties used by the tools: ProcessId, ParentProcessId, Name,
# CommandLine, ExecutablePath, CreationDate, WorkingSetSize, PrivatePageCount)
function ihwt-procs {
    if ($IHWT_ON_WINDOWS) { return @(Get-CimInstance Win32_Process -ErrorAction SilentlyContinue) }
    return @(& ps -eo pid=,ppid=,rss=,lstart=,args= 2>$null | ForEach-Object {
        if ($_ -match '^\s*(\d+)\s+(\d+)\s+(\d+)\s+(\w{3} \w{3}\s+\d+ [\d:]+ \d{4})\s+(.*)$') {
            $exe = ""; try { $exe = "$((Get-Item -LiteralPath "/proc/$($Matches[1])/exe" -ErrorAction Stop).Target)" } catch { }
            $st = $null; try { $st = [datetime]::ParseExact(($Matches[4] -replace '\s+', ' '), 'ddd MMM d HH:mm:ss yyyy', [Globalization.CultureInfo]::InvariantCulture) } catch { }
            [pscustomobject]@{ ProcessId = [int]$Matches[1]; ParentProcessId = [int]$Matches[2]; Name = (($Matches[5] -split ' ')[0] | Split-Path -Leaf)
                               CommandLine = $Matches[5]; ExecutablePath = $exe; CreationDate = $st
                               WorkingSetSize = [long]$Matches[3] * 1024; PrivatePageCount = [long]0 }
        } })
}

#------------------------------------------------------------------------------
# Output directory of a tool (2026-12-07.6)
#   ihwt-outbase GIVEN EXPLICIT SCRIPTDIR -> full path, "" when it cannot be used
#   -OutBase given : that directory, created when it does not exist
#   not given      : "out" next to the script (created); inside a git work tree
#                    or when it cannot be written: the TEMP of the user
#   Says on the console where the output goes - a TEMP of a remote desktop
#   session (...\Temp\2) is hard to find afterwards and is emptied at logoff.
#------------------------------------------------------------------------------
function ihwt-outbase {
    param([string] $Given, [bool] $Explicit, [string] $ScriptDir)
    $why = ""; $dir = ""
    if ($Explicit -and $Given) { $dir = $Given; $why = "-OutBase" }
    else {
        $ingit = $false
        if ($ScriptDir -and (Get-Command git -ErrorAction SilentlyContinue)) {
            $null = (& git -C $ScriptDir rev-parse --show-toplevel 2>$null); if ($LASTEXITCODE -eq 0) { $ingit = $true }
        }
        if ($ScriptDir -and -not $ingit) { $dir = Join-Path $ScriptDir "out"; $why = "default: 'out' next to the script" }
    }
    if ($dir) {
        try {
            if (-not (Test-Path -LiteralPath $dir -PathType Container)) {
                New-Item -ItemType Directory -Path $dir -Force -ErrorAction Stop | Out-Null
                if (Test-Path -LiteralPath $dir -PathType Container) { Write-Host "Output directory created: $dir" }
            }
            $probe = Join-Path $dir (".ihwt_write_test_{0}" -f $PID)
            [IO.File]::WriteAllText($probe, "x"); Remove-Item -LiteralPath $probe -Force -ErrorAction SilentlyContinue
            $dir = (Resolve-Path -LiteralPath $dir -ErrorAction Stop).Path
        } catch {
            if ($Explicit) { Write-Host "Output directory cannot be created or written: $dir - $($_.Exception.Message)" -ForegroundColor Red; return "" }
            Write-Host "Cannot write to $dir - using the TEMP directory of this user instead" -ForegroundColor Yellow
            $dir = ""
        }
    }
    if (-not $dir) {
        $dir = $(if ($env:TEMP) { $env:TEMP } else { "/tmp" }); $why = "TEMP of this user - use -OutBase DIR for a fixed place"
        try { $dir = (Resolve-Path -LiteralPath $dir -ErrorAction Stop).Path } catch { Write-Host "Output directory does not exist: $dir" -ForegroundColor Red; return "" }
    }
    Write-Host "Output directory: $dir ($why)"
    return $dir
}

#------------------------------------------------------------------------------
# Git guard - customer data never into a git work tree (unless ignored)
#------------------------------------------------------------------------------
function ihwt-git-guard {
    param([string] $Dir, [string] $Name)
    if (-not (Get-Command git -ErrorAction SilentlyContinue)) { return $true }
    $top = (& git -C $Dir rev-parse --show-toplevel 2>$null)
    if ($LASTEXITCODE -ne 0 -or -not $top) { return $true }
    $full = [IO.Path]::GetFullPath((Join-Path $Dir $Name))
    & git -C $top check-ignore -q -- $full 2>$null
    if ($LASTEXITCODE -eq 0) { return $true }
    Write-Host "REFUSED: $Dir is inside the git work tree $top and not ignored -" -ForegroundColor Red
    Write-Host "         it would contain customer data. Use a path outside git or an ignored path." -ForegroundColor Red
    return $false
}

#------------------------------------------------------------------------------
# Passphrase + encryption - compatible with
#   openssl enc -aes-256-cbc -pbkdf2 -iter 200000 -md sha256
# (header "Salted__" + 8 byte salt, PBKDF2-HMAC-SHA256 -> 32 byte key + 16 byte
# IV, PKCS#7). Decrypt on our side with the same openssl command as the bash
# archives. No openssl.exe needed on the customer host.
#------------------------------------------------------------------------------
# ihwt-read-passphrase WHAT - ask twice (hidden); returns the passphrase or ""
# when there is no interactive console
function ihwt-read-passphrase {
    param([string] $What = "archive")
    if (-not [Environment]::UserInteractive -or [Console]::IsInputRedirected) {
        Write-Host "Encryption needs a passphrase from a console ($What)" -ForegroundColor Yellow; return ""
    }
    while ($true) {
        $a = Read-Host -AsSecureString "  Passphrase for the $What"
        $b = Read-Host -AsSecureString "  Repeat passphrase       "
        $pa = [Runtime.InteropServices.Marshal]::PtrToStringBSTR([Runtime.InteropServices.Marshal]::SecureStringToBSTR($a))
        $pb = [Runtime.InteropServices.Marshal]::PtrToStringBSTR([Runtime.InteropServices.Marshal]::SecureStringToBSTR($b))
        if ($pa -and $pa -ceq $pb) { $pb = ""; return $pa }
        Write-Host "  empty or not equal - again"
    }
}
# PBKDF2-HMAC-SHA256 - .NET 4.7.2+ / .NET Core have it built in; Windows Server
# 2016 with .NET 4.6.2 gets the manual loop (slower, same result)
function _ihwt-pbkdf2 {
    param([byte[]] $Pass, [byte[]] $Salt, [int] $Iter, [int] $Len)
    try {
        $kdf = New-Object System.Security.Cryptography.Rfc2898DeriveBytes($Pass, $Salt, $Iter, [System.Security.Cryptography.HashAlgorithmName]::SHA256)
        $r = $kdf.GetBytes($Len); $kdf.Dispose(); return ,$r
    } catch { }
    # .NET Framework before 4.7.2 (Windows Server 2016: 4.6.2) has no SHA-256
    # PBKDF2: the same algorithm compiled once with Add-Type (seconds), the
    # pure PowerShell loop only when Add-Type is blocked (constrained language)
    try {
        if (-not ('IhwtPbkdf2' -as [type])) {
            Add-Type -ErrorAction Stop -TypeDefinition @"
public static class IhwtPbkdf2 {
    public static byte[] Derive(byte[] pass, byte[] salt, int iter, int len) {
        var h = new System.Security.Cryptography.HMACSHA256(pass);
        byte[] outp = new byte[len]; int pos = 0;
        for (int i = 1; pos < len; i++) {
            byte[] ib = System.BitConverter.GetBytes(i); System.Array.Reverse(ib);
            byte[] s = new byte[salt.Length + 4]; System.Array.Copy(salt, s, salt.Length); System.Array.Copy(ib, 0, s, salt.Length, 4);
            byte[] u = h.ComputeHash(s); byte[] t = (byte[])u.Clone();
            for (int j = 1; j < iter; j++) { u = h.ComputeHash(u); for (int k = 0; k < t.Length; k++) t[k] ^= u[k]; }
            int n = System.Math.Min(t.Length, len - pos); System.Array.Copy(t, 0, outp, pos, n); pos += n;
        }
        h.Dispose(); return outp;
    }
}
"@
        }
        return ,([IhwtPbkdf2]::Derive($Pass, $Salt, $Iter, $Len))
    } catch {
        Write-Host "  key derivation in PowerShell (old .NET, Add-Type blocked) - about 1 minute ..." -ForegroundColor Yellow
        $h = New-Object System.Security.Cryptography.HMACSHA256(,$Pass)
        $out = New-Object byte[] $Len; $blocks = [math]::Ceiling($Len / 32); $pos = 0
        for ($i = 1; $i -le $blocks; $i++) {
            $ib = [BitConverter]::GetBytes([int]$i); [Array]::Reverse($ib)
            $u = $h.ComputeHash([byte[]]($Salt + $ib)); $t = [byte[]]$u.Clone()
            for ($j = 1; $j -lt $Iter; $j++) { $u = $h.ComputeHash($u); for ($k = 0; $k -lt 32; $k++) { $t[$k] = $t[$k] -bxor $u[$k] } }
            $n = [math]::Min(32, $Len - $pos); [Array]::Copy($t, 0, $out, $pos, $n); $pos += $n
        }
        $h.Dispose(); return ,$out
    }
}
function _ihwt-aes {
    param([byte[]] $Key, [byte[]] $Iv)
    $aes = [System.Security.Cryptography.Aes]::Create()
    $aes.Mode = [System.Security.Cryptography.CipherMode]::CBC
    $aes.Padding = [System.Security.Cryptography.PaddingMode]::PKCS7
    $aes.Key = $Key; $aes.IV = $Iv
    return $aes
}
# ihwt-encrypt IN OUT PASS
function ihwt-encrypt {
    param([string] $In, [string] $Out, [string] $Pass)
    $salt = New-Object byte[] 8
    $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create(); $rng.GetBytes($salt); $rng.Dispose()
    $kiv = _ihwt-pbkdf2 ([Text.Encoding]::UTF8.GetBytes($Pass)) $salt 200000 48
    $aes = _ihwt-aes $kiv[0..31] $kiv[32..47]
    $fo = [IO.File]::Create($Out)
    try {
        $hdr = [Text.Encoding]::ASCII.GetBytes("Salted__"); $fo.Write($hdr, 0, 8); $fo.Write($salt, 0, 8)
        $cs = New-Object System.Security.Cryptography.CryptoStream($fo, $aes.CreateEncryptor(), [System.Security.Cryptography.CryptoStreamMode]::Write)
        $fi = [IO.File]::OpenRead($In); $fi.CopyTo($cs); $fi.Close(); $cs.FlushFinalBlock(); $cs.Close()
    } finally { $fo.Close(); $aes.Dispose() }
}
# ihwt-decrypt IN OUT PASS - $false on a wrong passphrase (OUT removed)
function ihwt-decrypt {
    param([string] $In, [string] $Out, [string] $Pass)
    $fi = [IO.File]::OpenRead($In)
    try {
        $hdr = New-Object byte[] 16; [void]$fi.Read($hdr, 0, 16)
        if ([Text.Encoding]::ASCII.GetString($hdr, 0, 8) -ne "Salted__") { return $false }
        $kiv = _ihwt-pbkdf2 ([Text.Encoding]::UTF8.GetBytes($Pass)) ([byte[]]$hdr[8..15]) 200000 48
        $aes = _ihwt-aes $kiv[0..31] $kiv[32..47]
        $cs = New-Object System.Security.Cryptography.CryptoStream($fi, $aes.CreateDecryptor(), [System.Security.Cryptography.CryptoStreamMode]::Read)
        $fo = [IO.File]::Create($Out)
        try { $cs.CopyTo($fo); $fo.Close(); $cs.Close(); return $true }
        catch { $fo.Close(); Remove-Item -LiteralPath $Out -Force -ErrorAction SilentlyContinue; return $false }
    } finally { $fi.Close() }
}

# ihwt-pack BASE NAME PASS - pack BASE\NAME into NAME.zip, with PASS into
# NAME.zip.enc (the plain ZIP is removed), plus "<sha256>  <file>" in .sha256
# (sha256sum format). Returns the archive file name, "" on an error.
function ihwt-pack {
    param([string] $Base, [string] $Name, [string] $Pass = "")
    # own ZIP with "/" in the entry names and the directory NAME/ as top level
    # (like zip -r of the bash version) - Compress-Archive of Windows
    # PowerShell 5.1 writes "\", unzip on Linux then creates broken file names
    $zip = Join-Path $Base "$Name.zip"; $src = Join-Path $Base $Name
    try {
        Add-Type -AssemblyName System.IO.Compression -ErrorAction SilentlyContinue
        Add-Type -AssemblyName System.IO.Compression.FileSystem -ErrorAction SilentlyContinue
        if (Test-Path -LiteralPath $zip) { Remove-Item -LiteralPath $zip -Force }
        $za = [System.IO.Compression.ZipFile]::Open($zip, [System.IO.Compression.ZipArchiveMode]::Create)
        try {
            foreach ($f in @(Get-ChildItem -LiteralPath $src -Recurse -File -Force)) {
                $rel = $f.FullName.Substring($src.Length).TrimStart('\', '/') -replace '\\', '/'
                [void][System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($za, $f.FullName, "$Name/$rel")
            }
        } finally { $za.Dispose() }
    } catch { Write-Host "packing failed: $_" -ForegroundColor Red; Remove-Item -LiteralPath $zip -Force -ErrorAction SilentlyContinue; return "" }
    $a = "$Name.zip"
    if ($Pass) {
        try { ihwt-encrypt $zip "$zip.enc" $Pass }
        catch { Remove-Item -LiteralPath $zip, "$zip.enc" -Force -ErrorAction SilentlyContinue; Write-Host "encryption failed - unencrypted archive removed: $_" -ForegroundColor Red; return "" }
        Remove-Item -LiteralPath $zip -Force; $a = "$a.enc"
    }
    $h = (Get-FileHash -LiteralPath (Join-Path $Base $a) -Algorithm SHA256).Hash.ToLower()
    [IO.File]::WriteAllText((Join-Path $Base "$a.sha256"), "$h  $a`n")
    return $a
}

# ihwt-identity WIDTH OH DH - identification lines "KEY<pad>value" of a run
function ihwt-identity {
    param([int] $Width, [string] $OH, [string] $DH)
    $fmw = ""; if ($OH) { $m = Select-String -LiteralPath (ihwt-jp @($OH, "inventory", "registry.xml")) -Pattern 'version="1[0-9.]+"' -ErrorAction SilentlyContinue | Select-Object -First 1; if ($m) { $fmw = $m.Matches[0].Value } }
    $java = ""
    if ($OH) { foreach ($j in @((ihwt-jp @($OH, "oracle_common", "jdk", "bin", "java.exe")), (ihwt-jp @($OH, "oracle_common", "jdk", "bin", "java")))) {
        if (Test-Path -LiteralPath $j -PathType Leaf) { $java = ((ihwt-exec $j @("-version") -TimeoutSec 60).Out -split "`n" | Select-Object -First 1).Trim(); break } } }
    $ram = ""
    if ($IHWT_ON_WINDOWS) { $cs = Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue; if ($cs) { $ram = [math]::Round($cs.TotalPhysicalMemory / 1MB) } }
    elseif (Test-Path /proc/meminfo) { $m = Select-String -LiteralPath /proc/meminfo -Pattern '^MemTotal:\s+(\d+)' | Select-Object -First 1; if ($m) { $ram = [math]::Floor([long]$m.Matches[0].Groups[1].Value / 1024) } }
    $hn = [Environment]::MachineName; try { $hn = [System.Net.Dns]::GetHostEntry([string]$hn).HostName } catch { }
    $f = "{0,-$Width} {1}"
    return @(
        ($f -f "Host", $hn),
        ($f -f "ORACLE_HOME", $(if ($OH) { $OH } else { "(not found)" })),
        ($f -f "DOMAIN_HOME", $(if ($DH) { $DH } else { "(not found)" })),
        ($f -f "Platform", ("{0} {1}" -f $(if ($IHWT_ON_WINDOWS) { "Windows" } elseif ("$([Environment]::OSVersion.Platform)" -eq "Unix" -and (Test-Path -LiteralPath /proc/version)) { "Linux" } else { [Environment]::OSVersion.Platform }), $(if ([Environment]::Is64BitOperatingSystem) { "x86_64" } else { "x86" }))),
        ($f -f "FMW version", $fmw),
        ($f -f "Java", $java),
        ($f -f "CPUs", [Environment]::ProcessorCount),
        ($f -f "RAM MB", $ram))
}

#------------------------------------------------------------------------------
# Web tier: Nginx (Windows: installed by hand), Apache httpd (+ mod_wl), OHS,
# IIS (+ WebLogic IIS plug-in). Same formats as the bash functions:
#   ihwt-webtier-find DH...           -> "type;main_conf" strings
#   ihwt-webtier-flatten TYPE MAIN    -> lines with all includes inlined (#@@ markers)
#   ihwt-webtier-routes TYPE MAIN L   -> routing rows ($IHWT_WT_HEAD)
#   ihwt-webtier-settings TYPE MAIN L -> "type;conf;key;value;file"
#------------------------------------------------------------------------------
# ihwt-nginx-installs [PROCS] - every Nginx of the host: running processes,
# Windows services (also through a wrapper: NSSM, WinSW, srvany), scheduled
# tasks, usual directories. Objects: Exe, Conf, Prefix, StartedBy, Pid, Started
function ihwt-nginx-installs {
    param($Procs = $null)
    if ($null -eq $Procs) { $Procs = ihwt-procs }
    $found = [ordered]@{}
    $add = {
        param([string] $exe, [string] $conf, [string] $prefix, [string] $by, $procId, $started)
        if (-not $exe -and -not $conf) { return }
        if ($exe) { try { $exe = [IO.Path]::GetFullPath($exe) } catch { } }
        $key = if ($exe) { $exe.ToLower() } else { $conf.ToLower() }
        if ($found.Contains($key)) {
            $o = $found[$key]
            if ($by -and $o.StartedBy -notmatch [regex]::Escape($by)) { $o.StartedBy = (@($o.StartedBy, $by) | Where-Object { $_ }) -join ', ' }
            if ($procId -and -not $o.Pid) { $o.Pid = $procId; $o.Started = $started }
            if ($conf -and -not $o.Conf) { $o.Conf = $conf }
            return
        }
        $found[$key] = [pscustomobject]@{ Exe = $exe; Conf = $conf; Prefix = $prefix; StartedBy = $by; Pid = $procId; Started = $started }
    }
    $confOf = {
        param([string] $exe, [string] $cmd)
        $prefix = ""; $conf = ""
        if ($cmd -match '\s-p\s+"?([^"]+?)"?(\s+-|\s*$)') { $prefix = $Matches[1] }
        if ($cmd -match '\s-c\s+"?([^"]+?)"?(\s+-|\s*$)') { $conf = $Matches[1] }
        # no -c: the compiled-in --conf-path (nginx -V), relative to the prefix
        # (Windows builds: conf/nginx.conf below the directory of nginx.exe)
        if (-not $conf -and $exe -and (Test-Path -LiteralPath $exe -PathType Leaf)) {
            $v = (ihwt-exec $exe @("-V") -TimeoutSec 30).Out
            if ($v -match '--conf-path=(\S+)') { $conf = $Matches[1] }
            if (-not $prefix -and $v -match '--prefix=(\S+)' -and [IO.Path]::IsPathRooted($Matches[1])) { $prefix = $Matches[1] }
        }
        if (-not $prefix -and $exe) { $prefix = Split-Path -Parent $exe }
        if ($conf -and -not [IO.Path]::IsPathRooted($conf) -and $prefix) { $conf = Join-Path $prefix $conf }
        if (-not $conf -and $prefix) { $conf = ihwt-jp @($prefix, "conf", "nginx.conf") }
        return @($conf, $prefix)
    }
    # running: Windows nginx.exe (master = the one whose parent is no nginx);
    # Linux test run: "nginx: master process <bin> [-c conf]"
    $npids = @($Procs | Where-Object { $_.Name -match '^nginx(\.exe)?$' -or "$($_.CommandLine)" -like 'nginx: master process*' } | ForEach-Object { $_.ProcessId })
    foreach ($p in @($Procs | Where-Object { $_.Name -match '^nginx(\.exe)?$' -or "$($_.CommandLine)" -like 'nginx: master process*' })) {
        $cmd = "$($p.CommandLine)"
        if ($cmd -like 'nginx: worker*' -or $cmd -like 'nginx: cache*') { continue }
        if ($IHWT_ON_WINDOWS -and ($npids -contains $p.ParentProcessId)) { continue }
        $exe = "$($p.ExecutablePath)"
        if (-not $exe -and $cmd -match '^nginx: master process (\S+)') { $exe = $Matches[1] }
        $c = & $confOf $exe $cmd
        & $add $exe $c[0] $c[1] "" $p.ProcessId $p.CreationDate
    }
    if ($IHWT_ON_WINDOWS) {
        foreach ($s in @(Get-CimInstance Win32_Service -ErrorAction SilentlyContinue)) {
            $pn = "$($s.PathName)"; $exe = ""; $cmd = ""; $by = ""
            $par = "HKLM:\SYSTEM\CurrentControlSet\Services\$($s.Name)\Parameters"
            if ($pn -match '(?i)nssm(\.exe)?') {
                $app = (Get-ItemProperty -LiteralPath $par -Name Application -ErrorAction SilentlyContinue).Application
                if ("$app" -notmatch '(?i)nginx') { continue }
                $exe = $app; $cmd = "$app " + (Get-ItemProperty -LiteralPath $par -Name AppParameters -ErrorAction SilentlyContinue).AppParameters
                $dir = (Get-ItemProperty -LiteralPath $par -Name AppDirectory -ErrorAction SilentlyContinue).AppDirectory
                if ($dir -and $cmd -notmatch '\s-p\s') { $cmd += " -p `"$dir`"" }
                $by = "service $($s.Name) (NSSM, $($s.StartMode), $($s.StartName))"
            } elseif ($pn -match '(?i)nginx') {
                $w = ($pn -replace '^"([^"]+)".*$', '$1') -replace '^(\S+).*$', '$1'
                $xml = [IO.Path]::ChangeExtension($w, ".xml")
                if ($w -notmatch '(?i)nginx\.exe$' -and (Test-Path -LiteralPath $xml)) {
                    # WinSW: <executable> / <arguments> / <workingdirectory> next to the wrapper
                    $x = Get-Content -LiteralPath $xml -Raw
                    $exe = if ($x -match '<executable>\s*([^<]+?)\s*</executable>') { $Matches[1] } else { "" }
                    if ($exe -and -not [IO.Path]::IsPathRooted($exe)) { $exe = Join-Path (Split-Path -Parent $w) $exe }
                    $cmd = "$exe " + $(if ($x -match '<arguments>\s*([^<]+?)\s*</arguments>') { $Matches[1] } else { "" })
                    if ($x -match '<workingdirectory>\s*([^<]+?)\s*</workingdirectory>' -and $cmd -notmatch '\s-p\s') { $cmd += " -p `"$($Matches[1])`"" }
                    $by = "service $($s.Name) (WinSW, $($s.StartMode), $($s.StartName))"
                } else {
                    $exe = $w; $cmd = $pn
                    $by = "service $($s.Name) ($(if ($w -match '(?i)srvany') { 'srvany, ' })$($s.StartMode), $($s.StartName))"
                    if ($w -match '(?i)srvany') {
                        $exe = (Get-ItemProperty -LiteralPath $par -Name Application -ErrorAction SilentlyContinue).Application; $cmd = "$exe"
                    }
                }
            } else { continue }
            if ($exe -and $exe -notmatch '(?i)nginx') { continue }
            $c = & $confOf $exe $cmd
            & $add $exe $c[0] $c[1] $by $null $null
        }
        foreach ($t in @(Get-ScheduledTask -ErrorAction SilentlyContinue | Where-Object { (ihwt-task-cmd $_) -match '(?i)nginx' })) {
            foreach ($ac in @($t.Actions)) {
                $exe = (ihwt-objprop $ac 'Execute') -replace '"', ''; if ($exe -notmatch '(?i)nginx') { continue }
                $wd = ihwt-objprop $ac 'WorkingDirectory'
                $cmd = "$exe $(ihwt-objprop $ac 'Arguments')"; if ($wd -and $cmd -notmatch '\s-p\s') { $cmd += " -p `"$wd`"" }
                $c = & $confOf $exe $cmd
                & $add $exe $c[0] $c[1] "scheduled task $($t.TaskPath)$($t.TaskName)" $null $null
            }
        }
        $dirs = @("C:\nginx*", "D:\nginx*", "E:\nginx*", "C:\tools\nginx*", "D:\tools\nginx*", "C:\opt\nginx*", "D:\opt\nginx*")
        if ($env:ProgramFiles) { $dirs += (Join-Path $env:ProgramFiles "nginx*") }
        foreach ($d in @(Get-Item -Path $dirs -ErrorAction SilentlyContinue | Where-Object { $_.PSIsContainer })) {
            foreach ($x in @(Get-ChildItem -LiteralPath $d.FullName -Filter nginx.exe -File -Recurse -Depth 2 -ErrorAction SilentlyContinue)) {
                $c = & $confOf $x.FullName ""
                & $add $x.FullName $c[0] $c[1] "" $null $null
            }
        }
    } else {
        foreach ($f in @("/usr/sbin/nginx", "/usr/local/nginx/sbin/nginx", "/opt/nginx/sbin/nginx")) {
            if (Test-Path -LiteralPath $f -PathType Leaf) {
                $conf = ""; $v = (ihwt-exec $f @("-V") -TimeoutSec 30).Out
                if ($v -match '--conf-path=(\S+)') { $conf = $Matches[1] }
                & $add $f $conf (Split-Path -Parent $f) "" $null $null
            }
        }
    }
    foreach ($o in $found.Values) { if (-not $o.StartedBy) { $o.StartedBy = $(if ($o.Pid) { "running, started by hand (no service / task found)" } else { "not started (no service / task / process)" }) } }
    return @($found.Values)
}

# ihwt-webtier-find DH... - "type;main_conf" of every web server configuration
function ihwt-webtier-find {
    param([string[]] $DomainHomes = @(), $Procs = $null, $NginxInstalls = $null)
    if ($null -eq $Procs) { $Procs = ihwt-procs }
    if ($null -eq $NginxInstalls) { $NginxInstalls = ihwt-nginx-installs $Procs }
    $l = New-Object System.Collections.Generic.List[string]
    foreach ($n in $NginxInstalls) { if ($n.Conf) { $l.Add("nginx;$($n.Conf)") } }
    # Apache / OHS httpd: -f conf / -d root of the process, else conf\httpd.conf next to bin
    foreach ($p in @($Procs | Where-Object { $_.Name -match '^(httpd|apache2?)(\.exe)?$' })) {
        $cmd = "$($p.CommandLine)"; $exe = "$($p.ExecutablePath)"
        $t = if ($cmd -match '(?i)OHS|[\\/]ohs[\\/]') { "ohs" } else { "apache" }
        $conf = ""; $root = ""
        if ($cmd -match '\s-f\s+"?([^"\s]+)') { $conf = $Matches[1] }
        if ($cmd -match '\s-d\s+"?([^"\s]+)') { $root = $Matches[1] }
        if (-not $conf -and $root) { $conf = Join-Path $root "conf\httpd.conf" }
        if (-not $conf -and $exe) { $conf = ihwt-jp @((Split-Path -Parent (Split-Path -Parent $exe)), "conf", "httpd.conf") }
        if ($t -eq "ohs") { $conf = $conf -replace '([\\/])components\1OHS\1instances\1([^\\/]+)\1', '$1components$1OHS$1$2$1' }
        if ($conf) { $l.Add("$t;$conf") }
    }
    if ($IHWT_ON_WINDOWS) {
        foreach ($f in @("C:\Apache24\conf\httpd.conf", "D:\Apache24\conf\httpd.conf", "C:\xampp\apache\conf\httpd.conf")) { if (Test-Path -LiteralPath $f) { $l.Add("apache;$f") } }
        $iis = Join-Path "$env:windir" "System32\inetsrv\config\applicationHost.config"
        if ((Get-Service W3SVC -ErrorAction SilentlyContinue) -and (Test-Path -LiteralPath $iis)) { $l.Add("iis;$iis") }
    } else {
        foreach ($f in @("/etc/httpd/conf/httpd.conf", "/etc/apache2/apache2.conf", "/usr/local/apache2/conf/httpd.conf")) { if (Test-Path -LiteralPath $f) { $l.Add("apache;$f") } }
    }
    foreach ($d in $DomainHomes) {
        if (-not $d) { continue }
        foreach ($c in @(Get-ChildItem -LiteralPath (ihwt-jp @($d, "config", "fmwconfig", "components", "OHS")) -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -ne "instances" })) {
            $f = Join-Path $c.FullName "httpd.conf"; if (Test-Path -LiteralPath $f) { $l.Add("ohs;$f") }
        }
    }
    $seen = @{}; $res = @()
    foreach ($e in $l) {
        $t = $e.Substring(0, $e.IndexOf(';')); $f = $e.Substring($e.IndexOf(';') + 1)
        if (-not (Test-Path -LiteralPath $f)) { continue }
        try { $f = (Get-Item -LiteralPath $f -Force).FullName } catch { }
        if ($seen.ContainsKey($f.ToLower())) { continue }
        $seen[$f.ToLower()] = 1; $res += "$t;$f"
    }
    return $res
}

function _ihwt-wt-flat {
    param([string] $Type, [string] $File, [string] $Root, [hashtable] $Vars, [int] $Depth, [System.Collections.Generic.List[string]] $Out)
    if ($Depth -gt 8) { $Out.Add("#@@ TOO_DEEP $File"); return }
    $lines = $null
    try { $lines = [IO.File]::ReadAllLines($File) } catch { $Out.Add("#@@ UNREADABLE $File"); return }
    $Out.Add("#@@ FILE $File")
    foreach ($line in $lines) {
        $Out.Add($line)
        $inc = ""
        if ($Type -eq "nginx") { if ($line -match '^\s*include\s+([^;]+);') { $inc = $Matches[1] } }
        elseif ($Type -ne "iis") { if ($line -match '^\s*(?i:include(optional)?)\s+"?([^"]+)"?') { $inc = $Matches[2] } }
        if (-not $inc) { continue }
        $inc = $inc.Trim() -replace '"', '' -replace "'", ''
        foreach ($k in $Vars.Keys) { $inc = $inc.Replace('${' + $k + '}', $Vars[$k]) }
        $inc = $inc -replace '([\\/])components\1OHS\1instances\1([^\\/]+)\1', '$1components$1OHS$1$2$1'
        if ($inc -match '\$\{') { $Out.Add("#@@ UNRESOLVED $inc"); continue }
        if (-not [IO.Path]::IsPathRooted($inc)) { $inc = Join-Path $Root $inc }
        if ((Split-Path -Leaf $inc) -match '^(mime\.types|.*fastcgi_params|uwsgi_params|scgi_params|koi-.*|win-utf)$') { $Out.Add("#@@ SKIPPED $inc"); continue }
        $hits = @(Get-Item -Path $inc -Force -ErrorAction SilentlyContinue | Sort-Object FullName)
        if (-not $hits.Count) { $Out.Add("#@@ NOT_FOUND $inc"); continue }
        foreach ($h in $hits) { if (-not $h.PSIsContainer) { _ihwt-wt-flat $Type $h.FullName $Root $Vars ($Depth + 1) $Out } }
    }
    $Out.Add("#@@ END $File")
}
# ihwt-webtier-flatten TYPE MAIN - lines with all includes inlined
function ihwt-webtier-flatten {
    param([string] $Type, [string] $Main)
    $vars = @{}; $root = Split-Path -Parent $Main
    if ($Type -eq "ohs") {
        $n = Split-Path -Leaf $root
        $d = $root -replace '[\\/]config[\\/]fmwconfig[\\/]components[\\/]OHS[\\/].*$', ''
        $vars = @{ ORACLE_INSTANCE = $d; DOMAIN_HOME = $d; COMPONENT_TYPE = "OHS"; COMPONENT_NAME = $n }
    } elseif ($Type -eq "apache") {
        $m = Select-String -LiteralPath $Main -Pattern '^\s*ServerRoot\s+"?([^"\s]+)' -ErrorAction SilentlyContinue | Select-Object -First 1
        $root = if ($m -and (ihwt-isdir $m.Matches[0].Groups[1].Value)) { $m.Matches[0].Groups[1].Value } else { Split-Path -Parent (Split-Path -Parent $Main) }
    }
    $out = New-Object System.Collections.Generic.List[string]
    _ihwt-wt-flat $Type $Main $root $vars 0 $out
    return $out.ToArray()
}

# ihwt-webtier-routes TYPE MAIN LINES - routing rows ($IHWT_WT_HEAD), the
# logic of ihwt_webtier_routes (bash) line by line
function ihwt-webtier-routes {
    param([string] $Type, [string] $Main, [string[]] $Lines)
    $rows = New-Object System.Collections.Generic.List[string]
    if ($Type -eq "nginx") {
        $tok = New-Object System.Collections.Generic.List[string]
        foreach ($raw in $Lines) {
            if ($raw -like '#@@*') { continue }
            $x = $raw -replace '\s#.*$', '' -replace '^\s*#.*$', ''
            $x = $x.Replace('{', "{`n").Replace('}', "`n}`n").Replace(';', ";`n")
            foreach ($t in ($x -split "`n")) { $tok.Add($t) }
        }
        $trim = { param($s) ($s -replace '^\s+', '') -replace '[\s;{]+$', '' }
        $args_ = { param($s) ((& $trim $s) -replace '^\S+\s*', '') }
        $ctx = @{}; $carg = @{}; $sp = 0; $cur = 0; $ns = 0; $up = ""
        $SV = @{}; $ups = @{}; $gpr = ""; $RT = New-Object System.Collections.Generic.List[object]
        $lp = @{}; $lt = @{}; $la = @{}
        foreach ($t in $tok) {
            $l = & $trim $t
            if ($l -eq "" -and $t -notmatch '}') { continue }
            $w = $l -replace '\s.*$', ''
            if ($t -match '\{\s*$') {
                $sp++; $ctx[$sp] = $w; $carg[$sp] = & $args_ $l
                if ($w -eq "server" -and $ctx[$sp - 1] -eq "http") { $ns++; $SV[$ns] = @{ sl = ""; sn = ""; tls = "no"; pr = ""; acc = ""; cert = ""; rows = 0; ret = "" }; $cur = $ns }
                if ($w -eq "location") { $lp[$sp] = $carg[$sp]; $lt[$sp] = "-"; $la[$sp] = "" }
                if ($w -eq "upstream") { $up = $carg[$sp] }
                continue
            }
            if ($t -match '^}') {
                if ($ctx[$sp] -eq "location" -and $cur) { $RT.Add(@{ s = $cur; p = $lp[$sp]; t = $lt[$sp]; a = $la[$sp] }); $SV[$cur].rows++ }
                if ($ctx[$sp] -eq "server") { $cur = 0 }
                if ($ctx[$sp] -eq "upstream") { $up = "" }
                $sp--; continue
            }
            $a = & $args_ $l
            if ($w -eq "ssl_protocols") { if ($cur) { $SV[$cur].pr = $a } else { $gpr = $a } }
            if ($w -eq "upstream") { continue }
            if ($ctx[$sp] -eq "upstream" -and $w -eq "server") { $u = $a -replace '\s.*$', ''; $ups[$up] = $(if ($ups.ContainsKey($up) -and $ups[$up]) { "$($ups[$up]),$u" } else { $u }); continue }
            if (-not $cur) { continue }
            $s = $SV[$cur]
            if ($w -eq "listen") { $v = $a; if ($v -match '(^|\s)ssl(\s|$)') { $s.tls = "yes" }; $v = $v -replace '\s.*$', ''; if ($v -notmatch ':') { $v = "*:$v" }; $s.sl = $(if ($s.sl) { "$($s.sl),$v" } else { $v }) }
            if ($w -eq "ssl" -and $a -match '^on') { $s.tls = "yes" }
            if ($w -eq "server_name") { $s.sn = $a -replace '\s+', ',' }
            if ($w -eq "ssl_certificate") { $s.cert = $a }
            if (($w -eq "allow" -and $a -notmatch '^all') -or ($w -eq "deny" -and $a -match '^all') -or ($w -eq "auth_basic" -and $a -notmatch '^off') -or $w -eq "auth_request") {
                if ($ctx[$sp] -eq "location") { $la[$sp] = "restricted" } else { $s.acc = "restricted" } }
            if ($ctx[$sp] -eq "location" -and $w -eq "proxy_pass") { $h = ($a -replace '^[a-z]+://', '') -replace '/.*$', ''; $lt[$sp] = $h }
            if ($ctx[$sp] -eq "location" -and $w -eq "return" -and $a -match '^30[1278]') { $lt[$sp] = "redirect " + ($a -replace '^[0-9]+\s*', '') }
            if ($ctx[$sp] -eq "location" -and ($w -eq "alias" -or $w -eq "root") -and $lt[$sp] -eq "-") { $lt[$sp] = "static $a" }
            if ($ctx[$sp] -eq "server" -and $w -eq "return" -and $a -match '^30[1278]') { $s.ret = "redirect " + ($a -replace '^[0-9]+\s*', '') }
        }
        foreach ($r in $RT) {
            $s = $SV[$r.s]; $t = $r.t
            if ($t -notmatch '^(redirect|static) ' -and $t -ne "-" -and $t -notmatch ':' -and $ups.ContainsKey($t)) { $t = "$t($($ups[$t]))" }
            $rows.Add(("nginx;{0};{1};{2};{3};{4};{5};{6};{7};{8}" -f $Main, $s.sl, $s.sn, $s.tls, $(if ($s.pr) { $s.pr } else { $gpr }), $r.p, $t, $(if ($r.a) { $r.a } elseif ($s.acc) { $s.acc } else { "open" }), $s.cert))
        }
        for ($i = 1; $i -le $ns; $i++) { $s = $SV[$i]; if ($s.rows) { continue }
            $rows.Add(("nginx;{0};{1};{2};{3};{4};-;{5};{6};{7}" -f $Main, $s.sl, $s.sn, $s.tls, $(if ($s.pr) { $s.pr } else { $gpr }), $(if ($s.ret) { $s.ret } else { "-" }), $(if ($s.acc) { $s.acc } else { "open" }), $s.cert)) }
        $rows = @($rows | ForEach-Object { $_ -replace '\s*;', ';' })
    } elseif ($Type -eq "iis") {
        # sites + bindings of applicationHost.config; WebLogic target from the
        # iisproxy.ini of the plug-in (WebLogicHost / WebLogicPort / WebLogicCluster)
        $txt = $Lines -join "`n"; $tgt = "-"
        $ini = @(Get-ChildItem -Path "$env:SystemDrive\inetpub", "C:\Oracle", "D:\Oracle" -Filter iisproxy.ini -File -Recurse -Depth 4 -ErrorAction SilentlyContinue | Select-Object -First 1)
        if ($ini.Count) { $it = Get-Content -LiteralPath $ini[0].FullName -Raw
            if ($it -match '(?im)^\s*WebLogicCluster\s*=\s*(\S+)') { $tgt = $Matches[1] }
            elseif ($it -match '(?im)^\s*WebLogicHost\s*=\s*(\S+)') { $h = $Matches[1]; $tgt = $h + ":" + $(if ($it -match '(?im)^\s*WebLogicPort\s*=\s*(\d+)') { $Matches[1] } else { "7001" }) } }
        foreach ($m in [regex]::Matches($txt, '<site\s+name="([^"]*)"[\s\S]*?</site>')) {
            foreach ($b in [regex]::Matches($m.Value, '<binding\s+protocol="([^"]*)"\s+bindingInformation="([^"]*)"')) {
                $bi = $b.Groups[2].Value -split ':'; $lis = $(if ($bi[0] -eq '*' -or $bi[0] -eq '') { '*' } else { $bi[0] }) + ":" + $bi[1]
                $rows.Add(("iis;{0};{1};{2};{3};;/;{4};open;" -f $Main, $lis, $(if ($bi.Count -gt 2 -and $bi[2]) { $bi[2] } else { $m.Groups[1].Value }), $(if ($b.Groups[1].Value -eq 'https') { 'yes' } else { 'no' }), $(if ($m.Value -match '(?i)iisproxy|iisforward') { $tgt } else { "-" })))
            }
        }
    } else {
        # Apache / OHS (the awk of ihwt_webtier_routes)
        $hport = @{}
        $st = @{ vh = 0; nv = 0; gl = ""; gn = ""; gt = ""; gpr = ""; gcert = ""; gwh = ""; gwp = ""; gwc = ""; gred = ""; grows = 0; inl = $false; lpth = ""; lh = $false; lwh = ""; lwp = ""; lwc = ""; lacc = "open"; lpx = "" }
        $VH = @{}; $RT = New-Object System.Collections.Generic.List[object]
        $wlt = { param($h, $p, $c)
            if ($c) { return $c }
            $v = $(if ($st.vh) { $VH[$st.vh] } else { $null })
            if (-not $h -and -not $p) { if ($v -and $v.wc) { return $v.wc }; if ($st.gwc) { return $st.gwc } }
            if (-not $h) { $h = $(if ($v -and $v.wh) { $v.wh } else { $st.gwh }) }
            if (-not $p) { $p = $(if ($v -and $v.wp) { $v.wp } else { $st.gwp }) }
            return "${h}:$p" }
        # $stat: static row (Alias) - no own route of the VirtualHost (inheritance as before)
        $row = { param($path, $target, $acc, $stat) $RT.Add(@{ v = $st.vh; p = $path; t = $target; a = $acc }); if ($stat) { return }; if ($st.vh) { $VH[$st.vh].rows++ } else { $st.grows++ } }
        foreach ($raw in $Lines) {
            if ($raw -like '#@@*') { continue }
            $x = $raw -replace '^\s*#.*$', ''; $l = $x.Trim(); if (-not $l) { continue }
            $w = ($l -replace '\s.*$', '').ToLower(); $a = ($l -replace '^\S+\s*', '').Trim()
            $v = $(if ($st.vh) { $VH[$st.vh] } else { $null })
            if ($w -match '^<virtualhost') { $st.nv++; $st.vh = $st.nv; $VH[$st.vh] = @{ vl = (($a -replace '>$', '') -replace '\s+', ','); vt = "no"; vpr = ""; vn = ""; vcert = ""; wh = ""; wp = ""; wc = ""; red = ""; rows = 0 }; continue }
            if ($w -match '^</virtualhost') { $st.vh = 0; continue }
            if ($w -match '^<location(match)?>?$' -or $w -match '^<location(match)?>') { $st.inl = $true; $st.lpth = ($a -replace '"', '') -replace '>$', ''; $st.lh = $false; $st.lwh = ""; $st.lwp = ""; $st.lwc = ""; $st.lacc = "open"; $st.lpx = ""; continue }
            if ($w -match '^</location') { if ($st.lh -or $st.lpx) { & $row $st.lpth $(if ($st.lpx) { $st.lpx } else { & $wlt $st.lwh $st.lwp $st.lwc }) $st.lacc }; $st.inl = $false; continue }
            switch ($w) {
                "listen" { $vv = $a -replace '\s.*$', ''; if ($vv -notmatch ':') { $vv = "*:$vv" }; $st.gl = $(if ($st.gl) { "$($st.gl),$vv" } else { $vv })
                           if ($a -match '\shttps$') { $hport[($vv -replace '.*:', '')] = 1 }; continue }
                "servername" { $vv = ($a -replace '^https?://', '') -replace ':.*$', ''; if ($v) { $v.vn = $vv } else { $st.gn = $vv }; continue }
                "serveralias" { if ($v) { $v.vn = ("$($v.vn),$a") -replace '\s+', ',' }; continue }
                "sslengine" { if ($a.ToLower() -match '^on') { if ($v) { $v.vt = "yes" } else { $st.gt = "yes" } }; continue }
                "sslprotocol" { if ($v) { $v.vpr = $a } else { $st.gpr = $a }; continue }
                { $_ -eq "sslcertificatefile" -or $_ -eq "sslwallet" } { if ($v) { $v.vcert = $a -replace '"', '' } else { $st.gcert = $a -replace '"', '' }; continue }
                "sethandler" { if ($a.ToLower() -match 'weblogic-handler' -and $st.inl) { $st.lh = $true }; continue }
                "weblogichost" { if ($st.inl) { $st.lwh = $a } elseif ($v) { $v.wh = $a } else { $st.gwh = $a }; continue }
                "weblogicport" { if ($st.inl) { $st.lwp = $a } elseif ($v) { $v.wp = $a } else { $st.gwp = $a }; continue }
                "weblogiccluster" { if ($st.inl) { $st.lwc = $a } elseif ($v) { $v.wc = $a } else { $st.gwc = $a }; continue }
                # Alias = static directory (APEX /i/ ...); stock aliases of Apache / OHS left out (as bash)
                "alias" { if (-not $st.inl) { $al = @($a -split '\s+'); $ap = $al[0] -replace '"', ''; $ad = $al[1] -replace '"', ''
                              if ($ap -notmatch '^/(icons|error|noindex)/?$|^/(\.noindex\.html|poweredby\.png|system_noindex_logo\.png)$' -and $ad -notmatch '^/usr/share/httpd/') { & $row $ap ("static " + $ad) "open" $true } }; continue }
                "matchexpression" { & $row ($a -replace '\s.*$', '') (& $wlt "" "" "") "open"; continue }
                "proxypass" { $pp = @($a -split '\s+')
                              # inside <Location>: "ProxyPass URL [key=value]" (one path-less argument)
                              if ($st.inl -and $pp[0] -match '://') { $pu = $pp[0] } elseif ($pp.Count -lt 2 -or $pp[1] -eq "!") { continue } else { $pu = $pp[1] }
                              $tt = ($pu -replace '^[a-z]+://', '') -replace '/.*$', ''
                              if ($st.inl) { $st.lpx = $tt } else { & $row $pp[0] $tt "open" }; continue }
            }
            if (($w -eq "require" -and $a.ToLower() -notmatch '^all granted') -or $w -eq "allow" -or $w -eq "deny" -or $w -eq "authtype") { if ($st.inl) { $st.lacc = "restricted" }; continue }
            if ($w -eq "redirect" -or $w -eq "redirectmatch" -or ($w -eq "rewriterule" -and $a -match 'https:')) { if ($v) { $v.red = "redirect $a" } else { $st.gred = "redirect $a" } }
        }
        # global routes are inherited by every VirtualHost, except a path the
        # vhost defines itself (as bash): global rows keep only the listeners
        # no vhost covers
        $used = @{}; $inh = @{}
        for ($i = 1; $i -le $st.nv; $i++) { if ($st.grows) { $inh[$i] = 1; foreach ($q in ($VH[$i].vl -split ',')) { $used[($q -replace '.*:', '')] = 1 } } }
        $glp = @(($st.gl -split ',') | Where-Object { $_ -and -not $used.ContainsKey(($_ -replace '.*:', '')) -and -not $hport.ContainsKey(($_ -replace '.*:', '')) }) -join ','
        if (-not $st.nv) { $glp = $st.gl }
        foreach ($r in $RT) { $v = $(if ($r.v) { $VH[$r.v] } else { $null })
            if (-not $v -and -not $glp) { continue }
            $rows.Add(("{0};{1};{2};{3};{4};{5};{6};{7};{8};{9}" -f $Type, $Main, $(if ($v) { $v.vl } else { $glp }), $(if ($v -and $v.vn) { $v.vn } else { $st.gn }),
                $(if ($v) { $v.vt } elseif ($st.gt) { $st.gt } else { "no" }), $(if ($v -and $v.vpr) { $v.vpr } else { $st.gpr }), $r.p, $r.t, $r.a, $(if ($v -and $v.vcert) { $v.vcert } else { $st.gcert }))) }
        for ($i = 1; $i -le $st.nv; $i++) { if (-not $inh.ContainsKey($i)) { continue }; $v = $VH[$i]
            $own = @{}; foreach ($r in @($RT | Where-Object { $_.v -eq $i })) { $own[$r.p] = 1 }
            foreach ($r in @($RT | Where-Object { -not $_.v -and -not $own.ContainsKey($_.p) })) {
                $rows.Add(("{0};{1};{2};{3};{4};{5};{6};{7};{8};{9}" -f $Type, $Main, $v.vl, $(if ($v.vn) { $v.vn } else { $st.gn }), $v.vt, $(if ($v.vpr) { $v.vpr } else { $st.gpr }), $r.p, $r.t, $r.a, $(if ($v.vcert) { $v.vcert } else { $st.gcert }))) } }
        for ($i = 1; $i -le $st.nv; $i++) { $v = $VH[$i]; if ($v.rows -or $inh.ContainsKey($i)) { continue }
            $rows.Add(("{0};{1};{2};{3};{4};{5};-;{6};open;{7}" -f $Type, $Main, $v.vl, $(if ($v.vn) { $v.vn } else { $st.gn }), $v.vt, $(if ($v.vpr) { $v.vpr } else { $st.gpr }), $(if ($v.red) { $v.red } else { "-" }), $(if ($v.vcert) { $v.vcert } else { $st.gcert }))) }
        if (-not $st.nv -and -not $st.grows) { $rows.Add(("{0};{1};{2};{3};{4};{5};-;{6};open;{7}" -f $Type, $Main, $st.gl, $st.gn, $(if ($st.gt) { $st.gt } else { "no" }), $st.gpr, $(if ($st.gred) { $st.gred } else { "-" }), $st.gcert)) }
        if ($Type -eq "ohs") {
            $cd = Split-Path -Parent $Main; $n = Split-Path -Leaf $cd; $d = $cd -replace '[\\/]config[\\/]fmwconfig[\\/]components[\\/]OHS[\\/].*$', ''
            $rows = @($rows | ForEach-Object { ($_.Replace('${ORACLE_INSTANCE}', $d).Replace('${DOMAIN_HOME}', $d).Replace('${COMPONENT_TYPE}', 'OHS').Replace('${COMPONENT_NAME}', $n)) -replace '([\\/])components\1OHS\1instances\1([^\\/]+)\1', '$1components$1OHS$1$2$1' })
        }
    }
    return @($rows | ForEach-Object { ihwt-mask $_ })
}

# ihwt-webtier-settings TYPE MAIN LINES - "type;conf;key;value;file" of the
# directives the analysis rates
function ihwt-webtier-settings {
    param([string] $Type, [string] $Main, [string[]] $Lines)
    $stk = New-Object System.Collections.Generic.Stack[string]; $res = @()
    foreach ($raw in $Lines) {
        if ($raw -like '#@@ FILE *') { $stk.Push($raw.Substring(9)); continue }
        if ($raw -like '#@@ END *') { if ($stk.Count) { [void]$stk.Pop() }; continue }
        if ($raw -match '^\s*#') { continue }
        $l = ($raw -replace '^\s+', '') -replace '[\s;]+$', ''; $w = $l -replace '\s.*$', ''; $a = $l -replace '^\S+\s*', ''; $lw = $w.ToLower()
        $f = $(if ($stk.Count) { $stk.Peek() } else { "" })
        if ($lw -match '^(server_tokens|servertokens|serversignature|traceenable|debugconfiginfo|autoindex|wlproxyssl|wlproxysslpassthrough)$') { $res += "$Type;$Main;$w;$a;$f" }
        elseif ($lw -eq "options" -and $a.ToLower() -match '(^|\s)\+?indexes') { $res += "$Type;$Main;Options;$a;$f" }
    }
    return $res
}

# _ihwt-dn DER - distinguished name in encoding order with openssl's short
# names ("C=DE, ST=Hessen, ..., CN=host") - .NET formats the RDNs in a
# platform-dependent order, so the DER (SEQUENCE OF SET OF SEQUENCE {OID,
# value}) is read directly
function _ihwt-dn {
    param([byte[]] $D)
    $names = @{ '2.5.4.6' = 'C'; '2.5.4.8' = 'ST'; '2.5.4.7' = 'L'; '2.5.4.10' = 'O'; '2.5.4.11' = 'OU'; '2.5.4.3' = 'CN'
                '2.5.4.5' = 'serialNumber'; '1.2.840.113549.1.9.1' = 'emailAddress'; '0.9.2342.19200300.100.1.25' = 'DC'; '2.5.4.9' = 'street'; '2.5.4.17' = 'postalCode' }
    $tl = { param([int] $p) $len = [int]$D[$p + 1]; $h = 2
            if ($len -band 0x80) { $n = $len -band 0x7F; $len = 0; for ($k = 0; $k -lt $n; $k++) { $len = ($len -shl 8) + $D[$p + 2 + $k] }; $h = 2 + $n }
            return @($D[$p], $h, $len) }
    $out = @()
    try {
        $t = & $tl 0; $pos = $t[1]; $end = $t[1] + $t[2]
        while ($pos -lt $end) {
            $set = & $tl $pos; $sp = $pos + $set[1]; $se = $sp + $set[2]
            while ($sp -lt $se) {
                $sq = & $tl $sp; $ip = $sp + $sq[1]
                $o = & $tl $ip; $ob = $D[($ip + $o[1])..($ip + $o[1] + $o[2] - 1)]
                $oid = "{0}.{1}" -f [math]::Floor($ob[0] / 40), ($ob[0] % 40); $v = 0
                for ($k = 1; $k -lt $ob.Count; $k++) { $v = ($v -shl 7) + ($ob[$k] -band 0x7F); if (-not ($ob[$k] -band 0x80)) { $oid += ".$v"; $v = 0 } }
                $vp = $ip + $o[1] + $o[2]; $vv = & $tl $vp; $vb = [byte[]]$D[($vp + $vv[1])..($vp + $vv[1] + $vv[2] - 1)]
                $val = if ($vv[0] -eq 0x1E) { [Text.Encoding]::BigEndianUnicode.GetString($vb) } else { [Text.Encoding]::UTF8.GetString($vb) }
                $out += ("{0}={1}" -f $(if ($names.ContainsKey($oid)) { $names[$oid] } else { $oid }), $val)
                $sp = $sp + $sq[1] + $sq[2]
            }
            $pos = $se
        }
    } catch { return "?" }
    return (($out -join ', ') -replace ';', ',')
}

# ihwt-certificates ROWS - subject / issuer / expiry (public part) of every
# HTTPS listener of the routing rows: TLS handshake with the server name, else
# the certificate file of the route. "source;subject;issuer;not_after;san;key;sig;chain"
# (no header, as bash ihwt_certificates; chain = certificates the server sends)
# openssl date format "%b %e %H:%M:%S %Y GMT" (day padded with a blank)
function _ihwt-osdate { param([datetime] $D) $u = $D.ToUniversalTime(); $ci = [Globalization.CultureInfo]::InvariantCulture
    return ("{0} {1,2} {2} GMT" -f $u.ToString('MMM', $ci), $u.Day, $u.ToString('HH:mm:ss yyyy', $ci)) }
function _ihwt-cert-cols {
    param($c)
    $san = ""
    foreach ($e in $c.Extensions) { if ($e.Oid.Value -eq '2.5.29.17') { $san = ($e.Format($false) -replace '(DNS Name|DNS|IP Address)[=:]', '' -replace '\s', '' -replace ';', ',') } }
    $ka = $c.PublicKey.Oid.Value; $kb = ""
    switch ($ka) {
        '1.2.840.113549.1.1.1' { $kn = 'RSA'; try { $kb = $c.PublicKey.GetRSAPublicKey().KeySize } catch { try { $kb = $c.PublicKey.Key.KeySize } catch { } } }
        '1.2.840.10045.2.1' { $kn = 'EC'; try { $kb = $c.PublicKey.GetECDsaPublicKey().KeySize } catch { } }
        '1.2.840.113549.1.1.10' { $kn = 'RSA-PSS' }
        default { $kn = $c.PublicKey.Oid.FriendlyName }
    }
    $sm = @{ '1.2.840.113549.1.1.11' = 'sha256WithRSAEncryption'; '1.2.840.113549.1.1.12' = 'sha384WithRSAEncryption'; '1.2.840.113549.1.1.13' = 'sha512WithRSAEncryption'
             '1.2.840.113549.1.1.5' = 'sha1WithRSAEncryption'; '1.2.840.113549.1.1.4' = 'md5WithRSAEncryption'; '1.2.840.113549.1.1.10' = 'rsassaPss'
             '1.2.840.10045.4.3.2' = 'ecdsa-with-SHA256'; '1.2.840.10045.4.3.3' = 'ecdsa-with-SHA384'; '1.2.840.10045.4.3.4' = 'ecdsa-with-SHA512' }
    $sg = $(if ($sm.ContainsKey($c.SignatureAlgorithm.Value)) { $sm[$c.SignatureAlgorithm.Value] } else { $c.SignatureAlgorithm.FriendlyName })
    return ("{0};{1} {2};{3}" -f $(if ($san) { $san } else { '' }), $kn, $kb, $sg)
}
function ihwt-certificates {
    param([string[]] $Rows)
    $seen = @{}; $res = @()
    $hn = [Environment]::MachineName; try { $hn = [System.Net.Dns]::GetHostEntry([string]$hn).HostName } catch { }
    foreach ($r in $Rows) {
        $f = $r -split ';'; if ($f.Count -lt 10 -or $f[4] -ne "yes") { continue }
        $sn = ($f[3] -split ',')[0]
        foreach ($lis in ($f[2] -split ',')) {
            if ($lis -match '^\[' -and $lis -notmatch '^\[::\]:') { continue }
            $port = $lis -replace '^.*:', ''; $key = "$($f[0]);$port;$sn"; if ($seen.ContainsKey($key)) { continue }; $seen[$key] = 1
            $h = $lis.Substring(0, $lis.LastIndexOf(':')); if ($h -in @('*', '0.0.0.0', '[::]', '')) { $h = "127.0.0.1" }
            $name = $(if ($sn -in @('', '_', 'localhost') -or $sn -like '`**') { $hn } else { $sn })
            $src = "https $($f[0]) $lis ($name)"; $c = $null; $script:_ihwt_chain = "-"
            try {
                $tcp = New-Object System.Net.Sockets.TcpClient
                if ($tcp.ConnectAsync($h, [int]$port).Wait(10000)) {
                    # the certificates the server sent are in the ExtraStore of the chain (.NET Core)
                    $cb = { param($snd, $crt, $chn, $err) try { $script:_ihwt_chain = "$(1 + @($chn.ChainPolicy.ExtraStore | Where-Object { $_.Thumbprint -ne $crt.GetCertHashString() }).Count)" } catch { }; $true }
                    $ssl = New-Object System.Net.Security.SslStream($tcp.GetStream(), $false, ($cb -as [System.Net.Security.RemoteCertificateValidationCallback]))
                    $ssl.AuthenticateAsClient($name)
                    $c = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2($ssl.RemoteCertificate)
                    $ssl.Close()
                }
                $tcp.Close()
            } catch { $c = $null }
            if (-not $c -and $f[9] -and (Test-Path -LiteralPath $f[9] -PathType Leaf)) {
                try { $c = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2($f[9]); $src = "https $($f[0]) $lis (file $($f[9]))"; $script:_ihwt_chain = "file" } catch { $c = $null }
            }
            # openssl order and names ("C=DE, ST=..., CN=...") like the bash version
            $dn = { param($x) _ihwt-dn $x.RawData }
            if ($c) { $res += ("{0};{1};{2};{3};{4};{5}" -f $src, (& $dn $c.SubjectName), (& $dn $c.IssuerName), $(_ihwt-osdate $c.NotAfter), (_ihwt-cert-cols $c), $script:_ihwt_chain) }
            else { $res += "$src;-;-;not reachable / no readable certificate file;-;-;-;-" }
        }
    }
    return $res
}

#------------------------------------------------------------------------------
# ihwt-nginx-service - Windows: how the service starts Nginx, "key;value" lines (2026-12-07.3).
# A wrapper (NSSM, WinSW, srvany) hides the program: Win32_Service.PathName only shows the
# wrapper, the real values are in HKLM\SYSTEM\CurrentControlSet\Services\<svc>\Parameters.
# Values of AppEnvironmentExtra are never printed (names only). Read-only; empty on Linux.
# ihwt-writable-by PATH [PATH ...] - who may write these files / directories (Allow entries with
# FullControl / Modify / Write), returned as two "key;value" tails: all identities, and those that
# are not administrators (Users, Authenticated Users, Everyone, INTERACTIVE, Domain Users - also
# the German names). Reason: a service program that an ordinary user may replace runs his
# program with the rights of the service at the next start (2026-12-07.5).
function ihwt-writable-by {
    param([string[]] $Paths)
    $all = New-Object System.Collections.Generic.List[string]
    foreach ($p in @($Paths | Where-Object { $_ })) {
        $acl = Get-Acl -LiteralPath $p -ErrorAction Stop
        foreach ($a in @($acl.Access)) {
            if ($a.AccessControlType -eq 'Allow' -and ("$($a.FileSystemRights)" -match 'FullControl|Modify|Write|ChangePermissions|TakeOwnership')) {
                $id = "$($a.IdentityReference)"; if (-not $all.Contains($id)) { $all.Add($id) }
            }
        }
    }
    $weak = @($all | Where-Object { $_ -match '(?i)\\Users$|Authenticated Users|Everyone|\\INTERACTIVE$|Domain Users|\\Benutzer$|Authentifizierte Benutzer|^Jeder$|\\INTERAKTIV$|Dom.nen-Benutzer' })
    return @((@($all | Sort-Object) -join ', '), $(if ($weak.Count) { (@($weak | Sort-Object) -join ', ') } else { 'no' }))
}
function ihwt-nginx-service {
    if (-not $IHWT_ON_WINDOWS) { return @() }
    $res = New-Object System.Collections.Generic.List[string]
    foreach ($s in @(Get-CimInstance Win32_Service -ErrorAction SilentlyContinue)) {
        $pn = "$($s.PathName)"; $par = "HKLM:\SYSTEM\CurrentControlSet\Services\$($s.Name)\Parameters"
        $n = Get-ItemProperty -LiteralPath $par -ErrorAction SilentlyContinue
        $app = $(if ($n -and $n.PSObject.Properties['Application']) { "$($n.Application)" } else { "" })
        $wrapper = ""
        if ($pn -match '(?i)nssm(\.exe)?' -and $app -match '(?i)nginx') { $wrapper = "nssm" }
        elseif ($pn -match '(?i)srvany' -and $app -match '(?i)nginx') { $wrapper = "srvany" }
        elseif ($pn -match '(?i)nginx\.exe') { $wrapper = "direct"; $app = ($pn -replace '^"([^"]+)".*$', '$1') -replace '^(\S+).*$', '$1' }
        elseif ($pn -match '(?i)nginx') { $wrapper = "winsw" }
        else { continue }
        $wexe = ($pn -replace '^"([^"]+)".*$', '$1') -replace '^(\S+\.exe).*$', '$1'
        $res.Add("service;$($s.Name)"); $res.Add("display_name;$($s.DisplayName)")
        $res.Add("wrapper;$wrapper"); $res.Add("wrapper_exe;$wexe")
        try { $res.Add("wrapper_version;$((Get-Item -LiteralPath $wexe -ErrorAction Stop).VersionInfo.FileVersion)") } catch { $res.Add("wrapper_version;") }
        # who may replace the wrapper program (file and its directory)? (2026-12-07.5)
        try { $wb = ihwt-writable-by @($wexe, (Split-Path -Parent $wexe)); $res.Add("wrapper_writable_by;$($wb[0])"); $res.Add("wrapper_writable_by_non_admins;$($wb[1])") }
        catch { $res.Add("wrapper_writable_by;not readable ($($_.Exception.Message))"); $res.Add("wrapper_writable_by_non_admins;unknown") }
        $res.Add("state;$($s.State)"); $res.Add("start_mode;$($s.StartMode)"); $res.Add("account;$($s.StartName)")
        $svk = Get-ItemProperty -LiteralPath "HKLM:\SYSTEM\CurrentControlSet\Services\$($s.Name)" -ErrorAction SilentlyContinue
        $res.Add("delayed_autostart;$(if ($svk -and $svk.PSObject.Properties['DelayedAutostart'] -and $svk.DelayedAutostart) { 'yes' } else { 'no' })")
        $res.Add("application;$app")
        if ($n) {
            foreach ($k in @('AppDirectory', 'AppParameters', 'AppStdout', 'AppStderr', 'AppRotateFiles', 'AppRotateOnline', 'AppRotateSeconds', 'AppRotateBytes')) {
                $res.Add(("{0};{1}" -f ($k -creplace '([a-z])([A-Z])', '$1_$2').ToLower(), $(if ($n.PSObject.Properties[$k]) { (@($n.$k)) -join ' ' } else { '' })))
            }
            $ee = @(); foreach ($k in @('AppEnvironmentExtra', 'AppEnvironment')) { if ($n.PSObject.Properties[$k]) { $ee += @(@($n.$k) | ForEach-Object { ("$_" -split '=', 2)[0] + "=<set>" }) } }
            $res.Add("app_environment;$($ee -join ' ')")
            $ax = Get-ItemProperty -LiteralPath "$par\AppExit" -ErrorAction SilentlyContinue
            $res.Add("app_exit_default;$(if ($ax -and $ax.PSObject.Properties['(default)']) { $ax.'(default)' } else { '' })")
        }
        # does the service point to a link (next update = switch the link) or to a versioned directory?
        $dir = $(if ($n -and $n.PSObject.Properties['AppDirectory'] -and $n.AppDirectory) { "$($n.AppDirectory)" } elseif ($app) { Split-Path -Parent $app } else { "" })
        $ptl = "unknown"
        if ($dir -and (Test-Path -LiteralPath $dir)) {
            $it = Get-Item -LiteralPath $dir -Force
            if ($it.PSObject.Properties['LinkType'] -and $it.LinkType) { $ptl = "yes ($dir -> $(@($it.Target) -join ' '))" }
            elseif ($dir -match '(?i)nginx[-_]?\d') { $ptl = "no (versioned directory $dir)" }
            else { $ptl = "no (real directory $dir)" }
        }
        $res.Add("points_to_link;$ptl")
        # a link to the same directory that the service does not use (2026-12-14.1)
        $li = (ihwt-link-info $dir) -split ';', 2
        $res.Add("unused_link;$(if ($li[0] -eq 'unused') { $li[1] } elseif ($li[0] -eq 'unknown') { 'unknown' } else { 'none' })")
        # \b: the line "REBOOT_MESSAGE :" of sc.exe is no action (until 2026-12-14.3 it made the value empty)
        $qf = (ihwt-exec "sc.exe" @("qfailure", $s.Name) -TimeoutSec 15).Out
        $acts = @([regex]::Matches("$qf", '(?im)^\s*(?:FAILURE_ACTIONS|FEHLERAKTIONEN)?\s*:?\s*(RESTART|NEUSTART|REBOOT|RUN PROCESS)\b[^\r\n]*') | ForEach-Object { $_.Value.Trim() -replace '^[A-Z_]+\s*:\s*', '' })
        $res.Add("recovery;$(if ($acts.Count) { $acts -join ' | ' } else { 'none (service is not restarted by Windows)' })")
    }
    return $res.ToArray()
}
# Outgoing proxy of the host (2026-12-07.4): where would a download from this host go?
# Read-only, NO connection is opened and no PAC file is fetched - only settings are read:
#   proxy;<source>;<key>;<value>      (value = rest of the line, may contain ';')
#   summary;<n> proxy value(s): ... | none found
# Sources: environment (process / user / machine), WinHTTP (netsh, text in the OS language),
# WinINET of THIS user and of the machine / policy, Java (domain scripts, net.properties of
# the JDKs, running java processes). Credentials inside a proxy URL are masked.
function ihwt-outbound-proxy {
    param([string] $DomainHome = "", [string[]] $JavaHomes = @())
    $res = New-Object System.Collections.Generic.List[string]
    $hits = New-Object System.Collections.Generic.List[string]
    $jre = '-D(?:https?|ftp)\.(?:proxyHost|proxyPort|nonProxyHosts)=[^\s"]+'
    function _px_add { param([string] $Src, [string] $Key, [string] $Val, [bool] $Hit = $false)
        $v = ("$Val".Trim() -replace '(://)[^/@\s]+@', '$1***MASKED***@')
        if (-not $v) { return }
        $row = "proxy;$Src;$Key;$v"
        if (-not $res.Contains($row)) { $res.Add($row) }
        $hv = $(if ($Key -eq 'java') { ($v -replace '^[A-Za-z.]+\s*=\s*', '') } else { $v })
        if ($Hit -and $hv -and -not $hits.Contains($hv)) { $hits.Add($hv) }
    }
    foreach ($sc in @('Process', 'User', 'Machine')) {
        foreach ($n in @('HTTP_PROXY', 'HTTPS_PROXY', 'ALL_PROXY', 'NO_PROXY')) {
            $v = ""; try { $v = [Environment]::GetEnvironmentVariable($n, $sc) } catch { }
            if ($v) { _px_add "environment ($sc)" $n $v ($n -ne 'NO_PROXY') }
        }
        foreach ($n in @('JAVA_TOOL_OPTIONS', '_JAVA_OPTIONS', 'JAVA_OPTIONS')) {
            $v = ""; try { $v = [Environment]::GetEnvironmentVariable($n, $sc) } catch { }
            if ($v) { foreach ($m in [regex]::Matches($v, $jre)) { _px_add "environment $n ($sc)" "java" ($m.Value -replace '^-D', '') ($m.Value -cmatch '\.proxyHost=') } }
        }
    }
    if ($IHWT_ON_WINDOWS) {
        try {
            $r = ihwt-exec "$env:SystemRoot\System32\netsh.exe" @("winhttp", "show", "proxy") -TimeoutSec 30
            foreach ($l in ("$($r.Out)" -split "`n")) { $t = $l.Trim(); if ($t) { _px_add "WinHTTP (netsh winhttp show proxy)" "line" $t ($t -match '[:=]\s*\S*[A-Za-z0-9\]]:\d{2,5}') } }
        } catch { _px_add "WinHTTP (netsh winhttp show proxy)" "line" "not readable: $($_.Exception.Message)" }
        $keys = @(
            @("WinINET (this user: $([Environment]::UserName))", 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings'),
            @("WinINET (machine)", 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Internet Settings'),
            @("WinINET (policy, machine)", 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CurrentVersion\Internet Settings'),
            @("WinINET (policy, this user)", 'HKCU:\Software\Policies\Microsoft\Windows\CurrentVersion\Internet Settings'))
        foreach ($k in $keys) {
            $p = Get-ItemProperty -LiteralPath $k[1] -ErrorAction SilentlyContinue
            if (-not $p) { continue }
            $en = $(if ($p.PSObject.Properties['ProxyEnable']) { "$($p.ProxyEnable)" } else { "" })
            foreach ($n in @('ProxyEnable', 'ProxyServer', 'ProxyOverride', 'AutoConfigURL', 'ProxySettingsPerUser')) {
                if (-not $p.PSObject.Properties[$n]) { continue }
                $hit = (($n -eq 'ProxyServer' -and $en -eq '1') -or $n -eq 'AutoConfigURL')
                _px_add $k[0] $n "$($p.$n)" $hit
            }
        }
    }
    if ($DomainHome) {
        foreach ($n in @('setDomainEnv', 'setUserOverrides', 'setStartupEnv', 'startWebLogic')) {
            foreach ($e in @('.cmd', '.sh')) {
                $f = Join-Path (Join-Path $DomainHome "bin") "$n$e"
                if (-not (Test-Path -LiteralPath $f -PathType Leaf)) { continue }
                $tx = ""; try { $tx = ((Get-Content -LiteralPath $f -ErrorAction Stop | Where-Object { $_ -notmatch '^\s*(#|@?rem\b|::)' }) -join "`n") } catch { }
                foreach ($m in [regex]::Matches($tx, $jre)) { _px_add $f "java" ($m.Value -replace '^-D', '') ($m.Value -cmatch '\.proxyHost=') }
            }
        }
    }
    foreach ($j in @($JavaHomes | Where-Object { $_ } | Sort-Object -Unique)) {
        foreach ($rel in @('conf', 'jre\lib', 'lib')) {
            $f = Join-Path (Join-Path $j $rel) "net.properties"
            if (-not (Test-Path -LiteralPath $f -PathType Leaf)) { continue }
            try {
                foreach ($l in (Get-Content -LiteralPath $f -ErrorAction Stop)) {
                    if ($l -match '^\s*((https?|ftp)\.proxy(Host|Port)\s*=.*|java\.net\.useSystemProxies\s*=\s*true.*)$') { _px_add $f "java" $l ($l -cmatch '\.proxyHost\s*=') }
                }
            } catch { }
        }
    }
    try {
        $jp = @()
        if ($IHWT_ON_WINDOWS) { $jp = @(Get-CimInstance Win32_Process -Filter "Name='java.exe' OR Name='javaw.exe'" -ErrorAction SilentlyContinue | ForEach-Object { "$($_.CommandLine)" }) }
        foreach ($c in $jp) { foreach ($m in [regex]::Matches($c, $jre)) { _px_add "running java processes" "java" ($m.Value -replace '^-D', '') ($m.Value -cmatch '\.proxyHost=') } }
    } catch { }
    if ($hits.Count) { $res.Add(("summary;{0} proxy value(s): {1}" -f $hits.Count, ($hits -join ', '))) }
    else { $res.Add("summary;none found (environment, WinHTTP, WinINET of this user / machine / policy, Java) - a transparent proxy or a firewall rule is not visible from the host") }
    return ($res -join "`n")
}

# ihwt-nginx-error-pattern MESSAGE - one line of the Nginx error log (without time and level)
# -> its pattern: process / connection numbers, client, request, host and every quoted
# value (paths, URLs with parameters) are removed, only the upstream target (scheme://host:port)
# stays. So equal causes count as one and no request data leaves the host. (2026-12-07.7)
function ihwt-nginx-error-pattern {
    param([string] $Msg)
    $m = $Msg -replace '^\d+#\d+: ', '' -replace '^\*\d+ ', ''
    $up = ""; if ($m -match 'upstream: "([a-z]+://[^/"]+)') { $up = $Matches[1] }
    $m = $m -replace ', client: .*$', ''
    $m = $m -replace '"[^"]*"', '"..."'
    $m = $m -replace '[A-Za-z]:[\\/]\S+', '<path>' -replace '(^|\s)/[^\s/]+/\S+', '$1<path>'
    $m = $m -replace '\b\d{1,3}(\.\d{1,3}){3}(:\d+)?\b', '<ip>'
    $m = $m -replace '\b[0-9a-fA-F]{12,}\b', '<id>'
    if ($up) { $m = "$m | upstream $up" }
    $m = ($m -replace ';', ',').Trim()
    if ($m.Length -gt 220) { $m = $m.Substring(0, 220) + "..." }
    return $m
}
# ihwt-nginx-error-top FILES [DAYS] - the error logs of Nginx, last DAYS days (default 14,
# IHWT_NGX_ERR_DAYS): lines per level and the 10 most frequent patterns of the levels
# emerg / alert / crit / error / warn. A file larger than 64 MB is read from its end only.
# Read-only; the file is opened shared (Nginx keeps writing).
function ihwt-nginx-error-top {
    param($Files, [int] $Days = 0)
    if ($Days -le 0) { $Days = 14; if ("$env:IHWT_NGX_ERR_DAYS" -match '^\d+$' -and [int]$env:IHWT_NGX_ERR_DAYS -gt 0) { $Days = [int]$env:IHWT_NGX_ERR_DAYS } }
    $res = New-Object System.Collections.Generic.List[string]
    $cut = (Get-Date).AddDays(-$Days).ToString('yyyy\/MM\/dd HH\:mm\:ss', [Globalization.CultureInfo]::InvariantCulture)
    $top = @{}; $last = @{}; $max = 64MB
    foreach ($f in @($Files)) {
        if (-not $f) { continue }
        $lev = @{}; $n = 0; $scan = [long]0
        try {
            $fs = New-Object IO.FileStream($f, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
            try {
                if ($fs.Length -gt $max) { [void]$fs.Seek(-$max, [IO.SeekOrigin]::End) }
                $scan = $fs.Length - $fs.Position
                $sr = New-Object IO.StreamReader($fs)
                while ($null -ne ($l = $sr.ReadLine())) {
                    if ($l.Length -lt 24 -or $l -notmatch '^(\d{4}/\d\d/\d\d \d\d:\d\d:\d\d) \[(\w+)\] (.*)$') { continue }
                    $ts = $Matches[1]; $lv = $Matches[2]; $msg = $Matches[3]
                    if ([string]::CompareOrdinal($ts, $cut) -lt 0) { continue }
                    $n++
                    if ($lev.ContainsKey($lv)) { $lev[$lv]++ } else { $lev[$lv] = 1 }
                    if ($lv -notmatch '^(emerg|alert|crit|error|warn)$') { continue }
                    $k = "$lv;" + (ihwt-nginx-error-pattern $msg)
                    if ($top.ContainsKey($k)) { $top[$k]++ } else { $top[$k] = 1 }
                    $last[$k] = $ts
                }
            } finally { $fs.Dispose() }
        } catch { $res.Add("errors;$f;not readable as $([Environment]::UserName)"); continue }
        $lv_s = (@($lev.Keys | Sort-Object | ForEach-Object { "$_=$($lev[$_])" }) -join ',')
        $res.Add(("errors;{0};days={1};scanned_bytes={2};lines={3};levels={4}" -f $f, $Days, $scan, $n, $(if ($lv_s) { $lv_s } else { "-" })))
    }
    foreach ($k in @($top.Keys | Sort-Object @{ Expression = { $top[$_] }; Descending = $true }, @{ Expression = { $_ } } | Select-Object -First 10)) {
        $i = $k.IndexOf(';')
        $res.Add(("errtop;{0};{1};{2};{3}" -f $top[$k], $k.Substring(0, $i), ($last[$k] -replace '/', '-'), $k.Substring($i + 1)))
    }
    return $res.ToArray()
}

# ihwt-nginx-logs INSTALLS FLAT [SERVICE_LINES] - Nginx log files and their rotation, "key;value"
# lines, the keys of ihwt_nginx_logs (bash) (2026-12-07.3). Windows: nobody rotates by itself -
# a scheduled task has to (tools/powershell/rotate_logs_nginx.ps1), and it must run under the
# account of the Nginx service ("nginx -s reopen" is refused for another account).
#   logdir;<dir>;files=<n>;bytes=<sum>;largest=<name> <bytes>;rotated=<n>;newest_rotated=<date>
#   file;<path>;<bytes>;<last write>                     the live *.log files
#   task;<name>;user=<u>;last_run=<t>;result=<code>;same_account=<yes|no|unknown>;state=<Ready|Disabled|...>
#   rotation;<task|rotated files only|logrotate|none|unknown>;<detail>
#   errors;<file>;days=<n>;scanned_bytes=<n>;lines=<n>;levels=<level>=<n>,...   (2026-12-07.7)
#   errtop;<count>;<level>;<last seen>;<pattern>          the 10 most frequent patterns
# real size of a file that another process holds open: the directory entry (Get-ChildItem) can
# still show the old size, 0 for a new log. Opened read-only with full sharing (2026-12-14.2).
function ihwt-file-len {
    param([string] $Path, [long] $Default = 0)
    try { $s = [IO.File]::Open($Path, [IO.FileMode]::Open, [IO.FileAccess]::Read, ([IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete)); try { return [long]$s.Length } finally { $s.Dispose() } }
    catch { return $Default }
}
function ihwt-nginx-logs {
    param($Installs, $Flat, $Svc = @())
    $res = New-Object System.Collections.Generic.List[string]
    $dirs = New-Object System.Collections.Generic.List[string]
    foreach ($i in @($Installs)) { if ($i.Exe) { $d = Join-Path (Split-Path -Parent $i.Exe) "logs"; if (-not $dirs.Contains($d)) { $dirs.Add($d) } } }
    foreach ($l in @($Flat | Where-Object { $_ -notmatch '^\s*#' })) {
        if ($l -match '^\s*(access_log|error_log)\s+([A-Za-z]:[\\/][^\s;]+|/[^\s;]+)') { $d = Split-Path -Parent ($Matches[2] -replace '/', [IO.Path]::DirectorySeparatorChar); if ($d -and -not $dirs.Contains($d)) { $dirs.Add($d) } }
    }
    if (-not $IHWT_ON_WINDOWS -and -not $dirs.Contains("/var/log/nginx")) { $dirs.Add("/var/log/nginx") }
    $rot_re = '(-\d{8}(_\d{6})?\.log|\.zip|\.gz|\.log-\d+|\.log\.\d+)$'
    $nrot = 0; $newest = ""; $biggest = 0
    foreach ($d in $dirs) {
        if (-not (Test-Path -LiteralPath $d)) { continue }
        $fs = @(Get-ChildItem -LiteralPath $d -File -Force -ErrorAction SilentlyContinue | ForEach-Object {
            [pscustomobject]@{ Name = $_.Name; FullName = $_.FullName; LastWriteTime = $_.LastWriteTime; Length = $(if ($_.Name -match '\.log$') { ihwt-file-len $_.FullName $_.Length } else { $_.Length }) } })
        if (-not $fs.Count -and -not (Get-ChildItem -LiteralPath $d -Force -ErrorAction SilentlyContinue)) {
            try { [void][IO.Directory]::GetFiles($d) } catch { $res.Add("logdir;$d;not readable as $([Environment]::UserName)"); continue }
        }
        $r = @($fs | Where-Object { $_.Name -match $rot_re }); $nrot += $r.Count
        $big = @($fs | Sort-Object Length -Descending | Select-Object -First 1)
        $nr = @($r | Sort-Object LastWriteTime | Select-Object -Last 1)
        if ($nr.Count) { $newest = $nr[0].LastWriteTime.ToString('yyyy-MM-dd') }
        $res.Add(("logdir;{0};files={1};bytes={2};largest={3};rotated={4};newest_rotated={5}" -f $d, $fs.Count, [long](($fs | Measure-Object -Property Length -Sum).Sum), $(if ($big.Count) { "$($big[0].Name) $($big[0].Length)" } else { "-" }), $r.Count, $(if ($nr.Count) { $newest } else { "-" })))
        foreach ($f in @($fs | Where-Object { $_.Name -match '\.log$' -and $_.Name -notmatch $rot_re } | Sort-Object Length -Descending | Select-Object -First 20)) {
            $res.Add(("file;{0};{1};{2}" -f $f.FullName, $f.Length, $f.LastWriteTime.ToString('yyyy-MM-dd HH:mm'))); if ($f.Length -gt $biggest) { $biggest = $f.Length }
        }
    }
    $errf = New-Object System.Collections.Generic.List[string]
    foreach ($d in $dirs) {
        if (-not (Test-Path -LiteralPath $d)) { continue }
        foreach ($f in @(Get-ChildItem -LiteralPath $d -File -Force -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '(?i)error' -and $_.Name -match '\.log$' -and $_.Name -notmatch $rot_re } | Sort-Object LastWriteTime -Descending | Select-Object -First 5)) { $errf.Add($f.FullName) }
    }
    foreach ($l in @(ihwt-nginx-error-top $errf.ToArray())) { $res.Add($l) }
    if ($IHWT_ON_WINDOWS) {
        $acct = ""; foreach ($l in @($Svc)) { if ($l -like 'account;*') { $acct = $l.Substring(8); break } }
        $ua = ($acct -split '[\\@]')[$(if ($acct -match '@') { 0 } else { -1 })]
        # ihwt-task-cmd: a task with a COM handler has no Execute - under StrictMode the direct access
        # threw, the catch hid it and the report said "no scheduled task" (seen 2026-12-14)
        $tasks = @(); $terr = ""
        try { $tasks = @(Get-ScheduledTask -ErrorAction Stop | Where-Object { "$($_.TaskName) $(ihwt-task-cmd $_)" -match '(?i)n(gin|gni)x' }) } catch { $terr = "$($_.Exception.Message)" -replace '[;\r\n]+', ' ' }
        $noff = @($tasks | Where-Object { (ihwt-objprop $_ 'State') -eq 'Disabled' }).Count
        foreach ($t in $tasks) {
            $ti = $null; try { $ti = $t | Get-ScheduledTaskInfo -ErrorAction Stop } catch { }
            $tu = "$($t.Principal.UserId)"; $ut = ($tu -split '[\\@]')[$(if ($tu -match '@') { 0 } else { -1 })]
            $same = $(if (-not $acct -or -not $tu) { "unknown" } elseif ($ut -ieq $ua -or ($ut -match '(?i)^(SYSTEM|S-1-5-18)$' -and $acct -match '(?i)LocalSystem')) { "yes" } else { "no" })
            $res.Add(("task;{0};user={1};last_run={2};result={3};same_account={4};state={5}" -f "$($t.TaskPath)$($t.TaskName)", $tu, $(if ($ti -and $ti.LastRunTime) { $ti.LastRunTime.ToString('yyyy-MM-dd HH:mm') } else { "-" }), $(if ($ti) { $ti.LastTaskResult } else { "-" }), $same, (ihwt-objprop $t 'State')))
        }
        if ($terr) { $res.Add("rotation;unknown;scheduled tasks not readable: $terr") }
        elseif ($tasks.Count -gt $noff) {
            $bad = @($res | Where-Object { $_ -like 'task;*same_account=no' }).Count
            $res.Add("rotation;task;$($tasks.Count) scheduled task(s) with nginx in the action$(if ($bad) { " - $bad run under another account than the service ($acct): 'nginx -s reopen' is refused" })$(if ($newest) { ", newest rotated file $newest" } else { ", but no rotated file in the log directory - check the last result of the task" })")
        } elseif ($nrot) { $res.Add("rotation;rotated files only;$nrot rotated / packed file(s) in the log directory (newest $newest) but no scheduled task with nginx in the action - rotated by hand or by a task under another name") }
        else { $res.Add("rotation;none;no $(if ($noff) { 'active ' })scheduled task and no rotated file - the logs grow without limit (largest live log $biggest bytes)") }
    } else {
        $lr = @(Get-ChildItem -Path /etc/logrotate.d -File -ErrorAction SilentlyContinue | Where-Object { (Get-Content -LiteralPath $_.FullName -Raw -ErrorAction SilentlyContinue) -match '/nginx' } | Select-Object -First 1)
        if ($lr.Count) { $res.Add("rotation;logrotate;$($lr[0].FullName)$(if ($newest) { ", newest rotated file $newest" })") }
        else { $res.Add("rotation;none;no logrotate configuration for nginx in /etc/logrotate.d") }
    }
    return $res.ToArray()
}
# ihwt-nginx-features LINES - flattened Nginx configuration -> "key;yes (<n> line(s))" / "key;no"
# for the directives a security advisory of nginx.org depends on (the keys of ihwt_nginx_features,
# bash; 80-FMW-Architecture/nginx_architecture.md section 5). Comment lines do not count. (2026-12-07.2)
function ihwt-nginx-features {
    param($Lines)
    $f = @($Lines | Where-Object { $_ -notmatch '^\s*#' })
    $rules = @(
        @('http2', '(^|[;{])\s*http2\s+on|(^|[;{])\s*listen\s[^;]*\shttp2([\s;]|$)'),
        @('http3_quic', '(^|[;{])\s*http3\s+on|(^|[;{])\s*listen\s[^;]*\squic([\s;]|$)'),
        @('ssl_early_data', '(^|[;{])\s*ssl_early_data\s+on'),
        @('tls13_named', '(^|[;{])\s*ssl_protocols\s[^;]*TLSv1\.3'),
        @('ssl_protocols_set', '(^|[;{])\s*ssl_protocols\s'),
        @('ssl_listener', '(^|[;{])\s*listen\s[^;]*\sssl([\s;]|$)'),
        @('ssl_session_tickets_off', '(^|[;{])\s*ssl_session_tickets\s+off'),
        @('resolver', '(^|[;{])\s*resolver\s'),
        @('alias', '(^|[;{])\s*alias\s'),
        @('try_files', '(^|[;{])\s*try_files\s'),
        @('rewrite', '(^|[;{])\s*rewrite\s'),
        @('rewrite_module', '(^|[;{])\s*(rewrite|if|set|return)[\s(]'),
        @('map', '(^|[;{])\s*map\s'),
        @('aio', '(^|[;{])\s*aio\s+(on|threads)'),
        @('ssi', '(^|[;{])\s*ssi\s+on'),
        @('stream', '(^|[;{])\s*stream\s*\{'),
        @('ssl_preread', '(^|[;{])\s*ssl_preread\s+on'),
        @('mail', '(^|[;{])\s*mail\s*\{'),
        @('proxy_protocol', 'proxy_protocol'),
        @('charset', '(^|[;{])\s*charset\s'),
        @('slice', '(^|[;{])\s*slice\s'),
        @('dav', '(^|[;{])\s*dav_methods\s'),
        @('mp4', '(^|[;{])\s*mp4\s*;'),
        @('scgi_uwsgi', '(^|[;{])\s*(scgi_pass|uwsgi_pass)\s'),
        @('grpc_proxy_v2', '(^|[;{])\s*grpc_pass\s|(^|[;{])\s*proxy_http_version\s+2'),
        @('proxy_ssl_upstream', '(^|[;{])\s*(proxy_pass|grpc_pass)\s+(https|grpcs)://')
    )
    foreach ($r in $rules) {
        $n = @($f | Where-Object { $_ -cmatch $r[1] }).Count
        if ($n) { "{0};yes ({1} line(s))" -f $r[0], $n } else { "{0};no" -f $r[0] }
    }
}
# Nginx patch facts - "key;value" lines, the keys of ihwt_nginx_patch (bash)
# plus the Windows keys (Nginx on Windows is installed by hand: no package
# manager, OpenSSL linked statically into nginx.exe)
#------------------------------------------------------------------------------
function ihwt-nginx-patch {
    param($Installs = $null)
    if ($null -eq $Installs) { $Installs = ihwt-nginx-installs }
    $Installs = @($Installs | Where-Object { $_.Exe -and (Test-Path -LiteralPath $_.Exe -PathType Leaf) })
    if (-not $Installs.Count) { return @("installed;no") }
    # the running one first, it is what the clients reach
    $main = @($Installs | Sort-Object @{ e = { if ($_.Pid) { 0 } else { 1 } } }, Exe)[0]
    $res = New-Object System.Collections.Generic.List[string]
    $res.Add("installed;yes"); $res.Add("binary;$($main.Exe)")
    $v = (ihwt-exec $main.Exe @("-V") -TimeoutSec 30).Out
    $ver = if ($v -match 'nginx version: nginx/(\S+)') { $Matches[1] } else { "" }
    $res.Add("version;$ver")
    $res.Add("openssl;$(if ($v -match '(?m)^built with (.+)$') { $Matches[1].Trim() } else { '' })")
    $mp = if ($v -match '--modules-path=(\S+)') { $Matches[1] } else { "" }
    $res.Add("dynamic_modules_dir;$mp")
    if ($ver -match '^\d+\.(\d+)\.') { $res.Add("line;$(if ([int]$Matches[1] % 2) { 'mainline (odd minor version)' } else { 'stable (even minor version)' })") }
    $fi = Get-Item -LiteralPath $main.Exe -Force
    $res.Add("binary_date;$($fi.LastWriteTime.ToString('yyyy-MM-dd'))")
    if ($IHWT_ON_WINDOWS) {
        $res.Add("package;none (installed by hand - no patches through a package manager)")
        $res.Add("origin;manual install (Windows)")
        $res.Add("file_version;$($fi.VersionInfo.FileVersion)")
        $res.Add("started_by;$($main.StartedBy)")
        $res.Add("config;$($main.Conf)")
        # who may write into the nginx directory (a directory below C:\ is often
        # writable for every user) - only the entries with write rights
        try {
            $acl = Get-Acl -LiteralPath (Split-Path -Parent $main.Exe)
            $wr = @($acl.Access | Where-Object { $_.AccessControlType -eq 'Allow' -and ("$($_.FileSystemRights)" -match 'FullControl|Modify|Write') } | ForEach-Object { "$($_.IdentityReference)" } | Sort-Object -Unique)
            $res.Add("writable_by;$($wr -join ', ')")
            $weak = @($wr | Where-Object { $_ -match '(?i)\\Users$|Authenticated Users|Everyone|\\Benutzer$|Authentifizierte Benutzer|Jeder' })
            $res.Add("writable_by_non_admins;$(if ($weak.Count) { $weak -join ', ' } else { 'no' })")
        } catch { $res.Add("writable_by;not readable ($_)") }
    } else {
        $pk = (ihwt-exec "rpm" @("-qf", "--qf", "%{NAME} %{VERSION}-%{RELEASE}", $main.Exe) -TimeoutSec 30).Out.Trim()
        if ($pk -and $pk -notmatch 'not owned|ERROR') { $res.Add("package;$pk"); $res.Add("origin;OS repository (rpm)") }
        else { $res.Add("package;none (built / copied by hand - no patches through dnf)"); $res.Add("origin;own build") }
    }
    if ($main.Pid) {
        $res.Add("master_pid;$($main.Pid)")
        if ($main.Started) {
            $started = [datetime]$main.Started
            $res.Add("master_started;$($started.ToString('yyyy-MM-dd HH:mm'))")
            $res.Add("restart_pending;$(if ($fi.LastWriteTime -gt $started) { 'yes (nginx binary newer than the running master)' } else { 'no' })")
        }
    } else { $res.Add("master_pid;not running") }
    $others = @($Installs | Where-Object { $_.Exe -ne $main.Exe })
    $res.Add("installs;$($Installs.Count)$(if ($others.Count) { ' - also: ' + (@($others | ForEach-Object { "$($_.Exe) ($($_.StartedBy))" }) -join '; ') })")
    return $res.ToArray()
}

#------------------------------------------------------------------------------
# OS update state (Windows): updates not installed from the Windows Update
# Agent CACHE (offline search of the last scan - no network forced), with a
# timeout. "N advisories (C critical/important, ...)" like ihwt_os_advisories.
#------------------------------------------------------------------------------
function ihwt-os-advisories {
    param([int] $TimeoutSec = 180, [string] $ListFile = "")
    if (-not $IHWT_ON_WINDOWS) { return "not available (no Windows)" }
    $job = Start-Job -ScriptBlock {
        try {
            $s = New-Object -ComObject Microsoft.Update.Session
            $q = $s.CreateUpdateSearcher(); $q.Online = $false
            $r = $q.Search("IsInstalled=0 and Type='Software' and IsHidden=0")
            foreach ($u in $r.Updates) { "{0};{1};{2}" -f $(if ($u.MsrcSeverity) { $u.MsrcSeverity } else { "-" }), (@($u.KBArticleIDs) -join ','), $u.Title }
        } catch { "ERROR;$_" }
    }
    if (-not (Wait-Job $job -Timeout $TimeoutSec)) { Stop-Job $job; Remove-Job $job -Force; return "not available (Windows Update search timed out after $TimeoutSec s)" }
    $l = @(Receive-Job $job); Remove-Job $job -Force
    if ($l.Count -and "$($l[0])" -like 'ERROR;*') { return "not available ($("$($l[0])".Substring(6)))" }
    if ($ListFile) { ihwt-write-file $ListFile $l }
    $c = @($l | Where-Object { $_ -match '^(Critical|Important);' }).Count
    return ("{0} advisories ({1} critical/important, Windows Update cache)" -f $l.Count, $c)
}

#------------------------------------------------------------------------------
# ORACLE_HOME / DOMAIN_HOME of the host (collector and export alike):
# parameter / environment, running WebLogic (-Dweblogic.home), registry
# HKLM\SOFTWARE\Oracle (ORACLE_HOME with OPatch + wlserver), usual directories;
# DOMAIN_HOME from domain-registry.xml, else -Dweblogic.RootDirectory.
# Returns @{ OH = ...; DH = ... } ("" when not found)
#------------------------------------------------------------------------------
function ihwt-find-homes {
    param([string] $OracleHome, [string] $DomainHome, $Procs = $null)
    if ($null -eq $Procs) { $Procs = ihwt-procs }
    if (-not (ihwt-isdir ($(if ("$OracleHome") { Join-Path "$OracleHome" "OPatch" } else { "" })))) {
        $OracleHome = ""
        foreach ($p in $Procs) {
            if ("$($p.CommandLine)" -match '-Dweblogic\.home="?([^"\s]+?)[\\/]wlserver[\\/]server') { $OracleHome = $Matches[1]; break }
        }
        if (-not (ihwt-isdir ($(if ("$OracleHome") { Join-Path "$OracleHome" "OPatch" } else { "" }))) -and $IHWT_ON_WINDOWS) {
            $OracleHome = ""
            foreach ($k in @(Get-ChildItem -LiteralPath "HKLM:\SOFTWARE\Oracle" -ErrorAction SilentlyContinue)) {
                $v = (Get-ItemProperty -LiteralPath $k.PSPath -Name ORACLE_HOME -ErrorAction SilentlyContinue).ORACLE_HOME
                if ($v -and (ihwt-isdir (Join-Path $v "OPatch")) -and (ihwt-isdir (Join-Path $v "wlserver"))) { $OracleHome = $v; break }
            }
            if (-not $OracleHome) {
                foreach ($d in @("C:", "D:", "E:")) {
                    foreach ($s in @("\Oracle\Middleware\Oracle_Home", "\Oracle\Oracle_Home", "\Oracle\fmw", "\app\oracle\fmw", "\oracle\product\mw")) {
                        if (ihwt-isdir "$d$s\OPatch") { $OracleHome = "$d$s"; break }
                    }
                    if ($OracleHome) { break }
                }
            }
        }
        if (-not $OracleHome -and -not $IHWT_ON_WINDOWS) {
            foreach ($c in @("/oracle/product/mw", "/u01/app/oracle/fmw", "/u01/oracle/fmw", "/u01/app/oracle/middleware", "/u01/oracle/middleware")) {
                if (ihwt-isdir "$c/OPatch") { $OracleHome = $c; break }
            }
        }
    }
    if (-not (ihwt-isdir ($(if ("$OracleHome") { Join-Path "$OracleHome" "OPatch" } else { "" })))) { $OracleHome = "" }
    if (-not $DomainHome -and $OracleHome -and (Test-Path -LiteralPath (Join-Path $OracleHome "domain-registry.xml"))) {
        $m = Select-String -LiteralPath (Join-Path $OracleHome "domain-registry.xml") -Pattern 'location="([^"]*)"' | Select-Object -First 1
        if ($m) { $DomainHome = $m.Matches[0].Groups[1].Value }
    }
    if (-not $DomainHome) {
        foreach ($p in $Procs) { if ("$($p.CommandLine)" -match '-Dweblogic\.RootDirectory="?([^"\s]+)') { $DomainHome = $Matches[1]; break } }
    }
    if ($DomainHome -and -not (Test-Path -LiteralPath (ihwt-jp @($DomainHome, "config", "config.xml")))) { $DomainHome = "" }
    return @{ OH = $OracleHome; DH = $DomainHome }
}

#------------------------------------------------------------------------------
# Paths, text files, strings
#------------------------------------------------------------------------------
# ihwt-fwd PATH - "/" instead of "\" (D:/Oracle/...) - every path in the derived
# files of the export, so the analyses on our side (basename, prefixes) read
# Windows and Linux archives alike; Windows accepts "/" too
function ihwt-fwd { param([string] $p) return ($p -replace '\\', '/') }
# ihwt-under PATH BASE - $true when PATH is BASE or below it (case-insensitive
# on Windows, "\" and "/" alike)
function ihwt-under {
    param([string] $p, [string] $b)
    if (-not $p -or -not $b) { return $false }
    $p = (ihwt-fwd $p).TrimEnd('/'); $b = (ihwt-fwd $b).TrimEnd('/')
    $cmp = $(if ($IHWT_ON_WINDOWS) { [StringComparison]::OrdinalIgnoreCase } else { [StringComparison]::Ordinal })
    return ($p.Equals($b, $cmp) -or $p.StartsWith("$b/", $cmp))
}
# ihwt-is-text FILE - like "grep -Iq ." (not empty, no NUL byte in the first 8 KB)
function ihwt-is-text {
    param([string] $f)
    try {
        $fs = ihwt-open-shared $f
        try { $buf = New-Object byte[] 8192; $n = $fs.Read($buf, 0, 8192) } finally { $fs.Close() }
        if ($n -le 0) { return $false }
        return ([Array]::IndexOf($buf, [byte]0, 0, $n) -lt 0)
    } catch { return $false }
}
# ihwt-strings FILE MINLEN - printable ASCII runs like "strings -n MINLEN"
function ihwt-strings {
    param([string] $f, [int] $Min = 4)
    try { $s = [Text.Encoding]::GetEncoding(28591).GetString([IO.File]::ReadAllBytes($f)) } catch { return @() }
    return @([regex]::Matches($s, "[\x20-\x7E\t]{$Min,}") | ForEach-Object { $_.Value })
}

#------------------------------------------------------------------------------
# Config file parsing (ihwt_cfgval / ihwt_sections / ihwt_keys of bash)
#------------------------------------------------------------------------------
function _ihwt-lines { param([string] $f) if (-not $f -or -not (Test-Path -LiteralPath $f -PathType Leaf)) { return @() }; try { return [IO.File]::ReadAllLines($f) } catch { return @() } }
# ihwt-cfgval FILE KEYREGEX - values of KEY=... (all occurrences, trailing blanks
# removed; case-sensitive like the sed of bash)
function ihwt-cfgval {
    param([string] $f, [string] $Key)
    return @(_ihwt-lines $f | ForEach-Object { if ($_ -cmatch "^\s*$Key\s*=\s*(.*)$") { $Matches[1] -replace '\s+$', '' } })
}
# ihwt-sections FILE - "section`tkey`tvalue" of an ini-like file
function ihwt-sections {
    param([string] $f)
    $s = ""; $res = New-Object System.Collections.Generic.List[string]
    foreach ($l in (_ihwt-lines $f)) {
        if ($l -match '^\s*[#;]') { continue }
        if ($l -match '^\s*\[([^\]]+)\]') { $s = $Matches[1]; continue }
        $i = $l.IndexOf('='); if ($i -lt 0) { continue }
        $k = $l.Substring(0, $i) -replace '\s', ''; $v = $l.Substring($i + 1) -replace '\s+$', ''
        if ($k) { $res.Add("$s`t$k`t$v") }
    }
    return $res.ToArray()
}
# ihwt-keys FILE - "key`tvalue" of a key=value file (no sections)
function ihwt-keys {
    param([string] $f)
    $res = New-Object System.Collections.Generic.List[string]
    foreach ($l in (_ihwt-lines $f)) {
        if ($l -match '^\s*[#;]') { continue }
        $i = $l.IndexOf('='); if ($i -lt 0) { continue }
        $k = $l.Substring(0, $i) -replace '\s', ''; $v = $l.Substring($i + 1) -replace '\s+$', ''
        if ($k) { $res.Add("$k`t$v") }
    }
    return $res.ToArray()
}
# ihwt-font-class FILE_NAME - "class;replacement" (the list of ihwt_font_class)
function ihwt-font-class {
    param([string] $n)
    $d = [char]0x2013   # en dash like the bash version (ASCII source for PS 5.1)
    switch -regex ($n.ToLower()) {
        '^(liberation|dejavu|carlito|caladea)'          { return 'free;OS package (14b-)' }
        '^(arialuni|arial-unicode|arial_unicode)'       { return "ms;DejaVu Sans / Noto (similar $d only needed for non-Latin text)" }
        '^arialn'                                       { return 'ms;Liberation Sans Narrow (identical metrics)' }
        '^(arial|ariblk)'                               { return 'ms;Liberation Sans (identical metrics)' }
        '^times'                                        { return 'ms;Liberation Serif (identical metrics)' }
        '^cour'                                         { return 'ms;Liberation Mono (identical metrics)' }
        '^calibri'                                      { return 'ms;Carlito (identical metrics)' }
        '^cambria'                                      { return 'ms;Caladea (identical metrics) - not set up in 14c yet, see reports_fonts_architecture.md' }
        '^(verdana|tahoma|trebuc|segoe|micross)'        { return "ms;DejaVu Sans (similar $d layout can shift)" }
        '^(georgia|pala|book|constan)'                  { return "ms;Liberation Serif (similar $d layout can shift)" }
        '^(consola|lucon)'                              { return 'ms;Liberation Mono (similar)' }
        '^(wingding|webdings|symbol|marlett)'           { return "ms;none $d symbol font, original TTF needed" }
        '^(candara|corbel|comic|impact|l_10646|gara|century|gothic|franklin)' { return "ms;DejaVu Sans / Liberation (similar $d check)" }
        default                                         { return "customer;none $d must move" }
    }
}

#------------------------------------------------------------------------------
# Windows: Oracle registry environment (KEY_<home>: FORMS_PATH, REPORTS_PATH,
# NLS_LANG, TNS_ADMIN ...) and the machine environment variables Oracle reads.
# Objects Source, Name, Value (empty list on Linux)
#------------------------------------------------------------------------------
function ihwt-registry-env {
    $res = @()
    if (-not $IHWT_ON_WINDOWS) { return $res }
    foreach ($root in @("HKLM:\SOFTWARE\Oracle", "HKLM:\SOFTWARE\WOW6432Node\Oracle")) {
        foreach ($k in @(Get-ChildItem -LiteralPath $root -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -like 'KEY_*' })) {
            $p = Get-ItemProperty -LiteralPath $k.PSPath -ErrorAction SilentlyContinue; if (-not $p) { continue }
            foreach ($pr in $p.PSObject.Properties) {
                if ($pr.Name -like 'PS*') { continue }
                $res += [pscustomobject]@{ Source = ("{0}\{1}" -f ($root -replace '^HKLM:', 'HKLM'), $k.PSChildName); Name = $pr.Name; Value = "$($pr.Value)" }
            }
        }
    }
    foreach ($n in @("ORACLE_HOME", "ORACLE_BASE", "TNS_ADMIN", "NLS_LANG", "NLS_DATE_FORMAT", "FORMS_PATH", "REPORTS_PATH", "REPORTS_TMP", "REPORTS_FONT_DIRECTORY", "TWO_TASK", "LOCAL", "JAVA_HOME", "DOMAIN_HOME")) {
        $v = [Environment]::GetEnvironmentVariable($n, 'Machine')
        if ($v) { $res += [pscustomobject]@{ Source = "ENV(Machine)"; Name = $n; Value = $v } }
    }
    return $res
}

#------------------------------------------------------------------------------
# Reports servers + load profile (ihwt_rs_list / ihwt_load_profile of bash)
#------------------------------------------------------------------------------
# ihwt-rs-list DH - objects Name, Type (standalone|in-process|servlet), Conf, NetConf, Dir
function ihwt-rs-list {
    param([string] $DH)
    $cfg = ihwt-jp @($DH, "config", "fmwconfig"); $names = New-Object System.Collections.Generic.List[string]; $res = @()
    $x = $null; try { [xml]$x = [IO.File]::ReadAllText((ihwt-jp @($DH, "config", "config.xml"))) } catch { }
    if ($x -and $x.domain.PSObject.Properties['system-component']) {
        foreach ($c in @($x.domain.'system-component')) { if ("$($c.'component-type')" -eq 'ReportsServerComponent') { $names.Add("$($c.name)") } }
    }
    foreach ($d in @(Get-ChildItem -LiteralPath (ihwt-jp @($cfg, "components", "ReportsServerComponent")) -Directory -ErrorAction SilentlyContinue)) {
        if ($d.Name -ne "mbeans" -and -not $names.Contains($d.Name)) { $names.Add($d.Name) }
    }
    foreach ($n in $names) { $d = ihwt-jp @($cfg, "components", "ReportsServerComponent", $n)
        $res += [pscustomobject]@{ Name = $n; Type = "standalone"; Conf = (Join-Path $d "rwserver.conf"); NetConf = (Join-Path $d "rwnetwork.conf"); Dir = $d } }
    foreach ($s in @(Get-ChildItem -LiteralPath (Join-Path $cfg "servers") -Directory -ErrorAction SilentlyContinue)) {
        foreach ($a in @(Get-ChildItem -LiteralPath (Join-Path $s.FullName "applications") -Directory -Filter "reports_*" -ErrorAction SilentlyContinue | Sort-Object Name)) {
            $d = Join-Path $a.FullName "configuration"; if (-not (ihwt-isdir $d)) { continue }
            $p = Join-Path $d "rwservlet.properties"; $srv = ""; $inp = ""
            if (Test-Path -LiteralPath $p) { $t = Get-Content -LiteralPath $p -Raw
                if ($t -match '<server>([^<]*)</server>') { $srv = $Matches[1] }; if ($t -match '<inprocess>([^<]*)</inprocess>') { $inp = $Matches[1] } }
            $res += [pscustomobject]@{ Name = $(if ($srv) { $srv } elseif ($inp -eq 'yes') { "in-process" } else { "-" }); Type = $(if ($inp -eq 'yes') { "in-process" } else { "servlet" })
                                       Conf = (Join-Path $d "rwserver.conf"); NetConf = (Join-Path $d "rwnetwork.conf"); Dir = $d }
        }
    }
    return $res
}

# ihwt-load-profile DH LOADDIR DAYS PROCS [RWAUTH] - AGGREGATED counts only (no
# raw log line leaves the host). Same files as ihwt_load_profile (bash); no
# sar on Windows (host_sar.csv missing = "not collected").
function ihwt-load-profile {
    param([string] $DH, [string] $Load, [int] $Days, $Procs, [string] $RwAuth = "")
    New-Item -ItemType Directory -Path $Load -Force | Out-Null
    $cut = (Get-Date).AddDays(-$Days).ToString('yyyy-MM-dd'); $since = (Get-Date).AddDays(-$Days)
    $logsOf = { param($pat)
        @(Get-ChildItem -LiteralPath (Join-Path $DH "servers") -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -like $pat } |
          ForEach-Object { Get-ChildItem -LiteralPath (Join-Path $_.FullName "logs") -File -Filter "access.log*" -ErrorAction SilentlyContinue } |
          Where-Object { $_.LastWriteTime -ge $since } | Sort-Object FullName) }
    $readLines = { param($f)
        if ($f.Name -like '*.gz') {
            $fs = ihwt-open-shared $f.FullName; $gz = New-Object IO.Compression.GZipStream($fs, [IO.Compression.CompressionMode]::Decompress)
            $sr = New-Object IO.StreamReader($gz); while ($null -ne ($ln = $sr.ReadLine())) { $ln }; $sr.Close()
        } else { ihwt-read-lines $f.FullName } }
    # ELF access log: field positions from the #Fields header
    $elf = { param($files, $onRow)
        # field positions carry over to the next file like in the bash stream (a
        # rotated WebLogic access log has no own #Fields header)
        $dI = $tI = $uI = $sI = $ttI = -1
        foreach ($f in $files) {
            foreach ($ln in (& $readLines $f)) {
                if ($ln -like '#Fields:*') { $a = $ln -split '[ \t]+'; for ($i = 1; $i -lt $a.Count; $i++) { switch ($a[$i]) { 'date' { $dI = $i - 1 } 'time' { $tI = $i - 1 } 'cs-uri' { $uI = $i - 1 } 'sc-status' { $sI = $i - 1 } 'time-taken' { $ttI = $i - 1 } } }; continue }
                if ($ln -like '#*' -or $dI -lt 0 -or $uI -lt 0) { continue }
                $c = $ln -split '[ \t]+'; if ($c.Count -le [math]::Max($dI, $uI)) { continue }
                $d = $c[$dI]; if ($d -notmatch '^\d{4}-' -or $d -lt $cut) { continue }
                & $onRow $d $(if ($tI -ge 0 -and $c.Count -gt $tI) { $c[$tI].Substring(0, [math]::Min(2, $c[$tI].Length)) } else { "" }) $c[$uI] $(if ($sI -ge 0 -and $c.Count -gt $sI) { $c[$sI] } else { "" }) $(if ($ttI -ge 0 -and $c.Count -gt $ttI) { $c[$ttI] } else { "" })
            } } }
    # --- Forms
    $fl = @(& $logsOf '*FORMS*')
    if ($fl.Count) {
        $starts = @{}; $hour = @{}; $ls = @{}; $req = @{}; $e5 = @{}; $tt = @{}; $tn = @{}
        & $elf $fl { param($d, $h, $u, $st, $t)
            if ($u -match '/frmservlet' -and $st -match '^2') { $c = "default"; if ($u -match '[?&]config=([^&]+)') { $c = $Matches[1] }; $c = $c -replace '[;\t ]', '_'
                $starts["$d;$c"] = 1 + $(if ($starts.ContainsKey("$d;$c")) { $starts["$d;$c"] } else { 0 }); $hour[$h] = 1 + $(if ($hour.ContainsKey($h)) { $hour[$h] } else { 0 }) }
            if ($u -match '/lservlet') { $ls[$d] = 1 + $(if ($ls.ContainsKey($d)) { $ls[$d] } else { 0 }) }
            $req[$d] = 1 + $(if ($req.ContainsKey($d)) { $req[$d] } else { 0 })
            if ($st -match '^5') { $e5[$d] = 1 + $(if ($e5.ContainsKey($d)) { $e5[$d] } else { 0 }) }
            if ($t -match '^[0-9.]+$') { $tt[$d] = [double]$t + $(if ($tt.ContainsKey($d)) { $tt[$d] } else { 0 }); $tn[$d] = 1 + $(if ($tn.ContainsKey($d)) { $tn[$d] } else { 0 }) } }
        if ($starts.Count) { ihwt-write-file (Join-Path $Load "forms_starts.csv") @($starts.Keys | ForEach-Object { "$_;$($starts[$_])" }) }
        if ($hour.Count) { ihwt-write-file (Join-Path $Load "forms_hourly.csv") @($hour.Keys | ForEach-Object { "$_;$($hour[$_])" }) }
        if ($req.Count) { ihwt-write-file (Join-Path $Load "forms_traffic.csv") @($req.Keys | ForEach-Object {
            "{0};{1};{2};{3};{4}" -f $_, $req[$_], $(if ($ls.ContainsKey($_)) { $ls[$_] } else { 0 }), $(if ($e5.ContainsKey($_)) { $e5[$_] } else { 0 }), $(if ($tn.ContainsKey($_)) { "{0:0}" -f (1000 * $tt[$_] / $tn[$_]) } else { "-" }) }) }
        ihwt-write-file (Join-Path $Load "forms_logfiles.txt") @($fl | ForEach-Object { $_.FullName.Replace($DH, '$DOMAIN_HOME') })
    }
    $frm = @($Procs | Where-Object { $_.Name -match '^frmweb(\.exe)?$' }); $ws = @($frm | ForEach-Object { [long]$_.WorkingSetSize })
    $now = @("frmweb_count=$($frm.Count)",
             "frmweb_rss_avg_mb=$(if ($ws.Count) { [math]::Floor(($ws | Measure-Object -Sum).Sum / $ws.Count / 1MB) } else { 0 })",
             "frmweb_rss_max_mb=$(if ($ws.Count) { [math]::Floor(($ws | Measure-Object -Maximum).Maximum / 1MB) } else { 0 })",
             "frmweb_rss_total_mb=$(if ($ws.Count) { [math]::Floor(($ws | Measure-Object -Sum).Sum / 1MB) } else { 0 })")
    # --- Reports: servlet requests per day and command
    $rl = @(& $logsOf '*REPORTS*')
    if ($rl.Count) {
        $r = @{}; $e = @{}
        & $elf $rl { param($d, $h, $u, $st, $t)
            if ($u -notmatch '/rwservlet') { return }
            $c = ($u -replace '^.*/rwservlet/?', '') -replace '[?;].*$', ''; if (-not $c) { $c = "(report run)" }; $c = $c -replace '[0-9]+$', ''
            $k = "$d;$c"; $r[$k] = 1 + $(if ($r.ContainsKey($k)) { $r[$k] } else { 0 }); if ($st -match '^5') { $e[$k] = 1 + $(if ($e.ContainsKey($k)) { $e[$k] } else { 0 }) } }
        if ($r.Count) { ihwt-write-file (Join-Path $Load "reports_requests.csv") @($r.Keys | ForEach-Object { "$_;$($r[$_]);$(if ($e.ContainsKey($_)) { $e[$_] } else { 0 })" }) }
    }
    $now += "rwengine_count=$(@($Procs | Where-Object { "$($_.CommandLine)" -match 'RWEngine|rwEng-[0-9]' }).Count)"
    # --- Reports: getserverinfo + past jobs of every RUNNING server (POST, authid never in a URL)
    $port = "9002"; $x = $null; try { [xml]$x = [IO.File]::ReadAllText((ihwt-jp @($DH, "config", "config.xml"))) } catch { }
    if ($x) { foreach ($s in @($x.domain.server)) { if ("$($s.name)" -match 'REPORTS' -and $s.PSObject.Properties['listen-port']) { $port = "$($s.'listen-port')"; break } } }
    $url = "http://127.0.0.1:$port/reports/rwservlet"; $nc = @(); $jobs = @(); $acc = @()
    # reports_access.txt (2026-12-07): who asked and what the servlet answered - never the password
    $au = $(if ($RwAuth) { ($RwAuth -split '/', 2)[0] } else { "none" })
    foreach ($rs in @(ihwt-rs-list $DH | Where-Object { $_.Type -ne 'servlet' } | ForEach-Object { $_.Name } | Sort-Object -Unique)) {
        if (-not @($Procs | Where-Object { "$($_.CommandLine)" -match "rwserver.*\bserver=$([regex]::Escape($rs))(\s|$)" }).Count) { continue }
        $body = @{ server = $rs; statusformat = "XML" }; if ($RwAuth) { $body.authid = $RwAuth }
        $siXml = $null; $code = "-"
        try { $resp = Invoke-WebRequest -Uri "$url/getserverinfo" -Method Post -Body $body -UseBasicParsing -TimeoutSec 60; $siXml = $resp.Content; $code = $resp.StatusCode }
        catch { $code = $(if ($_.Exception.PSObject.Properties['Response'] -and $_.Exception.Response) { [int]$_.Exception.Response.StatusCode } else { "- ($($_.Exception.Message))" }) }
        if ("$siXml" -notmatch '<serverInfo') {
            $nc += "$rs;getserverinfo;HTTP $code - no serverInfo (secured server: -RwAuth USER)"
            $repc = $(if ("$siXml" -match '(REP-[0-9]+)') { " $($Matches[1])" } else { "" })
            $acc += "$rs;auth=$au;getserverinfo=$code$repc;serverinfo=no;showjobs=-;jobs=0"; continue
        }
        ihwt-write-file (Join-Path $Load "reports_${rs}_serverinfo.xml") $siXml
        $body.queuetype = "past"; $body.count = "1000"; $sj = ""
        $sjc = "-"
        try { $rsj = Invoke-WebRequest -Uri "$url/showjobs" -Method Post -Body $body -UseBasicParsing -TimeoutSec 60; $sj = $rsj.Content; $sjc = $rsj.StatusCode }
        catch { $sjc = $(if ($_.Exception.PSObject.Properties['Response'] -and $_.Exception.Response) { [int]$_.Exception.Response.StatusCode } else { "-" }) }
        $acc += "$rs;auth=$au;getserverinfo=$code;serverinfo=yes;showjobs=$sjc;jobs=$([regex]::Matches("$sj", '<job ').Count)"
        $ep = { param($t) try { [long]([datetimeoffset]([datetime]::ParseExact($t, 'MMM d, yyyy, h:mm:ss/tt', [Globalization.CultureInfo]::InvariantCulture))).ToUnixTimeSeconds() } catch { "" } }
        foreach ($m in [regex]::Matches("$sj", '<job [\s\S]*?</job>')) { $j = $m.Value
            $id = if ($j -match '<job id="([^"]*)"') { $Matches[1] } else { "-" }
            $n = if ($j -match '<name>([^<]*)</name>') { $Matches[1] -replace ';', '_' } else { "-" }
            $c = if ($j -match '<status code="(\d+)"') { $Matches[1] } else { "-" }
            $sr = if ($j -match '<started>([^<]*)</started>') { $Matches[1] } else { "" }; $fr = if ($j -match '<finished>([^<]*)</finished>') { $Matches[1] } else { "" }
            $st = if ($sr) { & $ep $sr } else { "" }; $fi = if ($fr) { & $ep $fr } else { "" }
            $jobs += ("{0};{1};{2};{3};{4};{5};{6};{7}" -f $rs, $id, $n, $c, $st, $(if ($st -ne "" -and $fi -ne "") { $fi - $st } else { "" }), ($sr -replace ';', ','), ($fr -replace ';', ',')) }
    }
    $RwAuth = ""
    if ($nc.Count) { ihwt-write-file (Join-Path $Load "reports_not_collected.txt") $nc }
    if ($acc.Count) { ihwt-write-file (Join-Path $Load "reports_access.txt") $acc }
    if ($jobs.Count) { ihwt-write-file (Join-Path $Load "reports_jobs.csv") $jobs }
    $up = ""
    if ($IHWT_ON_WINDOWS) { $os = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue; if ($os) { $up = "up {0:%d} days, {0:%h} hours" -f ((Get-Date) - $os.LastBootUpTime) } }
    else { $up = (& uptime -p 2>$null) }
    $now += "uptime=$up"; $now += "loadavg=$(if ($IHWT_ON_WINDOWS) { 'n/a (Windows)' } elseif (Test-Path /proc/loadavg) { ((Get-Content /proc/loadavg) -split ' ')[0..2] -join ' ' })"; $now += "load_days=$Days"
    ihwt-write-file (Join-Path $Load "now.txt") $now
}

#------------------------------------------------------------------------------
# Licence indicators (80-FMW-Architecture/fmw_forms_reports_licence.md) - NO
# licence statement. Same lines as ihwt_wls_basic / ihwt_licence_host (bash):
#   context;<key>;<value>
#   deployment;<name>;<module-type>;<order|->;<targets>;<in_oracle_home>
#   library;<name>;<targets>;<in_oracle_home>
#   indicator;<key>;<object>;<value>
#   host;<key>;<value>
#------------------------------------------------------------------------------
function _ihwt-child { param($n, [string] $t) if (-not $n) { return "" }; $c = $n.SelectSingleNode("*[local-name()='$t']"); if ($c) { return "$($c.InnerText)" }; return "" }
function ihwt-wls-basic {
    param([string] $DH, [string] $OH = "")
    $cf = ihwt-jp @($DH, "config", "config.xml")
    if (-not (Test-Path -LiteralPath $cf -PathType Leaf)) { return @() }
    $x = $null; try { [xml]$x = [IO.File]::ReadAllText($cf) } catch { return @("context;config_xml;not readable") }
    $ohf = (ihwt-fwd $OH).TrimEnd('/')
    $inoh = { param([string] $p) if (-not $p) { return "-" }
        $f = ihwt-fwd $p
        if ($f -notmatch '^(/|[A-Za-z]:/|//)') { return "yes (relative)" }
        if ($ohf -and $f.StartsWith("$ohf/", $(if ($IHWT_ON_WINDOWS) { [StringComparison]::OrdinalIgnoreCase } else { [StringComparison]::Ordinal }))) { return "yes" }
        return "no" }
    $out = New-Object System.Collections.Generic.List[string]
    $prod = ""; $smode = ""; $aport = ""
    foreach ($n in @($x.DocumentElement.ChildNodes | Where-Object { $_.NodeType -eq 'Element' })) {
        $t = $n.LocalName; $nm = _ihwt-child $n 'name'; if (-not $nm) { $nm = "-" }
        switch ($t) {
            'production-mode-enabled'     { $prod = $n.InnerText }
            'administration-port-enabled' { $aport = $n.InnerText }
            'cluster-constraints-enabled' { if ($n.InnerText -eq 'true') { $out.Add("indicator;cluster_constraints;domain;true") } }
            'security-configuration'      { $s = $n.SelectSingleNode("*[local-name()='secure-mode']"); if ($s) { $v = _ihwt-child $s 'secure-mode-enabled'; if ($v) { $smode = $v } } }
            'app-deployment' {
                $mt = _ihwt-child $n 'module-type'; $od = _ihwt-child $n 'deployment-order'; $tg = _ihwt-child $n 'target'
                $out.Add(("deployment;{0};{1};{2};{3};{4}" -f $nm, $(if ($mt) { $mt } else { "-" }), $(if ($od) { $od } else { "-" }), $(if ($tg) { $tg } else { "-" }), (& $inoh (_ihwt-child $n 'source-path'))))
                if ($mt -in @('jdbc', 'jms', 'wldf')) { $out.Add("indicator;module_deployment;$nm;$mt") }
            }
            'library' {
                $tg = _ihwt-child $n 'target'
                $out.Add(("library;{0};{1};{2}" -f $nm, $(if ($tg) { $tg } else { "-" }), (& $inoh (_ihwt-child $n 'source-path'))))
                if ($nm.ToLower() -like 'pubsub*') { $out.Add("indicator;http_pubsub;$nm;-") }
            }
            { $_ -in @('server', 'cluster', 'migratable-target') } {
                $sm = _ihwt-child $n 'startup-mode'
                if ($t -eq 'server' -and $sm.ToUpper() -in @('ADMIN', 'STANDBY')) { $out.Add("indicator;server_startup_mode;$nm;$($sm.ToUpper())") }
                if ($t -eq 'server' -and (_ihwt-child $n 'auto-migration-enabled') -eq 'true') { $out.Add("indicator;auto_migration;$nm;true") }
                $ct = _ihwt-child $n 'cluster-type'; if ($t -eq 'cluster' -and $ct -in @('man', 'wan')) { $out.Add("indicator;cluster_type;$nm;$ct") }
                if ($t -eq 'cluster' -and (_ihwt-child $n 'migration-basis') -eq 'consensus') { $out.Add("indicator;migration_basis;$nm;consensus") }
                $mp = _ihwt-child $n 'migration-policy'; if ($t -eq 'migratable-target' -and $mp -and $mp -ne 'manual') { $out.Add("indicator;migration_policy;$nm;$mp") }
                $op = $n.SelectSingleNode("*[local-name()='overload-protection']")
                if ($op -and $t -ne 'migratable-target') {
                    $ov = @(foreach ($a in @('failure-action', 'panic-action')) { $v = _ihwt-child $op $a; if ($v -and $v -ne 'no-action') { "$a=$v" } }) -join ' '
                    if ($ov) { $out.Add("indicator;overload_protection;$nm;$ov") }
                }
            }
            'self-tuning'           { foreach ($w in @($n.SelectNodes("*[local-name()='work-manager']"))) { $out.Add("indicator;global_work_manager;$(_ihwt-child $w 'name');-") } }
            'snmp-agent'            { if ((_ihwt-child $n 'enabled') -eq 'true') { $out.Add("indicator;snmp_agent;domain;enabled") } }
            'snmp-agent-deployment' { $out.Add("indicator;snmp_agent;$nm;deployment") }
            'singleton-service'     { $out.Add("indicator;singleton_service;$nm;-") }
            'saf-agent'             { $out.Add("indicator;saf_agent;$nm;-") }
            'wtc-server'            { $out.Add("indicator;wtc_server;$nm;-") }
            'wldf-system-resource'  { if ($nm -notlike 'Module-FMWDFW*') { $out.Add("indicator;wldf_resource;$nm;-") } }
        }
    }
    $out.Add("context;production_mode;$(if ($prod) { $prod } else { 'not set' })")
    $out.Add("context;secure_mode;$(if ($smode) { $smode } else { 'not set' })")
    $out.Add("context;admin_port_domain;$(if ($aport) { $aport } else { 'not set' })")
    if ($aport -eq 'true') { $out.Add("indicator;admin_port_domain;domain;true") }
    foreach ($f in @(Get-ChildItem -LiteralPath (ihwt-jp @($DH, "config", "jdbc")) -Filter '*-jdbc.xml' -File -ErrorAction SilentlyContinue | Sort-Object Name)) {
        $tx = [IO.File]::ReadAllText($f.FullName)
        if ($tx -match '<fan-enabled>true</fan-enabled>|<ons-node-list>[^<]+</ons-node-list>|<active-gridlink>true') { $out.Add("indicator;active_gridlink;$($f.Name);fan / ons") }
    }
    foreach ($f in @(Get-ChildItem -LiteralPath (ihwt-jp @($DH, "config", "jms")) -Filter '*.xml' -File -ErrorAction SilentlyContinue | Sort-Object Name)) {
        $tx = [IO.File]::ReadAllText($f.FullName)
        if ($tx -match '<default-unit-of-order>[^<]*</default-unit-of-order>' -and $tx -notmatch '<default-unit-of-order>None</default-unit-of-order>') { $out.Add("indicator;jms_unit_of_order;$($f.Name);-") }
        if ($tx -match '<unit-of-work-handling-policy>' -and $tx -notmatch '<unit-of-work-handling-policy>PassThrough<') { $out.Add("indicator;jms_unit_of_work;$($f.Name);-") }
    }
    return $out.ToArray()
}
# ihwt-db-edition DB_HOME - edition chosen at the installation (EE, SE2, SE ...)
# from inventory/globalvariables/oracle.server/globalvariables.xml; "" = no DB home
function ihwt-db-edition {
    param([string] $H)
    $f = ihwt-jp @($H, "inventory", "globalvariables", "oracle.server", "globalvariables.xml")
    $m = Select-String -LiteralPath $f -Pattern 'NAME="oracle_install_db_InstallEdition"[^>]*VALUE="([^"]*)"' -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($m) { return $m.Matches[0].Groups[1].Value }; return ""
}
# ihwt-licence-host OH DH PROCS - CPU, virtualization, database instances,
# ORDS processes, WebLogic domains of the home
function ihwt-licence-host {
    param([string] $OH = "", [string] $DH = "", $Procs = $null)
    if ($null -eq $Procs) { $Procs = ihwt-procs }
    $so = ""; $co = ""; $th = ""; $mo = ""; $vi = ""; $pr = ""; $db = ""
    if ($IHWT_ON_WINDOWS) {
        $cpu = @(Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue)
        if ($cpu.Count) {
            $so = $cpu.Count; $co = ($cpu | Measure-Object NumberOfCores -Sum).Sum
            $lp = ($cpu | Measure-Object NumberOfLogicalProcessors -Sum).Sum; if ($co) { $th = [math]::Round($lp / $co) }
            $mo = "$($cpu[0].Name)".Trim()
        }
        $cs = Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue
        if ($cs) {
            $pr = "$($cs.Manufacturer) $($cs.Model)".Trim()
            $vi = switch -regex ($pr) { 'VMware' { 'vmware' } 'Microsoft Corporation Virtual' { 'microsoft (Hyper-V)' } 'QEMU|KVM' { 'kvm' } 'Xen' { 'xen' } 'VirtualBox|innotek' { 'oracle (VirtualBox)' } 'Amazon EC2' { 'amazon' } 'Google' { 'google' } default { if ($cs.PSObject.Properties['HypervisorPresent'] -and $cs.HypervisorPresent) { 'hypervisor present' } else { 'none' } } }
        }
        $db = @(Get-Service -Name 'OracleService*' -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Running' } | ForEach-Object { $_.Name -replace '^OracleService', '' } | Sort-Object) -join ','
    } else {
        $ls = (& lscpu 2>$null) -join "`n"
        if ($ls -match '(?m)^Socket\(s\):\s*(\d+)') { $so = $Matches[1] }
        if ($ls -match '(?m)^Core\(s\) per socket:\s*(\d+)') { $co = $Matches[1]; if ($so) { $co = [int]$so * [int]$co } }
        if ($ls -match '(?m)^Thread\(s\) per core:\s*(\d+)') { $th = $Matches[1] }
        if ($ls -match '(?m)^Model name:\s*(.+)$') { $mo = $Matches[1].Trim() }
        $vi = "$(& systemd-detect-virt 2>$null)".Trim()
        if (-not $vi -and $ls -match '(?m)^Hypervisor vendor:\s*(.+)$') { $vi = $Matches[1].Trim().ToLower() }
        try { $pr = ([IO.File]::ReadAllText('/sys/class/dmi/id/product_name')).Trim() } catch { }
        $db = @($Procs | ForEach-Object { if ("$($_.CommandLine)" -match '^ora_pmon_(.+)$') { $Matches[1].Trim() } } | Sort-Object -Unique) -join ','
    }
    # public cloud (same markers as cloud-init / bash ihwt_cloud): chassis
    # asset tag OracleCloud.com = OCI, 7783-7084-3265-9085-8269-3286-77 = Azure,
    # vendor / BIOS Amazon EC2 = AWS, product Google Compute Engine = GCP
    $at = ""; $sv = ""; $bv = ""; $pn = ""; $ar = ""
    if ($IHWT_ON_WINDOWS) {
        $en = Get-CimInstance Win32_SystemEnclosure -ErrorAction SilentlyContinue | Select-Object -First 1; if ($en) { $at = "$($en.SMBIOSAssetTag)".Trim() }
        if ($cs) { $sv = "$($cs.Manufacturer)"; $pn = "$($cs.Model)" }
        $bi = Get-CimInstance Win32_BIOS -ErrorAction SilentlyContinue | Select-Object -First 1; if ($bi) { $bv = "$($bi.Manufacturer) $($bi.SMBIOSBIOSVersion)" }
        $ar = "$env:PROCESSOR_ARCHITECTURE"
    } else {
        foreach ($k in 'chassis_asset_tag', 'sys_vendor', 'product_name', 'bios_version', 'bios_vendor') {
            $v = ""; try { $v = ([IO.File]::ReadAllText("/sys/class/dmi/id/$k")).Trim() } catch { }
            switch ($k) { 'chassis_asset_tag' { $at = $v } 'sys_vendor' { $sv = $v } 'product_name' { $pn = $v } default { $bv = "$bv $v" } }
        }
        $ar = "$(& uname -m 2>$null)".Trim()
    }
    $cl = $(if ($at -match 'OracleCloud') { 'oci' } elseif ($at -eq '7783-7084-3265-9085-8269-3286-77') { 'azure' } elseif ("$sv $bv" -cmatch 'Amazon EC2|amazon') { 'aws' } elseif ($pn -match 'Google Compute Engine') { 'gcp' } else { 'none' })
    # edition chosen at the installation of each database home (no database
    # login): running instance -> home (Linux /proc/<pmon>/exe, Windows the
    # image path of the OracleService<SID> service), plus every home of the inventory
    $ed = New-Object System.Collections.Generic.List[string]
    if ($IHWT_ON_WINDOWS) {
        foreach ($sv in @(Get-CimInstance Win32_Service -Filter "Name LIKE 'OracleService%'" -ErrorAction SilentlyContinue | Where-Object { $_.State -eq 'Running' } | Sort-Object Name)) {
            $sid = $sv.Name -replace '^OracleService', ''; $hm = ""
            if ("$($sv.PathName)" -match '^"?(.+?)[\\/]bin[\\/]oracle\.exe') { $hm = $Matches[1] }
            $e = $(if ($hm) { ihwt-db-edition $hm } else { "" })
            $ed.Add("host;oracle_db_edition;$sid=$(if ($e) { $e } else { 'unknown' }) ($(if ($hm) { $hm } else { 'path not readable' }))")
        }
        $inv = ""; try { $inv = (Get-ItemProperty -LiteralPath "HKLM:\SOFTWARE\Oracle" -Name inst_loc -ErrorAction Stop).inst_loc } catch { }
    } else {
        foreach ($p in @($Procs | Where-Object { "$($_.CommandLine)" -match '^ora_pmon_' } | Sort-Object ProcessId)) {
            $sid = "$($p.CommandLine)" -replace '^ora_pmon_', ''; $sid = $sid.Trim(); $exe = "$($p.ExecutablePath)"
            if ($exe) { $hm = $exe -replace '/bin/oracle$', ''; $e = ihwt-db-edition $hm } else { $hm = "(not readable as $([Environment]::UserName))"; $e = "" }
            $ed.Add("host;oracle_db_edition;$sid=$(if ($e) { $e } else { 'unknown' }) ($hm)")
        }
        $inv = ""; $m = Select-String -LiteralPath /etc/oraInst.loc -Pattern '^inventory_loc=(.*)$' -ErrorAction SilentlyContinue | Select-Object -First 1; if ($m) { $inv = $m.Matches[0].Groups[1].Value.Trim() }
    }
    if ($inv) {
        foreach ($m in @(Select-String -LiteralPath (ihwt-jp @($inv, "ContentsXML", "inventory.xml")) -Pattern '<HOME ' -ErrorAction SilentlyContinue | Where-Object { $_.Line -notmatch 'REMOVED="T"' })) {
            if ($m.Line -match ' LOC="([^"]*)"') { $h = $Matches[1]; $e = ihwt-db-edition $h; if ($e) { $ed.Add("host;oracle_db_home;$h=$e") } }
        }
    }
    $od = @($Procs | Where-Object { "$($_.CommandLine)" -match 'ords\.war|ords\s+serve|oracle\.dbtools\.launcher' } | ForEach-Object { $_.ProcessId }) -join ','
    $dm = ""
    if ($OH -and (Test-Path -LiteralPath (Join-Path $OH "domain-registry.xml"))) {
        $dm = @(Select-String -LiteralPath (Join-Path $OH "domain-registry.xml") -Pattern 'location="([^"]*)"' -AllMatches | ForEach-Object { $_.Matches } | ForEach-Object { $_.Groups[1].Value }) -join ','
    }
    return @("host;cpu_sockets;$(if ($so) { $so } else { '-' })",
             "host;cpu_cores;$(if ($co) { $co } else { [Environment]::ProcessorCount })",
             "host;cpu_threads_per_core;$(if ($th) { $th } else { '-' })",
             "host;cpu_model;$(if ($mo) { $mo } else { '-' })",
             "host;virtualization;$(if ($vi) { $vi } else { 'none' })",
             "host;product_name;$(if ($pr) { $pr } else { '-' })",
             "host;cpu_arch;$(if ($ar) { $ar } else { '-' })",
             "host;cloud;$cl",
             "host;oracle_db_instances;$(if ($db) { $db } else { 'none' })") + $ed.ToArray() + @(
             "host;ords_process;$(if ($od) { $od } else { 'none' })",
             "host;wls_domains;$(if ($dm) { $dm } elseif ($DH) { $DH } else { '-' })")
}

# ihwt-realpath P - resolved path (Linux: readlink -f, Windows: full path)
function ihwt-realpath {
    param([string] $P)
    if (-not $IHWT_ON_WINDOWS) { $r = "$(& readlink -f $P 2>$null)".Trim(); if ($r) { return $r } }
    if ($IHWT_ON_WINDOWS -and $P -and $P -notmatch '^[\\/]{2}') {   # not for UNC paths
        # resolve junctions / symbolic links component by component (C:\srv\tomcat -> C:\srv\tomcat-9.0.121)
        try {
            $parts = [IO.Path]::GetFullPath($P).TrimEnd('\').Split('\'); $cur = $parts[0] + '\'
            for ($i = 1; $i -lt $parts.Count; $i++) {
                if (-not $parts[$i]) { continue }
                $cur = [IO.Path]::Combine($cur, $parts[$i])
                $it = Get-Item -LiteralPath $cur -Force -ErrorAction SilentlyContinue
                if ($it -and $it.PSObject.Properties['LinkType'] -and $it.LinkType -and @($it.Target).Count) {
                    $t = "$(@($it.Target)[0])" -replace '^\\\?\?\\', ''
                    if (-not [IO.Path]::IsPathRooted($t)) { $t = [IO.Path]::Combine((Split-Path -Parent $cur), $t) }
                    $cur = [IO.Path]::GetFullPath($t).TrimEnd('\')
                }
            }
            return $cur.TrimEnd('\')
        } catch { }
    }
    try { return [IO.Path]::GetFullPath($P).TrimEnd('\', '/') } catch { return $P }
}

# ihwt-link-info DIR - is DIR (the directory a service starts from) a link, or is there a link
# next to it that points to DIR and that the service does not use? "<state>;<detail>":
#   yes;<link> -> <target>      the service starts from a link
#   unused;<link> -> <target>   the service starts from the real directory, the link is beside it
#   no;<dir>                    real directory, no link found
#   unknown;<dir>               not readable
# Seen 2026-12-14: NSSM started the versioned Nginx directory although C:\srv\nginx pointed to
# it - the collection only said "no link". Reads the parent directory of DIR only.
function ihwt-link-info {
    param([string] $Dir)
    if (-not $Dir) { return "unknown;-" }
    $d = $Dir.Trim().TrimEnd('\', '/')
    try {
        $it = Get-Item -LiteralPath $d -Force -ErrorAction Stop
        if ($it.PSObject.Properties['LinkType'] -and $it.LinkType -and $it.LinkType -ne 'HardLink') { return "yes;$d -> $(@($it.Target)[0])" }
        $real = ihwt-realpath $d
        $hit = @(Get-ChildItem -LiteralPath (Split-Path -Parent $d) -Directory -Force -ErrorAction Stop |
            Where-Object { $_.PSObject.Properties['LinkType'] -and $_.LinkType -and (ihwt-realpath $_.FullName) -eq $real } |
            Sort-Object Name | ForEach-Object { "$($_.FullName) -> $real" })
        if ($hit.Count) { return "unused;$($hit -join ', ')" }
        return "no;$d"
    } catch { return "unknown;$d" }
}

# ihwt-java4shell OH DH PROCS - Java4Shell (CVE-2026-114938, Base64 intrinsic of
# HotSpot, AVX-512 VBMI path) facts, read-only - the lines of bash ihwt_java4shell:
#   java4shell;cpu;<model>;avx512f=y|n|? avx512bw=.. avx512vbmi=.. bmi2=..;vulnerable=yes|no|unknown;source=jvm|dotnet|win32|cpuinfo
#   java4shell;bundled_jdk;<version>;affected|not-affected|java8|none
#   java4shell;reports_sh;<reports.bat / reports.cmd / reports.sh | ENV(Machine)>;flag=yes|no|no-file
#   java4shell;engine;<rwserver.conf>;<engine id>;flag=yes|no
#   java4shell;process;<pid>;<name>;<binary>;flag=yes|no|unknown
# CPU: Windows has no API for AVX-512 BW / VBMI -> asked from the bundled JVM
# (java -Xlog:os+cpu, Java 11+: the features the OS really enables), else .NET 8
# (PowerShell 7.4+: System.Runtime.Intrinsics.X86), else IsProcessorFeaturePresent
# (only AVX-512 F, the rest "?"). Native rwserver.exe: environment of another
# process not readable on Windows -> flag=unknown.
function ihwt-java4shell {
    param([string] $OH, [string] $DH, $Procs)
    $out = New-Object System.Collections.Generic.List[string]
    $bjdir = ""; $bjx = ""; $v = ""; $m = 0
    if ($OH) {
        $bjdir = ihwt-jp @($OH, "oracle_common", "jdk")
        foreach ($j in @((ihwt-jp @($bjdir, "bin", "java.exe")), (ihwt-jp @($bjdir, "bin", "java")))) { if (Test-Path -LiteralPath $j -PathType Leaf) { $bjx = $j; break } }
    }
    if ($bjx) {
        $vl = "$(((ihwt-exec $bjx @("-version") -TimeoutSec 60).Out -split "`n") | Select-Object -First 1)"
        if ($vl -match '"([0-9][^"]*)"') { $v = $Matches[1] }
        $pp = $v -split '[._-]'; if ($pp[0] -eq '1') { $m = [int]$pp[1] } elseif ($pp[0] -match '^\d+$') { $m = [int]$pp[0] }
    }
    # --- CPU ---
    $f = [ordered]@{ avx512f = '?'; avx512bw = '?'; avx512vbmi = '?'; bmi2 = '?' }; $src = ""
    if ($bjx -and $m -ge 11) {
        $cl = "$(((ihwt-exec $bjx @("-Xlog:os+cpu", "-version") -TimeoutSec 60).Out -split "`n") | Where-Object { $_ -match '\[os,cpu\] CPU:' } | Select-Object -First 1)"
        if ($cl) {
            $tok = @($cl -split ',\s*' | ForEach-Object { $_.Trim() })
            $f.avx512f = $(if ($tok -contains 'avx512f') { 'y' } else { 'n' })
            $f.avx512bw = $(if ($tok -contains 'avx512bw') { 'y' } else { 'n' })
            $f.avx512vbmi = $(if ($tok -contains 'avx512_vbmi' -or $tok -contains 'avx512vbmi') { 'y' } else { 'n' })
            $f.bmi2 = $(if ($tok -contains 'bmi2') { 'y' } else { 'n' })
            $src = "jvm"
        }
    }
    if (-not $src) {
        # types looked up by name - no type literals (Windows PowerShell 5.1 / .NET Framework has none of them)
        $ti = @{ avx512f = 'Avx512F'; avx512bw = 'Avx512BW'; avx512vbmi = 'Avx512Vbmi'; bmi2 = 'Bmi2' }
        if ([Type]::GetType('System.Runtime.Intrinsics.X86.Avx512Vbmi')) {
            foreach ($k in @($ti.Keys)) {
                $t = [Type]::GetType("System.Runtime.Intrinsics.X86.$($ti[$k])")
                $f[$k] = $(if ($t -and $t.GetProperty('IsSupported').GetValue($null)) { 'y' } else { 'n' })
            }
            $src = "dotnet"
        }
    }
    if (-not $src -and -not $IHWT_ON_WINDOWS -and (Test-Path -LiteralPath /proc/cpuinfo)) {
        $fl = @(((Get-Content -LiteralPath /proc/cpuinfo | Where-Object { $_ -match '^flags' } | Select-Object -First 1) -replace '^[^:]*:\s*', '') -split '\s+')
        foreach ($k in @($f.Keys)) { $f[$k] = $(if ($fl -contains $k) { 'y' } else { 'n' }) }
        $src = "cpuinfo"
    }
    if (-not $src -and $IHWT_ON_WINDOWS) {
        try {
            if (-not ('Ihwt.Cpu' -as [type])) { Add-Type -Namespace Ihwt -Name Cpu -MemberDefinition '[DllImport("kernel32.dll")] public static extern bool IsProcessorFeaturePresent(uint f);' -ErrorAction Stop }
            $f.avx512f = $(if (('Ihwt.Cpu' -as [type])::IsProcessorFeaturePresent(41)) { 'y' } else { 'n' })   # PF_AVX512F_INSTRUCTIONS_AVAILABLE
            $src = "win32"
        } catch { $src = "none" }
    }
    $vals = @($f.Values)
    $vul = $(if ($vals -contains 'n') { 'no' } elseif ($vals -contains '?') { 'unknown' } else { 'yes' })
    $model = ""
    if ($IHWT_ON_WINDOWS) { $model = "$((Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1).Name)".Trim() }
    elseif (Test-Path -LiteralPath /proc/cpuinfo) { $model = ((Get-Content -LiteralPath /proc/cpuinfo | Where-Object { $_ -match '^model name' } | Select-Object -First 1) -replace '^[^:]*:\s*', '') }
    $out.Add(("java4shell;cpu;{0};{1};vulnerable={2};source={3}" -f ($model -replace ';', ','), (($f.Keys | ForEach-Object { "$_=$($f[$_])" }) -join ' '), $vul, $src))
    # --- bundled JDK (range of the Oracle / OpenJDK advisory 2026-11-17) ---
    if (-not $bjx) { $out.Add("java4shell;bundled_jdk;-;none") }
    else {
        $st = "not-affected"; $lo = ""; $fix = ""
        switch ($m) { 8 { $st = "java8" } 17 { $lo = "17.0.6"; $fix = "17.0.21.1" } 21 { $fix = "21.0.13.1" } 25 { $fix = "25.0.5.1" } 27 { $fix = "27.0.1.1" } }
        if ($fix) {
            $nv = { param($x) [version](((@($x -split '[^0-9]+' | Where-Object { $_ }) + @('0', '0', '0', '0'))[0..3]) -join '.') }
            $st = "affected"
            if ($lo -and (& $nv $v) -lt (& $nv $lo)) { $st = "not-affected" }
            if ((& $nv $v) -ge (& $nv $fix)) { $st = "not-affected" }
        }
        $out.Add(("java4shell;bundled_jdk;{0};{1}" -f $(if ($v) { $v } else { "?" }), $st))
    }
    # --- configuration ---
    if ($DH) {
        $rf = ""
        foreach ($n in @("reports.bat", "reports.cmd", "reports.sh")) { $c = ihwt-jp @($DH, "reports", "bin", $n); if (Test-Path -LiteralPath $c -PathType Leaf) { $rf = $c; break } }
        if ($rf) {
            $has = @(_ihwt-lines $rf | Where-Object { $_ -match '^\s*(set\s+|export\s+)?"?REPORTS_JVM_OPTIONS=' -and $_ -match 'UseBASE64Intrinsics' }).Count -gt 0
            $out.Add(("java4shell;reports_sh;{0};flag={1}" -f $rf, $(if ($has) { 'yes' } else { 'no' })))
        } else { $out.Add(("java4shell;reports_sh;{0};flag=no-file" -f (ihwt-jp @($DH, "reports", "bin", "reports.bat")))) }
        if ($IHWT_ON_WINDOWS) {
            $ev = [Environment]::GetEnvironmentVariable('REPORTS_JVM_OPTIONS', 'Machine')
            if ($ev) { $out.Add(("java4shell;reports_sh;ENV(Machine);flag={0}" -f $(if ($ev -match 'UseBASE64Intrinsics') { 'yes' } else { 'no' }))) }
        }
        $cfg = ihwt-jp @($DH, "config", "fmwconfig")
        foreach ($rc in @(Get-ChildItem -LiteralPath $cfg -Recurse -Filter rwserver.conf -File -ErrorAction SilentlyContinue)) {
            $txt = ""; try { $txt = [IO.File]::ReadAllText($rc.FullName) } catch { continue }
            foreach ($e in [regex]::Matches($txt, '<engine\s[^>]*jvmOptions="[^"]*"')) {
                $id = $(if ($e.Value -match '\sid="([^"]*)"') { $Matches[1] } else { "?" })
                $out.Add(("java4shell;engine;{0};{1};flag={2}" -f $rc.FullName, $id, $(if ($e.Value -match 'UseBASE64Intrinsics') { 'yes' } else { 'no' })))
            }
        }
    }
    # --- running processes on the bundled JDK + native Reports binaries ---
    if ($OH) {
        $bjf = (ihwt-fwd $bjdir).ToLower() + "/bin/java"; $rwf = (ihwt-fwd (ihwt-jp @($OH, "bin"))).ToLower() + "/rw"
        foreach ($p in @($Procs)) {
            $ex = (ihwt-fwd "$($p.ExecutablePath)").ToLower()
            $isj = $ex.StartsWith($bjf); $isn = $ex.StartsWith($rwf)
            if (-not ($isj -or $isn)) { continue }
            $cmd = "$($p.CommandLine)"
            $nm = $(if ($cmd -match 'oracle\.reports\.component=(\S+)') { $Matches[1] } else { [IO.Path]::GetFileNameWithoutExtension("$($p.ExecutablePath)") })
            $fg = "no"
            if ($cmd -match 'UseBASE64Intrinsics') { $fg = "yes" }
            elseif ($isn) {
                if ($IHWT_ON_WINDOWS) { $fg = "unknown" }
                else { try { if (([IO.File]::ReadAllText("/proc/$($p.ProcessId)/environ") -split "`0" | Where-Object { $_ -like 'REPORTS_JVM_OPTIONS=*' }) -match 'UseBASE64Intrinsics') { $fg = "yes" } } catch { $fg = "unknown" } }
            }
            $out.Add(("java4shell;process;{0};{1};{2};flag={3}" -f $p.ProcessId, $nm, $p.ExecutablePath, $fg))
        }
    }
    return $out
}

# ihwt-listen-ports - listening TCP ports, normalised (as bash ihwt_listen_ports):
# "port;<addr>;<port>;<scope>;<pid>;<process>", scope local / ip / all.
# Windows: Get-NetTCPConnection (every process visible); Linux: ss.
function ihwt-listen-ports {
    $items = New-Object System.Collections.Generic.List[object]
    if ($IHWT_ON_WINDOWS) {
        $pn = @{}; Get-Process -ErrorAction SilentlyContinue | ForEach-Object { $pn[$_.Id] = $_.ProcessName }
        foreach ($c in @(Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue)) {
            $items.Add(@{ a = ("$($c.LocalAddress)" -replace '%.*$', ''); p = [int]$c.LocalPort; pid = "$($c.OwningProcess)"; pn = $(if ($pn.ContainsKey([int]$c.OwningProcess)) { $pn[[int]$c.OwningProcess] } else { '-' }) })
        }
    } else {
        foreach ($l in @(& ss -ltnpH 2>$null)) {
            $f = ($l.Trim() -split '\s+'); if ($f.Count -lt 4) { continue }
            $la = $f[3]; $pr = $(if ($f.Count -ge 6) { $f[-1] } else { '' })
            if ($la -notmatch '^(.*):(\d+)$') { continue }
            $ad = $Matches[1] -replace '%[^\]]*', ''; $po = [int]$Matches[2]
            $pid_ = '-'; $pnm = '-'
            if ($pr -match 'pid=(\d+)') { $pid_ = $Matches[1]; if ($pr -match '"([^"]*)"') { $pnm = $Matches[1] } }
            $items.Add(@{ a = $ad; p = $po; pid = $pid_; pn = $pnm })
        }
    }
    $seen = @{}; $out = New-Object System.Collections.Generic.List[object]
    foreach ($i in $items) {
        $k = "$($i.a):$($i.p)"; if ($seen.ContainsKey($k)) { continue }; $seen[$k] = 1
        $sc = 'ip'
        if ($i.a -match '^(\*|0\.0\.0\.0|\[::\]|::|\[::ffff:0\.0\.0\.0\])$') { $sc = 'all' }
        elseif ($i.a -match '^(127\.|\[::1\]|::1$|\[::ffff:127\.)') { $sc = 'local' }
        $out.Add([pscustomobject]@{ a = $i.a; p = $i.p; line = ("port;{0};{1};{2};{3};{4}" -f $i.a, $i.p, $sc, $i.pid, $i.pn) })
    }
    $arr = $out.ToArray()
    [Array]::Sort($arr, [Comparison[object]] { param($x, $y) $d = $x.p.CompareTo($y.p); if ($d -ne 0) { return $d }; return [string]::CompareOrdinal($x.a, $y.a) })
    return @($arr | ForEach-Object { $_.line })
}

# ihwt-domains-find OH DH PROCS - the OTHER WebLogic domains of this host (top
# level, read-only), as bash ihwt_domains_find: domain-registry.xml and
# nodemanager.domains of OH and every inventory home, running servers
# (-Dweblogic.RootDirectory, -Ddomain.home, working directory on Linux),
# nodemanager.domains of DH and the sibling directories of DH; DH left out.
# IHWT_DOMAINS_EXTRA (tests only): additional candidates.
function ihwt-domains-find {
    param([string] $OH, [string] $DH, $Procs)
    $cand = New-Object System.Collections.Generic.List[string]
    $homes = New-Object System.Collections.Generic.List[string]
    if ($OH) { $homes.Add($OH) }
    $inv = ""
    if ($IHWT_ON_WINDOWS) { try { $inv = (Get-ItemProperty -LiteralPath "HKLM:\SOFTWARE\Oracle" -Name inst_loc -ErrorAction Stop).inst_loc } catch { } }
    else { $m = Select-String -LiteralPath /etc/oraInst.loc -Pattern '^inventory_loc=(.*)$' -ErrorAction SilentlyContinue | Select-Object -First 1; if ($m) { $inv = $m.Matches[0].Groups[1].Value.Trim() } }
    if ($inv) {
        foreach ($m in @(Select-String -LiteralPath (ihwt-jp @($inv, "ContentsXML", "inventory.xml")) -Pattern '<HOME ' -ErrorAction SilentlyContinue | Where-Object { $_.Line -notmatch 'REMOVED="T"' })) {
            if ($m.Line -match ' LOC="([^"]*)"') { $homes.Add($Matches[1]) }
        }
    }
    foreach ($h in @($homes | Sort-Object -Unique)) {
        foreach ($m in @(Select-String -LiteralPath (Join-Path $h "domain-registry.xml") -Pattern 'location="([^"]*)"' -AllMatches -ErrorAction SilentlyContinue)) { foreach ($x in $m.Matches) { $cand.Add($x.Groups[1].Value) } }
        foreach ($l in @(Get-Content -LiteralPath (ihwt-jp @($h, "oracle_common", "common", "nodemanager", "nodemanager.domains")) -ErrorAction SilentlyContinue)) { if ($l -match '^[^#=]*=(.*)$') { $cand.Add(($Matches[1] -replace '\\:', ':' -replace '\\\\', '\')) } }
    }
    foreach ($p in @($Procs)) {
        $c = "$($p.CommandLine)"
        if ($c -match '-Dweblogic\.RootDirectory=("?)([^" ]+)\1') { $cand.Add($Matches[2]) }
        if ($c -match '-Ddomain\.home=("?)([^" ]+)\1') { $cand.Add($Matches[2]) }
        if (-not $IHWT_ON_WINDOWS -and $c -match '-Dweblogic\.Name=') { $w = "$(& readlink -f "/proc/$($p.ProcessId)/cwd" 2>$null)".Trim(); if ($w) { $cand.Add($w) } }
    }
    if ($DH) {
        foreach ($l in @(Get-Content -LiteralPath (ihwt-jp @($DH, "nodemanager", "nodemanager.domains")) -ErrorAction SilentlyContinue)) { if ($l -match '^[^#=]*=(.*)$') { $cand.Add(($Matches[1] -replace '\\:', ':' -replace '\\\\', '\')) } }
        $par = Split-Path -Parent $DH
        if ($par) { foreach ($d in @(Get-ChildItem -LiteralPath $par -Directory -ErrorAction SilentlyContinue)) { $cand.Add($d.FullName) } }
    }
    if ($env:IHWT_DOMAINS_EXTRA) { foreach ($x in ($env:IHWT_DOMAINS_EXTRA -split '\s+')) { if ($x) { $cand.Add($x) } } }
    $rd = $(if ($DH) { ihwt-realpath $DH } else { "" })
    $out = New-Object System.Collections.Generic.List[string]
    foreach ($c in $cand) {
        if (-not $c -or -not (Test-Path -LiteralPath (ihwt-jp @($c, "config", "config.xml")))) { continue }
        $r = ihwt-realpath $c
        if ($r -eq $rd -or $out.Contains($r)) { continue }
        $out.Add($r)
    }
    $a = [string[]]$out.ToArray(); [Array]::Sort($a, [StringComparer]::Ordinal); return $a
}

# ihwt-domain-product NAME - product of a deployment / server name (as bash)
function ihwt-domain-product {
    param([string] $Name)
    $n = ($Name -split '#')[0].ToLower()
    switch -regex ($n) {
        '^formsapp' { return 'Forms' } '^reports' { return 'Reports' }
        '^(xmlpserver|bipublisher)' { return 'BI Publisher' }
        '^(analytics|bimad|bi-|biee|bicomposer)' { return 'BI / Oracle Analytics' }
        '^(oam_server|oam_admin|oamsso)' { return 'OAM' } '^(oim|identity)' { return 'OIM' }
        '^(soa-infra|soa_server)' { return 'SOA' } '^ords' { return 'ORDS' } '^apex' { return 'APEX' }
        '^fads' { return 'FADS' } '^em$' { return 'Fusion Middleware Control' } '^wsm-pm' { return 'OWSM' }
    }
    return ''
}

# ihwt-domain-summary D PROCS - top level of one domain (same lines as bash
# ihwt_domain_summary): name, version, production mode, home / JAVA_HOME of
# setDomainEnv, servers (address, port, cluster, pid / java / -Xmx when
# running), deployments with targets, products
function ihwt-domain-summary {
    param([string] $D, $Procs)
    $cf = ihwt-jp @($D, "config", "config.xml")
    if (-not (Test-Path -LiteralPath $cf)) { return @() }
    $x = $null; try { $x = [xml](Get-Content -LiteralPath $cf -Raw) } catch { return @("domain;path;$D", "domain;name;unreadable config.xml") }
    $dm = $x.DocumentElement
    $r = New-Object System.Collections.Generic.List[string]
    $r.Add("domain;path;$D")
    $r.Add("domain;name;$(_ihwt-child $dm 'name')")
    $r.Add("domain;version;$(_ihwt-child $dm 'domain-version')")
    $r.Add("domain;production_mode;$(_ihwt-child $dm 'production-mode-enabled')")
    $sde = @((ihwt-jp @($D, "bin", "setDomainEnv.sh")), (ihwt-jp @($D, "bin", "setDomainEnv.cmd"))) | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
    $wl = ""; $oh = ""; $jh = ""
    if ($sde) {
        $lines = @(Get-Content -LiteralPath $sde -ErrorAction SilentlyContinue)
        foreach ($l in $lines) { if (-not $wl -and $l -match '^\s*(export\s+|set\s+)?WL_HOME="?([^"$%]*)"?\s*$') { $wl = $Matches[2] } }
        if ($wl) { $oh = Split-Path -Parent $wl }
        if (-not $oh) { foreach ($l in $lines) { if (-not $oh -and $l -match '^\s*(export\s+|set\s+)?(MW_HOME|ORACLE_HOME)="?([^"$%]*)"?\s*$') { $oh = $Matches[3] } } }
        foreach ($l in $lines) { if ($l -match '^\s*(export\s+|set\s+)?JAVA_HOME="?([^"$%]*)"?\s*$') { $jh = $Matches[2] } }
    }
    # WebLogic plug-in enabled (web-app-container = domain, cluster, server), as bash
    $pe = New-Object System.Collections.Generic.List[string]
    foreach ($nd in @($dm.ChildNodes)) {
        if ($nd.NodeType -ne 'Element' -or $nd.LocalName -notin @('server', 'cluster', 'web-app-container')) { continue }
        $v = _ihwt-child $nd 'weblogic-plugin-enabled'
        if ($v) { $pe.Add(("{0}={1}" -f $(if ($nd.LocalName -eq 'web-app-container') { 'domain' } else { _ihwt-child $nd 'name' }), $v)) }
    }
    $r.Add("domain;weblogic_plugin_enabled;$(if ($pe.Count) { $pe -join ',' } else { 'not set' })")
    $r.Add("domain;oracle_home;$(if ($oh) { $oh } else { '-' })")
    $r.Add("domain;java_home;$(if ($jh) { $jh } else { '-' })")
    $wls = @($Procs | Where-Object { "$($_.CommandLine)" -match '-Dweblogic\.Name=' })
    $names = New-Object System.Collections.Generic.List[string]
    foreach ($s in @($dm.SelectNodes("*[local-name()='server']"))) {
        $n = _ihwt-child $s 'name'; $names.Add($n)
        $a = _ihwt-child $s 'listen-address'; $p = _ihwt-child $s 'listen-port'; $cl = _ihwt-child $s 'cluster'
        $pid_ = ""; $ja = "-"; $xm = "-"
        foreach ($q in $wls) {
            $c = "$($q.CommandLine)"
            if ($c -notmatch ('-Dweblogic\.Name=' + [regex]::Escape($n) + '(\s|$)')) { continue }
            $hit = $c.Contains("=$D ") -or $c.Contains("=$D/") -or $c.Contains("=$D\") -or $c.Contains("$D/") -or $c.Contains("$D\")
            if (-not $hit -and -not $IHWT_ON_WINDOWS) { $hit = ("$(& readlink -f "/proc/$($q.ProcessId)/cwd" 2>$null)".Trim() -eq $D) }
            if ($hit) {
                $pid_ = "$($q.ProcessId)"
                $ja = $(if ($c -match '^"([^"]+)"') { $Matches[1] } else { ($c -split '\s+')[0] })
                $xa = @([regex]::Matches($c, '-Xmx[0-9]+[kKmMgG]?')); if ($xa.Count) { $xm = $xa[-1].Value }
                break
            }
        }
        $r.Add(("server;{0};{1};{2};{3};{4};{5};{6}" -f $n, $(if ($a) { $a } else { '-' }), $(if ($p) { $p } else { '7001' }), $(if ($cl) { $cl } else { '-' }), $(if ($pid_) { $pid_ } else { 'no' }), $ja, $xm))
    }
    foreach ($ad in @($dm.SelectNodes("*[local-name()='app-deployment']"))) { $an = _ihwt-child $ad 'name'; $names.Add($an); $r.Add("deployment;$an;$(_ihwt-child $ad 'target')") }
    $pr = @($names | ForEach-Object { ihwt-domain-product $_ } | Where-Object { $_ } | Sort-Object -Unique)
    $pa = [string[]]$pr; [Array]::Sort($pa, [StringComparer]::Ordinal)
    $r.Add("domain;products;$(if ($pa.Count) { $pa -join ',' } else { 'unknown' })")
    return $r.ToArray()
}

# ihwt-webgate DH - WebGate configured in the OHS instances of the domain (as
# bash ihwt_webgate): "webgate;<instance>;loaded=..;id=..;security=..;primary=..;cert_until=.."
# or "webgate;none;-" - names, mode, OAM server, certificate expiry, no passphrase
function ihwt-webgate {
    param([string] $DH)
    $root = $(if ($DH) { ihwt-jp @($DH, "config", "fmwconfig", "components", "OHS") } else { "" })
    if (-not $root -or -not (Test-Path -LiteralPath $root)) { return @("webgate;none;-") }
    $out = New-Object System.Collections.Generic.List[string]
    $files = @(Get-ChildItem -LiteralPath $root -Recurse -File -Filter ObAccessClient.xml -ErrorAction SilentlyContinue |
               Where-Object { ($_.FullName -replace '\\', '/') -match '/webgate/config/ObAccessClient\.xml$' -and ($_.FullName -replace '\\', '/') -notmatch '/lang/' } |
               Sort-Object { $_.FullName } -Culture ([Globalization.CultureInfo]::InvariantCulture))
    foreach ($f in $files) {
        $base = $f.Directory.Parent.Parent.FullName; $inst = Split-Path -Leaf $base
        if (($base -replace '\\', '/') -match '/instances/') { $inst = "instances/$inst" }
        $t = (Get-Content -LiteralPath $f.FullName -Raw) -replace "[\r\n]", ' '
        $kv = @{}
        foreach ($m in [regex]::Matches($t, 'ParamName="([^"]*)"\s+Value="([^"]*)"')) { $k = $m.Groups[1].Value.ToLower(); if (-not $kv.ContainsKey($k)) { $kv[$k] = $m.Groups[2].Value } }
        $ce = "-"
        foreach ($c in @(Get-ChildItem -LiteralPath (Join-Path $base (Join-Path "webgate" "config")) -Recurse -File -Filter aaa_cert.pem -ErrorAction SilentlyContinue)) {
            try { $x509 = [Security.Cryptography.X509Certificates.X509Certificate2]::new($c.FullName); $u = $x509.NotAfter.ToUniversalTime()
                  $ce = "{0} {1,2} {2} GMT" -f $u.ToString('MMM', [Globalization.CultureInfo]::InvariantCulture), $u.Day, $u.ToString('HH:mm:ss yyyy', [Globalization.CultureInfo]::InvariantCulture); break } catch { }
        }
        $ld = $(if (Select-String -LiteralPath (Join-Path $base "httpd.conf") -Pattern '^\s*include\s.*webgate\.conf' -Quiet -ErrorAction SilentlyContinue) { 'yes' } else { 'no' })
        $pri = $(if ($kv['host']) { "$($kv['host']):$($kv['port'])" } else { '' })
        $out.Add(("webgate;{0};loaded={1};id={2};security={3};primary={4};cert_until={5}" -f $inst, $ld, $(if ($kv['id']) { $kv['id'] } else { '-' }), $(if ($kv['security']) { $kv['security'] } else { '-' }), $pri, $ce))
    }
    if ($out.Count -eq 0) { return @("webgate;none;-") }
    return $out.ToArray()
}

# ihwt-security DH OH PROCS - security facts of the domain (as ihwt_security
#   of ihw_tools_lib.sh, same "security;key;..." lines). Windows: the mode
#   field is "acl" (readers beyond owner / SYSTEM / Administrators in field 7)
#   or "acl-world" (Users / Authenticated Users / Everyone may read = world-
#   readable); owner groups = local Administrators / ORA_DBA of this account,
#   db_on_host = a running OracleService*; umask n/a. Read-only, no values.
function _ihwt-sec-tag { param([string] $T, [string] $E) $m = [regex]::Match($T, "<(?:\w+:)?$E>([^<]*)"); if ($m.Success) { return $m.Groups[1].Value }; return "" }
function _ihwt-sec-file {
    param([string] $F, [string] $Label)
    if (-not (Test-Path -LiteralPath $F -PathType Leaf)) { return $null }
    if ($IHWT_ON_WINDOWS) {
        try {
            $acl = Get-Acl -LiteralPath $F
            $rd = @($acl.Access | Where-Object { $_.AccessControlType -eq 'Allow' -and ("$($_.FileSystemRights)" -match 'FullControl|Modify|Read') } | ForEach-Object { "$($_.IdentityReference)" } |
                    Where-Object { $_ -ne "$($acl.Owner)" -and $_ -notmatch '(?i)^(NT AUTHORITY\\SYSTEM|NT-AUTORIT.T\\SYSTEM|BUILTIN\\(Administrators|Administratoren)|CREATOR OWNER|ERSTELLER-BESITZER|NT SERVICE\\TrustedInstaller)$' } | Sort-Object -Unique)
            $weak = @($rd | Where-Object { $_ -match '(?i)\\Users$|Authenticated Users|Everyone|\\Benutzer$|Authentifizierte Benutzer|Jeder' })
            return ("security;file;{0};{1};{2};-;{3};{4}" -f $Label, $(if ($weak.Count) { 'acl-world' } else { 'acl' }), $acl.Owner, $(if ($rd.Count) { $rd -join ',' } else { '-' }), $F)
        } catch { return "security;file;$Label;unreadable;-;-;-;$F" }
    }
    $s = ((ihwt-exec "stat" @("-c", "%a;%U;%G", $F) -TimeoutSec 30).Out).Trim() -split ';'
    $mem = @()
    $ge = ((ihwt-exec "getent" @("group", $s[2]) -TimeoutSec 30).Out).Trim() -split ':'
    if ($ge.Count -ge 4 -and $ge[3]) { $mem += @($ge[3] -split ',') }
    if ($ge.Count -ge 3 -and $ge[2]) { $mem += @(((ihwt-exec "getent" @("passwd") -TimeoutSec 30).Out -split "`n") | Where-Object { ($_ -split ':')[3] -eq $ge[2] } | ForEach-Object { ($_ -split ':')[0] }) }
    $oth = @($mem | Where-Object { $_ -and $_ -ne $s[1] } | Sort-Object -Unique -Culture ([Globalization.CultureInfo]::InvariantCulture))
    return ("security;file;{0};{1};{2};{3};{4};{5}" -f $Label, $s[0], $s[1], $s[2], $(if ($oth.Count) { $oth -join ',' } else { '-' }), $F)
}
function ihwt-security {
    param([string] $DH, [string] $OH, $Procs)
    $c = ihwt-jp @($DH, "config", "config.xml")
    if (-not $DH -or -not (Test-Path -LiteralPath $c)) { return @() }
    $out = New-Object System.Collections.Generic.List[string]
    # owner and its groups
    if ($IHWT_ON_WINDOWS) {
        $id = [Security.Principal.WindowsIdentity]::GetCurrent(); $pr = [Security.Principal.WindowsPrincipal]::new($id)
        $gn = @($id.Groups | ForEach-Object { try { $_.Translate([Security.Principal.NTAccount]).Value } catch { } })
        $ag = $(if ($pr.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { 'Administrators' } else { 'none' })
        $dg = @($gn | Where-Object { $_ -match '(?i)\\ORA_.*DBA$|\\ORA_OPER$' } | ForEach-Object { ($_ -split '\\')[-1] })
        $db = $(if (@(Get-Service -Name 'OracleService*' -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Running' }).Count) { 'yes' } else { 'no' })
        $out.Add(("security;owner;{0};groups={1};admin_group={2};db_group={3};db_on_host={4}" -f $id.Name, ((@($gn | ForEach-Object { ($_ -split '\\')[-1] }) | Select-Object -First 20) -join ','), $ag, $(if ($dg.Count) { $dg -join ',' } else { 'none' }), $db))
    } else {
        $ow = ((ihwt-exec "stat" @("-c", "%U", $DH) -TimeoutSec 30).Out).Trim()
        $g = @(((ihwt-exec "id" @("-nG", $ow) -TimeoutSec 30).Out).Trim() -split '\s+')
        $ag = @($g | Where-Object { $_ -in @('wheel', 'sudo', 'admin') }); $dg = @($g | Where-Object { $_ -in @('dba', 'oper', 'backupdba', 'dgdba', 'kmdba', 'racdba') })
        $db = $(if (@($Procs | Where-Object { $_.CommandLine -match '^ora_pmon_' }).Count) { 'yes' } else { 'no' })
        $out.Add(("security;owner;{0};groups={1};admin_group={2};db_group={3};db_on_host={4}" -f $ow, ($g -join ','), $(if ($ag.Count) { $ag -join ',' } else { 'none' }), $(if ($dg.Count) { $dg -join ',' } else { 'none' }), $db))
    }
    # file modes / ACLs of the secrets
    $key = ihwt-jp @($DH, "security", "SerializedSystemIni.dat")
    if (Test-Path -LiteralPath $key) { $out.Add((_ihwt-sec-file $key "domain_key")) } else { $out.Add("security;file;domain_key;missing;-;-;-;$key") }
    $out.Add((_ihwt-sec-file $c "config.xml"))
    foreach ($f in @(Get-ChildItem -LiteralPath (ihwt-jp @($DH, "config", "jdbc")) -Filter *.xml -File -ErrorAction SilentlyContinue | Sort-Object Name -Culture ([Globalization.CultureInfo]::InvariantCulture))) { $out.Add((_ihwt-sec-file $f.FullName "jdbc")) }
    $n = 0; $cf = @()
    foreach ($f in @(Get-ChildItem -LiteralPath (ihwt-jp @($DH, "servers")) -Recurse -Filter boot.properties -File -ErrorAction SilentlyContinue | Sort-Object FullName -Culture ([Globalization.CultureInfo]::InvariantCulture))) {
        $p = $f.FullName -replace '\\', '/'
        $l = "boot.properties:" + $(if ($p -match '/servers/([^/]+)/') { $Matches[1] } else { '?' })
        if ($p -match '/data/nodemanager/') { $l += ":nm_cache" }
        $out.Add((_ihwt-sec-file $f.FullName $l)); $n++
        $t = Get-Content -LiteralPath $f.FullName -ErrorAction SilentlyContinue
        if (@($t | Where-Object { $_ -match '^\s*password\s*=' }).Count -and -not @($t | Where-Object { $_ -match '^\s*password\s*=\s*\{AES' }).Count) { $cf += $f.FullName }
    }
    $out.Add(("security;boot_properties;{0};cleartext={1};{2}" -f $n, $cf.Count, $(if ($cf.Count) { $cf -join ',' } else { '-' })))
    # realm
    $cx = ((Get-Content -LiteralPath $c -Raw) -replace "[\r\n]", '')
    $m = [regex]::Match($cx, '<(?:sec:)?user-lockout-manager>.*?</(?:sec:)?user-lockout-manager>')
    if (-not $m.Success) { $out.Add("security;lockout;enabled=default;threshold=default;duration=default;reset=default") }
    else { $v = $m.Value; $out.Add(("security;lockout;enabled={0};threshold={1};duration={2};reset={3}" -f @('lockout-enabled', 'lockout-threshold', 'lockout-duration', 'lockout-reset-duration' | ForEach-Object { $x = _ihwt-sec-tag $v $_; if ($x) { $x } else { 'default' } }))) }
    $m = [regex]::Match($cx, '<(?:sec:)?password-validator.*?</(?:sec:)?password-validator>')
    if (-not $m.Success) { $out.Add("security;password_validator;present=no") }
    else { $v = $m.Value; $out.Add(("security;password_validator;present=yes;min_length={0};upper={1};lower={2};numeric={3};special={4};numeric_or_special={5};reject_user={6}" -f @('min-password-length', 'min-uppercase-characters', 'min-lowercase-characters', 'min-numeric-characters', 'min-non-alphanumeric-characters', 'min-numeric-or-special-characters', 'reject-equal-or-contain-username' | ForEach-Object { $x = _ihwt-sec-tag $v $_; if ($x) { $x } else { '-' } }))) }
    $x = _ihwt-sec-tag $cx 'configuration-audit-type'; $out.Add("security;config_audit;$(if ($x) { $x } else { 'none' })")
    $out.Add("security;auditor;$(if ($cx -match '<(sec:)?auditor') { 'yes' } else { 'no' })")
    # OPSS audit of the default jpsContext
    $jc = ihwt-jp @($DH, "config", "fmwconfig", "jps-config.xml"); $ai = ""; $fp = ""
    if (Test-Path -LiteralPath $jc) {
        $jt = ((Get-Content -LiteralPath $jc -Raw) -replace "[\r\n]", '')
        $dc = [regex]::Match($jt, '<jpsContext name="default">.*?</jpsContext>').Value
        $ai = [regex]::Match($dc, 'serviceInstanceRef ref="(audit[^"]*)"').Groups[1].Value
        $si = [regex]::Match($jt, ('<serviceInstance name="{0}"[^>]*>.*?</serviceInstance>' -f [regex]::Escape($(if ($ai) { $ai } else { 'audit' })))).Value
        $fp = [regex]::Match($si, 'name="audit.filterPreset" value="([^"]*)"').Groups[1].Value
    }
    $out.Add(("security;opss_audit;instance={0};filterPreset={1}" -f $(if ($ai) { $ai } else { '-' }), $(if ($fp) { $fp } else { '-' })))
    # applications on the AdminServer besides the FMW infrastructure
    $infra = '^(em|opss-rest|DMS Application.*|state-management-provider.*|coherence-transaction-rar|wsm-pm|FMW Welcome Page Application.*|fmw-welcome.*|mds-.*|owsm-.*|jms-.*|wls-.*|bea_wls.*|ORDS.*-rest|sdpmessaging.*|usermessagingserver.*)$'
    $adm = @([regex]::Matches($cx, '<app-deployment>.*?</app-deployment>') | ForEach-Object { $nm = _ihwt-sec-tag $_.Value 'name'; $tg = _ihwt-sec-tag $_.Value 'target'
               if ((",$tg,") -match ',AdminServer,' -and $nm -notmatch $infra) { $nm } })
    $out.Add("security;admin_apps;$(if ($adm.Count) { $adm -join ',' } else { 'none' })")
    # further copies of the domain key below ORACLE_BASE / the domain parent
    $roots = @($(if ($env:ORACLE_BASE) { $env:ORACLE_BASE } else { Split-Path -Parent (Split-Path -Parent $DH) }), (Split-Path -Parent $DH)) | Where-Object { $_ } | Sort-Object -Unique
    $kc = @($roots | ForEach-Object { Get-ChildItem -LiteralPath $_ -Recurse -Depth 8 -Filter SerializedSystemIni.dat -File -ErrorAction SilentlyContinue } | ForEach-Object { $_.FullName } |
            Sort-Object -Unique -Culture ([Globalization.CultureInfo]::InvariantCulture) | Where-Object { $_ -ne $key })
    $out.Add("security;key_copies;$(if ($kc.Count) { $kc -join ',' } else { 'none' })")
    if ($IHWT_ON_WINDOWS) { $out.Add("security;umask;n/a;-") }
    else {
        $bp = Join-Path ((((ihwt-exec "getent" @("passwd", $ow) -TimeoutSec 30).Out).Trim() -split ':')[5]) ".bash_profile"
        $um = @(Get-Content -LiteralPath $bp -ErrorAction SilentlyContinue | Where-Object { $_ -match '^\s*umask\s+[0-7]+' } | ForEach-Object { ($_.Trim() -split '\s+')[1] }) | Select-Object -Last 1
        $out.Add("security;umask;$(if ($um) { $um } else { 'none' });$bp")
    }
    # ORDS: ords.war of the running processes / domain deployments
    $wars = @(@($Procs | ForEach-Object { $cl = "$($_.CommandLine)"
                [regex]::Matches($cl, '[^\s="]*ords\.war') | ForEach-Object { $_.Value }
                $h = [regex]::Match($cl, '-Doracle\.dbtools\.cmdline\.home=("?)([^\s"]+)\1'); if ($h.Success) { Join-Path $h.Groups[2].Value "ords.war" } }) +
              @([regex]::Matches($cx, '<source-path>([^<]*ords[^<]*\.war)</source-path>') | ForEach-Object { $_.Groups[1].Value }) |
            Where-Object { $_ -and (Test-Path -LiteralPath $_ -PathType Leaf) } | ForEach-Object { ihwt-realpath $_ } | Sort-Object -Unique -Culture ([Globalization.CultureInfo]::InvariantCulture))
    if (-not $wars.Count) { $out.Add("security;ords;none;-") }
    foreach ($w in $wars) {
        $ver = "?"
        try {
            Add-Type -AssemblyName System.IO.Compression.FileSystem -ErrorAction SilentlyContinue
            $z = [IO.Compression.ZipFile]::OpenRead($w)
            $vs = @($z.Entries | ForEach-Object { $mm = [regex]::Match($_.FullName, '^WEB-INF/lib/ords-[a-z-]+-(\d+\.\d+\.\d+\.\d+\.\d+)\.jar$'); if ($mm.Success) { $mm.Groups[1].Value } })
            $z.Dispose()
            if ($vs.Count) { $ver = ($vs | Group-Object | Sort-Object Count -Descending | Select-Object -First 1).Name }
        } catch { }
        $out.Add("security;ords;$w;$ver")
    }
    $out.Add("security;sudo;not-probed")
    return $out.ToArray()
}

#------------------------------------------------------------------------------
# ihwt-frmweb-dump FILE - one summary line of a Forms runtime dump
#   (frmweb_dump_<pid>, a TEXT stack trace frmweb writes itself on a crash)
#   the line of ihwt_frmweb_dump (bash):
#   frmweb_dump;<file>;<mtime>;<bytes>;<FORM.BLOCK.FIELD>;<last trigger>;
#               <kind signal|error>;<top frames a>b>c>;<call stack signature>
#------------------------------------------------------------------------------
function ihwt-frmweb-dump {
    param([string] $f)
    if (-not $f -or -not (Test-Path -LiteralPath $f -PathType Leaf)) { return $null }
    $it = Get-Item -LiteralPath $f
    $fbf = ""; $lt = ""; $sig = ""; $fr = New-Object System.Collections.Generic.List[string]; $s = 0
    $text = ""
    try {
        $fs = [IO.File]::Open($f, 'Open', 'Read', 'ReadWrite')
        try { $n = [math]::Min($fs.Length, 4MB); $buf = New-Object byte[] $n; [void]$fs.Read($buf, 0, $n); $text = [Text.Encoding]::ASCII.GetString($buf) } finally { $fs.Close() }
    } catch { $text = "" }
    foreach ($l in ($text -split "`r?`n")) {
        if ($l -match '^Last Trigger +FORM/BLOCK/FIELD:\s*(.*)$') { $fbf = $Matches[1]; continue }
        if ($l -match '^Last trigger:\s*(.*)$') { $lt = $Matches[1]; continue }
        if ($l -match '^Call stack signature:.*\s(\S+)\s*$') { $sig = $Matches[1]; continue }
        if ($l -match '^([A-Za-z_][A-Za-z0-9_$.]*)\(\)\+[0-9]+ +([a-z?]+) ') {
            $fr.Add($Matches[1]); if ($Matches[2] -eq 'signal' -and -not $s) { $s = $fr.Count }
        }
    }
    $kind = if ($s) { "signal" } else { "error" }
    $st = $s
    if (-not $st) {
        for ($i = 1; $i -le $fr.Count; $i++) {
            if ($fr[$i - 1] -notmatch '^(kgdsdst|skgudmp|ksedst|ksedmp|ksfdmp|dbgex|dbge|dbgr|kgerinv|kgeriv|kgerin|kgesin|kgesic|kgeasi|kgerev|kgersel|siehjmpterm|__sighandler|sighandler|ssexhd|sslss|skgesig)') { $st = $i; break }
        }
    }
    if (-not $st) { $st = 1 }
    $top = @(); for ($i = $st; $i -le $fr.Count -and $i -lt $st + 6; $i++) { $top += $fr[$i - 1] }
    $c = { param($v) if ($v) { $v -replace ';', ',' } else { "-" } }
    return ("frmweb_dump;{0};{1};{2};{3};{4};{5};{6};{7}" -f $f, $it.LastWriteTime.ToString('yyyy-MM-dd HH:mm'), $it.Length,
            (& $c $fbf), (& $c $lt), $(if ($fr.Count) { $kind } else { "-" }), (& $c ($top -join '>')), (& $c $sig))
}

#------------------------------------------------------------------------------
# ORDS / APEX discovery (collect_ords_apex.ps1, fact in collect_fmw_env.ps1) -
# the twin of the bash functions ihwt_ords_war_version / ihwt_apex_version /
# _ihwt_ords_cfgval / ihwt_ords_find, same line format
#------------------------------------------------------------------------------
# ihwt-ords-war-version WAR - ORDS version from the jar names in WEB-INF/lib
# (ords.war file or an exploded directory)
function ihwt-ords-war-version {
    param([string] $War)
    $names = @()
    if (ihwt-isdir $War) {
        $names = @(Get-ChildItem -LiteralPath (ihwt-jp @($War, "WEB-INF", "lib")) -File -ErrorAction SilentlyContinue | ForEach-Object { "WEB-INF/lib/$($_.Name)" })
    } elseif ($War -and (Test-Path -LiteralPath $War -PathType Leaf)) {
        try {
            Add-Type -AssemblyName System.IO.Compression.FileSystem -ErrorAction SilentlyContinue
            $z = [System.IO.Compression.ZipFile]::OpenRead($War)
            try { $names = @($z.Entries | ForEach-Object { $_.FullName }) } finally { $z.Dispose() }
        } catch { return "" }
    }
    $c = @{}
    foreach ($n in $names) {
        $m = [regex]::Match($n, '^WEB-INF/lib/ords-[a-z-]+-(\d+\.\d+\.\d+\.\d+\.\d+)\.jar$')
        if ($m.Success) { $v = $m.Groups[1].Value; if ($c.ContainsKey($v)) { $c[$v]++ } else { $c[$v] = 1 } }
    }
    if (-not $c.Count) { return "" }
    return "$(($c.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 1).Key)"
}
# ihwt-apex-version DIR - APEX version of an images directory: apex_version.js
# (gApexVersion, with the patch set bundle - as bash), else apex_version.txt
function ihwt-apex-version {
    param([string] $Dir)
    foreach ($l in (_ihwt-lines (Join-Path $Dir "apex_version.js"))) { if ($l -match 'gApexVersion\s*=\s*"([0-9][0-9.]*)"') { return $Matches[1] } }
    foreach ($l in (_ihwt-lines (Join-Path $Dir "apex_version.txt"))) { if ($l -match 'Version:\s*([0-9][0-9.]*)') { return $Matches[1] } }
    return ""
}
# ihwt-ords-cfgval CONFIGDIR KEY [FILE] - value of an entry of global\settings.xml
function ihwt-ords-cfgval {
    param([string] $Cfg, [string] $Key, [string] $File = "")
    if (-not $Cfg -or $Cfg -eq '-') { return "" }
    if (-not $File) { $File = ihwt-jp @($Cfg, "global", "settings.xml") }
    foreach ($l in (_ihwt-lines $File)) { $m = [regex]::Match($l, '<entry key="' + [regex]::Escape($Key) + '">([^<]*)</entry>'); if ($m.Success) { return $m.Groups[1].Value } }
    return ""
}
# ihwt-ords-entries FILE - all "key;value" entries of an ORDS xml file
function ihwt-ords-entries {
    param([string] $File)
    return @(_ihwt-lines $File | ForEach-Object { $m = [regex]::Match($_, '<entry key="([^"]*)">([^<]*)</entry>'); if ($m.Success) { "$($m.Groups[1].Value);$($m.Groups[2].Value)" } })
}
# _ihwt-argv TEXT - tokens of a command line, quotes removed ("C:\a b\x.war")
function _ihwt-argv {
    param([string] $Text)
    return @([regex]::Matches("$Text", '(?:[^\s"]+|"[^"]*")+') | ForEach-Object { $_.Value -replace '"', '' })
}
function _ihwt-argval { param([string[]] $A, [string] $Prefix) foreach ($t in $A) { if ($t.StartsWith($Prefix)) { return $t.Substring($Prefix.Length) } }; return "" }
function _ihwt-argnext { param([string[]] $A, [string] $Key) for ($i = 0; $i -lt $A.Count - 1; $i++) { if ($A[$i] -eq $Key) { return $A[$i + 1] } }; return "" }
# _ihwt-owner PATH - owner of a file (Windows ACL owner / stat on Linux)
function _ihwt-owner {
    param([string] $P)
    try {
        if ($IHWT_ON_WINDOWS) { return "$((Get-Acl -LiteralPath $P -ErrorAction Stop).Owner)" }
        return "$(& stat -c %U $P 2>$null)".Trim()
    } catch { return "-" }
}
# ihwt-ords-svc-text SERVICE - everything that tells how a Windows service
# starts ORDS / Tomcat: PathName, NSSM parameters (Application, AppParameters,
# AppDirectory, AppEnvironmentExtra, AppStdout / AppStderr), Procrun (Tomcat
# service: Java options, Jvm, StartPath, LogPath), WinSW (<exe>.xml)
function ihwt-ords-svc-text {
    param($Svc)
    if (-not $Svc) { return "" }
    $t = New-Object System.Collections.Generic.List[string]
    $t.Add("PathName=$($Svc.PathName)"); $t.Add("StartName=$($Svc.StartName)"); $t.Add("StartMode=$($Svc.StartMode)"); $t.Add("State=$($Svc.State)")
    if (-not $IHWT_ON_WINDOWS) { return ($t -join "`n") }
    $np = "HKLM:\SYSTEM\CurrentControlSet\Services\$($Svc.Name)\Parameters"
    $n = Get-ItemProperty -LiteralPath $np -ErrorAction SilentlyContinue
    if ($n) { foreach ($k in @('Application', 'AppParameters', 'AppDirectory', 'AppEnvironmentExtra', 'AppEnvironment', 'AppStdout', 'AppStderr')) { if ($n.PSObject.Properties[$k]) { $t.Add("nssm.$k=$((@($n.$k)) -join ' ')") } } }
    foreach ($b in @("HKLM:\SOFTWARE\WOW6432Node\Apache Software Foundation\Procrun 2.0\$($Svc.Name)\Parameters", "HKLM:\SOFTWARE\Apache Software Foundation\Procrun 2.0\$($Svc.Name)\Parameters")) {
        foreach ($s in @('Java', 'Start', 'Log')) {
            $r = Get-ItemProperty -LiteralPath "$b\$s" -ErrorAction SilentlyContinue
            if (-not $r) { continue }
            foreach ($pp in @($r.PSObject.Properties | Where-Object { $_.Name -notmatch '^PS' })) { $t.Add("procrun.$s.$($pp.Name)=$((@($pp.Value)) -join ' ')") }
        }
    }
    $exe = ""; $m = [regex]::Match("$($Svc.PathName)", '^\s*"?([^"]+?\.exe)'); if ($m.Success) { $exe = $m.Groups[1].Value }
    if ($exe) { $x = [IO.Path]::ChangeExtension($exe, ".xml"); if (Test-Path -LiteralPath $x) { $t.Add("winsw.xml=$x"); foreach ($l in (_ihwt-lines $x)) { $t.Add("winsw: $($l.Trim())") } } }
    return ($t -join "`n")
}
# _ihwt-ords-parse TEXT - home / war / config / catalina.base / weblogic root of a
# command line or service text
function _ihwt-ords-parse {
    param([string] $Text)
    $a = _ihwt-argv $Text
    $cfg = _ihwt-argnext $a "--config"; if (-not $cfg) { $cfg = _ihwt-argval $a "-Dconfig.url=" }
    $hm = _ihwt-argval $a "-Doracle.dbtools.cmdline.home="
    $war = _ihwt-argnext $a "-jar"; if ($war -notmatch '\.war$') { $war = "" }
    if (-not $war) { $w = @($a | Where-Object { $_ -match '(?i)ords[^\\/]*\.war$' }); if ($w.Count) { $war = $w[0] } }
    if (-not $hm) { $b = @($a | Where-Object { $_ -match '(?i)[\\/]bin[\\/]ords(\.cmd|\.bat)?$' }); if ($b.Count) { $hm = Split-Path -Parent (Split-Path -Parent $b[0]) } }
    if (-not $war -and $hm) { $war = [IO.Path]::Combine($hm, "ords.war") }   # no Join-Path: a drive that does not exist (service of a removed disk) throws
    return @{ Cfg = $cfg; Home = $hm; War = $war; Base = (_ihwt-argval $a "-Dcatalina.base="); Root = (_ihwt-argval $a "-Dweblogic.RootDirectory="); DomHome = (_ihwt-argval $a "-Ddomain.home=") }
}
# _ihwt-tomcat-ords BASE TEXT - ords web application + config dir of a Tomcat
function _ihwt-tomcat-ords {
    param([string] $Base, [string] $Text)
    $war = ""
    foreach ($w in @(Get-ChildItem -LiteralPath (Join-Path $Base "webapps") -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '^ords.*\.war$' -or ($_.PSIsContainer -and $_.Name -eq 'ords') })) { $war = $w.FullName; break }
    $cfg = (_ihwt-ords-parse $Text).Cfg
    if (-not $cfg) {
        foreach ($f in @((ihwt-jp @($Base, "bin", "setenv.bat")), (ihwt-jp @($Base, "bin", "setenv.sh")))) {
            foreach ($l in (_ihwt-lines $f)) { $m = [regex]::Match($l, 'config\.url=([^\s"]+)'); if ($m.Success) { $cfg = $m.Groups[1].Value; break } }
            if ($cfg) { break }
        }
    }
    if (-not $cfg) {
        foreach ($f in @(Get-ChildItem -Path (ihwt-jp @($Base, "conf", "Catalina", "*", "ords*.xml")) -File -ErrorAction SilentlyContinue)) {
            $m = [regex]::Match([IO.File]::ReadAllText($f.FullName), 'name="config\.url"[^>]*value="([^"]+)"'); if ($m.Success) { $cfg = $m.Groups[1].Value; break }
        }
    }
    return @{ War = $war; Cfg = $cfg }
}
# ihwt-ords-find [PROCS] [EXTRA] - every ORDS installation of the host, one line each:
#   ords;<id>;<mode>;<home>;<war>;<config>;<pid>;<unit>;<user>;<ports>
#   modes as bash: standalone | tomcat | weblogic | standalone-stopped |
#   tomcat-stopped | not-running | old-layout | software | software-used
#   Windows: processes (Win32_Process command line: java -jar ords.war serve,
#   ords.cmd, Tomcat Bootstrap or Procrun TomcatN.exe //RS//, weblogic.Server),
#   the Windows service of the process or one of its parents (NSSM / WinSW /
#   cmd wrapper), services not running (name / path *ords* or a Tomcat with an
#   ords web application), a bounded search below Oracle / ORDS / Tomcat
#   directories of every fixed drive. Linux (test run): processes + cgroup unit
#   + the bounded find. "unit" = Windows service name (or systemd unit).
function ihwt-ords-find {
    param($Procs = $null, [string[]] $Extra = @())
    if ($null -eq $Procs) { $Procs = ihwt-procs }
    $out = New-Object System.Collections.Generic.List[string]
    $seen = @{}; $wars = @{}; $donePid = @{}; $wapps = @{}
    $byPid = @{}; foreach ($p in $Procs) { $byPid[[int]$p.ProcessId] = $p }
    $svcs = @(); if ($IHWT_ON_WINDOWS) { $svcs = @(Get-CimInstance Win32_Service -ErrorAction SilentlyContinue) }
    $svcByPid = @{}; foreach ($s in $svcs) { if ($s.ProcessId) { $svcByPid[[int]$s.ProcessId] = $s } }
    $lports = @(ihwt-listen-ports)
    $rp = { param($x) if (-not $x -or $x -eq '-') { return "" }; return (ihwt-realpath $x).ToLower() }
    $emit = {
        param($mode, $hm, $war, $cfg, $pidv, $unit, $user, $ports)
        $k = & $rp $(if ($cfg) { $cfg } else { $war })
        if ($mode -like 'software*') { $k = (& $rp $war) + "#sw" }
        if ($seen.ContainsKey($k)) { return }
        $seen[$k] = 1
        if ("$pidv" -match '^\d+$') { $donePid[[int]$pidv] = 1 }
        if ($war -and $mode -notlike 'software*') { $wars[(& $rp $war)] = 1; if ($war -match '[\\/]webapps[\\/]') { $wapps[(& $rp (Split-Path -Parent $war))] = 1 } }
        $id = "$unit" -replace '\.service$', ''; if ($id -match '@(.+)$') { $id = $Matches[1] }
        if (-not $id -or $id -eq '-') { $id = $(if ($cfg) { Split-Path -Leaf (Split-Path -Parent $cfg) } elseif ($hm) { Split-Path -Leaf $hm } else { "x" }) }
        $f = @($id, $mode, $hm, $war, $cfg, $pidv, $unit, $user, $ports) | ForEach-Object { if ("$_") { "$_" -replace ';', ',' } else { "-" } }
        $out.Add("ords;" + ($f -join ';'))
    }
    # 1. processes
    foreach ($p in @($Procs | Where-Object { "$($_.CommandLine)" -match '(?i)ords\.war|oracle\.dbtools\.launcher|[\\/]bin[\\/]ords|catalina\.startup\.Bootstrap|//RS//|weblogic\.Server' })) {
        $cl = "$($p.CommandLine)"; $pidv = [int]$p.ProcessId
        # only the JVM (or the Procrun service exe of a Tomcat) - not a shell / editor
        # whose command line just mentions ords.war
        $a0 = (@(_ihwt-argv $cl) + @("-"))[0] -replace '^.*[\\/]', ''
        if ($a0 -notmatch '(?i)^(java|javaw)(\.exe)?$|^tomcat\d*w?\.exe$|^prunsrv') { continue }
        $ps = _ihwt-ords-parse $cl
        $unit = "-"; $user = "-"; $svc = $null
        if ($IHWT_ON_WINDOWS) {
            $q = $pidv
            for ($i = 0; $i -lt 4 -and $q; $i++) { if ($svcByPid.ContainsKey($q)) { $svc = $svcByPid[$q]; break }; if ($byPid.ContainsKey($q)) { $q = [int]$byPid[$q].ParentProcessId } else { $q = 0 } }
            if ($svc) { $unit = $svc.Name }
            try { $o = Invoke-CimMethod -InputObject $p -MethodName GetOwner -ErrorAction Stop; if ($o.User) { $user = "$($o.Domain)\$($o.User)" } } catch { }
        } else {
            try { $cg = [IO.File]::ReadAllText("/proc/$pidv/cgroup"); $m = [regex]::Match($cg, '/([^/\s]+\.service)\s*$', 'Multiline'); if ($m.Success) { $unit = $m.Groups[1].Value } } catch { }
            $user = "$(& ps -o user= -p $pidv 2>$null)".Trim()
        }
        $ports = (@($lports | Where-Object { ($_ -split ';')[4] -eq "$pidv" } | ForEach-Object { ($_ -split ';')[2] }) | Sort-Object -Unique) -join ','
        $svctext = $(if ($svc) { ihwt-ords-svc-text $svc } else { "" })
        if ($cl -match 'catalina\.startup\.Bootstrap|//RS//') {
            $base = $ps.Base
            if (-not $base -and $svctext) { $base = (_ihwt-ords-parse $svctext).Base }
            if (-not $base -and $p.ExecutablePath -and $cl -match '//RS//') { $base = Split-Path -Parent (Split-Path -Parent "$($p.ExecutablePath)") }
            if (-not $base) { continue }
            $t = _ihwt-tomcat-ords $base "$cl`n$svctext"
            if (-not $t.War) { continue }
            & $emit "tomcat" $base $t.War $t.Cfg $pidv $unit $user $ports
        } elseif ($cl -match 'weblogic\.Server') {
            $base = $ps.Root; if (-not $base) { $base = $ps.DomHome }
            if (-not $base -and -not $IHWT_ON_WINDOWS) { try { $base = "$((Get-Item -LiteralPath "/proc/$pidv/cwd" -ErrorAction Stop).Target)" } catch { } }
            if (-not $base) { continue }
            $cx = ""; try { $cx = [IO.File]::ReadAllText((ihwt-jp @($base, "config", "config.xml"))) } catch { }
            $m = [regex]::Match($cx, '<source-path>([^<]*ords[^<]*\.war)</source-path>'); if (-not $m.Success) { continue }
            $cfg = $ps.Cfg
            if (-not $cfg) { foreach ($f in @("setUserOverrides.cmd", "setUserOverrides.sh", "setDomainEnv.cmd", "setDomainEnv.sh")) { foreach ($l in (_ihwt-lines (ihwt-jp @($base, "bin", $f)))) { $mm = [regex]::Match($l, 'config\.url=([^\s"]+)'); if ($mm.Success) { $cfg = $mm.Groups[1].Value; break } }; if ($cfg) { break } } }
            & $emit "weblogic" $base $m.Groups[1].Value $cfg $pidv $unit $user $ports
        } else {
            if (-not ($ps.War + $ps.Cfg)) { continue }
            & $emit "standalone" $ps.Home $ps.War $ps.Cfg $pidv $unit $user $ports
        }
    }
    # 2. Windows services (ORDS standalone wrapper or Tomcat with ORDS): the ones
    # that do not run, and running ones whose process step 1 did not see - without
    # administrator rights Win32_Process has no command line for a process of
    # another account (Procrun Tomcat9 as LocalSystem), the service text
    # (registry: Procrun Java options, NSSM parameters) still has the paths
    foreach ($s in @($svcs | Where-Object { "$($_.Name) $($_.DisplayName) $($_.PathName)" -match '(?i)ords|tomcat' -and
                                            ($_.State -ne 'Running' -or -not $_.ProcessId -or -not $donePid.ContainsKey([int]$_.ProcessId)) })) {
        $tx = ihwt-ords-svc-text $s; $ps = _ihwt-ords-parse $tx
        $run = ($s.State -eq 'Running' -and $s.ProcessId)
        $spid = $(if ($run) { [int]$s.ProcessId } else { "-" })
        $sports = $(if ($run) { (@($lports | Where-Object { ($_ -split ';')[4] -eq "$spid" } | ForEach-Object { ($_ -split ';')[2] }) | Sort-Object -Unique) -join ',' } else { "" })
        if ("$($s.Name) $($s.PathName)" -match '(?i)tomcat') {
            $base = $ps.Base; if (-not $base) { $m = [regex]::Match("$($s.PathName)", '^\s*"?([^"]+?)[\\/]bin[\\/][^\\/"]+\.exe'); if ($m.Success) { $base = $m.Groups[1].Value } }
            if (-not $base) { continue }
            $t = _ihwt-tomcat-ords $base $tx; if (-not $t.War) { continue }
            if ($run) { & $emit "tomcat" $base $t.War $t.Cfg $spid $s.Name "$($s.StartName)" $sports }
            else { & $emit "tomcat-stopped" $base $t.War $t.Cfg "-" $s.Name "$($s.StartName)" "" }
        } else {
            if (-not ($ps.War + $ps.Cfg)) { continue }
            if ($run) { & $emit "standalone" $ps.Home $ps.War $ps.Cfg $spid $s.Name "$($s.StartName)" $(if ($sports) { $sports } else { ihwt-ords-cfgval $ps.Cfg "standalone.http.port" }) }
            else { & $emit "standalone-stopped" $ps.Home $ps.War $ps.Cfg "-" $s.Name "$($s.StartName)" (ihwt-ords-cfgval $ps.Cfg "standalone.http.port") }
        }
    }
    # 3. bounded search: installations that do not run (+ old configuration layout)
    $roots = New-Object System.Collections.Generic.List[string]
    if ($IHWT_ON_WINDOWS) {
        foreach ($d in @(Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3" -ErrorAction SilentlyContinue)) {
            $dr = "$($d.DeviceID)\"
            foreach ($c in @(Get-ChildItem -LiteralPath $dr -Directory -Force -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '(?i)oracle|ords|apex|^app|tomcat|apache|middleware|product|^u0\d|^srv$|^opt$' })) { $roots.Add($c.FullName) }
            foreach ($pf in @("Program Files\Apache Software Foundation", "Program Files\Oracle", "Program Files (x86)\Apache Software Foundation")) { $x = Join-Path $dr $pf; if (ihwt-isdir $x) { $roots.Add($x) } }
        }
    } else {
        foreach ($f in @("/u01", "/u02", "/opt", "/app", "/srv", "/oracle", "/etc/ords")) { if (ihwt-isdir $f) { $roots.Add($f) } }
    }
    foreach ($x in $Extra) { if (ihwt-isdir $x) { $roots.Add($x) } }
    $sw = [Diagnostics.Stopwatch]::StartNew(); $hits = New-Object System.Collections.Generic.List[string]
    foreach ($r in $roots) {
        if ($sw.Elapsed.TotalSeconds -gt 90) { break }
        foreach ($f in @(Get-ChildItem -LiteralPath $r -Recurse -Depth 7 -File -Force -Include 'settings.xml', 'ords*.war', 'defaults.xml' -ErrorAction SilentlyContinue)) {
            $fn = $f.FullName
            if ($fn -match '(?i)[\\/](\.patch_storage|backup[^\\/]*|ConfigBackup)[\\/]') { continue }
            if ($f.Name -eq 'settings.xml' -and $fn -notmatch '[\\/]global[\\/]settings\.xml$') { continue }
            $hits.Add($fn)
        }
    }
    foreach ($f in @($hits | Sort-Object -Unique)) {
        $nm = Split-Path -Leaf $f
        if ($nm -eq 'settings.xml') {
            $cfg = Split-Path -Parent (Split-Path -Parent $f)
            & $emit "not-running" "" "" $cfg "-" "-" (_ihwt-owner $f) (ihwt-ords-cfgval $cfg "standalone.http.port")
        } elseif ($f -match '[\\/]webapps[\\/]ords[^\\/]*\.war$') {
            $hm = Split-Path -Parent (Split-Path -Parent $f)
            if ($wars.ContainsKey((& $rp $f)) -or $wapps.ContainsKey((& $rp (Split-Path -Parent $f)))) { continue }   # same Tomcat (exploded ords dir / junction)
            $port = ""; $sx = ""; try { $sx = [IO.File]::ReadAllText((ihwt-jp @($hm, "conf", "server.xml"))) } catch { }
            foreach ($cm in [regex]::Matches($sx, '<Connector[^>]*>')) { if ($cm.Value -notmatch 'AJP') { $pm = [regex]::Match($cm.Value, 'port="(\d+)"'); if ($pm.Success) { $port = $pm.Groups[1].Value; break } } }
            & $emit "tomcat-stopped" $hm $f "" "-" "-" (_ihwt-owner $f) $port
        } elseif ($nm -eq 'ords.war') {
            $mode = $(if ($wars.ContainsKey((& $rp $f))) { "software-used" } else { "software" })
            $rf = ihwt-realpath $f   # a link dir (ords_1\ords -> ..\ords-<ver>): the real software dir
            & $emit $mode (Split-Path -Parent $rf) $rf "" "-" "-" (_ihwt-owner $f) ""
        } elseif ($nm -eq 'defaults.xml') {
            $tx = ""; try { $tx = [IO.File]::ReadAllText($f) } catch { }
            if ($tx -notmatch 'db\.|apex\.') { continue }
            & $emit "old-layout" "" "" (Split-Path -Parent $f) "-" "-" (_ihwt-owner $f) ""
        }
    }
    return $out.ToArray()
}
