---
nav_title: "F&R 12 – CSPU Nov 2026"
title: "Oracle Forms & Reports 12.2.1.19 – CSPU November 2026 on Linux and Windows"
description: "CSPU November 2026 for Oracle Forms & Reports 12.2.1.19: which page and which cookbook for Linux and for Windows Server, the stack that is patched, and what to check on the client side first."
permalink: /70-Customer-Projects/FormsReports12_patch_cspu_2026-11/
---

# Oracle Forms & Reports 12.2.1.19: CSPU November 2026

> **Frozen – do not edit.** State of the CSPU November 2026 cycle. Current
> cycle: [FormsReports12_patch_cspu_2026-12](../FormsReports12_patch_cspu_2026-12/README.md) (CSPU December 2026).
> The Windows steps 01 to 04 of this folder stay valid for December and are
> linked from there.

This folder patches an Oracle Forms & Reports 12.2.1.19 server (FMW
Infrastructure / WebLogic Server 12.2.1.4) to the **CSPU November 2026**
(Critical Security Patch Update, released 2026-11-17). It has two sections:
Linux and Windows Server. Both work by hand, without the IHateWeblogic
scripts on the customer host.

The Windows section is the blueprint for the next request of this kind: it
was written from two real runs on customer hosts and documents every step
with the output seen there.

