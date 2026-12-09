---
nav_title: "Win 01: JDK 8u513 via link"
title: "Windows step 01: server JDK 8u513 and a version-neutral JDK link"
description: "Install Oracle JDK 8u513 beside the old JDK on a Windows Forms & Reports 12.2.1.19 server, switch WebLogic, Node Manager, OPatch and the system variables to one link, check and roll back."
permalink: /70-Customer-Projects/FormsReports12_patch_cspu_2026-11/windows/01-java_jdk8u513_link_windows/
---

# Windows step 01: server JDK 8u513 via a link

Step 01 of the Windows run installs Oracle JDK 8u513 next to the old server
JDK and points every configuration file at one link, `E:\Java\jdk-1.8`.
After that, a JDK update is one link switch: no file and no system variable
changes again. The step covers the **server** JDK that runs WebLogic, Node
Manager, OPatch and WLST in a Forms & Reports 12.2.1.19 home (WebLogic
12.2.1.4). It does not touch the JDK inside the home
(`oracle_common\jdk`) and not the client JRE of the Forms users.

The German cookbook with every command is beside this page:
[01-Java_JDK8u513_Link_CSPU_Nov2026_Windows_Kochbuch_de.txt](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/FormsReports12_patch_cspu_2026-11/windows/01-Java_JDK8u513_Link_CSPU_Nov2026_Windows_Kochbuch_de.txt).
A "cookbook" in this repository is a plain-text guide in which the customer
types one command at a time, with the expected output under each command.
The Linux side of the same cycle is in [../linux/README.md](../linux/README.md).

## What changes

| Item | Before (example) | After | Cookbook step |
|---|---|---|---|
| Server JDK | `E:\Java\jdk1.8.0_471` | `E:\Java\jdk1.8.0_513`, old one stays | 2 |
| Link | none | `E:\Java\jdk-1.8` -> `E:\Java\jdk1.8.0_513` (`mklink /D`) | 5 |
| `oui\.globalEnv.properties` (`JAVA_HOME`, `JAVA_HOME_1_8`) | versioned path | link | 6.2 |
| `bin\setDomainEnv.cmd` / `.sh` | versioned path | link | 6.1 |
| `bin\setNMJavaHome.cmd` / `.sh` | versioned path | link | 6.1 |
| `nodemanager\nodemanager.properties` (`JavaHome=`) | versioned path | link | 6.1 |
| System variables `JAVA_HOME`, `Path` | versioned path | link | 6.4 |
| Forms `default.env` (`PATH=`) | often a JDK that does not exist | link, `jre\bin\server` | 7 |
| `oracle_common\jdk` (8u341) | unchanged | unchanged | none |

`OH` is `E:\oracle\fmw`, `DH` is `E:\oracle\user_projects\domains\fr_domain`
in all examples. The cookbook reads the real values of the server in its
step 1.

## Why a link, and which kind

The WebLogic domain names the JDK in six files and in the system variables.
On a host where these name the versioned directory, every JDK update means
editing all of them again. With a link, the files name `E:\Java\jdk-1.8`
and only the link knows the version.

- **confirmed (live, run B)**: Windows Server 2025, 2026-12-08. The JDK was
  a real directory `jdk1.8.0_471`, named in 15 lines of 6 files
  (`.globalEnv.properties` 2, `setDomainEnv.cmd` / `.sh` 3 each,
  `setNMJavaHome.cmd` / `.sh` 3 each, `nodemanager.properties` 1). All 15
  were switched to the link; the before / after lists match line by line.
- **confirmed (live, run A)**: Windows Server 2022, 2026-12-02. The JDK was
  a real directory with the neutral name `jdk-1.8`. It was renamed to its
  versioned name and a link with the old neutral name was created, so no
  file had to change.
- **confirmed (live, run A and run B)**: a symbolic link (`cmd /c mklink
  /D`) works for WebLogic, Node Manager and OPatch. Run A had planned a
  junction first and changed to `mklink /D` in the corrected cookbook of
  2026-12-04; a junction was not tested.

The cookbook decides between three variants in its step 1.2:

| Variant | Found | Action |
|---|---|---|
| A (run B) | config names `jdk1.8.0_<nr>`, a real directory | create the link, switch the 6 files and the system variables |
| B (run A) | config names a neutral path that is a real directory | rename the directory to `jdk<old version>`, create the link with the neutral name, change no file |
| C (later cycles) | config names a link | `cmd /c rmdir` the link, `mklink /D` to the new JDK |

**Never delete a link with `Remove-Item`.** Windows PowerShell 5.1 follows
the link and deletes the content of the target. Only `cmd /c rmdir <link>`
removes the link alone.

