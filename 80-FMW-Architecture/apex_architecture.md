---
title: "Oracle APEX and ORDS – How a Request Reaches the Database"
description: "How Oracle APEX 26.2 works beside a Forms & Reports domain: request path through Nginx and ORDS, the APEX database accounts, SQL in the parsing schema."
---

# Oracle APEX and ORDS – How a Request Reaches the Database

An APEX page is PL/SQL in the database. Everything in front of it only
carries the request there: Nginx takes the TLS connection, ORDS (Oracle REST
Data Services, a Java web server) turns the URL into a database call. This
page shows that path beside a Forms / Reports domain:
- which parts take part in a request;
- the APEX database accounts of 26.2;
- how an APEX page call becomes SQL in the application schema, and which
  APEX objects live in SYS (removal, export / import).

ORDS itself is described in [ords_architecture.md](ords_architecture.md):
Jetty, Java base, APEXlang compiler, the two configuration levels, the proxy
right, features and their risks, REST / OAuth2 / APEX session. This page keeps
only the key ORDS facts.

The installation is in [12-APEX-Ords/README.md](../12-APEX-Ords/README.md).

Markers: **documented** (source in section 9), **confirmed (live)** (test
host or customer, date given), **assumption** (not proven yet), **open** (not
known, with what closes it). The table of all markers is in
[README.md](README.md). APEX 26.2 and ORDS 26.3 run on the test host since
2026-10-23, installed with the scripts `12-APEX-Ords/01-` to `05-` into a PDB
(pluggable database) on database 19.30. Request path, proxy rights and
sections 5a / 5b are checked there.

---

## 1. The parts

