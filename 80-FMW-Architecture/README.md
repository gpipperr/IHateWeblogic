---
title: "Oracle Forms, Reports & WebLogic 14c Architecture – How It Works Internally"
description: "How Oracle Forms, Reports and WebLogic 14.1.2 work internally: Oracle/Domain Home, Node Manager, RCU schemas, Reports engines, fonts, certificates – verified."
permalink: /80-FMW-Architecture/
---

# 80-FMW-Architecture – how Forms/Reports/WebLogic work internally

Background knowledge gained while installing, operating and debugging
FMW 14.1.2 environments. These documents are neither installation steps
(`09-Install/`) nor operating procedures (`01-Run/`, `07-Maintenance/`,
`70-Customer-Projects/`) – they explain **why** something behaves the way it
does, so that the scripts, docs and cookbooks can refer to one place.

Every statement is marked by how it is backed:

| Marker | Meaning |
|---|---|
| **confirmed (code)** | read from the bytecode of the shipped JARs (`javap -c`) |
| **confirmed (live)** | reproduced on the test host or seen at a customer, with date |
| **documented** | Oracle documentation / MOS note, not reproduced |
| **assumption** | plausible, not verified – to be checked; also a conclusion we draw from a source that does not say it itself |
| **open** | not known yet – written with what is needed to close it (a command, a test, a source) |