| Platform | Analysis / guides | Cookbooks (German, plain text) | Evidence |
|---|---|---|---|
| Linux x86-64 | [linux/README.md](linux/README.md): patch list, README facts of every patch, CVEs, client JRE, open points | full run and cumulative on top of CPU October 2026 | analysis 2026-11-18, checked 2026-12-09 against the 14c run and the Windows runs ([section 8](linux/README.md#8-findings-after-2026-11-18-14c-run-and-two-windows-runs)) |
| Windows Server | [windows/README.md](windows/README.md): five guides, steps 01 to 05 | one per step, **full run only** | run A (Windows Server 2022, 2026-12-02/03) and run B (Windows Server 2025, 2026-12-08) |

Windows has no cumulative cookbook. Both Windows hosts started from levels
older than CPU October 2026, and the full run is the safer path on a home
whose history is not known: OPatch skips what is already in.

## The stack that is patched

The picture shows the request path through a Windows server of this kind
as the blueprint builds it, and the step of the Windows section that
patches each part. ORDS found inside Tomcat is moved out to standalone in
step 03.

![fr12-cspu-stack](diagrams/fr12-cspu-stack.svg?v=3d28fdc0)
<sub>Source: [diagrams/fr12-cspu-stack.prompt](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/FormsReports12_patch_cspu_2026-11/diagrams/fr12-cspu-stack.prompt) · [D2](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/FormsReports12_patch_cspu_2026-11/diagrams/fr12-cspu-stack.d2)</sub>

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

On the Linux hosts of this library the front is nginx or the colocated
Oracle HTTP Server (patched by the OHS bundle, Linux section 3.5) and ORDS
runs standalone; ORDS and APEX on Linux are covered in
[OrdsApex_Patch_cspu_202612](../OrdsApex_Patch_cspu_202612/README.md).
The database itself (RU, MRP) has its own window and is not part of this
folder.

Oracle JDK on the host runs Oracle products only: JDK 8u513 for Forms and
WebLogic, JDK 21 for ORDS, which runs standalone with its built-in Jetty.
Tomcat is historic for new environments; where a customer still has own
applications in it, it runs on OpenJDK 21, because Oracle JDK 21 outside
Oracle products needs a contract. See
[windows/README.md](windows/README.md#java-on-the-server-oracle-jdk-for-oracle-products-openjdk-for-tomcat).

## Facts that hold on both platforms

| Fact | Where |
|---|---|
| Oracle Forms and Oracle Reports have no row of their own in the CSPU November 2026; the patches come from WebLogic, the FMW infrastructure bundles and Java | [linux/README.md section 0](linux/README.md#0-what-is-new-against-cpu-october-2026) |
| Server JDK 8u513 closes the Java CSPU November and the eMudhra alert CVE-2026-114820 | [linux/README.md section 3.1](linux/README.md#31-java-se-on-the-server-jdk-8) |
| Premier Support for 12.2.x ends December 2026; the final CPU for 12.2.1.4 is December 2027 | [linux/README.md section 2](linux/README.md#2-support-status-1221x) |
| CVEs of the cycle and the patch that closes each | [linux/README.md section 4](linux/README.md#4-why-cves-of-the-cspu-november-2026-for-a-12214-home) |
| Forms QPR 39888613 / Reports QPR 39600813 exist for Linux only; Windows takes Forms 38744525 and Reports 38787322 (MOS KB933265) | [windows/05-forms_reports_patch_full_windows.md](windows/05-forms_reports_patch_full_windows.md) |

## The Forms client comes first

The Forms client is part of every cycle. Users start Forms with Java Web
Start or with the standalone launcher FSAL, and both run on a Java runtime on
the user's PC: here JRE 8u513 (patch 40239650). That runtime is a TLS client
and executes the jars the server hands out.

**Before a client Java patch is rolled out, the jars are checked for
compatibility with the new runtime.** Newer Java builds reject jars and keys
that older builds accepted, and a Forms session then fails on the client, not
on the server. Check:

1. Every jar the client loads: Forms jars (`frmall.jar`, `frmsal.jar`),
   WebUtil and JACOB, own JavaBeans and PJCs.
2. For each signed jar: signature algorithm and key length (SHA-1 and weak
   keys are rejected), timestamp, expiry of the signing certificate
   (`jarsigner -verify -verbose -certs <jar>` with the new runtime).
3. JACOB DLL bitness = bitness of the client JRE.
4. TLS 1.2 or newer at the web server in front of Forms.
5. A test session on a few PCs, then the rollout by the software deployment.

Background: how the client is built and which jars it loads in
[forms_runtime_architecture.md section 1](../../80-FMW-Architecture/forms_runtime_architecture.md#1-the-parts),
the client as a TLS client in
[section 1.1](../../80-FMW-Architecture/forms_runtime_architecture.md#11-where-tls-is-spoken--and-who-uses-javas-jsse),
own jars in an own runtime in
[java_jlink_forms_env.md 3.2](../../80-FMW-Architecture/java_jlink_forms_env.md#32-own-jars-of-the-application-javabeans-pjcs),
what a session can do on the PC in
[forms_jakob_webutil.md 10.1](../../80-FMW-Architecture/forms_jakob_webutil.md#101-what-the-session-can-do-on-the-client--threat-model).
The client JRE table (versions, distribution, licence) is
[linux/README.md section 5](linux/README.md#5-client-side-the-jre-of-the-forms-users);
it holds for Windows servers as well, because the client side does not
depend on the server platform.

## Using this folder for the next request

1. Collect the server state read-only with the collector
   ([tools/README.md](../tools/README.md): `collect_fmw_env.sh` on Linux,
   `collect_fmw_env.ps1` on Windows).
2. Compare `opatch lspatches` with the patch list of the platform section
   and the current KA1182 (MOS "CPU Patch Advisor for Oracle Fusion
   Middleware"); patch numbers change every month.
3. Copy the cookbooks of the needed steps into the customer folder, put the
   real paths into step 0 and give the copy the cycle in its name. A new
   cycle gets new cookbooks; handed-over ones are not refreshed
   ([cookbook-Skill.md](../cookbook-Skill.md) section 3).

## Open points

| # | Question |
|---|---|
| 1 | A Linux 12.2.1.19 run of the November set has not been reported yet; the Linux cookbooks still carry expected output from the analysis, not from a run |
| 2 | Bundled JDK `oracle_common/jdk` (8u341): still no FMW patch in KA1182 ([linux/README.md section 7](linux/README.md#7-open-points-for-the-customer), point 14) |
| 3 | Open points of the single Windows steps: see the end of each guide in [windows/](windows/README.md) |
