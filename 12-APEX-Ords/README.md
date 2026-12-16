---
title: "Oracle APEX 26.2 and ORDS beside Oracle Forms 14c – Installation"
description: "Install Oracle APEX 26.2 with ORDS 26 in standalone Jetty mode behind the Nginx of an Oracle Forms & Reports 14.1.2 host: scripts, manual reference, checks."
permalink: /12-APEX-Ords/
---

# 12-APEX-Ords – Oracle APEX and ORDS beside Oracle Forms

> Certificates, keys and trust stores of the whole stack (terms, where what lives, who needs what, customer PKI / TLS interception): [certificates_trust_stores.md](../80-FMW-Architecture/certificates_trust_stores.md)

Installation of **Oracle APEX 26.2** with **ORDS 26.x in standalone (Jetty)
mode** behind the Nginx of this library – scripts `01-` … `06-` (section 5),
the manual procedure stays as the reference (section 5a).

**Status:** live on the test host since 2026-10-23 (APEX 26.2 + ORDS 26.3,
workspace + application tested through Nginx); patched 2026-11-18 (APEX
26.2.1, ORDS 26.3.1), 2026-12-08 (ORDS 26.3.2) and 2026-12-16 (APEX 26.2.2 –
re-release of the patch set bundle 40040466). Sources: the author's wiki
guide (APEX / ORDS 26.1 standalone + Nginx on OL9) and a real customer
upgrade (ORDS 23 → 26.3, APEX 23 → 26.2, Tomcat removed, October 2026 –
anonymised).

---

## 1. Why APEX beside Forms