How the pages of this repository are written (reader, tone, evidence, procedures,
typography): [documentation_style.md](https://github.com/gpipperr/IHateWeblogic/blob/main/80-FMW-Architecture/documentation_style.md).

## Documents

The pages are grouped by product. Pages that touch several products stand where the reader looks first.

### Oracle basics

Patching, licensing, the repository database and the security entry page apply to every product below.

| Document | Topic |
|---|---|
| [security_overview.md](security_overview.md) | **Security entry page** of the library: security model at a glance, the current patch cycle (updated each cycle), hardening by layer with fix + check scripts, passwords of the library (des3), Reports invocation essentials, deliberate deviations and residual risks, checks to run |
| [oracle_patch_basics.md](oracle_patch_basics.md) | **Oracle patch basics:** cycle (CPU / CSPU / Alert), patch vehicles FMW (SPB, PSU, BP, QPR, one-off) and DB (RU, OCW, OJVM, JDK, Data Pump, Windows Bundle Patch, `datapatch`), platforms Linux 226 / Windows 233 / Generic (MOS 226P / 233P / 2000P), the numbers from patch number to **ARU / Unique Patch ID**, FMW vs. DB, reading `opatch lsinventory`, superset / subset behaviour, Java "latest" patches as example of one number with several builds |
| [fmw_forms_reports_licence.md](fmw_forms_reports_licence.md) | **Forms & Reports licensing – technical classification, no legal advice (disclaimer EN / DE):** glossary of the abbreviations, what the OFR licence covers (runtime + restricted-use SSO / OAM Basic / OID / OHS / WLS Basic / Analytics Publisher / OWSM), Builder not covered (iDS, OTN licence texts), NUP vs. processor with core factor, minimums, Oracle Store / price list prices and examples, virtualization (Partitioning Policy), RCU database, WebLogic Basic restrictions (only OFR applications – no ORDS / APEX / own WAR), MOS note 885587.1 assessed + collector licence indicators, Reports deprecated / Reports-only and Lifetime Support dates, old contracts, checklist – every statement with its source |
| [rcu_middleware_architecture.md](rcu_middleware_architecture.md) | RCU and the FMW repository: schemas and who uses them (ASCII), schema version registry `SYSTEM.SCHEMA_VERSION_REGISTRY$` (also: missing registry → RCU cannot drop), **§4.4 clean-up of old prefixes** (find, prove unused, shared objects that stay, backup, drop with RCU GUI / silent / SQL, verify – queries live-tested), service table `_STB` with encrypted passwords, where the schema passwords live, password expiry of profile `DEFAULT` → own profile `RCU_USER`, patching vs. upgrade (OPatch vs. Upgrade Assistant, no PSA since 12c) – theory for phase 8; §9 database requirements 19c / 26ai (version, AL32UTF8, JVM, parameter minimums vs. our DB, edition EE / SE2 ORA-00439, licence: separately licensed DB + audit wording EN/DE) |

### Java

Which Java runtime runs where, and how certificates reach the Java trust stores of server and client.

| Document | Topic |
|---|---|
| [java_jlink_forms_env.md](java_jlink_forms_env.md) | Own Java runtime for the Forms client: module system, JMOD files, `jlink` / `jdeps` (and why `jdeps` misses service providers), module list for Forms 14.1.2, **cross-build of a Windows runtime on Linux** (61 MB), CA inside the runtime's `cacerts`, first real FSAL session against the test host with a Linux `jlink` runtime (2026-10-22), JEP 493 outlook |
| [certificates_trust_stores.md](certificates_trust_stores.md) | **Certificates, keys and trust stores – central description:** terms (TLS/SSL, chain, PEM / DER / PKCS#7 / #8 / #12, JKS, Oracle wallet, KSS, Windows store), quality of a CA certificate (SHA-1/MD5 signatures rejected, key size, container encryption, checklist), three directions of trust, inventory of every store of the stack with owner / permissions / writer / reader (live), Oracle JDK vs. OS root lists differ, who needs what, customer PKI + TLS interception, options to centralise the Java trust stores (symlink to the OS store recommended), concept for a trust-anchor directory + check/sync script, link list of every script / doc that touches a store |

### Nginx

Nginx is the only entry from outside; it routes to WebLogic and ORDS and ends TLS.

| Document | Topic |
|---|---|
| [nginx_architecture.md](nginx_architecture.md) | **Nginx in front of WebLogic:** role and routes, basics (master / workers, includes, reload vs restart), **Linux package vs Windows zip** (who patches, backports vs "the version is the patch level", OpenSSL shared vs linked into `nginx.exe`, service wrapper, limits of the Windows build), release lines and minimum versions, update procedure per platform, the advisories of nginx.org of October / November 2026 with the directive that makes each one relevant, what the library template uses, sources. Used by `09-Install/04-`, the collectors and the customer patch report |
| [nginx_as_secure_proxy.md](nginx_as_secure_proxy.md) | **Nginx as the access gate:** the castle picture (no influence on the network, only on what our host lets through), four access classes public / internal / admin / not routed, the path list per product (WebLogic, Forms, Reports, ORDS, APEX, wlsmon) with live answers, `allow` / `deny`, the `geo` sketch for private ranges, real client address behind a load balancer, the configuration files today and the target (one place for the addresses, one file per product), the directives that matter, checks |
| [nginx_windows.md](nginx_windows.md) | **Nginx on Windows:** layout with a versioned directory and a link, autostart as a service with **NSSM** (what it is, setup, where the parameters are stored, the `PathName` trap, account, restart), why the **log files need a rotation job** and why it has to run under the account of the service (`nginx -s reopen`), the tool `rotate_logs_nginx.ps1` and the scheduled task, what the collector and the patch report read |

### WebLogic

The domain that carries Forms and Reports: homes, servers, Node Manager, passwords, monitoring and what the domain sends out.

| Document | Topic |
|---|---|
| [weblogic_middleware_architecture.md](weblogic_middleware_architecture.md) | **Start here – base overview:** Oracle Home vs. Domain Home vs. Node Manager home, the infrastructure components of every home (OPSS, ADF, EM, OWSM, UMS, WebCenter Core, OAMCLIENT, LibOVD – installed / deployed / reachable, §3.7), what a patch changes and what it does not reach, swapping a patched home (§7a), AdminServer / managed servers / clusters / Node Manager / system components (Forms, Reports) and how they are joined (t3, NM protocol, CORBA, OPSS DB, NGINX), who starts whom (systemd → `fmw_ctl.sh` → NM), who provides EM and the Remote Console, table of software / configuration / log locations per component, evolution 10g → 11g → 12c → 14c, Oracle sources incl. the older guides |
| [weblogic_rest_monitoring.md](weblogic_rest_monitoring.md) | **Monitoring WebLogic with the REST Management API:** one `domainRuntime/search` POST for state, health, heap, stuck / hogging threads and JDBC pools of every server, field names verified on 14.1.2 (real answer), expected server list, timing (first call 11 s, then 0.2 s), read-only monitor user in `Monitors` and no lockout after HTTP 401, fallback when the AdminServer is down, why `/management` never goes through Nginx and how wlsmon checks it |
| [weblogic_outbound_connections.md](weblogic_outbound_connections.md) | What a Forms/Reports domain sends to other hosts (nothing to the internet – confirmed by capture), the **external-DTD trap** (JAXP downloads `java.sun.com` DTDs; refused = 55 ms, dropped = 130 s, silent firewall = hangs forever), mitigations (`accessExternalDTD`, `sun.net.client` timeouts, `/etc/hosts`), how to measure (tcpdump, ss, jstack, root-free reproducer) |
| [fmw_pwd_handling.md](fmw_pwd_handling.md) | **Password handling in the domain:** the domain key `SerializedSystemIni.dat` next to every `{AES256}` value (= obfuscation, the host is the boundary), **how attackers use it** (file read / RCE as `oracle` – two public cases), **blast radius** of the owner account, `boot.properties` and the **Node Manager's own copy** in `data/nodemanager/` (written when the AdminServer starts a server, stale after a password change, rebuilt differently by `start()` vs. `nmStart`), all other stores (JDBC, OPSS wallets, Reports `<identifier>`, clear-text `cgicmd.dat` `authid`), permissions found live, security rules, test plan |
| [em_principal_search_libovd.md](em_principal_search_libovd.md) | EM "Add Principal" finds no users: the EM search goes through libOVD; the Reports server rewrites the shared libOVD config and leaves `ovd.lok`, an AdminServer started with it has no LDAP adapter – trace, test series, fix in the start scripts |
| [stig_weblogic_forms_reports.md](stig_weblogic_forms_reports.md) | **DISA STIG for WebLogic** (12c V2R2, 73 rules) read against a Forms / Reports 14c domain: transferable findings open on the test host (no configuration / OPSS audit, password rule 8/1, lockout values vs. service users `RepRunner` / `monUser`, Nginx log as audit source, 12c = CAT I "unsupported", umask), what the library already meets, the deliberate deviation "TLS at Nginx, WebLogic on loopback", what does not apply, order of the open changes |
| [fmw_derby_history.md](fmw_derby_history.md) | **Apache Derby in every domain:** what runs on `127.0.0.1:1527` and who starts it (`DERBY_FLAG` in `setDomainEnv.sh`, every `startWebLogic.sh`), history BEA PointBase → Apache Derby (WebLogic 10.3.3), what it was for (samples, Configuration Wizard, Portal repository, Java EE default data source, Quick Start instead of RCU), why Forms & Reports do not need it, switching off with `DERBY_FLAG=false` in `setUserOverrides.sh` |
| [clone_golden_image.md](clone_golden_image.md) | Clone-capable installation / golden image: which socket binds where (WebLogic, Node Manager, SSL ports, Reports ORB via `ORBServerHost`, Coherence, `frmweb`, multicast), what holds the host name / IP / machine identity (JDBC, OPSS, `*.des3` = disk UUID, Nginx certificate), what changes after a clone, recipe; check [`02-Checks/clone_check.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/02-Checks/clone_check.sh) |

### Forms

How a Forms session runs on the server, how it is tuned and deployed, and what the client needs.

| Document | Topic |
|---|---|
| [forms_runtime_architecture.md](forms_runtime_architecture.md) | How a Forms session runs: frmservlet / lservlet / one `frmweb` per session (child of WLS_FORMS, outside the heap), config sections and inheritance from `[default]`, **runtime pooling** (prestart in `[default]` = 50 idle processes, Oracle advice), timeout chain `heartBeat` < `FORMS_TIMEOUT` / `session-timeout`, shared FMX memory, `maxRuntimeProcesses`, logs / ODL levels / dumps |
| [forms_performance_analyse_tuning.md](forms_performance_analyse_tuning.md) | "Forms is slow" – method: the chain client → Nginx → `lservlet` → `frmweb` → DB, what to measure per layer (Nginx `rt` / `urt`, WebLogic `time-taken`, `frmweb`), symptom → cause → setting, what does not help, DB side as open point |
| [forms_fads_app_dep_service.md](forms_fads_app_dep_service.md) | **Forms Application Deployment Services (FADS):** `.far` archives, web UI / CLI on the AdminServer, archive repository; merges `app.cfg` / `app.env` / registry / JVM controller settings into `formsweb.cfg`, `<app>.env`, `Registry.dat`, `jvmcontrollers.cfg`; software in every Forms home, in the domain only with the extension template + `fads_config.py` (OWSM keystore + policy set, UMS) and `updateHostPort` after every Forms patch; pros / cons |
| [forms_fsal.md](forms_fsal.md) | **Forms Standalone Launcher (FSAL), 12c vs. 14c:** what FSAL is, version table (client Java 8 / 17+, certificate importer from 12.2.1.19, self-update and `-bypassHostnameVerification` new in 14.1.2, Plug-in desupport, audio / JavaFX), `frmsal.jar` bound to its server, **four TLS trust variants** (importer + `formstruststore`, `-autoImportCert` = test only, `-cert_truststore java`, `Windows-ROOT` untested) with Oracle's own assessment, code signing, cache / proxy / protocol handler, error messages, how the library does it |
| [forms_jakob_webutil.md](forms_jakob_webutil.md) | WebUtil and JACOB (Java–COM bridge for OLE/Office automation): architecture, download source and checksums of JACOB 1.21, files and locations, `webutil.cfg` syslib list, signing, state of the test host; **signing** (how Oracle intends it, `extensions.jnlp` = own signer, code-signing / TLS certificates, who checks: Java Web Start vs. FSAL), maintenance after patches, client distribution concept (login script, software distribution, GPO) |

### Reports

The Reports server and its engines, fonts, images, jobs, mail, monitoring, error analysis and the Builder.

| Document | Topic |
|---|---|
| [reports_engine_architecture.md](reports_engine_architecture.md) | Reports server and engines: in-process (Oracle default, inside WLS_REPORTS, WebLogic realm) vs. standalone server (own JVM, Node Manager, `jps-config-jse.xml`), the two `rwserver.conf` files, who starts the engines, why the WebLogic console shows only WLS_REPORTS, performance parameters with Oracle's sizing formulas, history 6i → 14c (CGI, VisiBroker/OPMN → JDK ORB/Node Manager), broadcast discovery – idea and why it disturbs on one host, clustering hint, Oracle sources |
| [reports_server_discovery_multicast.md](reports_server_discovery_multicast.md) | How Reports servers, the rwservlet and the Reports tools find each other (UDP multicast, `rwnetwork.conf`), why a server stops with `REP-50600`/`REP-56040`, active search of the network with `rwdiag`/`DiagServerLocator`, hardening ideas, prerequisites and diagnosis |
| [reports_rwservlet_properties.md](reports_rwservlet_properties.md) | **`rwservlet.properties` in 14.1.2:** location, read at WLS_REPORTS start, all 19 elements of `rwservlet.xsd` with default / meaning / DEV-PROD recommendation / library value (`trace` commented out), what `13-` writes (whole file – hand-set elements get lost on a re-run), **`reloadkeymap`** (live: `cgicmd.dat` changes without restart), `cgicmd.dat` short, **job retry** (`<job retry>` in `rwserver.conf` + `JOBRETRY`, live: key wins, Reports server restart needed, normal REP errors retried too) with a "retry does not take" checklist |
| [reports_user_local_ldap.md](reports_user_local_ldap.md) | Who authenticates whom: standalone Reports server (Java SE, `jps-config-jse.xml`) vs. WebLogic realm; identity store switched to the embedded LDAP so `monUser`/`RW_MONITOR` and `RepRunner`/`RW_EXECREPORTS` work with `securityId`; slow first request explained (process reaper / ADR wait, stale CORBA IOR + 60 s ORB connect timeout) and fixed – test run with findings |
| [reports_fonts_architecture.md](reports_fonts_architecture.md) | **Reports fonts:** how a font name becomes a file (`uifont.ali`, screen printer, `[PDF:Subset]`, `REPORTS_FONT_DIRECTORY`), original vs. substitute, **licences** (Windows fonts may not be copied to another server – Microsoft FAQ; Office fonts; free OFL replacements Liberation / Carlito / Caladea / DejaVu; customer fonts), metric compatibility "identical" vs. "similar", Builder vs. server vs. browser, migration path with the font classes of the export tool, open points (Carlito / Caladea not set up) |
| [reports_server_image_handling.md](reports_server_image_handling.md) | Images in migrated reports: embedded vs. Link File vs. *Read from File*, `REPORTS_PATH` search, no fallback for Windows paths (`REP-108`), `<folderAccess>` – one `<read>`, `;`-separated, last element wins, no subdirectories (`REP-56132`, test series), migration with `rwconverter` |
| [reports_job_handling.md](reports_job_handling.md) | **Scheduled reports and job queues:** sources (14.1.2 library → 12.2.1.3 Reports books), job model future/current/past with parent/child jobs and `repserver01.dat` persistence (survives restart, revived by restore/clone), `SCHEDULE=` syntax, cron + `rwclient.sh cmdfile=` (recommended, rc=1 on error) vs. `SCHEDULE=` via rwservlet POST, `showjobs`/`killjobid` rights, `<write>` without subdirectories (`REP-56133`) – all live-tested |
| [reports_job_queue_monitoring.md](reports_job_queue_monitoring.md) | **Reports job queue in the database (`jobStatusRepository`):** table `RW_SERVER_JOB_QUEUE` as a read-only copy of the queue, setup on 14.1.2 with minimal rights (no `CREATE ANY TRIGGER`), `rw_server.sql` drops on re-run, csf key, xsd order, `dbconn` `host:port/service`, status codes and queries; tested 2026-11-17: the table mirrors the past queue (`maxQueueSize`), orphans after restarts, **a repository outage kills the Reports server**, silent package errors, `COMMAND_LINE` may hold passwords; old sources assessed |
| [reports_mail_handling.md](reports_mail_handling.md) | **Reports mail:** mail server in `rwserver.conf` (`host:port`, `enableSSL`, STARTTLS only with login), which `rwserver.conf` / note files / `rwbuilder.conf`, sender (`from=`, notification `sender`), demo calls (`destype=mail`, `notifysuccess` / `notifyfailure`), **failure mail to a ticket system** via `notifyfailure` in `cgicmd.dat` keys (live 2026-11-11: key wins over the request, `retry="3"` = 4 mails, rejected requests send none), debugging with a local SMTP sink |
| [reports_error_trace.md](reports_error_trace.md) | **Reports error analysis and trace levels:** which log holds the cause (`rwEng-N_diagnostic.log` already at the default level), ODL levels vs old `TRACE_*` options, where the level is set (Reports server `logging.xml` with `oracle.reports.server` / `.engine` / `.zrclient`, WLS_REPORTS via `setLogLevel`, `rwrun`), `TRACE:32` step by step with volume; tested 2026-11-17: `<trace>` in `rwserver.conf` gone, `traceopts=` in the URL → `REP-50125`, missing file reports `REP-56132`, `retry="3"` = four error blocks, no DB password in the trace |
| [reports_monitoring_getserverinfo.md](reports_monitoring_getserverinfo.md) | **Monitoring the Reports server:** `getserverinfo` as the only source of engine / queue / job state, request as POST (a GET `authid` lands in plain text in `WLS_REPORTS/logs/access.log` – live finding), real XML with field reference and units, cumulative counters → deltas, alarm table, checks around it (AdminServer LDAP, logs, end-to-end report), live-tested Nagios/Icinga/Checkmk plugin, Zabbix XPath items, PRTG |
| [fmw_load_test.md](fmw_load_test.md) | **Load test concept (Reports first):** which sizing values are only estimated today, what to measure per layer, load paths (rwservlet via Nginx / WLS port, `rwclient`, `rwrun` baseline), profiles baseline / step / spike / soak with stop criteria, proposed curl-based `reports_load_test.sh`, result → setting (`maxEngine`, engine heap, sizing), Forms options and limits (OATS, protocol tools, observed load) |
| [reports_rwbuilder.md](reports_rwbuilder.md) | **Reports Builder minimal setup** on a central Windows Server (RDP): why there is no "standalone Reports Builder", why a domain + RCU are unavoidable but the running server stack is not (templates JRF + EM + Reports Tools only, AdminServer once for `createReportsToolsInstance`, daily only `rwbuilder.bat`), Windows specifics (installer breaks ACL inheritance → developers need local admin, 2 RDP admin sessions), keeping Builder and Linux server consistent, alternatives – links the German customer cookbook; confirmed live 2026-10-27 |

### ORDS

ORDS connects the web server to the database for APEX and REST; it runs standalone with its own Jetty.

| Document | Topic |
|---|---|
| [ords_architecture.md](ords_architecture.md) | ORDS in depth: `ords.war` = executable WAR with Jetty 12, ojdbc / UCP and the **APEXlang compiler** (ORDS ≥ APEX), request pipeline (live `v$sql`), two configuration levels (files vs. `ORDS_METADATA`, 54 of 56 FKs `ON DELETE CASCADE`), `config set` accepts unknown keys (`standalone.binds`!), proxy right, features with risk (SDW, REST-enabled SQL, DB API, GraphQL on by default), REST / OAuth2 with `ORDS_SECURITY`, REST inside an APEX session |
| [ords_rest_interface.md](ords_rest_interface.md) | ORDS REST interfaces: module / template / handler, AutoREST, where `ORDS_METADATA` keeps them (`USER_` / `ALL_` / `DBA_ORDS_*`), export with SQLcl `rest export`, **APEX 26.2 removed the REST Workshop** (maintenance via PL/SQL API / SQLcl / SQL Developer Web per pool), what changed since the older wiki articles, security check queries |
| [ords_monitoring.md](ords_monitoring.md) | **Monitoring ORDS with the Instance API:** switch `instance.api.enabled`, the four calls below `/ords/_/instance-api/stable/` (status, connection pools with statistics), which values to watch, what the account with the role `System Administrator` opens besides, what changed since the article of 2023 (measured on ORDS 26.3.1, 2026-12-08) |

### APEX

APEX runs inside the database and is reached through ORDS.

| Document | Topic |
|---|---|
| [apex_architecture.md](apex_architecture.md) | Oracle APEX beside Forms: the parts of a request, APEX 26.2 database accounts (`APEX_LISTENER` gone, `APEX_PUBLIC_USER` without authentication, `APEX_PUBLIC_ROUTER`), **from `f?p=` to SQL** (`SYS.WWV_DBMS_SQL_<schema>` → `DBMS_SYS_SQL.parse_as_user`), APEX objects in SYS, removal only with the script of the same release, why APEX does not move with a Data Pump schema export (`KU_NOEXP_TAB`) |

## Where the scripts point here

The script READMEs describe **what** a script checks and link to these
documents for the **why**:

| Script(s) | Background |
|---|---|
| [`02-Checks/java_check.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/02-Checks/java_check.sh), [`10-Monitoring/cve_inventory.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/10-Monitoring/cve_inventory.sh) (two JDKs – WebLogic on `JDK_HOME`, Reports engines on `oracle_common/jdk`) | [weblogic_middleware_architecture.md](weblogic_middleware_architecture.md) §1, [reports_engine_architecture.md](reports_engine_architecture.md) §1, §4 |
| [`02-Checks/port_check.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/02-Checks/port_check.sh), [`02-Checks/weblogic_performance.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/02-Checks/weblogic_performance.sh) | [weblogic_middleware_architecture.md](weblogic_middleware_architecture.md) §4, §6 |
| [`02-Checks/db_connect_check.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/02-Checks/db_connect_check.sh), [`07-Maintenance/rcu_repository_check.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/07-Maintenance/rcu_repository_check.sh) | [rcu_middleware_architecture.md](rcu_middleware_architecture.md) §3, §6.1 |
| [`02-Checks/ssl_check.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/02-Checks/ssl_check.sh), [`08-SSL/ssl_local_ca.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/08-SSL/ssl_local_ca.sh) | [forms_jakob_webutil.md](forms_jakob_webutil.md) §9, §10 |
| [`02-Checks/reports_network_scan.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/02-Checks/reports_network_scan.sh) | [reports_server_discovery_multicast.md](reports_server_discovery_multicast.md), [reports_engine_architecture.md](reports_engine_architecture.md) §8 |
| [`01-Run/rwserver_status.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/01-Run/rwserver_status.sh), [`05-ReportsPerformance/engine_perf_settings.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/05-ReportsPerformance/engine_perf_settings.sh), [`05-ReportsPerformance/engine_perf_analyse.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/05-ReportsPerformance/engine_perf_analyse.sh) (shared [`01-Run/reports_server_lib.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/01-Run/reports_server_lib.sh)) | [reports_engine_architecture.md](reports_engine_architecture.md) §5, §6 |
| [`01-Run/rwrun_trace.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/01-Run/rwrun_trace.sh) | [reports_engine_architecture.md](reports_engine_architecture.md) §5.1 |
| [`02-Checks/egress_check.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/02-Checks/egress_check.sh), [`09-Install/04-oracle_pre_checks.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/04-oracle_pre_checks.sh) (check 10) | [weblogic_outbound_connections.md](weblogic_outbound_connections.md) |
| [`06-FormsDiag/forms_settings.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/06-FormsDiag/forms_settings.sh), [`forms_perf_settings.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/06-FormsDiag/forms_perf_settings.sh), [`forms_perf_analyse.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/06-FormsDiag/forms_perf_analyse.sh) (shared [`06-FormsDiag/forms_lib.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/06-FormsDiag/forms_lib.sh)), `09-Install/14-` prestart | [forms_runtime_architecture.md](forms_runtime_architecture.md) |
| [`02-Checks/tns_admin_check.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/02-Checks/tns_admin_check.sh) (one `TNS_ADMIN`) | [forms_runtime_architecture.md](forms_runtime_architecture.md) §2.1, [reports_engine_architecture.md](reports_engine_architecture.md) §5.2 |
| [`02-Checks/clone_check.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/02-Checks/clone_check.sh), `09-Install/08-` loopback block, `13-` `ORBServerHost` | [clone_golden_image.md](clone_golden_image.md) |
| [`02-Checks/ssl_check.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/02-Checks/ssl_check.sh), `08-SSL/`, [`10-Monitoring/cert_expiry_check.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/10-Monitoring/cert_expiry_check.sh), `40-` client `cacerts` | [certificates_trust_stores.md](certificates_trust_stores.md) |
| [`01-Run/startStop.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/01-Run/startStop.sh) / `fmw_ctl.sh` (`ovd.lok` removal), `09-Install/12-` | [em_principal_search_libovd.md](em_principal_search_libovd.md), [reports_user_local_ldap.md](reports_user_local_ldap.md) |
| `09-Install/13-` `REPORTS_SECURITY`, `<folderAccess>` / `REPORTS_PATH` | [reports_user_local_ldap.md](reports_user_local_ldap.md), [reports_server_image_handling.md](reports_server_image_handling.md) |
| [`09-Install/40-oracle_forms_client_bundle.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/40-oracle_forms_client_bundle.sh), `client_templates/` | [java_jlink_forms_env.md](java_jlink_forms_env.md), [forms_jakob_webutil.md](forms_jakob_webutil.md) |
| `09-Install/14-` JACOB / signing, `08-SSL/ssl_local_ca.sh codesign` | [forms_jakob_webutil.md](forms_jakob_webutil.md) |
| `12-APEX-Ords/01-` … `06-`, `03-Logs` group `ords` | [apex_architecture.md](apex_architecture.md), [ords_architecture.md](ords_architecture.md), [ords_rest_interface.md](ords_rest_interface.md) |
| `09-Install/07-oracle_setup_repository.sh --check`, `60-RCU-DB-19c/` | [rcu_middleware_architecture.md](rcu_middleware_architecture.md) §9 |
| `14-ReportsBuilder/` | [reports_rwbuilder.md](reports_rwbuilder.md) |

The installation steps link here per step: [09-Install/README.md §1](../09-Install/README.md#1-architecture--security-concept)
and every `09-Install/docs/*.md` (reviewed 2026-10-29).

Overview of the checks: [02-Checks/README.md](../02-Checks/README.md).

## Candidates for further documents

Findings already collected elsewhere that belong here as a whole:

- Node Manager credentials – two stores (`config.xml` encrypted vs.
  `nm_password.properties` hash), random credentials of WLST-offline domains
  (today in [`09-Install/docs/80-oracle_security.md`](../09-Install/docs/80-oracle_security.md) §5)
- rwservlet web commands – `webcommandaccess`, `<identifier>`,
  `checkDiagnostic` (today in [`09-Install/docs/81-reports_rwservlet_security.md`](../09-Install/docs/81-reports_rwservlet_security.md),
  design and tests done 2026-10-23)
- Which configuration file is effective (domain `config/fmwconfig/…` vs. the
  staged `servers/<ms>/tmp/_WL_user/…` copy vs. `$ORACLE_HOME/…/conf` templates)
- WLST credential resolution (`connect()` without arguments → default
  `~/<user>-WebLogicConfig.properties`, `boot.properties` of the target server)