![apex-parts](diagrams/apex-parts.svg?v=5b2f0e13)
<sub>Source: [diagrams/apex-parts.prompt](https://github.com/gpipperr/IHateWeblogic/blob/main/80-FMW-Architecture/diagrams/apex-parts.prompt) · [D2](https://github.com/gpipperr/IHateWeblogic/blob/main/80-FMW-Architecture/diagrams/apex-parts.d2)</sub>

<details markdown="block"><summary>ASCII version</summary>

```ascii?name=apex-parts
 browser                                        script / other system
   |  HTTPS  /ords/r/<app>/...                    |  HTTPS  /ords/<schema>/<module>/...
   v                                              v
 +------------------------- Nginx (TLS, one host name) -------------------------+
 |  /i/  -> alias /srv/apex/apex_1/  (static images, no ORDS)                         |
 |  /ords/ -> 127.0.0.1:8081     X-Forwarded-For = $remote_addr (overwritten)     |
 +-------------------------------------|-----------------------------------------+
                                       v
 +---------------- ORDS 26.x standalone (Jetty 12, java at JDK_HOME) ----------------+
 |  config dir  ords_1/config/   databases/<pool>/pool.xml + wallet,                 |
 |                               global/settings.xml, credentials, logging           |
 |  JDBC pool (UCP) - connects as ORDS_PUBLIC_USER (runtime user)                    |
 +-----------|------------------------------------------------|----------------------+
             | proxy: ORDS_PUBLIC_USER[APEX_PUBLIC_USER]       | proxy: ORDS_PUBLIC_USER[<SCHEMA>]
             v                                                v
 +--------------------------------- database (PDB) ----------------------------------+
 |  APEX_PUBLIC_USER -> APEX engine (schema APEX_260200, FLOWS_FILES):                |
 |                     wwv_flow.show/accept, the app's PL/SQL, session state          |
 |  <SCHEMA> (REST-enabled) -> handler PL/SQL / SQL of the REST module                |
 |  ORDS_METADATA  - REST modules/templates/handlers, privileges, roles, OAuth        |
 |                   clients, schema aliases (the "ORDS repository")                  |
 +------------------------------------------------------------------------------------+
```

</details>

| Part | Role |
|---|---|
| Nginx | TLS, one host name, serves the APEX images directly (`/i/` -> `/srv/apex/apex_1`), proxies `/ords/` |
| ORDS (standalone) | Java web server (embedded Jetty 12); maps the URL to a pool and to an APEX page or a REST handler, runs the database call, streams the answer. **Since 26.x it also carries the APEXlang compiler of APEX**, so ORDS ≥ APEX is a hard rule ([ords_architecture.md §1a](ords_architecture.md)) |
| `ORDS_PUBLIC_USER` | **runtime / pool user**: the only user ORDS logs in with; owns nothing |
| `APEX_PUBLIC_USER` | **PL/SQL gateway user** of APEX. ORDS switches to it for APEX pages with the proxy right (one database user may open a session as another one, [ords_architecture.md §5](ords_architecture.md#5-the-proxy-right--how-one-pool-serves-many-schemas)). 26.2 creates it **without authentication**: it is reached only through the proxy right and needs no password (section 2a) |
| `APEX_PUBLIC_ROUTER` | **new in 26.x**: minimally privileged account an ORDS REST module uses to resolve APEX **friendly URLs** (`/ords/r/<workspace>/<app>/<page>`). The `r` in that URL is the REST alias of this account; details in section 2a |
| `APEX_260200` | APEX engine and metadata of release 26.2. One schema per release: an upgrade creates a new one, the old one is dropped later. Rights that belong to the schema **name** have to move with it: `apexins.sql` copies the network ACLs for hosts and wallets (**confirmed (live)** 2026-12-14, [checks](../70-Customer-Projects/tools/sql/README.md#what-to-look-at)) |
| `FLOWS_FILES` | uploaded files of APEX |
| `APEX_REST_PUBLIC_USER` | created by `apex_rest_config.sql`. Serves the **static files** of workspaces / applications / plug-ins / themes through an APEX RESTful module; still required after a new 26.2 installation (`APEX_LISTENER` no longer exists, section 2a) |
| `ORDS_METADATA` | the ORDS repository: REST definitions, security, OAuth clients (created / upgraded by `ords install`) |
| REST-enabled schema | the owner of the data a REST module works on (`ords.enable_schema`) |

---

## 2. ORDS – the key facts (details: [ords_architecture.md](ords_architecture.md))

- **Two configuration levels:** files on the ORDS host (`ords_N/config/`: pool, wallet, settings) and the repository `ORDS_METADATA` in the PDB (REST modules, privileges, OAuth clients), see [§3](ords_architecture.md#3-two-levels-of-configuration--files-and-database).
- **Never `DELETE` in `ORDS_METADATA` by hand.** 54 of its 56 foreign keys are `ON DELETE CASCADE` (**confirmed (live)**, test host), so one deleted row takes the rows below it along. Export the REST interfaces before every change and every ORDS upgrade.
- **One pool user, many schemas:** ORDS logs in only as `ORDS_PUBLIC_USER` and switches per request with the **proxy right** into `APEX_PUBLIC_USER` (APEX) or a REST-enabled schema, see [§5](ords_architecture.md#5-the-proxy-right--how-one-pool-serves-many-schemas).
- **APEX metadata is not in `ORDS_METADATA`:** applications, workspaces and session state live in `APEX_260200`; only the REST services of APEX workspaces are stored in `ORDS_METADATA`.
- **APEXlang:** the compiler is inside `ords.war`, so APEX, ORDS and SQLcl are patched as one set ([§1a](ords_architecture.md#1a-apexlang--apex-and-ords-are-coupled-since-26x)).

---

## 2a. APEX database accounts in 26.2 – what changed

Checked 2026-10-23 against the APEX 26.2 installation guide ("About APEX
Database Accounts", "Configuring the APEX_PUBLIC_USER Account",
"Configuring Oracle REST Data Services") and the scripts in `apex_26.2.zip`
(**documented**):

| Account | Older releases / old guides | APEX 26.2 |
|---|---|---|
| `APEX_PUBLIC_USER` | password set and account unlocked after the installation; ORDS connected **as** this user | "created with **no authentication** in a new installation"; a password is needed only if ORDS is configured to connect as `APEX_PUBLIC_USER` instead of `ORDS_PUBLIC_USER` |
| `APEX_LISTENER` | created by `apex_rest_config.sql` (password prompt) | **gone**: not in the 26.2 account list; `apex_rest_config_core.sql` takes only a prefix and **one** password |
| `APEX_REST_PUBLIC_USER` | created by `apex_rest_config.sql` | still created by `apex_rest_config.sql`, **required after a new installation**: static files of workspaces, applications, plug-ins and themes are served by a RESTful module of APEX |
| `APEX_PUBLIC_ROUTER` | did not exist | **new**: resolves friendly URLs for an ORDS REST module; "on highly active systems may reach the maximum number of sessions allowed" (sessions per user / profile) |
| `APEX_260200`, `FLOWS_FILES` | release schema, files | unchanged (one schema per release; `FLOWS_FILES` always locked) |

Consequences for this library ([`12-APEX-Ords/02-install-apex.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/12-APEX-Ords/02-install-apex.sh)):
- **No password and no unlock for `APEX_PUBLIC_USER`.** Our ORDS uses `ORDS_PUBLIC_USER` + proxy right ([ords_architecture.md §5](ords_architecture.md#5-the-proxy-right--how-one-pool-serves-many-schemas)). A gateway account without a password cannot be used for a direct login. That is a smaller attack surface than the old "unlock with password".
- One password less: only `APEX_REST_PUBLIC_USER` (random, `apex_sec.conf.des3`).
- `APEX_PUBLIC_ROUTER` gets the profile `APEX_USER` like the other runtime accounts. It has no password either (`authentication_type = NONE`) and is reached through the proxy right of `ORDS_PUBLIC_USER` (**confirmed (live)** 2026-12-08, test host; details below).
- Old guides and scripts that unlock `APEX_PUBLIC_USER` or expect `APEX_LISTENER` are outdated for 26.2.
- **ORDS setting recommended by the 26.2 guide:** `security.requestValidationFunction = ords_util.authorize_plsql_gateway`. With it only procedures allowed for the PL/SQL gateway can be called through `/ords/` (`12-APEX-Ords/README.md` §5.5).

### What is known about `APEX_PUBLIC_ROUTER`, and what is not

A friendly URL is a REST call. `/ords/r/...` does not go through the PL/SQL
gateway user: `r` is the alias of the REST-enabled schema `APEX_PUBLIC_ROUTER`,
and one REST module of that schema takes every path below it.

Measured on the test host on 2026-12-08 (APEX 26.2 with patch 40040466, as
SYS in the PDB, after calls through friendly URLs; all **confirmed (live)**):

| What | Result | Source |
|---|---|---|
| Account | `OPEN`, `authentication_type = NONE`, profile `APEX_USER` | `dba_users` |
| How ORDS reaches it | `ORDS_PUBLIC_USER` holds the proxy right for the client `APEX_PUBLIC_ROUTER` | `proxy_users` |
| REST schema | `APEX_PUBLIC_ROUTER`, alias (pattern) `r`, status `ENABLED` | `ords_metadata.dba_ords_schemas` |
| REST module | `apex-friendly-url`, prefix `/`, template `:firstsegment/:path*`, method `GET`, source type `plsql/block` | `dba_ords_modules` / `_templates` / `_handlers` |
| SQL parsed as this account | `owa.init_cgi_env(...)` + `htp.init`, then `APEX_260200.wwv_flow.route_friendly_url(p_first_segment => ...)`, 37 executions each; also `wpg_docload.get_download_blob` and the privilege lookups of ORDS | `v$sql`, `parsing_schema_name` |

How ORDS takes the URL `/ords/r/gpi/ihateweblogic/home` apart (workspace
`GPI` of the test host):

| Part of the URL | Meaning | Where it is defined |
|---|---|---|
| `/ords` | context path of ORDS | ORDS configuration |
| `/r` | alias of the REST-enabled schema `APEX_PUBLIC_ROUTER` | `dba_ords_schemas.pattern` |
| `/` | prefix of the module `apex-friendly-url` | `dba_ords_modules.uri_prefix` |
| `gpi` | `:firstsegment`, here the path prefix of the workspace | template `:firstsegment/:path*` |
| `ihateweblogic/home` | `:path*`, everything behind it with any number of segments | the same template |

The handler of the module is this PL/SQL block (`dba_ords_handlers.source`,
**confirmed (live)** 2026-12-08):

```sql
begin
    APEX_260200.wwv_flow.route_friendly_url(
        p_first_segment => :firstsegment,
        p_path          => :path);
end;
```

The template knows neither an application nor a page. That `ihateweblogic`
is the alias of the application and `home` the alias of the page is decided
inside `route_friendly_url`. Its body is wrapped, so what it does there
(look up workspace, application and page, then render or redirect) is an
**assumption**.

No ORDS privilege is attached to the module: the join of
`dba_ords_privilege_modules` and `dba_ords_privileges` returns no row for
`apex-friendly-url` (**confirmed (live)** 2026-12-08). A privilege that
protects by URL pattern (`dba_ords_privilege_mappings`) was not checked,
that part is **open**. Without a privilege ORDS lets every request for
`/ords/r/...` through, which it has to: the sign-in page of an application is
behind this module. Who may see a page is decided by APEX (session cookie,
authentication scheme of the application), as it is behind `f?p=`.

The module cannot be read out as an OpenAPI (Swagger) document. Asked
without a login at the local ORDS of the test host (**confirmed (live)**
2026-12-08):

| Call | Answer | Who answers |
|---|---|---|
| `/ords/r/open-api-catalog/` | 404, JSON "Not Found" | ORDS |
| `/ords/r/metadata-catalog/` | 404, JSON "Not Found" | ORDS |
| `/ords/r/open-api-catalog/apex-friendly-url/` | 404, HTML "Sorry, this page isn't available" | APEX |
| `/ords/r/metadata-catalog/gpi/item` | 404, the same HTML page | APEX |

ORDS gives out no catalog for the schema `r`. A longer path is already taken
by the friendly-URL handler, with `open-api-catalog` as `:firstsegment`, and
APEX finds no workspace of that name. **Open:** why ORDS has no catalog for
this schema (a setting of the schema, or the missing login), and whether the
catalog of another REST-enabled schema answers on the same host. Closes with
the same two calls for such a schema. There would be little to read anyway:
the module has one handler, and which workspaces, applications and pages
exist is in the APEX metadata, not in ORDS.

The install scripts of the APEX 26.2 zip say how the account gets there
(**confirmed (code)**, read 2026-12-08):
- `coreins.sql` creates the user and gives it the same grants as
  `APEX_PUBLIC_USER`: `create session` and execute rights on a few SYS
  packages that ORDS needs to read the `htp` buffer.
- The REST enabling is not part of the APEX installation itself. It happens
  in `core/validate_apex.sql`, step "Post-ORDS updates", through
  `sys.wwv_util_APEX_260200.post_ords_upgrade`. That step can only work when
  `ORDS_METADATA` already exists in the PDB.
- `apxremov2.sql` removes these REST definitions again
  (`ords_admin.drop_rest_for_schema`).

What this corrects and what stays open:
- On 2026-10-23, right after `ords install`, `proxy_users` on the same host
  had **no** row for `APEX_PUBLIC_ROUTER`, and this page said so. Today the
  row is there. **Open:** which step added it between the two dates (the
  post-ORDS step of a later `validate_apex` run, the APEX patch, or an ORDS
  upgrade). Closes with a fresh installation and `proxy_users` after each
  step.
- On 2026-10-23 `v$sql` showed `wwv_flow.resolve_friendly_url` parsed as
  `APEX_PUBLIC_USER`. On 2026-12-08 no statement with that name was in the
  shared pool; the friendly URL ran as `APEX_PUBLIC_ROUTER` with
  `route_friendly_url`. **Open:** whether the page itself is then rendered in
  the same session or handed over to `APEX_PUBLIC_USER`. Closes with one page
  call and `v$sql` filtered on both accounts right after it.
- The proxy session itself was not looked at (`v$session` of 19c has no
  column for it). **Open**, closes with `v$session_connect_info` for a
  session of the account.
- Pool sessions of this account are visible in `v$session` with the program
  "Oracle REST Data Services" (**confirmed (live)** 2026-12-08, production
  system of a customer).
- The APEX Builder is opened through a friendly URL, so it depends on this
  module. When ORDS cannot read the handler of the module, the Builder does
  not start while applications called with `f?p=` still answer
  (**assumption** from one customer case of 2026-12-08, cause not proven).

Check on any system, as SYS in the PDB:

```sql
select proxy, client from proxy_users where client = 'APEX_PUBLIC_ROUTER';

select parsing_schema, pattern, status
  from ords_metadata.dba_ords_schemas
 where parsing_schema = 'APEX_PUBLIC_ROUTER';
```

One row each is the expected state. No row in the second query means the
post-ORDS step did not run: friendly URLs then cannot work.

---

## 2b. ORDS password handling – the pool wallet can be read back

ORDS logs in with exactly one password, the one of the pool user
`ORDS_PUBLIC_USER`. It lives in the configuration directory of the instance:

```
<config>/databases/<pool>/wallet/cwallet.sso     auto-login wallet, password of ORDS_PUBLIC_USER
```

**The wallet protects nothing by itself.** `cwallet.sso` is an
**auto-login** wallet, the same format as the wallet of the Secure External
Password Store behind `sqlplus /@alias`. It is not encrypted with a password,
only obfuscated: it has to open without any input, otherwise ORDS could not
start after a reboot. Whoever can read the file can use it. ORDS even prints
the password in clear text:

```bash
ords --config <config> config get --secret db.password
```

`ords config get --help` (ORDS 26.3.1, test host 2026-12-02): "Sensitive
values will be replaced with: ******", and for `--secret`: "Force the plain
text of sensitive values to be shown" (**documented** by the CLI help; the
call was deliberately not run). The command needs nothing but read access to
the configuration directory. No database login, no ORDS admin user.

**Why that password matters:** `ORDS_PUBLIC_USER` holds the proxy right into
`APEX_PUBLIC_USER` and into **every REST-enabled schema**
([ords_architecture.md §5](ords_architecture.md#5-the-proxy-right--how-one-pool-serves-many-schemas)).
With the password, any Oracle client on any host that reaches the listener
can open such a session with `sqlplus "ORDS_PUBLIC_USER[HR]/<pw>@<db>"`. It
has all privileges of that schema, past ORDS, past Nginx and past every REST
privilege.

This is not a bug of ORDS: every service that starts unattended keeps its
secret readable for its own OS user (WebLogic `boot.properties` +
`SerializedSystemIni.dat`, the Node Manager wallet, this library's `.des3`
files). The protection is the **file permission**, and who can log in to
the application server.

### How to protect it

| Layer | Rule | Check |
|---|---|---|
| Directory | the **configuration directory** is `700`, owner = the OS user ORDS runs as (`oracle` for standalone, `tomcat` in a Tomcat deployment) | Linux: `namei -l <config>/databases/default/wallet/cwallet.sso`: some directory in the path must deny "other" |
| File | the file itself is created `644`. On the test host (**confirmed (live)** 2026-12-02) it is protected **only** by the `700` of `config/` ([`04-install-ords.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/12-APEX-Ords/04-install-ords.sh) sets it). Copying the directory (upgrade, new config next to the old one) keeps that only with `cp -a` and a `700` target | `ls -ld <config>` after every copy |
| Tomcat setups | a config directory created by hand with umask 022 is `755`: **then every local user can read the pool password** (typical for `ords.war` in Tomcat, `-Dconfig.url=...`) | `chown -R tomcat:tomcat <config> && chmod 700 <config>` |
| Windows | the ACL of the config directory (e.g. `C:\srv\ords`) must not grant `BUILTIN\Users` / `Authenticated Users` read; only the service account (Tomcat `LocalService` / NSSM account), administrators and SYSTEM | `icacls <config>` |
| Backups | every copy of the config directory carries the wallet: backup files `600`, outside the config directory ([`backup_config.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/07-Maintenance/backup_config.sh) category `ords` does this) | `ls -l` of the backup place |
| Database | the pool user may log in from the application server only: `tcp.invited_nodes` in the `sqlnet.ora` of the database, a logon trigger or the firewall; watch the logon hosts with Unified Audit | `select userhost, count(*) from unified_audit_trail where dbusername = 'ORDS_PUBLIC_USER' and action_name = 'LOGON' group by userhost;` |
| Blast radius | REST-enable only the schemas that need it, never a highly privileged one. The proxy list is the list of what the password opens | `select client from proxy_users where proxy = 'ORDS_PUBLIC_USER';` |

If the password may have been read (wrong permissions found): set a new one
in the database (`alter user ORDS_PUBLIC_USER identified by ...`) and in the
wallet (`ords --config <config> config --db-pool default secret db.password`,
which asks at the prompt, or `--password-stdin`; never on the command line),
then restart ORDS. Check: `curl -s -o /dev/null -w '%{http_code}\n'
http://127.0.0.1:8081/ords/` answers 200 or 302 again, and the ORDS log shows
no ORA-01017. Way back: there is none for the old password, which is the
point of the change; if ORDS does not connect, set the wallet secret again to
the password given in the database.

A collector / analysis check of these permissions and of the open REST
interfaces is an open item in the
[TODO](https://github.com/gpipperr/IHateWeblogic/blob/main/TODO.md) ("ORDS / APEX security check").

---

## 3. / 4. ORDS configuration directory and proxy right

Moved to [ords_architecture.md](ords_architecture.md) §4 (configuration
directory, `standalone.binds` pitfall) and §5 (proxy right, live
`proxy_users`).

---

## 5. An APEX page request

1. The browser calls Nginx with `/ords/r/<app>/<page>`, Nginx passes the request to ORDS on `127.0.0.1:8081`.
2. ORDS picks the pool (`default`) and takes a connection. For a friendly
   URL it opens the proxy session `APEX_PUBLIC_ROUTER` and runs the handler
   of the REST module `apex-friendly-url`: `owa.init_cgi_env` hands over the
   CGI variables (request method, headers, client address), then
   `wwv_flow.route_friendly_url` takes the path (**confirmed (live)**
   2026-12-08, `v$sql`, section 2a). For the classic `f?p=` URL it opens the
   proxy session `APEX_PUBLIC_USER` (section 5a).
3. The APEX engine (`APEX_260200`) checks the APEX session (cookie +
   `session` in the URL), runs the page process / render PL/SQL of the
   application's parsing schema, writes the HTML via the PL/SQL web toolkit
   (`htp`). ORDS streams it back.
4. CSS / JavaScript come from `/i/`. Nginx serves them from `/srv/apex/apex_1`
   without touching ORDS or the DB. The APEX instance parameter
   `IMAGE_PREFIX` (`/i/`) must match the Nginx location.
5. The client IP the application sees (`owa_util.get_cgi_env('REMOTE_ADDR')`,
   APEX activity log) comes from `X-Forwarded-For`. Nginx must **overwrite**
   it with `$remote_addr`, or the address is wrong and can be forged (customer
   finding, see 12-APEX-Ords §5.7).

---

## 5a. From `f?p=` to SQL in the application schema

The classic URL `https://<host>/ords/f?p=<app>:<page>:<session>` calls a
**procedure named `F`** through the PL/SQL gateway, and `p` is its first
parameter. How the SQL of the application then runs in the application's
**parsing schema**, not in the APEX schema, can be read from the clear-text
package specifications, `dba_dependencies`, `accessible by` clauses and
grants. No unwrapping is needed (**confirmed (live)** 2026-10-23, APEX 26.2):

```
/ords/f?p=100:1:<session>
  -> PUBLIC synonym F -> APEX_260200.F          procedure (body wrapped), EXECUTE to PUBLIC
       parameters P (= "app:page:session:request:debug:..."), P_SEP, C, CS, S,
       TZ, P_LANG, X01 ...; depends on WWV_FLOW, WWV_FLOW_SECURITY, DBMS_SQL
  -> APEX_260200.WWV_FLOW.show / accept         engine entry (spec clear, body wrapped)
  -> APEX_260200.WWV_FLOW_DYNAMIC_EXEC          dynamic SQL / PL/SQL of the application
  -> SYS.WWV_DBMS_SQL_APEX_260200               authid current_user,
       parse_as_user(p_cursor, p_query, p_username, p_use_roles)
       accessible by ONLY: WWV_FLOW_DYNAMIC_EXEC, WWV_FLOW_SESSION_RAS,
                           WWV_FLOW_CODE_EXEC_MLE, WWV_FLOW_DEEPSEC
  -> SYS.DBMS_SYS_SQL.parse_as_user             undocumented, no grant to anybody
  -> statement parsed as the parsing schema     name resolution + privileges of that
                                                schema (workspace <-> schema mapping:
                                                APEX_260200.WWV_FLOW_COMPANY_SCHEMAS)
```

- **Why APEX needs an object in SYS:** `DBMS_SYS_SQL` ("parse as another
  user") has **no grant at all** on the test host: only SYS can call it.
  So `apexins` (the install script `apexins.sql` of APEX) creates a SYS-owned
  wrapper and locks it down with
  `accessible by` to four APEX packages. That wrapper is the one place
  where APEX "switches" into the application schema.
- **One wrapper per release:** the package carries the APEX schema name
  (`WWV_DBMS_SQL_APEX_260200`), so an old and a new release can live side by
  side during an upgrade. Each engine calls its own wrapper.
- The same wrapper also holds `kill_session`, `fetch_credential_info` (web
  credentials) and, on DB 21+, `create_mle_context_as_user` (JavaScript /
  MLE in the parsing schema).
- The bodies of `F`, `WWV_FLOW` and the SYS wrappers are **wrapped**
  (obfuscated by Oracle, not readable). The order of calls *inside* them is
  an **assumption** taken from the dependencies. **Confirmed (live)**
  2026-10-23 with ORDS running (sign-in page, `v$sql`): the gateway calls
  ran as `APEX_PUBLIC_USER` (`owa.init_cgi_env`,
  `wwv_flow.resolve_friendly_url`, `htp` buffer), the engine SQL as
  `APEX_260200` (499 statements). For friendly URLs the measurement of
  2026-12-08 shows the account `APEX_PUBLIC_ROUTER` instead (section 2a).
- **Own application, confirmed (live)** 2026-10-23: workspace `GPI` with
  parsing schema `GPIDEV`, app 100 (`/ords/r/gpi/ihateweblogic/home`). After
  the login, `v$sql` shows the page processes of the app's login page
  parsed **as `GPIDEV`**, for example `begin :P9999_USERNAME :=
  apex_authentication.get_login_username_cookie; ...` and the call of
  `APEX_AUTHENTICATION.LOGIN` with `:P9999_USERNAME` / `:P9999_PASSWORD`
  binds. The application code runs with the name resolution and privileges
  of its parsing schema, the engine around it as `APEX_260200`. That is the
  switch of the chain above.
- **Wrapped code:** the 10g+ wrap format is only encoded and compressed,
  tools exist to decode it. But the Oracle license forbids reverse
  engineering, and decoded Oracle code never belongs into this repository.
  Everything on this page comes from clear specs, the dictionary and the
  install scripts of the zip.

---

## 5b. APEX objects outside the APEX schema – removal and export / import

`apexins` creates objects **outside** `APEX_260200` (**confirmed (live)**
2026-10-23, `dba_objects` / `dba_synonyms` / `dba_users`):

| Object | Owner | Per release? | Purpose |
|---|---|---|---|
| `WWV_DBMS_SQL_APEX_260200` | SYS | **yes** | parse as the application schema (section 5a), kill session, credentials |
| `WWV_UTIL_APEX_260200` | SYS | **yes** | utility functions of the engine |
| `WWV_FLOW_KEY`, `WWV_FLOW_VAL` + library `WWV_FLOW_VAL_LIB`, procedure `VALIDATE_APEX` | SYS | no, **shared** | key handling / validation, registry validation |
| context `APEX$SESSION` | SYS | no, shared | session context of the engine |
| public synonyms `F`, `WWV_FLOW`, `APEX_UTIL`, ... | PUBLIC | point to the current release | URL entry and API names |
| users `FLOWS_FILES`, `APEX_PUBLIC_USER`, `APEX_REST_PUBLIC_USER`, `APEX_PUBLIC_ROUTER`, roles `APEX_ADMINISTRATOR_ROLE` ... | not owned by a schema | no, shared | files, gateway / REST / router accounts |
| proxy right `APEX_REST_PUBLIC_USER` -> `APEX_PUBLIC_USER` | not owned by a schema | does not apply | created by `apex_rest_config.sql` (seen in `proxy_users` before ORDS was installed) |

All APEX users and the SYS objects are **`oracle_maintained = Y`**. They
are created under `_ORACLE_SCRIPT=true`, like Oracle's own schemas.

### Remove a release only with the remove script of the same release

What `apxremov.sql` of the 26.2 zip does (read 2026-10-23, **documented** by
the script itself):

1. `core/scripts/set_appun.sql` contains a **hard-coded** `define APPUN =
   'APEX_260200'`. The remove script of a zip knows only **its own** release
   schema and its own SYS wrappers (`drop package WWV_DBMS_SQL_^APPUN`,
   `WWV_UTIL_^APPUN`). The 26.2 script cannot remove an APEX 24.2 schema: it
   would aim at `APEX_260200`.
2. It switches on `_ORACLE_SCRIPT=true`. That is needed because the objects
   are Oracle-maintained; a plain `DROP USER` by the DBA is not the intended
   way.
3. Besides `drop user APEX_260200 cascade` it cleans what a `DROP USER`
   leaves behind: the public synonyms of the release
   (`wwv_flow_upgrade.drop_public_synonyms`), the release's objects in
   `FLOWS_FILES`, the REST definitions of `APEX_PUBLIC_ROUTER` in
   `ORDS_METADATA` (`ords_admin.drop_rest_for_schema`), the two SYS wrappers
   and the entry in `SYS.KU_NOEXP_TAB`.
4. **Shared objects only when it is the last release:**
   `set_ufrom_and_upgrade.sql` looks for an **older** APEX schema
   (`APEX_xxxxxx < APPUN` that owns `WWV_FLOWS`). When it finds one it sets
   `UPGRADE = 2`, and the shared users, roles, context and `WWV_FLOW_KEY` /
   `WWV_FLOW_VAL` stay (the older release still needs them). When it finds
   none it sets `UPGRADE = 1`, and they are dropped too, **including
   `FLOWS_FILES` with all uploaded files**.

Consequences:
- **Roll back a failed upgrade:** run `apxremov.sql` of the **new** release.
  It removes only the new schema and its wrappers and keeps the shared
  objects for the old release (then point the image link back). Check:
  `select version, schema, status from dba_registry where comp_id = 'APEX';`
  names the old release again.
- **Drop the old schema after a successful upgrade** (`APEX_240200` next to
  `APEX_260200`): its own `apxremov` would find no older schema, set
  `UPGRADE = 1` and drop the shared objects that the **new** release uses.
  Instead take the documented "remove prior installation" steps: `drop user
  APEX_240200 cascade` plus the two SYS packages of **that** release
  (`WWV_DBMS_SQL_APEX_240200`, `WWV_UTIL_APEX_240200`). This is an
  **assumption** from the 26.2 scripts. Check the remove section of the 26.2
  installation guide and the old zip before the first real clean-up. There is
  no way back after the drop except a restore of the PDB, so take a backup or
  a restore point first.
- **Remove APEX completely:** `apxremov.sql` of the installed release, with
  `FLOWS_FILES` / application exports saved first.

### Why APEX does not move with a Data Pump schema export

- `SYS.KU_NOEXP_TAB`, Data Pump's list of schemas **never exported**,
  contains `APEX_260200`, `FLOWS_FILES`, `APEX_PUBLIC_USER`,
  `APEX_REST_PUBLIC_USER`, `APEX_PUBLIC_ROUTER` and every older APEX / FLOWS
  schema name (**confirmed (live)** 2026-10-23). A schema or full export
  silently skips the APEX engine and its metadata.
- Even a forced copy would be incomplete: the SYS wrappers, the shared SYS
  packages, the context and the public synonyms live outside the schema.
- **What works:**
  - the whole PDB (unplug / plug, clone, RMAN): the APEX instance moves
    with everything;
  - a new APEX installation in the target (same release) plus the
    applications / workspaces exported with SQLcl `apex export` and imported
    again. The application schemas themselves move with Data Pump as usual.
- For [clone_golden_image.md](clone_golden_image.md): APEX belongs to the
  database side. It moves with the PDB, never with a schema export.

---

## 5c. From outside: entry paths and the APEX version

Anybody who reaches the web server can read the APEX version, without a
login. All calls below were made on the test host on 2026-12-08
(**confirmed (live)**, APEX 26.2 with patch 40040466, ORDS 26.3).

### Where `/ords/` leads

| Call | Answer | Who answers |
|---|---|---|
| `/ords/` | 302 to `/ords/_/landing` | ORDS |
| `/ords/_/landing` | 200, the landing page of ORDS with its tiles | ORDS |
| `/ords/_/landing/css/style.css`, `/ords/_/jet/...`, `/ords/_/lib/...` | 200, the files of that page | ORDS, from `ords.war` |
| `/ords/_/sql` | 401 | ORDS (REST-enabled SQL, needs a login) |
| `/ords/_/` and `/ords/_/landing/` | 404, JSON "Not Found" | ORDS |
| `/ords/r/_/landing` | 404, the APEX error page | APEX, through the friendly-URL module |
| `/ords/apex` and `/ords/f?p=4550` | 302 to `/ords/r/apex/workspace-sign-in/...` and `/ords/r/apex/workspace/home` | APEX |

So `_` is not a workspace and `landing` is not an application. `/ords/_/...`
is the place of ORDS itself: its landing page, its static files and its own
services. These calls do not go through `APEX_PUBLIC_ROUTER`: the JSON 404
comes from ORDS, and the same path below `/r/` gets the APEX error page
instead. That ORDS reserves `_` for itself in general is an **assumption**
from these calls and from the paths `/<alias>/_/sql` and `/<alias>/_sdw/` in
[ords_rest_interface.md](ords_rest_interface.md); the ORDS guide was not
read for it. The Builder sits behind the workspace path `apex`, which is a
normal friendly URL (section 2a). Which of these paths Nginx should open to
whom: [nginx_as_secure_proxy.md](nginx_as_secure_proxy.md) section 3.

### The version, in three steps

1. Call `/ords/`. It ends at the landing page; the tile for APEX or the
   direct call `/ords/apex` leads to the sign-in page.
2. Read the image prefix from the HTML of the sign-in page. Every style sheet
   and script starts with it, on the test host `/i/`:

   ```bash
   curl -sk -L https://<host>/ords/apex | grep -o 'href="[^"]*Core.min.css' | head -1
   # href="/i/apex_ui/css/Core.min.css
   ```

3. Ask for the version file below that prefix:

   ```bash
   curl -sk https://<host>/i/apex_version.js
   # var gApexVersion = "26.2.1";

   curl -sk https://<host>/i/apex_version.txt
   # Oracle APEX Version:  26.2
   ```

What the three places say on the test host:

| Place | Value | Meaning |
|---|---|---|
| `apex_version.js` | `26.2.1` | release with patch level (the patch is installed) |
| `apex_version.txt` | `26.2` | release only |
| `?v=26.2.1` behind every file of the sign-in page | `26.2.1` | the same value, already in the HTML of step 2 |

A path such as `/i/libraries/apex-utility-css/26.2.5/` is the version of that
library, not of APEX.

For security this means: the patch level of APEX is public as soon as the
sign-in page is. Blocking `apex_version.js` in Nginx does not hide it, the
`?v=` parameter carries the same number. Whether the value of the files
follows a patch depends on the image directory: Nginx serves `/i/` from a
directory of its own (`/srv/apex/apex_1`), so after an APEX patch in the
database the number only changes when the images of the patch are copied too.
A version here that is older than `dba_registry` says the images were
forgotten (**assumption**, not tested with a deliberately old directory).

### Hardening: block `/ords/_/` on addresses that are reachable from outside

The landing page is made for the administrator, not for users. On a public
address it tells a visitor that ORDS runs here and which tools the host
offers (APEX, SQL Developer Web, the REST-enabled SQL service behind
`/ords/_/sql`). Applications do not need it: the sign-in page of APEX on the
test host loads nothing from `/ords/_/`, every file comes from `/i/`
(**confirmed (live)** 2026-12-08, HTML of the sign-in page).

The better way is to close the whole path in Nginx and to answer `/ords/`
itself with the address of the application. Since 2026-12-09 the location
template of this library
([`12-APEX-Ords/templates/nginx-ords.conf.template`](https://github.com/gpipperr/IHateWeblogic/blob/main/12-APEX-Ords/templates/nginx-ords.conf.template))
has the first half as a switch: with `ORDS_N_INTERNAL_PATHS=true`,
`12-APEX-Ords/05-setup-nginx.sh` writes a `location ^~ /ords/_/` with
`include /etc/nginx/ihw.d/allow_internal.inc;` (loopback, private ranges,
admin networks). Default `false`; the access classes and the test with
simulated addresses are on
[nginx_as_secure_proxy.md](nginx_as_secure_proxy.md) §3 / §4.2. The second
half is still a sketch, **not tested**:

```nginx

# the bare context path goes to the application, not to the landing page
location = /ords/ {
    return 302 /ords/r/<workspace>/<application>/;
}
```

- Check from outside: `curl -sk -o /dev/null -w '%{http_code}\n'
  https://<host>/ords/_/landing` answers 403, the application still opens.
  The health check of this library asks ORDS directly on `127.0.0.1:8081`
  and is not touched by the rule.
- Way back: `ORDS_N_INTERNAL_PATHS=false` and `05-setup-nginx.sh --apply`;
  for the redirect, remove the location and `nginx -s reload`.
- **Open:** whether a page of the APEX Builder or of an application loads
  something from `/ords/_/` later (only the sign-in page was looked at).
  Closes with the rule in place on the test host, one walk through Builder
  and application, and a look into the access log for 403.
- **Open:** the ORDS setting `misc.defaultPage` (pool level, default
  `landing`, see [ords_rest_interface.md](ords_rest_interface.md) section
  3.3) names the page `/ords/` leads to. Whether another value takes the
  landing page away or only changes the redirect was not tested.
- The files of the landing page do not come from the APEX image directory
  `/i/`. They are inside `ords.war`, in archives of their own
  (**confirmed (code)**, file list of `ords.war` 26.3.2, 2026-12-08):
  `ords-landing-page` (14 files), `ords-static-shared-libs`
  (184 files, 135 of them JavaScript), `ords-common-ui` (355 files, 246
  JavaScript), `ords-jet-resources`, and for SQL Developer Web
  `ords-sdw-client` (57 MB). That makes ORDS runnable without APEX, and it
  means: script libraries that nobody copied to the web server are served
  below the ORDS context path, in the version that ORDS ships. They are
  patched only with ORDS. **Open:** which URL prefixes serve them when
  `/ords/_/` is closed (SQL Developer Web has paths of its own), and which
  library versions they are. Closes with the file lists of these archives
  and a test call per prefix.
- This closes one path. The services below a schema alias
  (`/ords/<alias>/_/sql`, `/ords/<alias>/_sdw/`) are a different path and are
  switched off in ORDS, see
  [ords_rest_interface.md](ords_rest_interface.md).

---

## 6. REST services through ORDS

REST interfaces as a whole (architecture, `ORDS_METADATA`, maintenance after the REST Workshop was removed in APEX 26.2, security checks): [ords_rest_interface.md](ords_rest_interface.md).

Moved to [ords_architecture.md §7](ords_architecture.md#7-rest-services-and-their-security):
module / template / handler, roles and privileges, OAuth2 client
credentials with `ORDS_SECURITY` (`OAUTH` / `OAUTH_ADMIN` desupported since
ORDS 25.3), and the REST call inside an APEX session
(`apex_session.attach` / `detach`).

---

## 7. Fit with the rest of this library

| Topic | Rule |
|---|---|
| Ports / clone | ORDS on `127.0.0.1` only, Nginx is the one door ([clone_golden_image.md](clone_golden_image.md)) |
| Oracle Net | pool via TNS alias from `TNS_ADMIN`, the same directory as Forms / Reports |
| Java | `JDK_HOME` (Oracle JDK 21; ORDS 26.3 supports 17, 21, 25) |
| Versions | ORDS ≥ APEX **and** the APEXlang compiler in `ords.war` ≥ APEX (APEX 26.2 needs ORDS 26.3.0 + SQLcl 26.3.0); one APEX schema per release (`APEX_260200`); images per version / patch level in `/srv/apex/APEX_<ver>[_p<nr>]` |
| Downloads | [`09-Install/04-oracle_pre_download.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/04-oracle_pre_download.sh) (OTN "latest" ZIPs, APEX patch via getMOSPatch platform `2000P` Generic, **confirmed (live)** 2026-10-23) |
| Database users | `ORDS_PUBLIC_USER`, `APEX_PUBLIC_USER`, `APEX_REST_PUBLIC_USER`, `APEX_PUBLIC_ROUTER` -> profile **`APEX_USER`** (no expiry / lock-out, [`12-APEX-Ords/apex_user_profile.sql`](https://github.com/gpipperr/IHateWeblogic/blob/main/12-APEX-Ords/apex_user_profile.sql), like `RCU_USER` in [rcu_middleware_architecture.md](rcu_middleware_architecture.md) §6.1). `APEX_REST_PUBLIC_USER` would have expired after 180 days (**confirmed (live)**, test host) |
| Scripts | `12-APEX-Ords/01-` prepare DB, `02-` install APEX, `03-` patch APEX, `04-` install ORDS, `05-` Nginx, `06-` patch ORDS |

---

## 8. History (short)

| Year | Step |
|---|---|
| 1990s | Oracle Web Server / Web Application Server with the PL/SQL cartridge, then **mod_plsql** in Oracle HTTP Server: the PL/SQL web toolkit (`htp`, `owa_util`) that APEX still uses |
| 2004 | **HTML DB** 1.5 (internal project "Flows" / "Marvel"), the origin of `FLOWS_FILES` and `wwv_flow` |
| 2006 | renamed **Oracle Application Express** (APEX 2.1); access through mod_plsql or the Embedded PL/SQL Gateway (EPG, 11g) |
| 2010 to 2014 | APEX Listener becomes **ORDS** (history: [ords_architecture.md §10](ords_architecture.md#10-history-short)) |
| 2018 | year-based versions (APEX 18.1) |
| 2026 | APEX 26.x: **APEXlang**, compiled by ORDS / SQLcl, so APEX 26.2 needs ORDS 26.3; friendly-URL account `APEX_PUBLIC_ROUTER`; `APEX_LISTENER` gone |

The history rows are background from the author's experience and Oracle's
release notes (**documented** only where a source of section 9 says so;
the dates before 2018 are an **assumption** to the year).

---

## 9. Sources

All checked 2026-10-23 (HTTP 200, title matches). The statements of
2026-12-08 in section 2a come from the test host, from the install scripts
of the APEX 26.2 zip and from one customer system, not from a new link:

- Oracle APEX Release 26.2, documentation library:
  <https://docs.oracle.com/en/database/oracle/apex/26.2/>
- Oracle APEX 26.2 Installation Guide:
  <https://docs.oracle.com/en/database/oracle/apex/26.2/htmig/>
- APEX 26.2 Installation Guide, About APEX Database Accounts:
  <https://docs.oracle.com/en/database/oracle/apex/26.2/htmig/about-apex-database-accounts.html>
- APEX 26.2 Installation Guide, Downloading and Installing APEX
  (APEX_PUBLIC_USER without authentication, APEX_PUBLIC_ROUTER):
  <https://docs.oracle.com/en/database/oracle/apex/26.2/htmig/downloading-installing-apex.html>
- APEX 26.2 Installation Guide, Configuring Oracle REST Data Services
  (`apex_rest_config.sql` for static files, `requestValidationFunction`):
  <https://docs.oracle.com/en/database/oracle/apex/26.2/htmig/configuring-ords.html>
- Oracle APEX 26.2 Administration Guide:
  <https://docs.oracle.com/en/database/oracle/apex/26.2/aeadm/>
- Oracle REST Data Services 26.3, Get Started:
  <https://docs.oracle.com/en/database/oracle/oracle-rest-data-services/26.3/>
- ORDS 26.3 Installation and Configuration Guide:
  <https://docs.oracle.com/en/database/oracle/oracle-rest-data-services/26.3/ordig/>
- ORDS 26.3 Developer's Guide (REST modules, privileges, OAuth):
  <https://docs.oracle.com/en/database/oracle/oracle-rest-data-services/26.3/orddg/>
- ORDS 21.3, Creating Customer Managed Oracle REST Data Services User (proxy
  grants, `GRANT CONNECT THROUGH`, warning without a gateway user):
  <https://docs.oracle.com/en/database/oracle/oracle-rest-data-services/21.3/aelig/creating-customer-managed-ords-user-role-autonomous-database.html>
- Oracle APEX Downloads (26.2, patch set bundles):
  <https://www.oracle.com/tools/downloads/apex-downloads.html>
- ORDS Download (26.3, supported Java):
  <https://www.oracle.com/database/sqldeveloper/technologies/db-actions/download/>
- Gunther Pipperr, APEX 26 / ORDS 26: OAuth2 client credentials and the APEX
  session in REST calls:
  <https://pipperr.de/dokuwiki/doku.php?id=prog:oracle_apex_26_ords_26_oauth_apex_session>
- Gunther Pipperr, APEX 26.1 with ORDS 26.1 standalone and Nginx on OL9:
  <https://pipperr.de/dokuwiki/doku.php?id=prog:oracle_apex_26_1_ords_standalone_nginx_ol9>
- MOS Doc ID 2770463.1 (ORDS 503, pool user not authorized to proxy): title only, the note was not read.
