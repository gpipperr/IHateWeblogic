---
nav_title: "F&R 12 – CSPU Dec 2026"
title: "Oracle Forms & Reports 12.2.1.19 – CSPU December 2026 on Linux and Windows"
description: "CSPU December 2026 for Oracle Forms & Reports 12.2.1.19: the new Forms QPR and six more patches, which page and which cookbook for Linux and for Windows Server, full run or on top of November."
permalink: /70-Customer-Projects/FormsReports12_patch_cspu_2026-12/
---

# Oracle Forms & Reports 12.2.1.19: CSPU December 2026

This folder patches an Oracle Forms & Reports 12.2.1.19 server (FMW
Infrastructure / WebLogic Server 12.2.1.4) to the **CSPU December 2026**
(Critical Security Patch Update, released 2026-12-15). The cycle is the
first one with a Forms row since we track them: the Forms QPR 40384992
closes CVE-2026-127468 (9.8, HTTP without login) and two more Forms CVEs.
Like the November folder it has a Linux and a Windows Server section, both
by hand, without the IHateWeblogic scripts on the customer host.

New against November: both platforms have a **full run** and, for the first
time on Windows too, a **cumulative run on top of the CSPU November 2026**.
The Windows runs of November brought customer hosts to a known state, so
the delta is now the shorter and safer way for them.

| Platform | Analysis / guides | Cookbooks (German, plain text) | Evidence |
|---|---|---|---|
| Linux x86-64 | [linux/README.md](linux/README.md): delta to November, patch list, CVEs, open points | full run, cumulative on top of CSPU November 2026 | KA1182 / CPU471 read 2026-12-16; **no run yet** |
| Windows Server | [windows/README.md](windows/README.md): step 05 new, steps 01 to 04 unchanged from November | step 05 full and cumulative | from the November runs A to C plus KA1182; **no December run yet** |

The 14.1.2 counterpart ran on our test host:
[FormsReports14_patch_cspu_2026-12](../FormsReports14_patch_cspu_2026-12/README.md).
The previous cycle stays frozen in
[FormsReports12_patch_cspu_2026-11](../FormsReports12_patch_cspu_2026-11/README.md);
the README details of every patch that did not change are only there.

## What changes in December

| Area | November | December |
|---|---|---|
| Forms QPR 12.2.1.19 | 39888613 (Linux), Windows fallback 38744525 | **40384992**, Linux **and** Windows x64: the Windows fallback is no longer needed |
| Reports QPR 12.2.1.19 | 39600813 (Linux), Windows fallback 38787322 | 40357906: the number is right (KA1182, CPU471, MOS marks 39600813 as superseded by it), but the patch is not released (2026-12-16): stays as before, addendum later |
| WLS SPB | 40213323 | **40360171** (marker 40360263, Third-Party BP 40330187 inside, PSU unchanged) |
| OWSM / UMS / OHS | 40047683 / 40132160 / 40176880 | **40357395 / 40300672 / 40307479** |
| JDK inside the home (`oracle_common/jdk`) | no patch | **FMW JDK SPU 40350247** (Linux and Windows x64, `opatch apply -jre`), first patch for it; the README names no target Java version, the ZIP brings **1.8.0_513-b04** and replaces the whole directory including `cacerts` and `java.security` |
| Server JDK, client JRE, ORDS, APEX, nginx, Tomcat | 8u513, ORDS 26.3.2, APEX 26.2.2 | unchanged |

ORDS and APEX on Linux:
[OrdsApex_Patch_cspu_202612](../OrdsApex_Patch_cspu_202612/README.md).

## The stack that is patched

Same stack as in November; the picture shows the request path through a
Windows server and the step of the Windows section that patches each part.

![fr12-cspu-stack](diagrams/fr12-cspu-stack.svg?v=3d28fdc0)
<sub>Source: [diagrams/fr12-cspu-stack.prompt](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/FormsReports12_patch_cspu_2026-12/diagrams/fr12-cspu-stack.prompt) · [D2](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/FormsReports12_patch_cspu_2026-12/diagrams/fr12-cspu-stack.d2)</sub>

<details markdown="block"><summary>ASCII version</summary>

```ascii?name=fr12-cspu-stack
 Users: browser, Forms client (JRE 8u513 / FSAL)
              |
              | HTTPS
              v
 +------------------------------------------------------------+
 | nginx  (step 02)                                           |
 +------------------------------------------------------------+
     | /forms /reports        | /ords            | own apps
     | /em /console           | (/i from nginx)  | (optional)
     v                        v                  v
 +--------------------+ +--------------------+ +--------------------+
 | WebLogic 12.2.1.4  | | ORDS standalone    | | Tomcat 9           |
 | AdminServer,       | | (Jetty, step 03)   | | own apps only      |
 | WLS_FORMS,         | | Oracle JDK 21      | | OpenJDK 21         |
 | WLS_REPORTS        | | (step 03)          | | (step 04)          |
 | Oracle JDK 8u513   | +--------------------+ +--------------------+
 | (step 01)          |           |
 | home patches (05)  |           | JDBC
 +--------------------+           v
     | SQL*Net / JDBC   +----------------------------+
     +----------------->| Database: application,     |
                        | RCU repository, APEX (03)  |
                        +----------------------------+
```

</details>

## The Forms client comes first

The December Forms QPR ships a new `frmsal.jar`. FSAL clients that keep a
local copy of the old file fail with "signer information does not match"
(seen at a customer after the October QPR). Both platform sections compare
the file before and after the QPR and have a client step. The checks of
the jars before a client Java patch are unchanged, see
[November: the Forms client comes first](../FormsReports12_patch_cspu_2026-11/README.md#the-forms-client-comes-first).

## Until the patch is in

CVE-2026-127468 needs only HTTP access to `/forms/`. Oracle names no
workaround except restricting the network path. Until the window: allow
`/forms/` at the web server in front only from known client networks or
the VPN, and keep the WLS_FORMS port unreachable from outside.

## Using this folder for the next request

1. Collect the server state read-only with the collector
   ([tools/README.md](../tools/README.md): `collect_fmw_env.sh` on Linux,
   `collect_fmw_env.ps1` on Windows).
2. Compare `opatch lspatches` with the November target state: complete,
   take the cumulative cookbook; otherwise the full one.
3. Copy the cookbooks of the needed steps into the customer folder, put the
   real paths into step 0 and give the copy the cycle in its name. A new
   cycle gets new cookbooks; handed-over ones are not refreshed
   ([cookbook-Skill.md](../cookbook-Skill.md) section 3).

## Open points

| # | Question |
|---|---|
| 1 | Reports QPR 40357906 (Linux and Windows) registered but not released on 2026-12-16 |
| 2 | READMEs of all new patches read online on 2026-12-16; only the ZIPs of 40350247 were unpacked, compare the others with their `README.txt` |
| 3 | FMW JDK SPU 40350247: Java 1.8.0_513-b04 and the shipped `cacerts` / `java.security` read from the ZIP (2026-12-16); the run on a 12c home is open |
| 4 | No run of the December set on a 12c host yet: what only a run shows carries `PRUEFEN:` |
| 5 | Further points per platform: [linux/README.md section 6](linux/README.md#6-open-points), end of [windows/README.md](windows/README.md) |