A modern Forms environment is Forms **and** APEX on the same database
([root README, Target Picture](../README.md#target-picture--forms-and-apex-side-by-side--the-main-idea-behind-this-installation)):

| Use | Tool |
|---|---|
| case processing, the proven PL/SQL logic, power users | Oracle Forms 14.1.2 |
| data capture, self-service, occasional users, mobile | Oracle APEX 26.2 |
| reporting for everyone (dashboards, interactive reports) | Oracle APEX (+ Oracle Reports for print) |

![apex-ords-overview](diagrams/apex-ords-overview.svg?v=6001bc48)
<sub>Source: [diagrams/apex-ords-overview.prompt](https://github.com/gpipperr/IHateWeblogic/blob/main/12-APEX-Ords/diagrams/apex-ords-overview.prompt) · [D2](https://github.com/gpipperr/IHateWeblogic/blob/main/12-APEX-Ords/diagrams/apex-ords-overview.d2)</sub>

<details markdown="block"><summary>ASCII version</summary>

```ascii?name=apex-ords-overview
   browser / FSAL
        |  HTTPS – one host name, one certificate
   +--- Nginx -------------------------------------------------------------------+
   |  /forms /reports        /ords  /i/                /ords_2  /i_2/               |
   +----|--------------------|------|--------------------|-------|------------------+
        v                    v      v                    v       v
   WLS_FORMS / WLS_REPORTS   ords_1 /srv/apex/apex_1     ords_2  /srv/apex/apex_2
   127.0.0.1:9001/9002       127.0.0.1:8081              127.0.0.1:8082
        |                    |                           |
        +---- DB A (Forms schema + APEX) ----+           DB B (other APEX)
```

</details>

---

## 2. Rules of this layout

1. **ORDS in standalone mode** (embedded Jetty) – no Tomcat, no WebLogic
   deployment. Started by systemd, listens on `127.0.0.1` only, Nginx is the
   only door (same rule as the rest of the domain,
   [clone_golden_image.md](../80-FMW-Architecture/clone_golden_image.md)).
2. **One ORDS per database.** A second database gets its own ORDS home
   (`ords_2`), its own URL (`/ords_2`) and may run another ORDS / APEX
   version.
3. **Software versioned, homes linked:** the ORDS zip is unpacked per version
   (`ords-26.3.2.329.1616`), each home links to the version it runs (`ords_1/ords`).
   Upgrade = new directory + new link, rollback = old link.
4. **The ORDS config directory holds nothing but the config.** ORDS reads
   every file under it, whatever the extension – no backups, no notes, no
   `*.bak` there (customer finding). Backups go to `07-Maintenance/ConfigBackup/`.
5. **APEX images are a copy under `/srv`** (security): the APEX zip with its
   SQL stays private under `$ORACLE_BASE`; Nginx only reads
   `/srv/apex/APEX_<version>` through the link `/srv/apex/apex_N` of its ORDS. Nginx
   never needs access to `$ORACLE_BASE`.
6. **Every APEX installation has its own image prefix** (`/i/` for DB A,
   `/i_2/` for DB B) – two APEX versions live side by side.
7. **Java = `JDK_HOME`** (Oracle JDK 21 of this library, the same as for
   WebLogic, patched by
   [`07-Maintenance/80-patch_java_os.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/07-Maintenance/80-patch_java_os.sh), updates via MOS 35702194; free when used with
   Oracle products, Doc ID 1557737.1). ORDS runs standalone on its own Jetty;
   Tomcat is not used here (ORDS 26.4, announced for winter 2026, supports
   only Tomcat 10 / WebLogic 15 – standalone is not affected), Java 25 is the
   outlook. `04-` and `06-` check that `JDK_HOME` is an Oracle JDK
   ([ords_architecture.md §1b](../80-FMW-Architecture/ords_architecture.md#1b-java-base)). The unit gets
   `JAVA_HOME` when `04-` renders it: a new `JDK_HOME` needs
   `04-install-ords.sh --apply`.
8. **Oracle Net = `TNS_ADMIN`** of `environment.conf` – ORDS connects with a
   TNS alias from the one Oracle Net directory.

---

## 3. Directory layout and instances

```
$ORACLE_BASE/product/ords/
  ords-26.3.2.329.1616/        unpacked ORDS zip, one directory per version
  ords_1/
    ords -> ../ords-26.3.2.329.1616   software link of this ORDS
    config/                    ORDS config of ords_1 (databases/, global/) - nothing else
  ords_2/
    ords -> ../ords-<ver>
    config/
$ORACLE_BASE/product/apex/
  APEX_26.2/apex/...           unpacked apex_26.2.zip (installer, SQL) - private
/srv/apex/                     web root for Nginx only (oracle:oinstall, 755 / 644)
  APEX_26.2/                   copy of APEX_26.2/apex/images
  apex_1 -> APEX_26.2          images of ords_1 (link inside /srv/apex, no root)
  apex_2 -> APEX_<ver>         images of ords_2
/var/log/ords_1/, /var/log/ords_2/     ORDS access + server log, systemd stdout/stderr
```

| Instance | URL context | Listener | Images | APEX `IMAGE_PREFIX` | Database |
|---|---|---|---|---|---|
| `ords_1` | `/ords` | `127.0.0.1:8081` | `/i/` → `/srv/apex/apex_1/` | `/i/` | DB A (TNS alias, e.g. the Forms PDB) |
| `ords_2` | `/ords_2` | `127.0.0.1:8082` | `/i_2/` → `/srv/apex/apex_2/` | `/i_2/` | DB B |

Ports 8081 / 8082 are free next to WebLogic (7001, 9001, 9002) and the Node
Manager (5556). In the steps below `N` = 1 or 2, shown for `ords_1`.

---

## 4. Prerequisites

| Item | Value |
|---|---|
| APEX | 26.2 (released 2026-10-06), `apex_26.2.zip` + language packs inside |
| ORDS | **26.3 or later** – APEX 26.2 installation guide: "Oracle APEX requires Oracle REST Data Services (ORDS) 26.3.0 or later" (SQLcl as well 26.3.0+); the APEXlang compiler of APEX lives in ORDS, so ORDS, APEX and SQLcl are patched as one set ([ords_architecture.md §1a](../80-FMW-Architecture/ords_architecture.md#1a-apexlang--apex-and-ords-are-coupled-since-26x)). Security minimum since the CSPU November 2026 (CPU431): ORDS 26.3.1, APEX 26.2.1 (patch set bundle 40040466, PATCH_VERSION 1); CSPU December 2026 has no APEX / ORDS row. Test host: ORDS 26.3.2 (2026-12-08), APEX 26.2.2 (40040466 PATCH_VERSION 2, 2026-12-16) |
| Java | Oracle JDK 21 at `JDK_HOME` (rule 7) |
| Database | 19c or 26ai, PDB; APEX 26.2 is supported on both |
| DB sizing | `processes` ≥ Σ `jdbc.MaxLimit` of all ORDS on this DB + 50–100, `sessions` ≈ processes × 1.1 (else `ORA-00020`) |
| Nginx | from [`09-Install/04-root_nginx.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/04-root_nginx.sh) (TLS, one host name) |
| Accounts | SYS of the PDB (once, for the installers) |

**Downloads – `09-Install/04-oracle_pre_download.sh --apply`** (with
`INSTALL_APEX=true`): the OTN "latest" ZIPs, version read from the ZIP,
stored per version; with `--mos` also the APEX patch set bundle
(`APEX_PATCH_NR`, platform Generic `2000P`) – see
[docs/04](../09-Install/docs/04-oracle_pre_download.md):

```
$PATCH_STORAGE/apex/26.2/apex_26.2.zip                       (SHA-256 = download page, checked 2026-10-23)
$PATCH_STORAGE/apex/26.2/patch/<APEX_PATCH_NR>/p<nr>_262_Generic.zip
$PATCH_STORAGE/ords/26.3.2.329.1616/ords-26.3.2.329.1616.zip
```

**Values – `environment.conf`** (interview block 4b,
[docs/01](../09-Install/docs/01-setup-interview.md)):

| Variable | Used here as |
|---|---|
| `INSTALL_APEX` | `true` = this page applies |
| `APEX_ORDS_BASE` | `$ORACLE_BASE/product/ords` (section 3) |
| `APEX_SW_BASE` | `$ORACLE_BASE/product/apex` |
| `APEX_WEB_DIR` | `/srv/apex` |
| `ORDS_1_DB_ALIAS` / `_PORT` / `_CONTEXT` / `_IMAGE_PREFIX` | `<PDB_ALIAS_1>`, `8081`, `/ords`, `/i/` (ords_2: `ORDS_2_*` by hand) |
| `ORDS_JAVA_HEAP` | `-Xms` = `-Xmx` in the systemd unit |
| `APEX_TABLESPACE`, `APEX_LANGUAGES` | `apexins.sql`, `load_<lang>.sql` |
| `apex_sec.conf.des3` | `APEX_ADMIN_USER`, `APEX_ADMIN_PWD`, `APEX_REST_PUBLIC_PWD` – generated by [`02-install-apex.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/12-APEX-Ords/02-install-apex.sh) if missing |

Background: [apex_architecture.md](../80-FMW-Architecture/apex_architecture.md)
(request path, APEX accounts, removal, entry paths),
[ords_architecture.md](../80-FMW-Architecture/ords_architecture.md) (Jetty, APEXlang, configuration,
features with risk), [ords_rest_interface.md](../80-FMW-Architecture/ords_rest_interface.md)
(REST metadata, export, SQL Developer Web), [ords_monitoring.md](../80-FMW-Architecture/ords_monitoring.md)
(Instance API), [nginx_as_secure_proxy.md](../80-FMW-Architecture/nginx_as_secure_proxy.md) (which path
is open to whom).

---

## 5. Installation

**Scripts** (live-tested on the test host 2026-10-23; real patch runs of
`03-` / `06-` on 2026-11-18 (APEX 26.2.1, ORDS 26.3.1), of `06-` on
2026-12-08 (ORDS 26.3.2) and of `03-` on 2026-12-16 (APEX 26.2.2); of the checks added on 2026-12-09 – see the table –
only `ords_java_check` / `ords_feature_check` ran against ORDS 26.3.2, the dry
runs of `01-` … `06-` and the `--apply` paths are still to do; the manual
steps in §5a stay as the reference). Every script is read-only
without `--apply`; `--instance N` selects `ords_N`. Shared functions:
[`apex_ords_lib.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/12-APEX-Ords/apex_ords_lib.sh), templates in `templates/`, the DB profile in
[`apex_user_profile.sql`](https://github.com/gpipperr/IHateWeblogic/blob/main/12-APEX-Ords/apex_user_profile.sql).

| Step | Script | What |
|---|---|---|
| 0 | `00-Setup/install_db_client_tools.sh --apply` | Instant Client 23.26 (`sqlplus`, tools) + SQLcl – SQL\*Plus for the APEX installer, SQLcl for `apex export` / `rest export` |
| 0 | `09-Install/04-oracle_pre_download.sh --apply [--mos]` | APEX / ORDS ZIPs, APEX patch |
| 0 | `09-Install/03-root_user_oracle.sh --apply` (root) | creates `APEX_WEB_DIR` (`/srv/apex`, owner oracle) |
| 1 | `12-APEX-Ords/01-prepare-database.sh [--apply]` | PDB check, APEX already installed (version, tablespace), tablespace for APEX **and** `ORDS_METADATA`, temp tablespace, DB profile `APEX_USER` (no expiry / lock-out) for the runtime accounts; WARN for an open `APEX_LISTENER` (gone since 26.2) and for schemas of older APEX releases ([apex_architecture.md §2a / §5b](../80-FMW-Architecture/apex_architecture.md#5b-apex-objects-outside-the-apex-schema--removal-and-export--import)) |
| 2 | `12-APEX-Ords/02-install-apex.sh [--apply]` | new installation **or release upgrade**: ORDS ≥ APEX and APEXlang compiler check, disabled constraints of the old schema before an upgrade, unpack, `apexins.sql`, after it: `not ok` steps / disabled constraints / invalid objects (registry `VALID` alone is no proof), open `APEX_LISTENER`, ADMIN, `apex_rest_config.sql`, profile, language packs (errors read from the spool), images to `/srv/apex/APEX_<ver>` + link `apex_1` |
| 3 | `12-APEX-Ords/03-patch-apex.sh [--apply]` | APEX patch set bundle (`APEX_PATCH_NR`): ORDS stop, `catpatch.sql`, APEXlang of the patch vs. the compiler in ORDS, invalid objects (`utl_recomp` hint), images to `/srv/apex/APEX_<ver>_p<nr>` + link switch (rollback = link back), `apex_version.js` = patch level, ORDS start + APEX sign-in page 200 |
| 4 | `12-APEX-Ords/04-install-ords.sh [--apply]` | Oracle JDK check, ORDS software `ords-<ver>` + home `ords_1` (config 700), `ords install` non-interactive (repository in the APEX tablespace, risky features off), `config set` with key check, **read-back of the settings with risk** (also when the install is skipped), systemd `ords@.service`, loopback check |
| 5 | `12-APEX-Ords/05-setup-nginx.sh [--apply]` | `/etc/nginx/oracle-wls.d/ords_1.conf` (`/ords/` + `/i/`, with `ORDS_1_INTERNAL_PATHS=true` also `/ords/_/` internal only), image / `IMAGE_PREFIX` / SELinux checks, `nginx -t` + reload + rollback, HTTPS check |
| 6 | `12-APEX-Ords/06-patch-ords.sh [--apply] [--rollback] [--keep N]` | Oracle JDK check, new ORDS release beside the old one, link switch, repository upgrade (one-way), after the start: loopback + read-back of the settings with risk (a new release can change defaults), rollback by link while the repository is unchanged |

## 5a. Installation by hand (reference)

### 5.1 Directories (root)

```bash
mkdir -p $ORACLE_BASE/product/ords $ORACLE_BASE/product/apex
mkdir -p /srv/apex /var/log/ords_1
chown -R oracle:oinstall $ORACLE_BASE/product/ords $ORACLE_BASE/product/apex /srv/apex /var/log/ords_1
chmod 755 /srv/apex
```

### 5.2 Software (oracle)

```bash
# ZIPs from 04-oracle_pre_download.sh (checksum checked there)
OV=26.3.2.329.1616                                  # version = directory name under $PATCH_STORAGE/ords
OZ=$PATCH_STORAGE/ords/$OV/ords-$OV.zip
AZ=$PATCH_STORAGE/apex/26.2/apex_26.2.zip

mkdir $ORACLE_BASE/product/ords/ords-$OV
unzip -q $OZ -d $ORACLE_BASE/product/ords/ords-$OV
mkdir -p $ORACLE_BASE/product/ords/ords_1/config
ln -sfn ../ords-$OV $ORACLE_BASE/product/ords/ords_1/ords
$ORACLE_BASE/product/ords/ords_1/ords/bin/ords --config $ORACLE_BASE/product/ords/ords_1/config --version

mkdir $ORACLE_BASE/product/apex/APEX_26.2
unzip -q $AZ -d $ORACLE_BASE/product/apex/APEX_26.2

# images: copy for Nginx, link for the ORDS instance
mkdir /srv/apex/APEX_26.2
cp -r $ORACLE_BASE/product/apex/APEX_26.2/apex/images/. /srv/apex/APEX_26.2/
ln -sfn APEX_26.2 /srv/apex/apex_1                  # link inside /srv/apex - no root needed
```

### 5.3 APEX into the database (oracle, SYSDBA in the PDB)

```bash
cd $ORACLE_BASE/product/apex/APEX_26.2/apex
export NLS_LANG=American_America.AL32UTF8
sqlplus sys@<PDB_ALIAS_1> as sysdba
```

Check first (new installation: no row in `dba_registry`; upgrade: the values
of the existing installation are the `apexins.sql` parameters):

```sql
select comp_id, version, status, schema from dba_registry where comp_id = 'APEX';
select property_value from database_properties where property_name = 'DEFAULT_TEMP_TABLESPACE';
select apex_instance_admin.get_parameter('IMAGE_PREFIX') from dual;   -- only if APEX exists
```

Install (own tablespace recommended for production):

```sql
create tablespace apex_data datafile size 500m autoextend on next 100m maxsize 4g;
spool /tmp/install_apex.log
@apexins.sql APEX_DATA APEX_DATA TEMP /i/          -- ords_2 / DB B: /i_2/
@apxchpwd.sql                                       -- INTERNAL admin password
@apex_rest_config.sql                               -- APEX_REST_PUBLIC_USER (static files)
select status from dba_registry where comp_id = 'APEX';   -- VALID
```

**APEX 26.2 accounts** ([apex_architecture.md §2a](../80-FMW-Architecture/apex_architecture.md#2a-apex-database-accounts-in-262--what-changed)):
- `APEX_PUBLIC_USER` stays **without password**: 26.2 creates it without authentication; ORDS reaches it through the proxy right of `ORDS_PUBLIC_USER`. Older guides unlocked it with a password – not needed any more. Whether 26.2 also locks it is **open** (`select account_status from dba_users where username = 'APEX_PUBLIC_USER';`).
- `apex_rest_config.sql` asks for **one** password (`APEX_REST_PUBLIC_USER`, static files of workspaces / apps) – `APEX_LISTENER` no longer exists. After an upgrade from a release before 26.2 the old account stays: lock it (`01-` / `02-` warn).
- New: `APEX_PUBLIC_ROUTER` (friendly URLs, the Builder): profile `APEX_USER`, REST-enabled schema and proxy client of `ORDS_PUBLIC_USER` – both are set by the post-ORDS step of APEX, so only when `ORDS_METADATA` exists. Check (`06-` does it after every ORDS upgrade):

  ```sql
  select proxy, client from proxy_users where client = 'APEX_PUBLIC_ROUTER';
  select parsing_schema, status from ords_metadata.dba_ords_schemas where parsing_schema = 'APEX_PUBLIC_ROUTER';
  ```

German language pack (optional): `cd builder/de` and `@load_de.sql` (the
script sets `current_schema` itself, no argument needed), then Manage
Instance → Instance Settings → Language.

### 5.4 ORDS install (oracle)

```bash
export ORDS_CONFIG=$ORACLE_BASE/product/ords/ords_1/config
cd $ORACLE_BASE/product/ords/ords_1/ords/bin
./ords --config $ORDS_CONFIG install
```

Non-interactive (what [`04-install-ords.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/12-APEX-Ords/04-install-ords.sh) runs – passwords via stdin in
the order of the user options: SYS, then `ORDS_PUBLIC_USER`; **no**
`--db-pool default`, ORDS 26.3 rejects it):

```bash
./ords --config $ORDS_CONFIG install --admin-user "SYS AS SYSDBA" --proxy-user \
  --db-tns-dir $TNS_ADMIN --db-tns-alias <PDB_ALIAS_1> \
  --schema-tablespace APEX_DATA --schema-temp-tablespace TEMP \
  --proxy-user-tablespace APEX_DATA --proxy-user-temp-tablespace TEMP \
  --gateway-mode proxied --gateway-user APEX_PUBLIC_USER \
  --feature-sdw false --feature-rest-enabled-sql false --feature-db-api false \
  --log-folder /tmp/ords_install --password-stdin <<'PWD'
<SYS password>
<ORDS_PUBLIC_USER password>
PWD
```

Answers: connection type **TNS** – TNS directory `$TNS_ADMIN`, alias
`<PDB_ALIAS_1>`; administrator `SYS`; features as needed (APEX, REST
services; Database Actions only if wanted); **do not start** (systemd does
that). The installer creates `ORDS_METADATA` / `ORDS_PUBLIC_USER` and
writes `config/databases/default/pool.xml`. Its log lands in the current
directory (`./logs`) – keep it outside `config/`.

### 5.5 ORDS settings (oracle)

```bash
O="./ords --config $ORDS_CONFIG config set"
$O standalone.binds 127.0.0.1                    # NOT standalone.http.host – unknown key, accepted silently!
$O standalone.http.port 8081                     # ords_2: 8082
$O standalone.context.path /ords                 # ords_2: /ords_2
$O standalone.access.log /var/log/ords_1
$O cache.metadata.enabled true
$O cache.metadata.timeout 900
$O jdbc.InitialLimit 10
$O jdbc.MinLimit 10
$O jdbc.MaxLimit 50
$O plsql.gateway.mode proxied                    # PL/SQL gateway through APEX_PUBLIC_USER (proxy)
$O security.externalSessionTrustedOrigins "https://<FQDN>"
$O security.requestValidationFunction ords_util.authorize_plsql_gateway   # APEX 26.2 guide
$O feature.graphql disable_all                   # ORDS default: enabled
$O security.httpsHeaderCheck "X-Forwarded-Proto: https"   # TLS ends at Nginx: else http:// links
./ords --config $ORDS_CONFIG config list         # check
```

The features with risk are set by `ords install` (`--feature-sdw false
--feature-rest-enabled-sql false --feature-db-api false`). The keys behind
them are `feature.sdw`, `restEnabledSql.active` (pool) and
`database.api.enabled` (global); names like `feature.db-api` are rejected.
`04-` and `06-` read them back with `config info` (value, else the ORDS
default) together with `feature.graphql`, `feature.mcp`, `mongo.enabled`,
`instance.api.enabled` and `standalone.binds`, and WARN on a difference
([ords_architecture.md §4 / §6](../80-FMW-Architecture/ords_architecture.md#6-features--and-their-risk),
[ords_rest_interface.md §3.1a](../80-FMW-Architecture/ords_rest_interface.md#31a-switching-sql-developer-web-on-for-rest-maintenance--all-switches)).
The Instance API stays off; switching it on needs a restart and the user
file `config/global/credentials` with mode 600
([ords_monitoring.md §2](../80-FMW-Architecture/ords_monitoring.md#2-switch-it-on)), which the check
also reads.

No `standalone.static.*` – Nginx serves the images (rule 5).

`$ORDS_CONFIG/global/logging.properties`:

```ini
handlers=java.util.logging.FileHandler
.level=WARNING
java.util.logging.FileHandler.pattern=/var/log/ords_1/ords_sys_%g.log
java.util.logging.FileHandler.limit=10485760
java.util.logging.FileHandler.count=5
java.util.logging.FileHandler.append=true
java.util.logging.FileHandler.formatter=java.util.logging.SimpleFormatter
java.util.logging.SimpleFormatter.format=%1$tY-%1$tm-%1$td %1$tH:%1$tM:%1$tS %4$-6s %2$s %5$s%6$s%n
oracle.dbtools.level=WARNING
```

### 5.6 systemd – one template unit for all instances (root)

`/etc/systemd/system/ords@.service` (`%i` = `ords_1`, `ords_2`; replace
`<ORACLE_BASE>` / `<JDK_HOME>` / `<TNS_ADMIN>` by the values of `environment.conf`;
`04-` renders it from [`templates/ords@.service.template`](https://github.com/gpipperr/IHateWeblogic/blob/main/12-APEX-Ords/templates/ords@.service.template)):

```ini
[Unit]
Description=Oracle REST Data Services %i (standalone)
After=network-online.target
Wants=network-online.target
RequiresMountsFor=<ORACLE_BASE>/product/ords <JDK_HOME> /var/log <TNS_ADMIN>

[Service]
Type=simple
User=oracle
Group=oinstall
Restart=on-failure
RestartSec=10
StandardOutput=append:/var/log/%i/ords_stdout.log
StandardError=append:/var/log/%i/ords_stderr.log
SyslogIdentifier=%i
Environment=JAVA_HOME=<JDK_HOME>
Environment=TNS_ADMIN=<TNS_ADMIN>
Environment="_JAVA_OPTIONS=-Xms2G -Xmx2G -XX:+UseG1GC -Djava.util.logging.config.file=<ORACLE_BASE>/product/ords/%i/config/global/logging.properties"
ExecStart=<ORACLE_BASE>/product/ords/%i/ords/bin/ords --config <ORACLE_BASE>/product/ords/%i/config serve
ExecStop=/bin/kill -TERM $MAINPID
TimeoutStopSec=60

[Install]
WantedBy=multi-user.target
```

```bash
systemctl daemon-reload
systemctl enable --now ords@ords_1
systemctl status ords@ords_1
```

Heap: dev 1–2 GB, test 2–4 GB, production ≥ 4 GB, `-Xms` = `-Xmx`.

### 5.7 Nginx (root)

Own file per instance, `/etc/nginx/oracle-wls.d/ords_1.conf` – included
**inside the 443 server block** of `/etc/nginx/conf.d/oracle-wls.conf`
(`include /etc/nginx/oracle-wls.d/*.conf;`, [`09-Install/nginx-wls.conf.template`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/nginx-wls.conf.template)
since 2026-10-23). [`05-setup-nginx.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/12-APEX-Ords/05-setup-nginx.sh) renders it from
[`templates/nginx-ords.conf.template`](https://github.com/gpipperr/IHateWeblogic/blob/main/12-APEX-Ords/templates/nginx-ords.conf.template):

```nginx
location /ords/ {
    proxy_pass         http://127.0.0.1:8081/ords/;
    proxy_set_header   Host              $host;
    # client IP for APEX / owa_util: OVERWRITE, never append (see below)
    proxy_set_header   X-Forwarded-For   $remote_addr;
    proxy_set_header   X-Real-IP         $remote_addr;
    proxy_set_header   X-Forwarded-Proto https;
    proxy_set_header   X-Forwarded-Port  443;
    proxy_set_header   X-Forwarded-Host  $host;
    proxy_connect_timeout 60s;
    proxy_read_timeout    300s;
    proxy_send_timeout    300s;
    proxy_buffer_size       128k;
    proxy_buffers           4 256k;
    proxy_busy_buffers_size 256k;
    client_max_body_size    100m;
}
location /i/ {
    alias   /srv/apex/apex_1/;
    expires 7d;
    access_log off;
}
# second instance: /ords_2/ -> 127.0.0.1:8082/ords_2/, /i_2/ -> /srv/apex/apex_2/
```

**`/ords/_/` only for internal addresses (switch, since 2026-12-09):** with
`ORDS_1_INTERNAL_PATHS=true` in `environment.conf` the file gets a further
`location ^~ /ords/_/` with `include /etc/nginx/ihw.d/allow_internal.inc;`
(loopback, private ranges and the admin networks; written by
`09-Install/04-root_nginx.sh`). `/ords/_/` is ORDS itself: landing page,
REST-enabled SQL, statistics, Instance API; applications do not need it
([ords_architecture.md §6.2](../80-FMW-Architecture/ords_architecture.md#62-the-path-_-is-ords-itself)).
Default `false` until it has run with APEX Builder and the applications of a
host (test steps: TODO "Test `ORDS_1_INTERNAL_PATHS=true`"); `05-setup-nginx.sh
--apply` writes the change, a public address then gets 403. The SQL Developer
Web paths (`/<alias>/_sdw/`, `/<alias>/_/sql`, `/<alias>/_/db-api/`,
`/sql-developer`) lie outside `/ords/_/` and are not covered: they stay off in
ORDS (section 5.5). Concept and path list:
[nginx_as_secure_proxy.md §3](../80-FMW-Architecture/nginx_as_secure_proxy.md#3-paths-per-product).

**Client IP to PL/SQL (customer finding, October 2026):** with Apache the
fix was `ProxyAddHeaders Off` plus `RequestHeader set X-Forwarded-For
"expr=%{REMOTE_ADDR}"`. The header must be **overwritten** with the real
client address. If it is appended, APEX / `owa_util.get_cgi_env('REMOTE_ADDR')`
get the wrong value, and a client can forge its address by sending its own
`X-Forwarded-For`. In Nginx that means `$remote_addr`, **not**
`$proxy_add_x_forwarded_for`, which appends to the value the client sent.
(Our common WebLogic headers in the template still use
`$proxy_add_x_forwarded_for` – open item, section 9.)

```bash
nginx -t && systemctl reload nginx
```

SELinux enforcing (customer hosts; not on the test host):
`semanage fcontext -a -t httpd_sys_content_t "/srv/apex(/.*)?"; restorecon -Rv /srv/apex`
and `setsebool -P httpd_can_network_connect 1`.

### 5.8 Verification

```bash
ss -ltnp | grep 808                                         # 127.0.0.1:8081 only
curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:8081/ords/_/landing
curl -sk https://<FQDN>/i/apex_version.txt                  # 26.2
curl -sk -o /dev/null -w '%{http_code}\n' https://<FQDN>/ords/apex
```

- Browser: `https://<FQDN>/ords/apex` – workspace `INTERNAL`, user `ADMIN`.
- Client IP: in an APEX page or with `owa_util.get_cgi_env('REMOTE_ADDR')`
  the real client address. A request with a forged
  `-H 'X-Forwarded-For: 1.2.3.4'` must **not** show 1.2.3.4.
- Reboot test: `systemctl is-enabled ords@ords_1 nginx` → `enabled`, after the
  reboot APEX answers again.

---

## 6. Upgrade (ORDS and APEX) – and the second version

**Manual check before and after – the SQL scripts of the customer tools**
([tools/sql](../70-Customer-Projects/tools/sql/README.md), read-only, also for
customer databases; on a library host in `70-Customer-Projects/tools/sql/`, on
a customer host in the `sql/` folder of the tools ZIP). As SYS in the PDB that
holds APEX; the argument is the spool file:

```bash
cd <tools>/sql
sqlplus "sys@<PDB_ALIAS_1> as sysdba"
```

```sql
-- before every patch / upgrade (also before 03- / 06-):
@apex_db_status.sql /tmp/apex_before.txt        -- releases, languages, tablespaces, invalid objects, accounts
@apex_space_check.sql /tmp/apex_space.txt       -- only before a release upgrade (apexins.sql): room for the second schema
-- after it:
@apex_db_status.sql /tmp/apex_after.txt         -- then: diff /tmp/apex_before.txt /tmp/apex_after.txt
@apex_acl_mail_check.sql /tmp/apex_acl.txt      -- after a release upgrade: network ACL / wallet of the new schema
exit
```

The scripts find the APEX schema in use themselves (`dba_registry`). Expected
differences after a patch: APEX version, patch number, ORDS version; more
invalid objects in an application schema → `exec
sys.utl_recomp.recomp_serial('<SCHEMA>')`. Manual cookbook for a customer
installation (ORDS update + APEX patch from the application server, German /
English, uses the same scripts):
[OrdsApex_Patch_cspu_202612](../70-Customer-Projects/OrdsApex_Patch_cspu_202612/README.md).

The ORDS part is scripted:
[`06-patch-ords.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/12-APEX-Ords/06-patch-ords.sh).
Without `--apply` it only shows what it would do. What it does, in this order:

1. Looks for the newest ORDS zip in `$PATCH_STORAGE/ords/<version>/`
   (brought there by `09-Install/04-oracle_pre_download.sh --apply`) and
   stops when it is not newer than the linked version.
2. Checks ORDS ≥ APEX and the APEXlang compiler inside the new `ords.war`.
3. Unpacks `ords-<new>`, stops `ords@ords_N`, copies the configuration
   directory to `ords_N/config_backup_<old version>_<timestamp>` (mode
   `700`, it holds the pool wallet) and switches the link.
4. Runs `ords install --db-only`, which upgrades `ORDS_METADATA`. This is
   one-way. When it fails, ORDS stays **stopped** and the script says which
   way back is left.
5. Starts ORDS and checks: the context path answers; the APEX sign-in page
   through a friendly URL answers 200 (`/ords/` alone answers with a
   redirect even when APEX is broken); `APEX_PUBLIC_ROUTER` is still a
   REST-enabled schema and a proxy client of `ORDS_PUBLIC_USER`
   ([apex_architecture.md §2a](../80-FMW-Architecture/apex_architecture.md#2a-apex-database-accounts-in-262--what-changed)).

Before the run, by hand: a database backup or a restore point of the PDB, and
an export of the REST definitions
([ords_rest_interface.md §2](../80-FMW-Architecture/ords_rest_interface.md#2-where-the-metadata-lives)).
Way back: `06-patch-ords.sh --rollback --apply` links back to the newest
version **older** than the linked one and starts ORDS. It refuses when the
repository was already upgraded; then only the database backup helps.

After the start (since 2026-12-09) it also checks that ORDS listens on the
loopback only and reads back the settings with risk (section 5.5) – a new
release can change a default; a difference is a WARN, the script does not set
the switches again. It does not export the REST definitions. Before the
upgrade it checks that `JDK_HOME` is an Oracle JDK 17+.

Run with the changes of 2026-12-08 on the test host: ORDS 26.3.1 -> 26.3.2
(complete `--apply`, no FAIL). Never run: `--rollback` and the branch of a
failed `install --db-only`.

**`03-patch-apex.sh` (APEX patch set bundle):** stops ORDS, runs `catpatch.sql`
(it ends with `ORA-20001: Stop further processing ... can be ignored` – not an
error, the script reads the result from `APEX_PATCHES`), compares the APEXlang
version of the patch with the compiler in the linked `ords.war`, counts invalid
objects (fix: `exec utl_recomp.recomp_serial('<APEX schema>')` as SYS), copies
the images per patch level and switches the link, compares `gApexVersion` of
`apex_version.js` with the patch level
([apex_architecture.md §5c](../80-FMW-Architecture/apex_architecture.md#5c-from-outside-entry-paths-and-the-apex-version)),
starts ORDS and asks for the APEX sign-in page (200). Way back for the images:
link back; the database part of a patch has no way back but the database
backup. Whether the language packs need a reload after a patch is **open**.

**Re-release under the same number (since 2026-12-16):** Oracle replaced the
bundle 40040466 on 2026-11-23 under the same number and file name
(PATCH_VERSION 1 = 26.2.1, PATCH_VERSION 2 = 26.2.2). `03-` therefore reads
the PATCH_VERSION from `<nr>/README.txt` of the ZIP and compares it with the
highest `PATCH_VERSION` of the number in `APEX_PATCHES` – equal or higher =
"already installed", lower = `catpatch.sql` runs again. From PATCH_VERSION 2
on the directories carry the version (`APEX_<ver>_patch_<nr>_v<n>`,
`/srv/apex/APEX_<ver>_p<nr>_v<n>`), so the link back to the images of the
previous version stays possible. `APEX_PATCHES.INSTALLED_ON` is a VARCHAR2 and
`PATCH_VERSION` only a counter (the version is `IMAGES_VERSION`) – both read
wrongly before 2026-12-16. Rule for every cycle: compare "Last Updated" of the
MOS page with the download date; same number ≠ same content.

The same by hand, from the customer upgrade, generic:

1. **ORDS:**
   - unpack the new zip into `ords-<new>`;
   - `systemctl stop ords@ords_1`;
   - `ln -sfn ../ords-<new> ords_1/ords`;
   - `ords --config … install`, select the existing pool – this **upgrades** the ORDS repository (customer: 23.3 → 26.3 in 30 s);
   - `config list`, start.
2. **APEX:**
   - ORDS first: ORDS ≥ APEX and the APEXlang compiler of ORDS ≥ APEX ([ords_architecture.md §1a](../80-FMW-Architecture/ords_architecture.md#1a-apexlang--apex-and-ords-are-coupled-since-26x));
   - unpack into `APEX_<new>`;
   - stop ORDS (downtime);
   - room for the second APEX schema: `apex_space_check.sql` (above);
   - `@apexins.sql` with the parameters of the check query (tablespaces, temp, image prefix);
   - **pitfall ORA-02298** (customer run 2026-12, APEX 24.2 -> 26.2.2): orphaned saved Interactive Grid reports stop the re-enable of the IG constraints; `apexins` still ends with the registry `VALID`, the constraints and triggers of the IG tables stay disabled and objects invalid. Find the step (`grep -n 'not ok'` in the spool / `install*.log`), back up and delete the orphaned rows, enable the constraints, `utl_recomp.recomp_serial`. `02-` warns about disabled constraints before and after the run. Procedure: [customer blueprint, Windows step 03](../70-Customer-Projects/FormsReports12_patch_cspu_2026-11/windows/03-ords_apex_update_windows.md);
   - after an upgrade from a release before 26.2: lock `APEX_LISTENER`;
   - language packs again;
   - recompile: `apexins.sql` can leave objects of **application schemas** invalid (customer run 2026-12-14: 32 instead of 0). Compare `dba_objects` per owner with the state before (`apex_db_status.sql` before / after, above), `exec sys.utl_recomp.recomp_serial('<SCHEMA>')`;
   - **network ACL and mail:** the rights belong to the schema name. `apexins.sql` copies host and wallet ACLs to the new schema (log section "Upgrading Host ACL", each line ends with `done`). Check with `apex_acl_mail_check.sql`, test as SYS with `apex_instance_admin.validate_email_config`, it sends no mail. Do it before the old schema is dropped ([tools/sql](../70-Customer-Projects/tools/sql/README.md#what-to-look-at));
   - read only the newest `install*.log`: an unpacked directory copied from another host brings the log of that host;
   - copy the images to `/srv/apex/APEX_<new>`, `ln -sfn` `/srv/apex/apex_1`;
   - start, check `/i/apex_version.txt`.
3. **Clean-up only after acceptance:**
   - drop the old `APEX_2x0x00` schema (check `dba_registry` first) with `drop user ... cascade` – **never** `apxremov.sql` of the old release, it also removes objects the new release shares (`FLOWS_FILES`, SYS packages) – [apex_architecture.md §5b](../80-FMW-Architecture/apex_architecture.md#5b-apex-objects-outside-the-apex-schema--removal-and-export--import);
   - remove the old ORDS / APEX directories;
   - check for invalid objects;
   - drop the restore point of the window (DBA): a guaranteed restore point holds flashback logs in the FRA until it is full (`select name from v$restore_point;`, `drop restore point <name>;`).
4. **Rollback before the clean-up:** switch the links back – but only as long as the database part was not upgraded (`apexins.sql` / ORDS repository are one-way – a database backup is needed before).

**The second version on the same host** (one ORDS per database, section 1)
– seen live at a customer 2026-12-02: two PDBs behind one web tier, one
staying on APEX 24.2 (`/i/`), the other upgraded to APEX 26.2.2 with ORDS
26.3.2 (own prefix). Each side is upgraded and patched on its own; per pair
only ORDS ≥ APEX must hold.

- **Pitfall – the image prefix of the other version:** `@apexins.sql … /i/`
  is easily copied from an example. In the second database the APEX pages
  then load the images of the **other** APEX release (wrong CSS / JS, broken
  pages). Use the prefix of this instance (`/i_2/` here; any name works as
  long as database and web tier match).
- **Fix without a reinstall** (as SYS in the PDB of that instance):

  ```sql
  begin
    apex_instance_admin.set_parameter('IMAGE_PREFIX', '/i_2/');
    commit;
  end;
  /

  select apex_instance_admin.get_parameter('IMAGE_PREFIX') from dual;
  ```

  The alternative `reset_image_prefix.sql` still exists in 26.2, in the
  **`utilities/`** directory of the APEX zip (not next to `apexins.sql`); it
  calls the same parameter, re-creates the APEX global and purges the page
  cache. After the API call restart that ORDS instance (page cache) and
  reload in the browser; the network tab must show `/i_2/…` without 404.
- Check per database before every APEX upgrade or patch which prefix it
  uses, and never copy images into the directory of the other instance.

---

## 7. Operations and pitfalls

| Topic | Note |
|---|---|
| Log rotation | ORDS rotates its own server log (`logging.properties` handler, 5 × 10 MB); the access log is **one file per day** (`ords_<yyyy_mm_dd>.log`) – old days are removed by `03-Logs/cleanLogFiles.sh --component ords --apply` (older than `LOG_RETAIN_DAYS`, 14) and compressed by [`archive_logs.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/03-Logs/archive_logs.sh). The systemd stdout / stderr files (owner root) need a small logrotate rule (`copytruncate`, weekly) – they normally stay almost empty |
| Logs | `03-Logs/` group `ords` (since 2026-10-29): [`get_all_logs.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/03-Logs/get_all_logs.sh) / [`grep_logs.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/03-Logs/grep_logs.sh) / `tail_logs.sh --component ords` |
| HTTP 502 | ORDS not running or not on `127.0.0.1:8081` – `journalctl -u ords@ords_1` |
| ORDS does not start | wrong `JAVA_HOME`, DB listener not reachable, wrong `--config` path, foreign files in `config/` |
| `OutOfMemoryError` | raise `-Xmx` in the unit |
| Locked / expired users | `ORDS_PUBLIC_USER`, `APEX_REST_PUBLIC_USER`, `APEX_PUBLIC_ROUTER`, `APEX_PUBLIC_USER` – profile `APEX_USER` (no expiry / lock-out) by `01-` / `02-` / `04-`; check: [`01-prepare-database.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/12-APEX-Ords/01-prepare-database.sh) (without the profile `APEX_REST_PUBLIC_USER` expired after 180 days) |
| `ORA-00020` / `ORA-00018` | `processes` / `sessions` too small for the pools |
| REST definitions lost | never `DELETE` in `ORDS_METADATA` by hand (`ON DELETE CASCADE` – whole interfaces vanish at once); export existing REST interfaces before every change and before every ORDS upgrade – [ords_rest_interface.md §2](../80-FMW-Architecture/ords_rest_interface.md#2-where-the-metadata-lives) |
| REST Workshop gone | APEX 26.2 removed it; REST modules are maintained with the PL/SQL API, SQLcl or SQL Developer Web – [ords_rest_interface.md §3.1](../80-FMW-Architecture/ords_rest_interface.md#31-apex-262-the-rest-workshop-is-gone) |
| Builder fails, `f?p` works | seen 2026-12-08 after the APEX 26.2.x patch: ORA-00604 / ORA-00942 in the ORDS handler lookup, the Builder works with trace on; `alter system flush shared_pool` fixed it, the cause is **not proven** ([apex_architecture.md §2a](../80-FMW-Architecture/apex_architecture.md#2a-apex-database-accounts-in-262--what-changed)) |
| APEX does not move with Data Pump | a schema export does not take the APEX objects – [apex_architecture.md §5b](../80-FMW-Architecture/apex_architecture.md#why-apex-does-not-move-with-a-data-pump-schema-export) |
| Path `/ords/_/` from outside | ORDS itself (landing page, REST-enabled SQL, Instance API) – switch `ORDS_N_INTERNAL_PATHS` (section 5.7), [nginx_as_secure_proxy.md](../80-FMW-Architecture/nginx_as_secure_proxy.md) |
| APEX jobs | `dba_scheduler_jobs` of the APEX schema (mail queue) running? |
| Scripted `apxchpwd.sql` / `apex_rest_config.sql` | their `ACCEPT … HIDE` reads **nothing** from stdin without a TTY: the password arrives empty (`ORA-20001: Invalid password`), the input line then runs as a command and is **echoed in `SP2-0734`** / `Enter value for 2:` – password in the spool. [`02-install-apex.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/12-APEX-Ords/02-install-apex.sh) therefore calls `create_or_update_admin_user` directly (bind variable, as `apxchpwd` does), sets the REST password again with `ALTER USER` and never spools these steps (live 2026-10-23). Empty stdin lines for "take the default" are skipped as well |
| Broken images | `/srv/apex/apex_1` link and `IMAGE_PREFIX` match? Nginx can read `/srv/apex`? |

---

## 8. Fit with this library

| Area | What applies |
|---|---|
| Loopback / clone | ORDS on `127.0.0.1`; host-specific: `security.externalSessionTrustedOrigins`, Nginx `server_name` – to add to [`02-Checks/clone_check.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/02-Checks/clone_check.sh) |
| Backup | `ords_N/config` (incl. `cwallet.sso`) – [`07-Maintenance/backup_config.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/07-Maintenance/backup_config.sh) category `ords` (since 2026-10-29, set mode 600, outside the config directory); restore with `restore_config.sh --category ords --apply`, then restart `ords@ords_<n>` |
| Patching | APEX + ORDS + SQLcl as **one set** (APEXlang compiler in ORDS): [`03-patch-apex.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/12-APEX-Ords/03-patch-apex.sh), [`06-patch-ords.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/12-APEX-Ords/06-patch-ords.sh), [`00-Setup/install_db_client_tools.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/00-Setup/install_db_client_tools.sh); cycle in [`09-Install/docs/00-patch-references.md`](../09-Install/docs/00-patch-references.md) |
| Certificates | Nginx certificate already covered by [`10-Monitoring/cert_expiry_check.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/10-Monitoring/cert_expiry_check.sh) |
| Java | `JDK_HOME` – the JDK upgrade of `80-` needs an ORDS restart too (`systemctl restart ords@ords_1`) |
| DB accounts | profile `APEX_USER` ([`apex_user_profile.sql`](https://github.com/gpipperr/IHateWeblogic/blob/main/12-APEX-Ords/apex_user_profile.sql)) – like `RCU_USER` for the FMW schemas |
| Java | Oracle JDK at `JDK_HOME`, checked by `04-` / `06-` (rule 7) |
| Web tier | one file per product in `/etc/nginx/oracle-wls.d/`, addresses only in `/etc/nginx/ihw.d/*.inc` (`09-Install/04-root_nginx.sh`) – [nginx_as_secure_proxy.md §5](../80-FMW-Architecture/nginx_as_secure_proxy.md#5-the-configuration) |
| Background | [ords_architecture.md](../80-FMW-Architecture/ords_architecture.md) (Jetty, APEXlang, features + risks, REST / OAuth2), [apex_architecture.md](../80-FMW-Architecture/apex_architecture.md) (accounts, f?p to SQL, removal, entry paths), [ords_rest_interface.md](../80-FMW-Architecture/ords_rest_interface.md) (REST metadata, export, SQL Developer Web), [ords_monitoring.md](../80-FMW-Architecture/ords_monitoring.md) (Instance API) |

---

## 9. Open items

Done (details in [CHANGELOG.md](../CHANGELOG.md) and `git log`): first installation
2026-10-23, patch runs 2026-11-18 / 2026-12-08, `startStop.sh` with ORDS,
`backup_config.sh` category `ords`, `X-Forwarded-For $remote_addr` in the
Nginx template. Still open:

- [ ] `06-patch-ords.sh`: `--rollback` and the branch of a failed
  `install --db-only` never ran.
- [ ] **Checks of 2026-12-09** (review of the scripts against the architecture
  pages; dry runs of `01-` … `06-` on the test host 2026-12-09 without WARN /
  FAIL): the new `--apply` paths run with the next APEX / ORDS patch; SQL that
  finds orphaned Interactive Grid report rows before an upgrade (ORA-02298,
  section 6) as a pre-check in `02-`; `SESSIONS_PER_USER` of the profile vs.
  `APEX_PUBLIC_ROUTER`.
- [ ] Test `ORDS_1_INTERNAL_PATHS=true` with APEX Builder and an application
  (steps in the root TODO).
- [ ] [`clone_check.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/02-Checks/clone_check.sh) and [`cve_inventory.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/10-Monitoring/cve_inventory.sh) do not know
  ORDS and APEX yet (host-specific ORDS settings; versions of APEX / ORDS /
  SQLcl / Instant Client).
- [ ] The `fmw_ctl.sh` of the autostart does not know ORDS (own systemd unit,
  started at boot anyway; `startStop.sh start-all` / `stop-all` include it).
- [ ] **`07-check-ords-apex-security.sh`** (read-only check, later
  `--apply` for the safe fixes) – security of what the **applications**
  bring into the APEX / ORDS instance, run after every app installation and
  regularly. Found live 2026-10-23 with workspace `GPI` / schema `GPIDEV`
  ([ords_architecture.md §6.1](../80-FMW-Architecture/ords_architecture.md#61-apex-workspaces-rest-enable-their-schema--with-an-open-catalog)):
  - REST-enabled schemas with **`auto_rest_auth` off** – metadata / OpenAPI
    catalog open without login (`/ords/<alias>/metadata-catalog/`, HTTP
    200); fix: `ords.enable_schema(p_enabled => true, p_schema => '<SCHEMA>',
    p_url_mapping_type => 'BASE_PATH', p_url_mapping_pattern => '<alias>',
    p_auto_rest_auth => true)`;
  - workspace / parsing schemas with profile `DEFAULT` (password expiry) –
    fix: profile `APEX_USER` ([`apex_user_profile.sql`](https://github.com/gpipperr/IHateWeblogic/blob/main/12-APEX-Ords/apex_user_profile.sql));
  - workspace tablespaces `APEX_<number>` created by APEX with maxsize
    100 MB – fill level / maxsize;
  - REST modules without a privilege (public), AutoREST-enabled objects,
    proxy rights of `ORDS_PUBLIC_USER` to schemas without REST modules;
  - instance settings: risky ORDS features on (SDW, REST-enabled SQL, DB
    API, GraphQL), `requestValidationFunction`, `standalone.binds`,
    `httpsHeaderCheck` – the values [`04-install-ords.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/12-APEX-Ords/04-install-ords.sh) sets, drift check;
  - APEX instance: e.g. `ADMIN` account, workspace provisioning, HTTPS-only
    / session settings (`apex_instance_admin` parameters) – to collect.

---

## 10. Sources

All checked 2026-10-23 (HTTP 200, title matches):

- Gunther Pipperr – Oracle APEX 26.1 with ORDS 26.1 Standalone and NGINX on
  Oracle Linux 9 –
  <https://pipperr.de/dokuwiki/doku.php?id=prog:oracle_apex_26_1_ords_standalone_nginx_ol9>
- Oracle APEX – Downloads (APEX 26.2, release date, supported databases) –
  <https://www.oracle.com/tools/downloads/apex-downloads.html>
- Oracle REST Data Services Download –
  <https://www.oracle.com/database/sqldeveloper/technologies/db-actions/download/>
- ORDS Changelog – <https://www.oracle.com/tools/ords/ords-changelog.html>
- Oracle REST Data Services documentation (releases) –
  <https://docs.oracle.com/en/database/oracle/oracle-rest-data-services/>
- Customer upgrade ORDS 23 → 26.3 / APEX 23 → 26.2, October 2026
  (anonymised; not in the repository).
