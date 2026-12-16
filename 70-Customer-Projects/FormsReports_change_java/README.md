---
nav_title: "F&R – Change Java"
title: "Forms & Reports: new JDK, link and domain switch"
description: "Install a new Oracle JDK for Forms & Reports 12.2.1.4 / 14.1.2, create a version-neutral link and switch the WebLogic domain to it by hand, step by step."
permalink: /70-Customer-Projects/FormsReports_change_java/
---

# Forms & Reports – install a new JDK and switch the domain to a link

The FMW installer and WLST (`createDomain`, `updateDomain`, Config Wizard)
resolve a JDK link and write the **real version directory**
(`jdk-21.0.12.1`) into the domain and the Oracle Home. If only the link is
moved at the next JDK update, Node Manager, servers, OPatch and WLST keep
running with the old JDK.

The cookbook (in German) describes the manual way, without the IHateWeblogic
scripts:

- [Java_wechsel_Kochbuch_de.txt](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/FormsReports_change_java/Java_wechsel_Kochbuch_de.txt) – unpack the
  new JDK, find and carry over the own changes in `java.security`,
  `java.policy` and `cacerts`, create or move the link, find all files with the old path, back
  them up and change them to the link with vi, check, way back.
  Steps 1.0 / 7.1 run the read-only customer tool
  [`java_check_fmw.sh`](../tools/README.md#java_check_fmwsh) (Windows:
  `java_check_fmw.ps1`) before and after the switch; the known problem
  "Reports does not start after the switch" (bundled `oracle_common/jdk`
  replaced by a link / `reports.sh` edited) is described there.

## What is changed

Found on the 14.1.2 test system (23 files):

| File | Purpose |
|---|---|
| `$DOMAIN_HOME/bin/setDomainEnv.sh`, `setNMJavaHome.sh` | JDK of the servers and the Node Manager |
| `$DOMAIN_HOME/nodemanager/nodemanager.properties` | `JavaHome=` of the Node Manager |
| `$DOMAIN_HOME/config/fmwconfig/components/FORMS/instances/*/bin/*.sh` | scripts of the Forms instance (compiler, Builder) |
| `$DOMAIN_HOME/init-info/*` | templates from which a later `updateDomain` rewrites the scripts |
| `$ORACLE_HOME/oui/.globalEnv.properties`, `oui/bin/*.sh` | `JAVA_HOME` of OPatch, `wlst.sh` and the installer |
| `$ORACLE_HOME/bin/aqxmlctl` | written by the installer (not a start path of Forms / Reports) |
| `~/.bash_profile` of the oracle user | own `JAVA_HOME` |

## Where the real path stays

- **The link itself** – the only place that points to the version directory.
- **`$ORACLE_HOME/oracle_common/jdk`** – the home's own JDK, not a link; the
  Reports engines always run with it (product behaviour). Since CSPU December
  2026 Oracle ships an OPatch patch for it (14c 40348873, 17.0.21.1; 12c
  40350247, 1.8.0_513), applied with `opatch apply -jre <JDK outside the
  home>`. It deletes the directory and unpacks a new one, so a link there
  breaks it and own `cacerts` / `java.security` entries in it are lost
  (**confirmed (code)**, `etc/config/actions.xml` of both ZIPs).
- **Logs, `*.bak`, `servers/*/adr` (incidents), `$ORACLE_HOME/inventory`** –
  history, not changed.
- **`java.security`, `java.policy` and `cacerts`** live *inside* the JDK
  directory: carry the own changes over into the new JDK at every change
  (next section).

After every `updateDomain` / Config Wizard run the real path is back in the
files – then repeat step 6 of the cookbook.

## Own changes in the JDK directory

Do not copy `cacerts` and `java.security` as whole files. Oracle changes both
with the JDK updates. An old `cacerts` brings back root certificates that
Oracle has removed. Between 21.0.13.0.2 and 21.0.13.1 these were four, three
of them emSign roots (CVE-2026-114820). Confirmed (live) 2026-12-14 with the
original files of both JDKs.

| File | How own changes are found | How they get into the new JDK |
|---|---|---|
| `cacerts` | Oracle's entries end with `[jdk]`, the rest was imported by hand | import only these certificates, after a look at owner and expiry date |
| `java.security` | compare the effective values, without comments and with joined lines | append the own values at the end, the last entry of a key counts |
| `java.policy` | `diff` old against new, the Oracle file was the same in both JDKs | copy it, but only when it has own entries |

An own value for `jdk.tls.disabledAlgorithms` needs a decision. Usually it
allows an old protocol, and it also hides what Oracle has disabled since then.

Step 3 of the cookbook has the commands and a check that asks the new JVM for
the values that count. They ran with copies of JDK 21 on the test host. With
JDK 8 (Forms & Reports 12.2.1.4) the test is **open**: the paths differ
(`jre/lib/security`) and the cookbook names them.

## Automated

With the IHateWeblogic library,
[07-Maintenance/domain_jdk_path.sh](https://github.com/gpipperr/IHateWeblogic/blob/main/07-Maintenance/domain_jdk_path.sh)
does steps 6.1 to 6.4 (without parameters it only lists, `--apply` with
backup); the JDK update itself is done by
[09-Install/02b-root_os_java.sh](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/02b-root_os_java.sh) `--upgrade-jdk`.
That script sets the SecureRandom value in the new JDK and prints a WARN for
every other own change it finds in the old one, already in the dry-run. Carry
these over by hand with step 3.
Background: [08-oracle_setup_domain.md §3b](../../09-Install/docs/08-oracle_setup_domain.md),
[01-root_setup_java.md](../../09-Install/docs/01-root_setup_java.md).
