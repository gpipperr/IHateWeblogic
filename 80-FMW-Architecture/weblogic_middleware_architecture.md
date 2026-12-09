---
title: "WebLogic 14.1.2 Fusion Middleware Architecture Overview"
description: "Base map of a Forms & Reports 14.1.2 domain: which processes exist, who starts whom, how they talk, which console does what, where homes, configs and logs live."
---

# WebLogic / Fusion Middleware architecture – how the components work together

Base overview for a Forms & Reports 14.1.2 domain: which processes exist,
who starts whom, how they talk to each other, who provides which console,
and where each component has its home, its configuration and its logs.
The other documents in this folder go into single topics in depth; this one
is the map they refer to.

Statements are marked as described in [README.md](README.md)
(**confirmed (live)** = seen on the test domain 2026-10-16,
**documented** = Oracle documentation, see [Sources](#9-sources)).
Paths use the layout of this repository (`ORACLE_BASE=/u01/app/oracle`,
domain `fr_domain`) – replace them with your `environment.conf` values.

---

## 1. Terms – the five "homes"

| Term | Path (this layout) | What it is | Changes when |
|---|---|---|---|
| **Oracle Home** (`ORACLE_HOME`, older: Middleware Home) | `/u01/app/oracle/fmw` | the installed **software**: `wlserver/` (WebLogic), `oracle_common/` (JRF, OPSS, WLST, EM libraries), `forms/`, `reports/`, `bin/` (`frmweb`, `rwserver`, `frmcmp_batch` …), `OPatch/` | installation, patches – identical on every host of the same version |
| **WebLogic Home** (`WL_HOME`) | `$ORACLE_HOME/wlserver` | the WebLogic Server part of the Oracle Home | patches |
| **Domain Home** (`DOMAIN_HOME`) | `/u01/app/oracle/domains/fr_domain` | the **configuration and runtime state** of one domain: `config/config.xml`, `config/fmwconfig/` (OPSS, components), `servers/<name>/` (logs, state, cache), `nodemanager/`, `bin/` (start scripts) | configuration, every start (logs, tmp) |
| **Node Manager Home** | `$DOMAIN_HOME/nodemanager` | properties, log and process ids of the per-domain Node Manager | NM configuration |
| **Applications Home** (`APPLICATIONS_HOME`, WLST `AppDir`) | new installs of this repo: `/u01/app/oracle/applications/fr_domain`; Oracle default and the test host: `$ORACLE_HOME/user_projects/applications/fr_domain` | the **deployment sources the domain got at creation**: `em.ear` (FMW Control), `forms/fads`, `.fads.domain` – `config.xml` deploys `em` from here | only at domain creation – **not by a patch**, see [§1a](#1a-oracle-home-domain-home-applications-home--who-holds-what) |

Further homes of the platform:

| Term | Path | Note |
|---|---|---|
| JDK | `/u01/app/oracle/java/jdk-21` (`JDK_HOME`, symlink → `jdk-21.0.x`) | used by the WebLogic servers and the Node Manager (`setDomainEnv.sh`, `setNMJavaHome.sh`), by OPatch / `wlst.sh` (`$ORACLE_HOME/oui/.globalEnv.properties`) and by ORDS. Updated by switching the link (`02b- --upgrade-jdk` / `07-Maintenance/80-`); installer and `createDomain` write the resolved path – [`07-Maintenance/domain_jdk_path.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/07-Maintenance/domain_jdk_path.sh) puts the link back (by hand: [FormsReports_change_java](../70-Customer-Projects/FormsReports_change_java/README.md)) |
| FMW-bundled JDK | `$ORACLE_HOME/oracle_common/jdk` | **used by the Reports engines** – `$DOMAIN_HOME/reports/bin/reports.sh` puts it first in `PATH`; test host 2026-10-19: 17.0.12 from July 2024 while `JDK_HOME` is 21.0.12.1 (**confirmed (live)**, `/proc/<pid>/exe`); since 2026-10-24 `JDK_HOME` = 21.0.13.0.2 (CPU Oct 2026), the bundled JDK is still 17.0.12 – no Oracle patch for it yet (SR). JDK updates via `JDK_HOME` do not reach it – checked by [`02-Checks/java_check.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/02-Checks/java_check.sh) and [`10-Monitoring/cve_inventory.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/10-Monitoring/cve_inventory.sh) |
| Inventory | `/u01/app/oracle/oraInventory` | OUI/OPatch registry of the Oracle Homes |
| Autostart control (this repo) | `$ORACLE_BASE/admin/fr_domain/ctrl` | `fmw_ctl.sh`, WLST keyfiles, logs – [`09-Install/30-configure_autostart.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/30-configure_autostart.sh) |

**Rule of thumb:** *Oracle Home = what Oracle delivered, Domain Home = what
you configured.* Never edit files under `$ORACLE_HOME/.../templates` to change
a domain – they are the source for new domains and are replaced by patches.
(**documented**, 11g Administrator's Guide "Understanding Oracle Fusion
Middleware Concepts", 14c Understanding Oracle Fusion Middleware)
The rule has exceptions in both directions, see
[§7a](#7a-what-a-patch-changes--oracle-home-domain-home-swapped-home).

### 1a. Oracle Home, Domain Home, Applications Home – who holds what

```ascii?name=fmw-homes
 ORACLE_BASE  /u01/app/oracle
  |
  +-- fmw/                    ORACLE_HOME - software, same on every host,
  |     wlserver/ oracle_common/ em/ forms/ reports/ bin/ OPatch/ inventory/
  |     em/archives/applications/em_fmwconsole.ear   <- patched by OPatch
  |     domain-registry.xml  (lists the domains of this home)
  |          ^                         |  writeDomain copies it ONCE
  |          | libraries + apps        v
  +-- domains/fr_domain/      DOMAIN_HOME - configuration + runtime state
  |     config/config.xml
  |       <source-path> fmw/...           (formsapp, reports, EM libraries ...)
  |       <source-path> applications/fr_domain/em.ear
  |     servers/*/tmp, cache  (unpacked copies, rebuilt at start)
  |                                    |
  +-- applications/fr_domain/ APPLICATIONS_HOME - deployment sources of
        em.ear  forms/fads  .fads.domain          the domain (WLST AppDir)
```

| Home | Holds | Written by | Same on every host? |
|---|---|---|---|
| Oracle Home | the software, incl. the source archives of all templates | installer, OPatch, a home swap | yes (one patch level) |
| Domain Home | `config.xml`, OPSS / component configuration, logs, state | domain creation, configuration, every start | no – per domain |
| Applications Home | copies of template archives the domain deploys from (`em.ear`), FADS marker | `writeDomain`, once | no – per domain |

**What the Applications Home is for.** `writeDomain` does not deploy every
application from the Oracle Home: for FMW Control it copies
`em/archives/applications/em_fmwconsole.ear` into the applications directory as
`em.ear`, fills the host / port placeholders of `META-INF/emoms.properties`
(`localhost`, `7001`) and deploys `em` from that copy (`nostage`). The
directory is needed at runtime – it is no cache – and there is nothing in it
to configure by hand. The copy is a thin shell (86 KB: `em.war` with
`web.xml`, `weblogic.xml`, skins); the EM code itself comes from shared
libraries in the Oracle Home (`emcore` = `em_fmwconsole.war`, `emas.war`,
`em_forms.war`, ADF). (**confirmed (live)** 2026-11-24, `config.xml`, `unzip -l`)

Without `AppDir` WLST puts the directory into the Oracle Home
(`user_projects/applications/<domain>`). [`08-oracle_setup_domain.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/08-oracle_setup_domain.sh)
sets `AppDir` to `APPLICATIONS_HOME` since 2026-11-24 (default
`$ORACLE_BASE/applications/<domain>`, the layout of Oracle's Enterprise
Deployment Guide), so the software and the domain's own files are cleanly
apart and a patched home can be swapped
([forms_reports_patch_transfer_fmw_home.md](../docs/forms_reports_patch_transfer_fmw_home.md)).
Existing domains keep their layout. `domain-registry.xml` always stays in the
Oracle Home.

**What a patch does in which home**

| Home | `opatch apply` (in place) | Home swap ([transfer concept](../docs/forms_reports_patch_transfer_fmw_home.md)) | JDK update |
|---|---|---|---|
| Oracle Home | written: binaries, jars, EARs, home inventory, `.patch_storage`; Forms / Reports QPRs relink | replaced as a whole; copy back `domain-registry.xml` and the JACOB / signed jars of `14-` | the bundled `oracle_common/jdk` only through its own patch |
| Domain Home | not touched; the servers load the new code after a restart; `servers/*/tmp` / `cache` are rebuilt ([`clean_domain_tmp.sh`](#deleting-the-rebuildable-files)); copies made at creation stay old ([§7a](#what-the-home-does-not-reach)) | stays; `clean_domain_tmp.sh --apply` | not touched as long as everything uses the `JDK_HOME` link (`domain_jdk_path.sh`) |
| Applications Home | **not touched** – `em.ear` stays the copy of the creation day (see below) | stays (old layout: copied back from the old home) – the same gap | – |
| `JDK_HOME` (link) | – | own step: switch the link, apply `java.security` / `cacerts` again | new directory, link switched |
| Central inventory | only the registration of the home; the patch list is in the home inventory | only checked | – |

In short: **a patch changes the Oracle Home only.** Domain Home and
Applications Home keep their state – that is why they can stay in place when
the home is swapped, and why a patch to a file that was *copied* into them
never arrives.

**`em.ear` is never patched** (**confirmed (live)** 2026-11-24, test host).
The FMW Control bundle patch 39995927 (CPU Oct 2026, applied 2026-10-24)
changes exactly one file, `em_fmwconsole.ear:em.war/WEB-INF/weblogic.xml`
(its `actions.xml`): Bug 39638518 "Scope the FMW Control session cookie to
/em to prevent collisions with /console" (`<cookie-path>/em</cookie-path>`).
The source EAR in the Oracle Home has it; the domain's `em.ear` of 2026-10-15
does not, and `/em` still answers `Set-Cookie: ADMINCONSOLESESSION=…; path=/`.
The README's post-install step is only "lspatches, start all processes".
A domain created after the patch gets the fixed copy (WLST test domain
2026-11-24). Open: Oracle's way to refresh it (MOS), a check and a refresh
procedure – [TODO.md](https://github.com/gpipperr/IHateWeblogic/blob/main/TODO.md). Per cycle, check whether a patch touches the
source EAR:

```bash
grep -l em_fmwconsole.ear $ORACLE_HOME/.patch_storage/*/original_patch/etc/config/actions.xml
```

---

## 2. Big picture

![wls-overview](diagrams/wls-overview.svg?v=f4928f11)
<sub>Source: [diagrams/wls-overview.prompt](https://github.com/gpipperr/IHateWeblogic/blob/main/80-FMW-Architecture/diagrams/wls-overview.prompt) · [D2](https://github.com/gpipperr/IHateWeblogic/blob/main/80-FMW-Architecture/diagrams/wls-overview.d2)</sub>

<details markdown="block"><summary>ASCII version</summary>

```ascii?name=wls-overview
                         Browser / Java Web Start / FSAL / curl
                                         |
                                  https :443 / :80
                                         |
                         +---------------v----------------+
                         |  NGINX reverse proxy (OS)      |   /forms/* -> :9001
                         |  /etc/nginx/conf.d/*.conf      |   /reports/* -> :9002
                         +-------+----------------+-------+   /em, /console -> :7001
                                 |                |
 ================================|================|===== WebLogic domain fr_domain ====
                                 |                |
 +-------------------------------|----------------|-------------------------------+
 |  Machine "AdminServerMachine" (one host)       |                               |
 |                               |                |                               |
 |  +---------------------+      |                |                               |
 |  | Node Manager  :5556 |<--------------------------------------+               |
 |  | (Java, per domain)  |  starts / kills / monitors            |               |
 |  +--+-------+------+---+      |                |               |               |
 |     |       |      |          |                |               |               |
 |     v       v      v          |                |               |               |
 |  +-----------------------+    |                |       +-------+------------+  |
 |  | AdminServer   :7001   |<---+---- t3 / JMX / config ----| (asks NM to start |  |
 |  |  - domain config      |    |                |       |  managed servers)  |  |
 |  |  - EM  (/em)          |    |                |       +--------------------+  |
 |  |  - Remote Console     |    |                |                               |
 |  |    (/console)         |    |                |                               |
 |  |  - embedded LDAP      |    |                |                               |
 |  +-----------+-----------+    |                |                               |
 |              | config push / runtime MBeans   |                               |
 |      +-------+-------------------+            |                               |
 |      v                           v            |                               |
 |  +------------------------+  +------------------------+                       |
 |  | WLS_FORMS     :9001    |  | WLS_REPORTS    :9002   |                       |
 |  | cluster_forms          |  | cluster_reports        |                       |
 |  |  formsapp (frmservlet, |  |  reports.ear           |                       |
 |  |   Listener Servlet)    |  |   (rwservlet)          |                       |
 |  +-----------+------------+  +-----------+------------+                       |
 |              | spawns                    | CORBA/IIOP (+ UDP multicast         |
 |              v one per session           |   discovery :14027)                 |
 |  +------------------------+  +-----------v------------+                       |
 |  | frmweb  (C, "forms1")  |  | rwserver "repserver01" |<-- started by the NM  |
 |  | Forms runtime          |  | Java SE + engines      |   (system component)  |
 |  +-----------+------------+  |  rwEng-0 / rwEng-1 ... |                       |
 |              |               +-----------+------------+                       |
 +--------------|---------------------------|------------------------------------+
                | SQL*Net                   | SQL*Net (report data)
                v                           v
 +--------------------------------------------------------------------------------+
 |  Oracle Database                                                               |
 |   application schemas (forms/report data)                                      |
 |   RCU schemas of the domain: <PREFIX>_STB  service table (config of the        |
 |   other schemas), _OPSS policy/credential/key store, _IAU audit, _WLS /        |
 |   _WLS_RUNTIME (WebLogic persistence)                                          |
 +--------------------------------------------------------------------------------+
```

</details>

- **confirmed (live)**: listeners `127.0.0.1:5556/7001/9001/9002` (Java),
  `:80/:443` NGINX; deployments from `config.xml`: `em` and `opss-rest` →
  AdminServer, `formsapp#14.1.2` → `cluster_forms`, `reports#14.1.2` →
  `cluster_reports`; system components `forms1` (FORMS), `reptools1`
  (ReportsToolsComponent), `repserver01` (ReportsServerComponent), all on
  machine `AdminServerMachine` (NM type `Plain`); data sources for
  `DEV_STB`, `DEV_OPSS`, `DEV_IAU_APPEND`/`_VIEWER`, `DEV_WLS`,
  `DEV_WLS_RUNTIME`.
- WebLogic listens on `localhost` only (`WLS_LISTEN_ADDRESS=localhost`) –
  clients reach it only through NGINX ([nginx_architecture.md](nginx_architecture.md): role, patching,
  security; [`09-Install/docs/00-root_os_network.md`](../09-Install/docs/00-root_os_network.md)).
  Since 2026-10-23 also the rest is loopback-only: the SSL demo listen ports
  9501 / 9512 are off, Coherence and the Reports ORB use `127.0.0.1`
  ([clone_golden_image.md](clone_golden_image.md), [`02-Checks/clone_check.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/02-Checks/clone_check.sh));
  only `frmweb` (no bind option) and a Coherence remainder stay on the host IP
  behind the firewall.
- Outside the domain, same NGINX: **ORDS / APEX** (`/ords`, `/i/`) as
  standalone Jetty on `127.0.0.1:8081`, systemd `ords@ords_1` on `JDK_HOME`
  ([ords_architecture.md](ords_architecture.md)), and the Forms client
  bundle `/formsWeb/` (static files, [java_jlink_forms_env.md](java_jlink_forms_env.md)).

---

## 3. The building blocks

### 3.1 Domain

A **domain** is the unit of administration: one `config.xml`, one security
realm, exactly **one Administration Server**, any number of managed servers,
clusters, machines and system components. (**documented**, Understanding
Domain Configuration – the 10.3 / 11g editions explain it best)

```
Domain fr_domain  ($DOMAIN_HOME/config/config.xml)
 |
 +-- Administration Server  AdminServer
 +-- Cluster cluster_forms    -- Managed Server WLS_FORMS
 +-- Cluster cluster_reports  -- Managed Server WLS_REPORTS
 +-- Machine AdminServerMachine
 |     +-- Node Manager  (localhost:5556, Plain)
 |     +-- servers + system components assigned to this machine
 +-- System components (Node Manager controlled, no WebLogic JVM)
 |     +-- forms1       FORMS                  (configuration of frmweb)
 |     +-- reptools1    ReportsToolsComponent  (configuration of rwrun/rwconverter...)
 |     +-- repserver01  ReportsServerComponent (process rwserver)
 +-- Security realm myrealm (DefaultAuthenticator = embedded LDAP in the AdminServer)
 +-- JDBC data sources (opss-data-source, WLSSchemaDataSource, LocalSvcTblDataSource ...)
 +-- Applications (em, formsapp, reports, opss-rest, dms ...)
```

### 3.2 Administration Server

- Holds the **master copy of the configuration**; all changes go through it
  (WLST `edit()/startEdit()/activate()`, EM, Remote Console) and it
  distributes them to the managed servers. (**documented**)
- Hosts the **embedded LDAP** (default authenticator: users, groups of
  `myrealm`) – managed servers keep a replica.
- Hosts the consoles: **Fusion Middleware Control (EM)** and the
  **WebLogic Remote Console** – see section 5.
- Managed servers run without it (Managed Server Independence, MSI – they
  use their local copy of the configuration), but no configuration change
  and no EM is possible while it is down. (**documented**, Managing Server
  Startup and Shutdown)

### 3.3 Managed servers and clusters

- Java EE containers that run the applications: `WLS_FORMS` (Forms servlet
  and Listener Servlet), `WLS_REPORTS` (rwservlet).
- At start a managed server contacts the AdminServer (admin URL) for its
  configuration; the NM-side file `servers/<ms>/data/nodemanager/startup.properties`
  carries the admin URL and JVM arguments. (**confirmed (live)**: file
  present for WLS_FORMS/WLS_REPORTS)
- Forms and Reports are each targeted to a **cluster** (`cluster_forms`,
  `cluster_reports`) even with one server – scaling out = adding servers.

### 3.4 Node Manager

- A separate Java process that starts, kills and monitors servers **and**
  system components of the domain on its machine; the AdminServer (and WLST
  `nmConnect`) talk to it. (**documented**, Node Manager Administrator's
  Guide)
- 12c/14c default: **per-domain Node Manager** in `$DOMAIN_HOME/nodemanager`
  (11g/10.3: one per host in `$WL_HOME/common/nodemanager`).
- Here: `ListenAddress=localhost`, `ListenPort=5556`,
  `SecureListener=false` (machine NM type `Plain`),
  `CrashRecoveryEnabled=false` (**confirmed (live)**,
  `nodemanager.properties`).
- Credentials: the NM user/password are stored twice – encrypted in
  `config.xml` (domain side) and hashed in
  `$DOMAIN_HOME/config/nodemanager/nm_password.properties` (NM side); see
  [`09-Install/docs/80-oracle_security.md`](../09-Install/docs/80-oracle_security.md).
- State per server: `servers/<name>/data/nodemanager/<name>.state`
  (`RUNNING`, `SHUTDOWN`, `FAILED_NOT_RESTARTABLE` …), `.pid`, `.lck`,
  `boot.properties`, `startup.properties`. A server started with
  `startManagedWebLogic.sh` has no such NM-written state → the NM sees
  `SHUTDOWN` (see section 4).

### 3.5 System components (Forms, Reports)

12c replaced **OPMN** and the **Oracle Instance** (`$ORACLE_INSTANCE`) of 11g
by system components that the Node Manager controls. (**documented**,
Understanding Oracle Fusion Middleware 12c/14c "system components")

| Component | Type in `config.xml` | Own process? | Started by | Configuration |
|---|---|---|---|---|
| `forms1` | `FORMS` | no – configuration only | – (the `frmweb` processes are spawned by WLS_FORMS) | `$DOMAIN_HOME/config/fmwconfig/components/FORMS/instances/forms1/` |
| `reptools1` | `ReportsToolsComponent` | no – configuration for `rwrun`, `rwconverter`, `rwbuilder` | – (tools via `$DOMAIN_HOME/reports/bin/*.sh`) | `$DOMAIN_HOME/config/fmwconfig/components/ReportsToolsComponent/reptools1/` |
| `repserver01` | `ReportsServerComponent` | **yes**, `rwserver` (Java SE) + engines | Node Manager (`nmStart … serverType='ReportsServerComponent'`) | `$DOMAIN_HOME/config/fmwconfig/components/ReportsServerComponent/repserver01/` |

**confirmed (live)**: `frmweb webfile=HTTP-0,default` processes are children
of the WLS_FORMS JVM; `rwserver` is a child of `rwserver.sh`, which the Node
Manager started.

### 3.6 Database (RCU schemas)

The domain is a JRF domain: it needs the RCU repository. `_STB` (service
table) tells the domain where the other schemas are; `_OPSS` holds the
policy, credential and key stores (shared by all JVMs of the domain incl.
the standalone Reports server); `_IAU*` audit; `_WLS`/`_WLS_RUNTIME`
WebLogic persistence (leasing, JMS/JDBC stores). (**documented**,
[`09-Install/docs/07-oracle_setup_repository.md`](../09-Install/docs/07-oracle_setup_repository.md))

### 3.7 Infrastructure components in every home – installed, deployed, reachable?

The Forms & Reports installer lays down the complete **FMW Infrastructure**
(JRF) into the Oracle Home, and the domain is created from JRF templates.
That is why MOS KA1182 asks for the same eight infrastructure bundle
patches in every Forms & Reports home – and why a risk matrix with a CVSS
9.8 for "Service Delivery Platform" concerns this home at all. Three
different things have to be told apart:

- **installed** – the software is on disk (`$ORACLE_HOME`). A scanner finds
  it, the patch has to go in;
- **deployed** – the domain uses it: as an application (own code, own URL)
  or only as a **shared library** that other applications load;
- **reachable** – an application that offers an endpoint (HTTP / SOAP / T3)
  a client can call. Only this makes a remote CVE exploitable here.

State of the test domain (**confirmed (live)** 2026-11-18, `config.xml`,
`init-info/domain-info.xml`, `curl` on the AdminServer and the managed
servers):

| Component | What it is | In this domain | KA1182 bundle (CSPU Nov 2026) |
|---|---|---|---|
| **OPSS** – Oracle Platform Security Services | policy, credential and key store of every JVM of the domain (DB schema `_OPSS`, `jps-config.xml` / `jps-config-jse.xml`); application roles, keystores | **used everywhere** – applications `opss-rest` (AdminServer), all servers and the standalone Reports server read it | OPSS BP 40154045 |
| **ADF** – Application Development Framework (+ MDS) | Java web framework of Oracle (JSF based, "ADF Faces"); risk-matrix product "JDeveloper" / "ADF" | **used by EM** – 38 `adf.*` shared libraries, template "Oracle ADF and MDS Extensions for JRF"; Forms / Reports themselves are no ADF applications | ADF BP 40155248 (+ Third-Party BP / WLS PSU of the same cycle, PNEWS2138) |
| **EM / FMW Control** – Fusion Middleware Control | the `/em` console (an ADF application) | **deployed + reachable** – application `em` on the AdminServer (loopback, through NGINX `/em`) | FMW Control BP 39995927 |
| **OWSM** – Oracle Web Services Manager | security policies for SOAP / REST web services (policy manager `wsm-pm`, agent, seed policies) | **libraries + agent only** – `oracle.wsm.*` shared libraries, templates "WSM Agent" / "Policy Attachment"; **no** policy manager application (`/wsm-pm` → 404) | OWSM BP 40024749 |
| **UMS** – User Messaging Service (risk matrix: **"Service Delivery Platform"**, component "Messaging Enabler") | sends notifications by e-mail, SMS, XMPP, push for SOA / BPM / WebCenter (UMS server + drivers, DB schema `_UMS`) | **client libraries only** – template "User Messaging Service **Client** Extensions for JRF", shared libraries `oracle.sdp.client` / `oracle.sdp.messaging`; **no** `usermessagingserver` / driver application, no UMS data source; the EARs only on disk (`oracle_common/communications/applications/`); `/ucs/messaging/webservice`, `/sdpmessaging/userprefs-ui` → 404 on 7001 / 9001 / 9002. CVE-2026-114826 (SOAP, 9.8) needs the UMS server → **not reachable** here | UMS BP 40145610 |
| **WebCenter Core** (Composer, Skin) | page-composer / skin libraries of WebCenter Portal, also used by EM | **libraries only** – `oracle.webcenter.composer` / `.skin`; no WebCenter Portal (`/webcenter` → 404) | WebCenter Core BP 40035984 |
| **OAMCLIENT** – Oracle Access Manager client | client libraries for OAM single sign-on (identity asserter, `oamcfgtool`) – **not** the OAM server (its 10.0 CVEs do not apply) | **on disk only** – no OAM identity asserter configured | OAMCLIENT BP 40057999 |
| **LibOVD** – Oracle Virtual Directory library | virtual LDAP layer of OPSS (several identity stores as one) | **used** by the identity store / EM user search (`config/fmwconfig/ovd/`) – [em_principal_search_libovd.md](em_principal_search_libovd.md) | LibOVD BP 39726399 |
| **Coherence** | in-memory data grid of WebLogic | WebLogic Coherence cluster extension; loopback since 2026-10-23 | inside the WLS SPB |
| **OHS, WebGate, Perl, FMW DBCLIENT** | Oracle HTTP Server + OAM WebGate binaries, Perl of the home, the DB client of the home | OHS / WebGate: **binaries only, no OHS instance** (NGINX is the front end); Perl / DBCLIENT: used by tools and the native processes | OHS BP 40181911, WebGate BP 39100536, PERL SPU 39951765, DBCLIENT in the SPB |

Rule: **the patch scope is what is installed, the risk rating follows what
is reachable.** KA1182 lists every bundle because every component is in the
home (and a scanner reports it); a CVE of a component that is only a
library or only on disk is patched anyway, but it is no open attack path.
A customer domain can differ (SOA / WebCenter templates, an OHS instance,
UMS server deployed) – check it:

```bash
C=$DOMAIN_HOME/config/config.xml
# applications of the domain (own code / URLs)
awk '/<app-deployment>/{f=1} f&&/<name>/{gsub(/ *<\/?name>/,"");print;f=0}' $C
# UMS server deployed?  (0 = client libraries only)
grep -c usermessagingserver $C
# OWSM policy manager deployed?  (0 = agent / libraries only)
grep -c 'wsm-pm' $C
# templates the domain was built from
grep -o 'extention-template-ref name="[^"]*"' $DOMAIN_HOME/init-info/domain-info.xml
# OHS instance?  (no directory = binaries only)
ls $DOMAIN_HOME/config/fmwconfig/components/OHS 2>/dev/null
```

The bundle numbers and the CVEs per cycle:
[00-patch-references.md](../09-Install/docs/00-patch-references.md); the
schemas behind OPSS / UMS / IAU:
[rcu_middleware_architecture.md](rcu_middleware_architecture.md).

---

## 4. Who starts whom – the control chain

![wls-startup](diagrams/wls-startup.svg?v=e9aa5500)
<sub>Source: [diagrams/wls-startup.prompt](https://github.com/gpipperr/IHateWeblogic/blob/main/80-FMW-Architecture/diagrams/wls-startup.prompt) · [D2](https://github.com/gpipperr/IHateWeblogic/blob/main/80-FMW-Architecture/diagrams/wls-startup.d2)</sub>

<details markdown="block"><summary>ASCII version</summary>

```ascii?name=wls-startup
 systemd  fmw-fr_domain.service   (09-Install/30-configure_autostart.sh)
   |   ExecStart = fmw_ctl.sh start all
   v
 fmw_ctl.sh  ($ORACLE_BASE/admin/fr_domain/ctrl)
   |-- 1. startNodeManager.sh ---------------> Node Manager :5556
   |-- 2. WLST nmConnect + nmStart(AdminServer) ----+
   |-- 3. WLST connect(AdminServer) + start(WLS_*)  |   AdminServer asks the NM
   |-- 4. WLST nmStart(repserver01, ReportsServerComponent)
   v                                                v
 Node Manager
   |-- startWebLogic.sh -> java AdminServer
   |-- startWebLogic.sh -> java WLS_FORMS ------> frmweb (one per Forms session)
   |-- startWebLogic.sh -> java WLS_REPORTS
   +-- rwserver.sh      -> rwserver repserver01 --> engines rwEng-0, rwEng-1 ...
```

</details>

- **confirmed (live)** process trees: AdminServer / WLS_REPORTS / WLS_FORMS:
  `java` ← `startWebLogic.sh` ← Node Manager JVM. A server started by hand
  instead: `java` ← `startWebLogic.sh` ← `startManagedWebLogic.sh` – no NM
  in the chain. The NM then reports `SHUTDOWN`, `fmw_ctl.sh`/systemd skip it
  and the next `nmStart` fails on the occupied port. [`01-Run/startStop.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/01-Run/startStop.sh)
  shows this in its column `Ctrl` (`NM`/`script`) and starts through
  `fmw_ctl.sh` / the NM since 2026-10-16.
- Order matters: NM → AdminServer → managed servers → Reports server; stop
  in reverse. The Reports server needs the AdminServer when it is secured
  (embedded LDAP, [reports_user_local_ldap.md](reports_user_local_ldap.md)).

---

## 5. Consoles – who provides what

![wls-consoles](diagrams/wls-consoles.svg?v=9494d647)
<sub>Source: [diagrams/wls-consoles.prompt](https://github.com/gpipperr/IHateWeblogic/blob/main/80-FMW-Architecture/diagrams/wls-consoles.prompt) · [D2](https://github.com/gpipperr/IHateWeblogic/blob/main/80-FMW-Architecture/diagrams/wls-consoles.d2)</sub>

<details markdown="block"><summary>ASCII version</summary>

```ascii?name=wls-consoles
   http(s)://<host>/em        http(s)://<host>/console       WLST / REST
            |                          |                           |
            v                          v                           v
 +----------------------+  +------------------------+  +-----------------------+
 | Fusion Middleware    |  | WebLogic Remote Console|  | wlst.sh  (t3:7001)    |
 | Control  "EM"        |  | hosted (14.1.2)        |  | /management/weblogic  |
 | em.ear               |  | wls-remote-console.war |  |  (REST, 401 w/o auth) |
 +----------+-----------+  +-----------+------------+  +-----------+-----------+
            |  all deployed on / served by the AdminServer         |
            +---------------------+--------------------------------+
                                  v
                    AdminServer: domain runtime MBean server
                      |              |                 |
             managed servers   Node Manager      OPSS (DB) / embedded LDAP
             (runtime MBeans)  (system components) (security, app roles)
```

</details>

| Console | URL | Provided by | Used for |
|---|---|---|---|
| **Fusion Middleware Control (EM)** | `/em` | application `em` (`em.ear`) deployed **only on the AdminServer** (**confirmed (live)**, `config.xml`) | FMW view: Forms/Reports components, start/stop of system components, logs (ODL), OPSS security (application roles – "Add Principal"), MBean browser, configuration of `rwserver.conf`/`formsweb.cfg` |
| **WebLogic Remote Console** (hosted) | `/console` | `wlserver/server/lib/wls-remote-console.war` (**confirmed (live)**: `/console` → `/console/welcome`; no classic console application found under `wlserver/`) – the hosted Remote Console replaces the classic WebLogic Administration Console in 14.1.2 | WebLogic view: servers, clusters, data sources, realm users/groups |
| WLST | `t3://localhost:7001`, NM `localhost:5556` | `$ORACLE_HOME/oracle_common/common/bin/wlst.sh` | scripting – everything in this repository |

Consequences:

- **AdminServer down = no EM, no console**; managed servers and the Reports
  server keep running (MSI), configuration changes wait.
- EM reads the state of system components through the NM and the
  AdminServer – a Reports server started past the NM is invisible to EM.
- EM's own logs: `$DOMAIN_HOME/sysman/log/emoms.log` (+ `emoms_startup.log`,
  `.trc`) (**confirmed (live)**).
- The EM user search "Add Principal" goes through libOVD of the AdminServer –
  see [em_principal_search_libovd.md](em_principal_search_libovd.md).

---

## 6. How the parts are joined

| From → To | Channel | Configured in |
|---|---|---|
| AdminServer ↔ managed servers | t3 (admin URL), configuration download at start, change distribution, runtime MBeans | `config.xml` (listen address/port), `startup.properties` |
| AdminServer / WLST → Node Manager | NM protocol, `plain` on `localhost:5556`, NM credentials | `config.xml` machine `<node-manager>`, `nodemanager.properties`, `nm_password.properties` |
| Node Manager → servers | starts `startWebLogic.sh` / `rwserver.sh`, watches the process | `servers/<name>/data/nodemanager/` |
| NGINX → WebLogic | HTTP proxy `localhost:7001/9001/9002`, forwards Host, `X-Forwarded-For` **overwritten** with the client address, `WL-Proxy-SSL` / `WL-Proxy-Client-IP` set, client-supplied `WL-Proxy-*` / `X-WebLogic-*` headers stripped (since 2026-10-26); the AdminServer trusts them via `weblogic-plugin-enabled` | `/etc/nginx/conf.d/oracle-wls.conf` (template [`09-Install/nginx-wls.conf.template`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/nginx-wls.conf.template)) |
| NGINX → ORDS | HTTP proxy `127.0.0.1:8081` (`/ords/`), APEX images served by NGINX itself (`/i/` → `/srv/apex/apex_1`) | `/etc/nginx/oracle-wls.d/ords_1.conf` |
| frmservlet → frmweb | WLS_FORMS spawns `frmweb` per session, Listener Servlet relays the client traffic | `formsweb.cfg`, `default.env` (`$DOMAIN_HOME/config/fmwconfig/servers/WLS_FORMS/applications/formsapp_14.1.2/config/`) |
| rwservlet → rwserver | CORBA/IIOP, server found by name via UDP multicast (`rwnetwork.conf`, port 14027 here) | [reports_server_discovery_multicast.md](reports_server_discovery_multicast.md) |
| all JVMs → OPSS | `jps-config.xml` (WebLogic) / `jps-config-jse.xml` (standalone Reports server) → `opss-data-source` | `$DOMAIN_HOME/config/fmwconfig/` |
| frmweb / Reports engines → application DB | SQL*Net – **one** `TNS_ADMIN` for every process (`environment.conf`) | `default.env`, `rwserver.conf`, `reports.sh`, `setUserOverrides.sh` – checked by [`02-Checks/tns_admin_check.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/02-Checks/tns_admin_check.sh); report `userid=` |

---

## 7. Where is what – homes, configuration, logs

`D` = `$DOMAIN_HOME` (`/u01/app/oracle/domains/fr_domain`),
`O` = `$ORACLE_HOME` (`/u01/app/oracle/fmw`). All rows **confirmed (live)**.

| Component | Software | Configuration | Logs |
|---|---|---|---|
| Node Manager | `O/wlserver` | `D/nodemanager/nodemanager.properties`, `D/config/nodemanager/nm_password.properties` | `D/nodemanager/nodemanager.log` |
| AdminServer | `O/wlserver`, `O/oracle_common` | `D/config/config.xml` (domain), `D/servers/AdminServer/security/boot.properties` | `D/servers/AdminServer/logs/AdminServer.log` (server log), `AdminServer.out` (stdout when started by the NM), `AdminServer-diagnostic.log` (ODL, FMW components), `access.log`, **domain log** `fr_domain.log` |
| EM (FMW Control) | `O/user_projects/applications/fr_domain/em.ear`, `O/em` | `D/sysman/config/` | `D/sysman/log/emoms.log`, `emoms_startup.log` |
| WLS_FORMS | `O/forms/j2ee/formsapp.ear` | `D/config/fmwconfig/servers/WLS_FORMS/applications/formsapp_14.1.2/config/` (`formsweb.cfg`, `default.env`, `registry/`) | `D/servers/WLS_FORMS/logs/WLS_FORMS.log`, `.out`, `WLS_FORMS-diagnostic.log`, `formsapp-diagnostic.log`, `access.log` |
| Forms runtime `frmweb` | `O/bin/frmweb`, `O/forms` | `D/config/fmwconfig/components/FORMS/instances/forms1/` (`server/webutil.cfg`, `admin/resource`, `bin/*.sh` tool wrappers) | `D/system_components/FORMS/forms1/trace/` (Forms trace, crash dumps) |
| WLS_REPORTS / rwservlet | `O/reports/j2ee/reports.ear` | `D/config/fmwconfig/servers/WLS_REPORTS/applications/reports_14.1.2/configuration/` (`rwservlet.properties`, `cgicmd.dat`, `rwserver.conf` of the in-process server) | `D/servers/WLS_REPORTS/logs/WLS_REPORTS.log`, `WLS_REPORTS-diagnostic.log`, `reports/` |
| Reports server `repserver01` | `O/bin/rwserver`, `O/reports` | `D/config/fmwconfig/components/ReportsServerComponent/repserver01/` (`rwserver.conf`, `rwnetwork.conf`, `logging.xml`, `jdbcpds.conf`), JVM: `D/reports/bin/reports.sh` | `D/servers/repserver01/logs/` (`rwserver_diagnostic.log`, `rwEng-N_diagnostic.log`, `repserver01.out`, `zrclient_diagnostic.log`) |
| Reports tools `reptools1` | `O/bin/rwrun`, `rwconverter` … | `D/config/fmwconfig/components/ReportsToolsComponent/reptools1/` (`rwbuilder.conf`, `rwnetwork.conf`), wrappers `D/reports/bin/*.sh` | per call (`~/oradiag_<user>/` ADR for crashes) |
| OPSS | `O/oracle_common/modules/oracle.jps` | `D/config/fmwconfig/jps-config.xml`, `jps-config-jse.xml`, DB schema `_OPSS` | in the server logs (`*-diagnostic.log`) |
| Autostart (this repo) | – | `$ORACLE_BASE/admin/fr_domain/ctrl/` (`fmw_env.sh`, keyfiles) | `$ORACLE_BASE/admin/fr_domain/ctrl/log/` |
| NGINX (OS) | `nginx` RPM | `/etc/nginx/conf.d/oracle-wls.conf`, `/etc/nginx/oracle-wls.d/*.conf`, `/etc/nginx/ihw.d/*.inc` | `/var/log/nginx/` (root) |
| ORDS (outside the domain) | `$ORACLE_BASE/product/ords/ords-<ver>` | `$ORACLE_BASE/product/ords/ords_1/config/` (only config, wallet) | `/var/log/ords_1/` (`03-Logs --component ords`) |

Log families:

- `<server>.log` – WebLogic server log (BEA-/WL- messages), rotated by
  WebLogic; `<domain>.log` on the AdminServer collects important messages
  of all servers. (**documented**, Configuring Log Files and Filtering Log
  Messages)
- `<server>.out` – stdout/stderr of a JVM started by the Node Manager.
- `*-diagnostic.log` – **ODL** (Oracle Diagnostic Logging) of the FMW
  components (JRF, OPSS, Forms, Reports), configured in `logging.xml`,
  readable in EM "Log Messages". (**documented**, Administrator's Guide 11g
  "Managing Log Files and Diagnostic Data")
- ADR (`D/diag/`, `~/oradiag_*`) – incidents of native code (`frmweb`,
  `rwserver` engines, tools).

### Temporary files outside the domain (`java.io.tmpdir`)

Not every file a domain writes lives under `D` or `O`. The audit framework
(OPSS / IAU) writes its message catalogs into the JVM temp directory:

- `component_event.xlf<random number>.jar` – created by
  `oracle.security.audit.config.dynamic.jaxb.XmlUtil` (in the client jars under
  `O/oracle_common/modules/clients/`) when a JVM loads the audit event
  definitions of the components: `File.createTempFile("component_event.xlf", ".jar")`
  with `deleteOnExit()`. (**confirmed (code)** on the 14c test host 2026-12-03;
  12.2.1.4 not checked, same framework)
- Where: `java.io.tmpdir` of the JVM – Linux `/tmp` (unless set otherwise),
  Windows `%TEMP%` of the user that starts the domain.
- `deleteOnExit` works only when the JVM ends cleanly. A hard stop (killed
  process, closed console window) leaves the files behind; on **Windows** the
  delete also fails silently while a class loader still holds the jar open.
  Result: a few files per domain restart pile up. (**confirmed (live)** on a
  Windows customer host 2026-12-03, `%TEMP%`, several files per restart; the
  Linux test host has none – Linux can delete a file that is still open)
- The files are harmless. Delete them with the domain stopped, or only the
  older ones (locked files are skipped):

```powershell
Get-ChildItem "$env:TEMP\component_event.xlf*.jar" | Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays(-1) } | Remove-Item -ErrorAction SilentlyContinue
```

```bash
find /tmp -maxdepth 1 -name 'component_event.xlf*.jar' -mtime +1 -delete
```

[`clean_domain_tmp.sh`](#deleting-the-rebuildable-files) does not touch
`java.io.tmpdir` – it only empties `servers/*/tmp` and `cache`.

---

## 7a. What a patch changes – Oracle Home, Domain Home, swapped home

Measured on the test host (14.1.2, CPU Oct 2026 applied with OPatch on 2026-10-24,
domain created 2026-10-15). Another version or another patch set can differ, so
repeat the checks at the end of this section on the host you patch.

**A patch writes into the Oracle Home, not into the Domain Home.** (**confirmed (live)**)

- All `<source-path>` entries in `config.xml` (92, all `nostage`) point into the
  Oracle Home, and outside `servers/*/tmp` and `cache` the domain holds no JAR, EAR or
  WAR. The servers load the patched code after a restart.
- The file actions of the 29 `actions.xml` in `$ORACLE_HOME/.patch_storage` (14,854
  entries) share only two file names with the domain: a `readme.txt` and the sample
  `network/admin/samples/tnsnames.ora`. This compares names only, it is an indication
  and not a proof.
- The post-install sections of the READMEs ask for "verify with `lspatches`, start all
  processes" (RDA: also its version check). The READMEs of the bundle patches have no
  such section and name no domain step, SQL or schema change. KB559857 (OHS) and
  Doc ID 3093394.1 (ADF) name no command either, see
  [00-patch-references.md](../09-Install/docs/00-patch-references.md). **Not read
  yet:** KB694158, the post-install note of the WLS PSU.

### What the home does not reach

| Stays old after the patch | Where | What to do |
|---|---|---|
| Copies made when the domain was created | 304 of 1,063 domain files are identical to a file in the home, mostly `config/fmwconfig/components/FORMS` (163) and `ReportsToolsComponent` (34) | Nothing in this cycle: no patch changed a file of the same name. Check per cycle, a patch of such a file would not reach the domain |
| `em.ear` in the applications directory | copy of `O/em/archives/applications/em_fmwconsole.ear` (not part of the 304: the comparison above only covered `$DOMAIN_HOME`) | **Missed in the CPU Oct 2026**: the cookie fix of 39995927 is not active – [§1a](#1a-oracle-home-domain-home-applications-home--who-holds-what) |
| Unpacked applications | `servers/*/tmp/_WL_user`, `_WL_internal` | Rebuilt at start. To be sure, delete them with [`clean_domain_tmp.sh`](#deleting-the-rebuildable-files) |
| The JDK of the domain | `JDK_HOME`, separate from the home | Updated on its own, see §1 |
| Settings from security advice | `config.xml` | Only by changing the configuration |

### What the domain leaves in the home

Files in the home that are newer than the domain and do not come from a patch:
(**confirmed (live)**)

| File in `$ORACLE_HOME` | Written by |
|---|---|
| `user_projects/applications/<domain>/em.ear` (86 KB, source path of EM in `config.xml`), `.fads.domain`, `forms/fads` – only in the old layout; new installs put them into `APPLICATIONS_HOME` ([§1a](#1a-oracle-home-domain-home-applications-home--who-holds-what)) | domain creation |
| `domain-registry.xml` (list of the domains of this home) | domain creation |
| `forms/java/jacob.jar`, `jacob.jar.orig`, `extensions.jnlp`, `forms/webutil/win32` + `win64/jacob-*.dll`, signed jars of an overlay | [`09-Install/14-oracle_setup_forms.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/14-oracle_setup_forms.sh) |
| `envPropertiesCache/` | at runtime |

OPatch leaves all of them alone: `em.ear` still has its date of 2026-10-15 although the
FMW Control patch of 2026-10-24 changed `O/em` – and with it the cookie fix of that patch
never reached EM ([§1a](#1a-oracle-home-domain-home-applications-home--who-holds-what)).
For a home swap they matter because they live inside the replaced home.

### Swapping a patched home

The complete procedure for patching once and transferring the home to QA and
production (clone family, inventories, Java, downtime, way back):
[forms_reports_patch_transfer_fmw_home.md](../docs/forms_reports_patch_transfer_fmw_home.md).

Replacing the Oracle Home with a patched copy under the same path, without touching the
domain, gives the same code as `opatch apply`. The difference is that nothing above is
carried over by itself, unless the new home was copied from this one. Not tested live on
the test host.

1. Stop everything, including the Node Manager.
2. Find what lives in the old home:
   ```bash
   grep '<source-path>' $DOMAIN_HOME/config/config.xml | grep user_projects
   ls -la $ORACLE_HOME/user_projects/applications/ $ORACLE_HOME/domain-registry.xml
   ```
   If the application directory is outside the home (`APPLICATIONS_HOME` of new
   installs, or a customer layout such as `/oracle/user_projects/applications`), this
   point does not apply.
3. Swap the home, then copy `user_projects/` and `domain-registry.xml` from the old one.
4. Run [`14-oracle_setup_forms.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/14-oracle_setup_forms.sh) again, or copy the files of the table above.
5. Delete the rebuildable files (next section), then start.
6. Check that the processes run from the new home with the expected patches:
   ```bash
   $ORACLE_HOME/OPatch/opatch lspatches
   ls -l /proc/$(pgrep -f 'weblogic.Name=AdminServer')/exe
   ```

"It runs" proves that the domain fits the home, not that the patch level is complete.
A missing `em.ear` shows at EM, not at Forms or Reports.

### Deleting the rebuildable files

[`clean_domain_tmp.sh`](../70-Customer-Projects/tools/README.md#clean_domain_tmpsh)
deletes the contents of `servers/*/tmp` and `servers/*/cache` of a stopped domain.
WebLogic rebuilds them at the next start, which then takes longer.

```bash
clean_domain_tmp.sh            # shows directories and sizes, deletes nothing
clean_domain_tmp.sh --apply    # deletes, refuses while a process of the domain or home runs
```

Never delete `servers/*/data` (embedded LDAP, stores) or `reports/cache` (job results).
`servers/*/stage` stays too: with a `stage` deployment it holds a copy that a patch does
not reach, so check it by hand. A first real start after `--apply` is still open.

### Repeat the checks on your host

The commands change nothing in the home or the domain, they only write `/tmp/dom.names`.
Not yet run as written.

```bash
# deployments: a stage entry means a copy under servers/*/stage
grep '<staging-mode>' $DOMAIN_HOME/config/config.xml | sort | uniq -c

# file names that a patch and the domain configuration share
find $DOMAIN_HOME/config -type f -printf '%f\n' | LC_ALL=C sort -u > /tmp/dom.names
find $ORACLE_HOME/.patch_storage -name actions.xml -exec grep -ohE 'file_name="[^"]+"' {} + \
  | sed -E 's/"$//; s/.*[/"]//' | LC_ALL=C sort -u | LC_ALL=C comm -12 /tmp/dom.names -

# what was written into the home after the domain was created (without patch machinery)
find $ORACLE_HOME -type f -newer $DOMAIN_HOME/config/fmwconfig/jps-config.xml \
     -not -path "$ORACLE_HOME/.patch_storage/*" -not -path "$ORACLE_HOME/inventory/*" \
     -not -path "$ORACLE_HOME/cfgtoollogs/*" | head -50
```

The last command is only a rough filter: it also lists the patched files, and it depends
on the date of `jps-config.xml`. On the test host the list above came from the creation
date of the domain directory.

---

## 8. How it evolved – why old documentation still helps

| Release | Middle tier | Control of non-Java processes | Console |
|---|---|---|---|
| 10g AS (10.1.2) | OC4J containers in an Oracle Application Server instance | **OPMN** (`opmnctl`) | Application Server Control |
| 11g (11.1.1 / 11.1.2) | **WebLogic domain** for Java EE + separate **Oracle Instance** (`$ORACLE_INSTANCE`) for system components | **OPMN** inside the instance; WebLogic servers via Node Manager | **Fusion Middleware Control** (EM, on the AdminServer) + WebLogic Administration Console |
| 12c (12.2.1.x) | WebLogic domain only – system components moved into the domain | **Node Manager** (OPMN removed), `startComponent.sh`/`stopComponent.sh` | EM + WebLogic Administration Console |
| 14c (14.1.2) | as 12c | Node Manager | EM + **WebLogic Remote Console** (hosted under `/console`; classic console not found on the test domain) |

The 10.3/11g guides explain domain, Node Manager and logging concepts in
more detail than the 12c/14c books, which mostly describe *what changed*.
The concepts (one AdminServer per domain, MSI, NM per machine, server log
vs. domain log, ODL) are unchanged – read the old chapter for the "why",
check the 14c book for current names and paths.

---

## 9. Sources

All links checked 2026-10-16 (HTTP 200, title matches).

**Concepts – older editions (best explanations of the basics)**

- WebLogic Server 10.3 – *Understanding WebLogic Server Domains* (domain,
  AdminServer, managed servers, clusters, machines):
  <https://docs.oracle.com/cd/E13222_01/wls/docs103/domain_config/understand_domains.html>
- WebLogic Server 10.3 – *Node Manager Overview*:
  <https://docs.oracle.com/cd/E13222_01/wls/docs103/nodemgr/overview.html>
- Fusion Middleware 11g – *Administrator's Guide*, chapter *Understanding
  Oracle Fusion Middleware Concepts* (Middleware Home, Oracle Home, WebLogic
  domain, **Oracle Instance**, OPMN, system components, Fusion Middleware
  Control): <https://docs.oracle.com/cd/E23943_01/core.1111/e10105/concepts.htm>
- Fusion Middleware 11g – *Concepts Guide* (overview of the components and of
  administration/operations):
  <https://docs.oracle.com/cd/E21764_01/core.1111/e10103/toc.htm>
- WebLogic Server 11g (10.3.6) – *Understanding Domain Configuration*:
  <https://docs.oracle.com/cd/E23943_01/web.1111/e13716/understand_domains.htm>
- WebLogic Server 11g – *Node Manager Administrator's Guide*:
  <https://docs.oracle.com/cd/E23943_01/web.1111/e13740/overview.htm>
- WebLogic Server 11g – *Managing Server Startup and Shutdown* (MSI, start
  order, boot identity): <https://docs.oracle.com/cd/E23943_01/web.1111/e13708/toc.htm>
- WebLogic Server 11g – *Configuring Log Files and Filtering Log Messages*
  (server log, domain log, stdout): <https://docs.oracle.com/cd/E23943_01/web.1111/e13739/toc.htm>
- Fusion Middleware 11g – *Administrator's Guide*, *Managing Log Files and
  Diagnostic Data* (ODL, EM log viewer):
  <https://docs.oracle.com/cd/E23943_01/core.1111/e10105/logs.htm>
- Forms 11g – *Forms Services Deployment Guide*, *Basics of Deploying Oracle
  Forms Applications* (Forms servlet, Listener Servlet, frmweb):
  <https://docs.oracle.com/cd/E28280_01/web.1111/e10240/basics.htm>
- Reports 11g – *Publishing Reports to the Web*, *Understanding the Oracle
  Reports Services Architecture*:
  <https://docs.oracle.com/cd/E28280_01/bi.1111/b32121/pbr_arch.htm>

**Current editions**

- *Understanding Oracle Fusion Middleware* 14.1.2:
  <https://docs.oracle.com/en/middleware/fusion-middleware/14.1.2/ascon/index.html>
  (12.2.1.4: <https://docs.oracle.com/en/middleware/fusion-middleware/12.2.1.4/ascon/index.html>)
- *Administering Oracle Fusion Middleware* 14.1.2 (EM, starting/stopping,
  logs): <https://docs.oracle.com/en/middleware/fusion-middleware/14.1.2/asadm/index.html>
  (12.2.1.4: <https://docs.oracle.com/en/middleware/fusion-middleware/12.2.1.4/asadm/index.html>)
- *Understanding Domain Configuration for Oracle WebLogic Server* 14.1.2:
  <https://docs.oracle.com/en/middleware/fusion-middleware/weblogic-server/14.1.2/domcf/index.html>
- *Administering Node Manager for Oracle WebLogic Server* 14.1.2:
  <https://docs.oracle.com/en/middleware/fusion-middleware/weblogic-server/14.1.2/nodem/index.html>
- *Working with Oracle Forms* 14.1.2:
  <https://docs.oracle.com/en/middleware/developer-tools/forms/14.1.2/working-forms/index.html>
- Reports: the Forms & Reports 14.1.2 book list
  (https://docs.oracle.com/en/middleware/developer-tools/forms/14.1.2/books.html)
  links the **12.2.1.3** Reports books – *Publishing Reports to the Web*,
  *Understanding the Oracle Reports Services Architecture*:
  <https://docs.oracle.com/middleware/12213/formsandreports/use-reports/pbr_arch.htm>

**Related documents in this repository**

- [reports_server_discovery_multicast.md](reports_server_discovery_multicast.md) – rwservlet ↔ rwserver discovery
- [reports_user_local_ldap.md](reports_user_local_ldap.md) – OPSS / identity store of the standalone Reports server
- [em_principal_search_libovd.md](em_principal_search_libovd.md) – EM user search, libOVD
- `01-Run/README.md` – [`startStop.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/01-Run/startStop.sh), column `Ctrl`, Node Manager control
- [`09-Install/docs/80-oracle_security.md`](../09-Install/docs/80-oracle_security.md) – Node Manager credentials, boot identity