## When the step runs: own window or inside the FMW window

JDK 8u331 and later break the WebLogic console and EM unless the LibOVD fix
(bug 33903365) is in the home. Today this fix ships in LibOVD bundle patch
39726402, which comes with step 05 (**documented**, LibOVD README via
[../linux/README.md section 3.3a](../linux/README.md#33a-from-the-bundle-readmes-new-ones-read-2026-11-18-the-others-2026-10-23)).

| Situation (cookbook step 1.6) | Where step 01 runs | Start after step 01 |
|---|---|---|
| bug 33903365 is in the home and the old JDK is already 8u331 or later | own window before the web stack (run B) | yes |
| bug missing, old JDK older than 8u331, or not sure | inside the step 05 window, right after its stop (run A) | **no**: the domain stays down until LibOVD 39726402 is in |

- **confirmed (live, run B)**: the old JDK was 8u471 and the predecessor fix
  was in the home; step 05 later reported it as "Sub-set patch ... has
  become inactive", which is a note, not an error. Whether the domain was
  started between step 01 and step 05 on 2026-12-08 is not recorded in the
  logs (**open**).
- **confirmed (live, run A)**: run A put the JDK switch into the FMW window
  and started the domain only after LibOVD 39726402.
- **assumption**: a home that already ran with 8u471 and the LibOVD fix
  behaves the same with 8u513, because 8u513 adds no new LibOVD dependency.

## Facts from the runs

| Fact | Evidence |
|---|---|
| Patch 40239638 (`p40239638_*_MSWIN-x86-64.zip`) contains `jdk-8u513-windows-x64.exe` | **confirmed (live, run A and run B)** |
| Silent install `/s ADDLOCAL=ToolsFeature INSTALLDIR=<dir> /L <log>` returns exit code 0 in about 7 seconds; the MSI log ends with "Java SE Development Kit 8 Update 513 (64-bit) ... Installation success or error status: 0." | **confirmed (live, run B)** |
| The installer did not change the system `Path` | **confirmed (live, run B)** |
| The installer could put `...\Common Files\Oracle\Java\javapath` in front of `Path` | **assumption**, kept as a check in cookbook step 2.4 |
| `getProperty.cmd JAVA_HOME` prints nothing on Windows; reading `.globalEnv.properties` with `Select-String` works | **confirmed (live, run B)** |
| `setProperty.cmd -name JAVA_HOME -value <link>` writes the properties form `E\:\\Java\\jdk-1.8` | **confirmed (live, run B)** |
| `opatch lspatches` on Windows prints no "OPatch succeeded." line | **confirmed (live, run B)** |
| `default.env` named `C:\Program Files\Java\jdk1.8.0_471\jre\bin\client`, a directory that did not exist; `client` does not exist in a 64-bit JDK | **confirmed (live, run B)** |
| Further Forms `.env` files named a JDK with the 8.3 short name `JDK18~2.0_1` that no longer existed; left unchanged in that run | **confirmed (live, run A)** |
| `java_check_fmw.ps1` before: 1 FAIL (`default.env`), 14 WARN (versioned paths); after: 0 FAIL, 1 WARN | **confirmed (live, run B)** |
| 8u513 is cumulative (Java CSPU November 2026, alert CVE-2026-91403, eMudhra alert CVE-2026-114820); security baseline `1.8.0_513-b04` | **documented** ([../linux/README.md section 3.1](../linux/README.md#31-java-se-on-the-server-jdk-8)) |
| Oracle JDK used only with Oracle products falls under the licence exception | **documented** (MOS Doc ID 1557737.1) |
| Neither ORDS nor Tomcat uses this server JDK. ORDS runs standalone on its own Oracle JDK 21 (`E:\Java\jdk-21`, step 03); Tomcat keeps only own applications and moves from its Oracle JDK 21 to OpenJDK 21 in step 04. Oracle JDK on this server: JDK 8 for Forms / WebLogic and JDK 21 for ORDS, both Oracle products | maintainer's decision of 2026-12-09, see [03-ords_apex_update_windows.md](03-ords_apex_update_windows.md) and [04-tomcat_update_jdk21_windows.md](04-tomcat_update_jdk21_windows.md) |

`java_check_fmw.ps1` is the read-only customer tool from
[../../tools/README.md](../../tools/README.md): it lists which JDK every
start file names, which JDK the running processes use and which files pin a
missing or versioned JDK path.

## java.security and cacerts on Windows

Both files live inside the JDK directory, so a new JDK comes with Oracle's
defaults.

**SecureRandom.** Every new JDK ships `securerandom.source=file:/dev/random`.
On Linux this repository sets `file:/dev/./urandom`. On Windows the comment
in `java.security` says that exactly `file:/dev/random` or
`file:/dev/urandom` switches on the native Microsoft CryptoAPI seeding
(**documented**, comment read in the `java.security` of JDK 21.0.13.1 and of
JDK 8u513 (DB home JDK on the test host) on 2026-12-09). The Windows
cookbook therefore keeps Oracle's value and only compares old and new JDK.
That `file:/dev/./urandom` on Windows falls back to a slower seed source
is an **assumption** from that comment, not tested. Neither run looked at
this file (**open**).

**cacerts.** A company CA that someone imported into the old JDK (LDAP,
WebGate, proxy) is missing in the new one. Cookbook step 2.6 compares the
alias lists. Entries removed by Oracle (emSign / eMudhra, 0 left in 8u513
according to the Linux README section 3.1) are expected; every other
missing alias is reported. Not run on Windows yet (**open**).

## Procedure overview

The numbers match the cookbook.

0. Open PowerShell as administrator and set the variables (in every new
   window).
1. Record the starting point with the system running: JDK named in
   `.globalEnv.properties`, variant A/B/C, all lines with the JDK path in
   the six files, a search over the domain and parts of the home for
   further hits (`Select-String` over `*.cmd`, `*.sh`, `*.properties`,
   `*.env`, `*.ini`, `*.xml`, including the 8.3 form `JDK18~`), system
   `JAVA_HOME` / `Path`, Windows services and Procrun entries, LibOVD bug
   33903365 in the home, `java_check_fmw.ps1`.
2. Unpack 40239638 to the stage folder, install the JDK silently beside the
   old one, check the version (`release`, `java -version`), check that the
   installer left `Path` alone, compare `java.security` and `cacerts`.
3. Stop the Reports server, the managed servers, the AdminServer and Node
   Manager; check that no process from the JDK or the home is left.
4. Back up the six files, `default.env` and the system environment key.
5. Create the link (variant A), or rename and link (B), or move the link
   (C).
6. Variant A: replace the old path in the five domain files in all three
   spellings (`\`, `/`, `\:\\`), set `JAVA_HOME` / `JAVA_HOME_1_8` with
   `oui\bin\setProperty.cmd`, then set the system `JAVA_HOME` and replace
   the JDK entry in `Path`.
7. Fix the `PATH=` line of `default.env` (only with the agreement of
   someone who knows the Forms application); report other `.env` files.
8. Check before the start: `opatch version`, `opatch lspatches` count,
   `java_check_fmw.ps1`.
9. Start and test, only in the own-window case.
10. Way back.
11. Close: old JDK stays until step 05 is accepted, next update is one link
    switch, client JRE separately.

## Check

The step is done when all of these hold:

| Check | Expected |
|---|---|
| `Get-Item E:\Java\jdk-1.8` | `LinkType SymbolicLink`, `Target E:\Java\jdk1.8.0_513` |
| `E:\Java\jdk-1.8\bin\java.exe -version` | `java version "1.8.0_513"` |
| `Select-String` over the six files for `jdk1\.8\.0_` | no output |
| `opatch version` | runs, "OPatch succeeded." |
| `java_check_fmw.ps1` | `Result: 0 FAIL`; section 1 every line `E:\Java\jdk-1.8 -> E:\Java\jdk1.8.0_513 (1.8.0_513 Oracle)`; section 5 "every JDK path in <n> file(s) exists and uses a link" (run B: 37 files) |
| after the start (own window only) | every `java.exe` runs from `E:\Java\jdk-1.8\bin`; console, EM, Forms and a report work |

The one remaining WARN in run B is section 3 of `java_check_fmw.ps1`: "no
rwserver running - Reports server down?". It is a false alarm when the
domain has no Reports server, and expected while a Reports server is
stopped (**confirmed (live, run B)**; tool fix **open**).

What the check does not cover: services that start Java with their own
fixed path (cookbook step 1.5 only reports them), and `.env` files of the
application outside the Forms configuration directory.

## Way back

The old JDK stays installed until step 05 is accepted.

```bat
rem quick way back, everything stopped (variant A and C)
rmdir "E:\Java\jdk-1.8"
mklink /D "E:\Java\jdk-1.8" "E:\Java\jdk1.8.0_471"
```

The configuration keeps pointing at the link, which now leads to the old
JDK. For variant B the link is removed and the directory renamed back. A
full return to the state without a link copies the seven files back from
the backup folder and imports `system_environment.reg`. The cookbook reads
the old path from `01_oldjdk.txt` in the log folder, so the way back also
works from a new window.

Do not roll back the JDK alone after LibOVD 39726402 has been rolled back
in step 05: with JDK 8u331 or later and without the LibOVD fix the
consoles fail (**documented**, LibOVD row in
[../linux/README.md section 3.3a](../linux/README.md#33a-from-the-bundle-readmes-new-ones-read-2026-11-18-the-others-2026-10-23)).

## Known problems

| Problem | Cause | Solution |
|---|---|---|
| `mklink`: "You do not have sufficient privilege" | PowerShell not started as administrator | new window as administrator, repeat step 5 |
| link points nowhere | `$NEWJDK` empty after a window change (run A) | `cmd /c rmdir` the link, read `01_newjdk.txt`, repeat `mklink` |
| JDK content gone after deleting a link | `Remove-Item -Recurse` on the link | only `cmd /c rmdir`; reinstall the lost JDK |
| `getProperty.cmd JAVA_HOME` prints nothing | Windows behaviour (run B) | read the file with `Select-String` |
| `Set-ExecutionPolicy` "overridden by a policy" | group policy | harmless, call scripts with `powershell -ExecutionPolicy Bypass -File` |
| a line with the old path stays after step 6.1 | different upper / lower case in a file (`.Replace` is case-sensitive, `Select-String` is not) | restore the file from the backup, report |
| console / EM fail after the start | LibOVD fix missing with a JDK 8u331 or later | way back, or continue with step 05 up to LibOVD 39726402 |
| `Rename-Item` (variant B) "in use by another process" | Derby, an Explorer window or another process still in the old JDK | repeat the process check, close Explorer |

## Client JRE

The Forms users run their own JRE; its patch (JRE 8u513, patch 40239650) is
not part of this step. Before a client JRE is rolled out, the jars have to
be checked for compatibility: signature algorithm, key length, timestamp,
certificate expiry and the bitness of the JACOB DLL. Background:
[../linux/README.md section 5](../linux/README.md#5-client-side-the-jre-of-the-forms-users),
[forms_runtime_architecture.md](../../../80-FMW-Architecture/forms_runtime_architecture.md),
[java_jlink_forms_env.md](../../../80-FMW-Architecture/java_jlink_forms_env.md),
[forms_jakob_webutil.md](../../../80-FMW-Architecture/forms_jakob_webutil.md).

## Differences to the Linux README

- Linux switches the link `/oracle/java/jdk` inside the FMW window
  (cookbook step 4). On Windows the switch can be its own window when the
  LibOVD fix is already in the home (run B); otherwise it stays in the FMW
  window like on Linux (run A).
- On Windows the configuration usually names the versioned directory
  first, so the first run also edits six files and the system variables.
- SecureRandom: Linux sets `file:/dev/./urandom`; the Windows cookbook keeps
  Oracle's `file:/dev/random` (see above).

## Open points

1. `java.security` and `cacerts` comparison (cookbook steps 2.5 and 2.6)
   has not run on Windows.
2. Search over domain and home (step 1.3) and the service check (step 1.5)
   have not run; both runs only checked the six files and the `.env` files.
3. Whether the domain was started between step 01 and step 05 in run B is
   not recorded.
4. Archive instead of an `.exe` in 40239638 (appendix 2.F) never seen.
5. `java_check_fmw.ps1` section 3 false alarm "no rwserver running" for
   domains without Reports: tool fix open.
6. Forms `.env` files with the 8.3 JDK name (run A): an own topic, not
   changed by this step.

## Sources

- Run B logs, 2026-12-08: `01_jdk_stellen_vorher.txt`,
  `06_jdk_stellen_nachher.txt`, `01_path_vorher.txt`, `02_jdk_install.log`,
  `java_check_fmw.ps1` log (tool version 2026-12-07.1), cookbook 01
  production version 1 (2026-12-08); read 2026-12-09.
- Run A corrected cookbook, step 4, and its change file, 2026-12-04; read
  2026-12-09.
- [../linux/README.md](../linux/README.md) sections 3.1 and 3.3a, read
  2026-12-09.
- [../../FormsReports_change_java/README.md](../../FormsReports_change_java/README.md)
  and its German cookbook (java.security, cacerts), read 2026-12-09.
- `java.security` of Oracle JDK 21 on the Linux test host, comment on
  `securerandom.source` for Windows, read 2026-12-09.
- MOS (as named in the run cookbooks): CPU435, patch 40239638, patch
  18143322, KB175049, Doc ID 1557737.1.
