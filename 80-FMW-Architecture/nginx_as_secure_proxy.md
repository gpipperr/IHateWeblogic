---
title: "Nginx as the Secure Proxy – Who Reaches Which Path of Forms, Reports, ORDS and APEX"
description: "Nginx as the access gate of an Oracle Forms & Reports 14c stack: the castle picture, four access classes, the path list per product (WebLogic, Forms, Reports, ORDS, APEX), the configuration files and the directives that matter, checks."
---

# Nginx as the secure proxy: who reaches which path

Nginx is the only listener of the middleware stack. Every path it knows is in
one of four classes: open to the users, open to the internal server network,
open to the maintenance network of the administrators, or not routed at all.
This page holds that rule for all products of the library in one place. The
other pages keep their facts and link here.

We have no influence on the network and on the world outside. Firewalls,
VLANs, VPNs and load balancers belong to other teams and change without us.
What we decide is what our own server lets through. So the rules sit on the
host, in Nginx, and they still hold when the network around them is weaker
than planned.

## 1. The picture: a castle

![nginx-castle](diagrams/nginx-castle.svg?v=88eb80b8)
<sub>Source: [diagrams/nginx-castle.prompt](https://github.com/gpipperr/IHateWeblogic/blob/main/80-FMW-Architecture/diagrams/nginx-castle.prompt) · [D2](https://github.com/gpipperr/IHateWeblogic/blob/main/80-FMW-Architecture/diagrams/nginx-castle.d2)</sub>

<details markdown="block"><summary>ASCII version</summary>

```ascii?name=nginx-castle
 hostile world: internet, partner networks, guest Wi-Fi, scanners    (no influence)
        |
 ~~~~~~~|~~~~~~~~~~ moat: firewall / load balancer, only 443 ~~~~~~~~~~~~~~~~~~~~~~
        |                         internal server network: REST callers, other apps
        |                                 |               (not ours, only "private")
        |                                 |       maintenance network ADMIN_IP_RANGE
        |                                 |                 |              (admins)
        v  public paths                   v  internal       v  admin paths
 ===================== ring wall: Nginx :443, path rules ==========================
   [public]                       [internal, switch]     [admin]
   /forms/  /formsWeb/            /ords/_/               /console  /em
   /reports/rwservlet             own REST modules       rwservlet admin commands
   /ords/r/<app>  /i/                                    APEX Builder (planned)
        |                                 |                 |
        v                                 v                 v
 ######################## keep: the host, 127.0.0.1 only ##########################
   WLS_FORMS :9001   WLS_REPORTS :9002   ORDS :8081   AdminServer :7001
   /management, Node Manager, Derby, Instance API: no path from outside
```

</details>

The further in, the harder the protection:

| Ring | Technical name | Who is there | What protects it |
|---|---|---|---|
| hostile world | internet, foreign networks | anybody | nothing of ours |
| moat | firewall, load balancer | network team | port 443 only (not ours, may be missing) |
| outer bailey | internal server network | other servers, REST callers, every internal user | only "private address", no identity |
| inner bailey | maintenance network (`ADMIN_IP_RANGE`) | administrators | address rule in Nginx, then the login of the product |
| keep | the host itself, `127.0.0.1` | local processes, our scripts | no socket on the network at all |

## 2. Four access classes

| Class | Who may call | How Nginx does it | Example |
|---|---|---|---|
| **public** | every client that reaches port 443 | `location` with `proxy_pass`, no address rule | `/forms/`, `/ords/r/<app>` |
| **internal** | private address ranges only | `include /etc/nginx/ihw.d/allow_internal.inc;` (section 4.2) | `/ords/_/` (switch `ORDS_N_INTERNAL_PATHS`) |
| **admin** | maintenance network only | `include /etc/nginx/ihw.d/allow_admin.inc;` (= `allow <ADMIN_IP_RANGE>; deny all;`) | `/console`, `/em` |
| **not routed** | nobody from outside | no `location` at all, Nginx answers 404 | `/management` |

A new path starts as **not routed**. It moves to an outer class only when an
application needs it, and that decision is written down in the table of
section 3. "Private" in the class **internal** says where the request comes
from, not who sends it: every user of the internal network still gets there.
Where that is too wide, use the class **admin** instead.

## 3. Paths per product

The column "Answer from `127.0.0.1`" is a request through the own Nginx on the
test host (**confirmed (live)** 2026-12-09, `curl -sk https://localhost<path>`).
`127.0.0.1` is not in the `ADMIN_IP_RANGE` of the test host (`10.0.0.0/8`), so
an admin path answers 403 there. That is the rule working, not a fault.

### WebLogic

| Path | Class | Why | In the template | Answer from `127.0.0.1` |
|---|---|---|---|---|
| `/console` | admin | administration console | yes, `weblogic_admin.conf` + `allow_admin.inc` | 403 |
| `/em` | admin | Fusion Middleware Control | yes, `weblogic_admin.conf` + `allow_admin.inc` | 403 |
| `/management` | not routed | REST Management API: can deploy and shut down; the monitor calls `localhost:7001` directly ([weblogic_rest_monitoring.md §7](weblogic_rest_monitoring.md#7-security-management-belongs-to-localhost-only)) | no location | 404 |
| `/bea_wls_internal/`, `/wls-wsat/` and every other WebLogic path | not routed | internal applications of WebLogic | no location | 404 |

### Forms

| Path | Class | Why | In the template | Answer from `127.0.0.1` |
|---|---|---|---|---|
| `/forms/frmservlet` | public | start of a Forms session (FSAL, Web Start) | `location /forms/` | 200 |
| `/forms/lservlet` | public | the session channel of the running client ([forms_runtime_architecture.md](forms_runtime_architecture.md)) | `location /forms/` | 403 from WebLogic to a plain GET |
| `/forms/html/fsal.htm` | public | download page of `frmsal.jar` for FSAL users | `location /forms/` | 200 |
| other files below `/forms/html/` and further Forms paths | **open** | which of them are test or diagnostic pages only is not measured; to close it: list the files of `forms/html` in the deployed `formsapp` and try each one | `location /forms/` | not tried |
| `/formsWeb/` | public | Forms client bundle, static files ([forms_client_distribution](../09-Install/docs/40-forms_client_distribution.md)) | yes (with `FORMS_CLIENT_DIST=true`) | not tried |

### Reports

| Path | Class | Why | In the template | Answer from `127.0.0.1` |
|---|---|---|---|---|
| `/reports/rwservlet` with a report | public | runs reports for Forms (`RUN_REPORT_OBJECT`) and users | `location /reports/` | not tried |
| `rwservlet/getjobid`, `showjobid`, `showmyjobs` | public | users fetch their own results | `location /reports/` | `showmyjobs`: 499 |
| `rwservlet/getserverinfo`, `showjobs`, `showenv`, `showmap`, `showauth`, `delauth`, `killjobid`, `parsequery`, `stopserver` | admin (+ `127.0.0.1`) | show server, job and environment details or change the state ([81-reports_rwservlet_security.md](../09-Install/docs/81-reports_rwservlet_security.md)) | yes, regex location in `reports.conf` + `allow_admin_cmds.inc` | `showjobs`: 499 |

499 is the answer of the Reports server itself to these requests from the
host; doc 81 expects 499 or 403 in its Nginx check. A brute force on `authid`
is not covered by the account lockout; a request limit in Nginx is planned
([reports_user_local_ldap.md §8](reports_user_local_ldap.md#8-account-lockout-does-not-cover-authid-test-host-2026-11-18)).

### ORDS

| Path | Class | Why | In the template | Answer from `127.0.0.1` |
|---|---|---|---|---|
| `/ords/_/` (landing page, `sql`, `conf`, `statistics`, `instance-api`) | internal | ORDS itself, not needed by applications ([ords_architecture.md §6.2](ords_architecture.md#62-the-path-_-is-ords-itself)) | switch `ORDS_N_INTERNAL_PATHS=true` (default `false` until tested with the applications) | `/ords/_/landing` 200, `/ords/_/sql` 401 |
| SQL Developer Web `/<alias>/_sdw/`, `/<alias>/_/sql`, `/<alias>/_/db-api/` | admin, or switched off in ORDS | SQL and database API per schema ([ords_rest_interface.md §3.1a](ords_rest_interface.md)) | no rule today | not tried |
| Instance API | internal | monitoring of ORDS ([ords_monitoring.md](ords_monitoring.md)) | lies below `/ords/_/`, follows its switch | not tried |
| own REST modules `/ords/<alias>/<module>/` | public or internal, per module | REST callers of other servers | `location /ords/` | not tried |

### APEX

| Path | Class | Why | In the template | Answer from `127.0.0.1` |
|---|---|---|---|---|
| `/ords/r/<workspace>/<app>/` | public | the applications | `location /ords/` | not tried |
| `/i/` | public | static files of APEX, also used by the Builder | `location /i/` (alias) | 403 to the bare directory, no listing |
| Builder: `/ords/r/apex/...`, `/ords/f?p=4550` | admin on production (**assumption**) | development tool, not needed by users | no rule | `workspace-sign-in`: 302 |

Whether the Builder can be closed by path without hurting the applications is
**open**: both run below `/ords/r/` and share `/i/` ([apex_architecture.md §5c](apex_architecture.md#5c-from-outside-entry-paths-and-the-apex-version)).

### Monitor of the library (wlsmon)

`/wlsmon/` answers 401 (login asked), takes only `GET`, has a request limit and
a list of allowed JSON paths; everything else is 404 (**confirmed (live)**
2026-12-09, `oracle-wls.d/wlsmon.conf`). An address rule has it not. Whether
it belongs into the class **admin** is **open** ([11-wlsmon](https://github.com/gpipperr/IHateWeblogic/blob/main/11-wlsmon/README.md)).

## 4. Building blocks

### 4.1 Admin network: `allow` and `deny`

`04-root_nginx.sh` writes one `allow` line per entry of `ADMIN_IP_RANGE`,
then `deny all`, into `/etc/nginx/ihw.d/allow_admin.inc`; the location
includes it ([04-root_nginx.md, files written](../09-Install/docs/04-root_nginx.md#files-written)):

```nginx
# /etc/nginx/ihw.d/allow_admin.inc
allow 10.10.10.0/24;    # one line per entry of ADMIN_IP_RANGE
deny  all;              # without it the location is open for everybody

# /etc/nginx/oracle-wls.d/weblogic_admin.conf
location /console {
    include /etc/nginx/ihw.d/allow_admin.inc;
    proxy_pass http://wls_admin;
}
```

Nginx checks the lines from top to bottom, the first match wins. `any` as the
value turns `allow_admin.inc` into `allow all;`; then only the WebLogic login
protects `/console` and `/em`. The Reports admin commands use their own
snippet `allow_admin_cmds.inc` and do not open with `any`: it falls back to
`allow 127.0.0.1; deny all;`.

### 4.2 Internal: the private ranges written once

Nginx has no keyword for "not from public addresses". The library writes the
private ranges once into `/etc/nginx/ihw.d/allow_internal.inc` (loopback,
`10.0.0.0/8`, `172.16.0.0/12`, `192.168.0.0/16`, `fc00::/7` and the admin
networks, then `deny all`). `12-APEX-Ords/05-setup-nginx.sh` adds
`location ^~ /ords/_/` with this include when `ORDS_N_INTERNAL_PATHS=true`
(default `false`). **confirmed (live)** 2026-12-09 on a scratch Nginx of the
test host with simulated client addresses: 200 from loopback, admin network
and `192.168.0.0/16`, 403 from a public address; the APEX applications were
not walked through with the switch on.

The other way is a `geo` map, used in the example of section 9. A sketch
(moved here from [ords_architecture.md §6.2](ords_architecture.md#62-the-path-_-is-ords-itself) on 2026-12-09):

```nginx
# http block, once: 1 = private or local address
geo $ihw_private {
    default         0;
    127.0.0.0/8     1;
    10.0.0.0/8      1;
    172.16.0.0/12   1;
    192.168.0.0/16  1;
    ::1/128         1;
    fc00::/7        1;
}

# server block: ORDS itself only for private addresses
location /ords/_/ {
    if ($ihw_private = 0) { return 403; }
    proxy_pass http://127.0.0.1:8081;
    # plus the proxy_set_header lines of the main location
}
```

`if` with nothing but `return` inside a location counts as the safe use of
`if` in Nginx (**assumption**, the Nginx article "If is evil" was not opened
for this page). The real trap is
the second comment line: a location that sets one `proxy_set_header` of its
own inherits none from the server block (section 5.3).

### 4.3 Behind a load balancer or a NAT gateway

Then Nginx sees the address of that device, and every client looks private or
looks like the admin network. The real address has to come from the device
first:

```nginx
set_real_ip_from 10.10.10.5;        # the load balancer, nothing else
real_ip_header   X-Forwarded-For;
```

Only the device in `set_real_ip_from` may set the header. A wider range lets a
client fake its address and walk past every rule of this page.

## 5. The configuration

### 5.1 Files

**confirmed (code)** `09-Install/04-root_nginx.sh` since 2026-12-09; earlier
installations kept everything of Forms, Reports and the admin paths in
`oracle-wls.conf` and are migrated by the next `04- --apply`:

```
/etc/nginx/
  conf.d/oracle-wls.conf              http: log format, server_tokens, upstreams; servers 80 / 443:
                                      TLS, headers, start page, health, include oracle-wls.d/*.conf
  conf.d/wlsmon_zone.conf             limit_req_zone of wlsmon (11-wlsmon)
  ihw.d/allow_admin.inc               admin networks + deny all ("any": allow all)      <- 04-
  ihw.d/allow_admin_cmds.inc          127.0.0.1 + admin networks + deny all             <- 04-
  ihw.d/allow_internal.inc            loopback, private ranges, admin networks + deny all <- 04-
  oracle-wls.d/weblogic_admin.conf    /console, /em                 allow_admin.inc     <- 04-
  oracle-wls.d/forms.conf             /forms/, /formsWeb/                               <- 04-
  oracle-wls.d/reports.conf           /reports/, admin commands     allow_admin_cmds.inc <- 04-
  oracle-wls.d/ords_N.conf            /ords/, /i/, /ords/_/ (switch) allow_internal.inc <- 12-APEX-Ords/05-
  oracle-wls.d/wlsmon.conf            /wlsmon/ (own address list WLSMON_ADMIN_IP_RANGE)   <- 11-wlsmon
```

Files in `conf.d/` are read inside the `http` block of `nginx.conf`, files in
`oracle-wls.d/` inside the `server` block of `oracle-wls.conf`, the `.inc`
files inside a location. `server_name`, `ssl_*`, `log_format ihw_timing` and
the upstreams stay in `oracle-wls.conf`, because `05-root_nginx_ssl.sh`,
`ssl_config.sh`, `90-oracle_validate.sh`, wlsmon and the collectors read them
there.

### 5.2 Why it is built like this

- The addresses stand in one place. Changing the admin network is
  `04-root_nginx.sh --apply --admin-range <list>`; the run writes the three
  snippets, checks with `nginx -t` and reloads.
- Three snippets, not one: `any` has to open `/console` and `/em`, but the
  Reports admin commands never. `allow_internal.inc` carries the admin
  networks too, so an admin network outside the private ranges still reaches
  the internal paths.
- Each script writes only its own file; a re-run of `04-` does not touch the
  ORDS rules and the other way round. Components that are not installed get
  no file (`REPORTS_ONLY`: no `forms.conf`).
- The snippets keep the native `allow` / `deny`. `allow` cannot take a
  variable, so the `geo` way of section 4.2 needs `if` in every location; the
  snippet does not. The checks that look for `deny all` in a location
  (`02-Checks/domain_secret_check.sh`, wlsmon `admin_locations`) read the
  included file since 2026-12-09.
- `.inc` and not `.conf`, so that no `include ...*.conf` loads a snippet in
  the wrong context. `include` stands alone on its line: the collectors
  expand only such lines.
- wlsmon keeps its own list `WLSMON_ADMIN_IP_RANGE` (other people, plus the
  address of the GUI host).

### 5.3 The directives that matter

| Directive | What it does | Where in our files |
|---|---|---|
| `listen 443 ssl`, `server_name` | the only port of the stack on the network; the host name the certificate is for | `oracle-wls.conf` |
| `ssl_protocols TLSv1.2 TLSv1.3` | no older TLS | `oracle-wls.conf` |
| `server_tokens off` | no version in the `Server` header ([nginx_architecture.md §5.2](nginx_architecture.md#52-what-the-template-of-this-library-uses)) | `oracle-wls.conf`, http context |
| `proxy_pass http://127.0.0.1:<port>` | the upstreams listen on the loopback only; Nginx is the way in | product files in `oracle-wls.d/` |
| `proxy_set_header X-Forwarded-For $remote_addr` | overwrites the header; appending would let a client fake its address in the WebLogic and ORDS logs | `oracle-wls.conf`, `ords_N.conf` |
| `proxy_set_header WL-Proxy-... ""` | strips WebLogic plug-in headers a client sends | `oracle-wls.conf` |
| inheritance of `proxy_set_header` | a location with one `proxy_set_header` of its own inherits none from the server block; never add a single one to a WebLogic location | comment in the template |
| `allow` / `deny` | address rule, first match wins | `ihw.d/*.inc` |
| `include` | reads another file at this place | `oracle-wls.d/*.conf` in the server block, `ihw.d/*.inc` in the locations |
| `geo` | sets a variable from the client address, http context | sketch 4.2, example 9 |
| `return 403` / `return 404` | answer without asking the upstream | `if` of the sketch, wlsmon |
| `location` order | `=` exact first, then the longest prefix with `^~`, then regex in file order, then the longest plain prefix; this is why the rwservlet regex wins over `location /reports/` | `reports.conf` |
| `limit_except GET { deny all; }` | other methods are refused | wlsmon |
| `limit_req_zone`, `limit_req` | requests per second per address | wlsmon; planned for `authid` |
| `client_max_body_size 100m` | largest upload | `oracle-wls.conf` |
| `set_real_ip_from`, `real_ip_header` | real client address behind a load balancer | not used today (4.3) |
| `access_log ... ihw_timing` | log with request and upstream time | `oracle-wls.conf` |

## 6. What it does not do

- An address rule is not a login. The products still need their own:
  WebLogic and EM login, `webcommandaccess` and `<identifier>` of the Reports
  server ([81-reports_rwservlet_security.md](../09-Install/docs/81-reports_rwservlet_security.md)),
  the feature switches of ORDS ([ords_architecture.md §6](ords_architecture.md)).
- It protects nothing that is reachable past Nginx. A WebLogic port on a
  network address is a finding of [`port_check.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/02-Checks/port_check.sh)
  and [`clone_check.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/02-Checks/clone_check.sh).
- The private ranges are not a trust zone. A compromised PC in the office has
  a private address.

## 7. Checks

- wlsmon checks every hour that `/management` is not routed and that every
  location to the AdminServer has `deny all` ([weblogic_rest_monitoring.md §7](weblogic_rest_monitoring.md#7-security-management-belongs-to-localhost-only)).
  It reads the configuration, because a probe from the host comes from
  `127.0.0.1` and cannot tell "restricted" from "open".
- The collector reads the Nginx directives for the customer report
  ([nginx_architecture.md §6](nginx_architecture.md#6-what-checks-it)).
- By hand, from three places: the host, a PC in the maintenance network, a PC
  outside it. Expected:

| Path | Host (`127.0.0.1`) | Maintenance network | Other client |
|---|---|---|---|
| `/console` | 403 | 200 or login | 403 |
| `/management/weblogic/latest` | 404 | 404 | 404 |
| `/reports/rwservlet/showjobs` | 499 | 499 or answer | 403 |
| `/forms/frmservlet` | 200 | 200 | 200 |
| `/ords/_/landing` | 200 | 200 | 200 with `ORDS_N_INTERNAL_PATHS=false`, 403 with `true` |

```bash
curl -sk -o /dev/null -w "%{http_code}\n" https://<host>/console
```

## 8. Windows

The rules are the same; the files lie in `C:\srv\nginx\conf\` and `include`
paths are relative to that directory. Layout, service and log rotation:
[nginx_windows.md](nginx_windows.md); update procedure on a Forms & Reports 12c
host: [12c CSPU Nov 2026, Windows step 02](../70-Customer-Projects/FormsReports12_patch_cspu_2026-11/windows/02-nginx_update_link_windows.md).

## 9. A complete example

One file with every directive of this page, for Forms, Reports, ORDS and APEX
on one host, each directive with a comment above it:
[examples/nginx_secure_proxy_example.conf](https://github.com/gpipperr/IHateWeblogic/blob/main/80-FMW-Architecture/examples/nginx_secure_proxy_example.conf).
It is an example for reading and comparing, not the configuration the library
writes (that comes from `04-` and `12-APEX-Ords/05-setup-nginx.sh`, section
5.1). Unlike the library it keeps everything in one file and writes the
addresses with two `geo` maps (`$ihw_private`, `$ihw_admin`) at the top, so the
addresses still stand in one place.

What differs from the library: one `geo` map for the admin network instead of
the `allow` snippets, `/ords/_/` closed without a switch,
`location / { return 404; }` so "not routed" is written down, an explicit 404
for `/management`, `ssl_session_tickets off`, three security headers,
`limit_req` for `/reports/` and `/ords/`, and the APEX Builder rule as a
commented block.

**confirmed (live)** test host 2026-12-09: `nginx -t` ok (1.20.1). The file ran
once unprivileged on port 18443 against the live upstreams of the host. The
client address was simulated with `set_real_ip_from 127.0.0.1` and an
`X-Forwarded-For` header (and `127.0.0.1` taken out of `$ihw_admin` for the
test):

| Path | Maintenance network `10.10.10.20` | Private (an address in `192.168.0.0/16`) | Public `8.8.8.8` |
|---|---|---|---|
| `/console`, `/em` | 302 (login) | 403 | 403 |
| `/management/weblogic/latest` | 404 | 404 | 404 |
| `/reports/rwservlet/showjobs` | 499 (Reports server) | 403 | 403 |
| `/forms/frmservlet` | 200 | 200 | 200 |
| `/ords/_/landing` | 200 | 200 | 403 |
| `/ords/r/apex/workspace-sign-in` | 302 | 302 | 302 |
| `/foo` (no location) | 404 | 404 | 404 |
| `/.git/config` | 403 | 403 | 403 |

Port 80 answered 301 to `https://`, and every answer carried `Server: nginx`
plus the three security headers. Not covered by the test: the `limit_req`
values under real load (APEX pages, report runs), the commented APEX Builder
block, a real client behind a load balancer, and whether the headers clash with
headers WebLogic or ORDS set themselves.

```nginx
# =============================================================================
# nginx_secure_proxy_example.conf - example of a secure Nginx configuration
# for Oracle Forms, Reports, ORDS and APEX on one host
# =============================================================================
# Concept page : 80-FMW-Architecture/nginx_as_secure_proxy.md (section 9)
# State        : EXAMPLE, 2026-12-09. "nginx -t" ok (1.20.1); run once on the
#                test host on a high port against the live upstreams, client
#                addresses simulated: the access classes answer as planned
#                (table in section 9 of the page). The limit_req values and
#                the APEX Builder block never ran against real users. The library itself writes its configuration from
#                09-Install/nginx-wls.conf.template and
#                12-APEX-Ords/templates/nginx-ords.conf.template.
# Place        : /etc/nginx/conf.d/<name>.conf (read inside the http block of
#                nginx.conf, so this file has no http {} of its own).
# Demo values  : host orafusion01.pipperr.local, admin network 10.10.10.0/24,
#                ports 9001 / 9002 / 7001 / 8081 - replace them.
#
# Access classes of the concept page:
#   public      every client that reaches port 443
#   internal    private address ranges only          ($ihw_private)
#   admin       maintenance network only             ($ihw_admin)
#   not routed  no path from outside, answer 404
# =============================================================================

# -----------------------------------------------------------------------------
# http context: once for the whole Nginx
# -----------------------------------------------------------------------------

# log_format: the "main" format plus three times (request, upstream answer,
# upstream connect), so a slow answer can be split into client and server side
log_format ihw_timing '$remote_addr - $remote_user [$time_local] "$request" '
                      '$status $body_bytes_sent "$http_referer" '
                      '"$http_user_agent" "$http_x_forwarded_for" '
                      'rt=$request_time urt=$upstream_response_time uct=$upstream_connect_time';

# server_tokens: no version number in the "Server" header and on error pages
server_tokens off;

# geo: sets $ihw_private to 1 for private and local client addresses
# (class "internal"); the only place where these ranges are written
geo $ihw_private {
    default         0;
    127.0.0.0/8     1;
    10.0.0.0/8      1;
    172.16.0.0/12   1;
    192.168.0.0/16  1;
    ::1/128         1;
    fc00::/7        1;
}

# geo: sets $ihw_admin to 1 for the maintenance network (class "admin");
# the only place where ADMIN_IP_RANGE is written. 127.0.0.1 lets the scripts
# of the host reach the Reports admin commands.
geo $ihw_admin {
    default         0;
    127.0.0.1/32    1;
    10.10.10.0/24   1;
}

# set_real_ip_from / real_ip_header: ONLY behind a load balancer or NAT
# gateway. Without them Nginx sees the address of that device, and every
# client looks private. Name exactly the device, never a whole range.
#set_real_ip_from 10.10.10.5;
#real_ip_header   X-Forwarded-For;

# limit_req_zone: memory zone that counts requests per client address
# (10 MB hold about 160 000 addresses). Values not tested with real load.
limit_req_zone $binary_remote_addr zone=ihw_reports:10m rate=10r/s;
limit_req_zone $binary_remote_addr zone=ihw_ords:10m    rate=50r/s;

# limit_req_status: answer for a request over the limit (default would be 503)
limit_req_status 429;

# upstream: the targets behind Nginx; all listen on the loopback only
upstream wls_forms {
    server 127.0.0.1:9001;
    # keepalive: idle connections to the upstream kept open for reuse
    keepalive 32;
}

upstream wls_reports {
    server 127.0.0.1:9002;
    keepalive 32;
}

upstream wls_admin {
    server 127.0.0.1:7001;
}

upstream ords {
    server 127.0.0.1:8081;
    keepalive 16;
}

# -----------------------------------------------------------------------------
# Port 80: only the redirect to HTTPS
# -----------------------------------------------------------------------------
server {
    # listen: port and address family this server answers on
    listen 80;
    listen [::]:80;

    # server_name: host name(s) this server block is for
    server_name orafusion01.pipperr.local;

    # return 301: permanent redirect, nothing is proxied on port 80
    return 301 https://$host$request_uri;
}

# -----------------------------------------------------------------------------
# Port 443: the only entry of the middleware stack
# -----------------------------------------------------------------------------
server {
    # listen ... ssl: TLS on this port
    listen 443 ssl;
    listen [::]:443 ssl;
    server_name orafusion01.pipperr.local;

    # ssl_certificate / ssl_certificate_key: certificate chain (server first,
    # then the intermediates) and its private key (mode 600, owner root)
    ssl_certificate     /etc/nginx/ssl/fullchain.pem;
    ssl_certificate_key /etc/nginx/ssl/privkey.pem;

    # ssl_protocols: TLS 1.2 and 1.3 only
    ssl_protocols TLSv1.2 TLSv1.3;

    # ssl_ciphers: TLS 1.2 ciphers with forward secrecy and AEAD only
    # (TLS 1.3 ciphers are not set here, OpenSSL picks safe ones)
    ssl_ciphers 'ECDHE-ECDSA-AES128-GCM-SHA256:ECDHE-RSA-AES128-GCM-SHA256:ECDHE-ECDSA-AES256-GCM-SHA384:ECDHE-RSA-AES256-GCM-SHA384:DHE-RSA-AES128-GCM-SHA256';

    # ssl_prefer_server_ciphers: the order above wins, not the client's
    ssl_prefer_server_ciphers on;

    # ssl_session_cache / ssl_session_timeout: TLS sessions resumed from a
    # shared cache, so a reconnect needs no full handshake
    ssl_session_cache   shared:SSL:10m;
    ssl_session_timeout 10m;

    # ssl_session_tickets: off = resumption only through the cache above;
    # no ticket key that never rotates (the library template keeps the default)
    ssl_session_tickets off;

    # add_header ... always: security headers on every answer, errors included.
    # A location with an add_header of its own inherits NONE of these.
    # Strict-Transport-Security: only after HTTPS works for every path, the
    # browser then refuses plain HTTP for a year
    #add_header Strict-Transport-Security "max-age=31536000; includeSubDomains" always;
    # X-Content-Type-Options: the browser does not guess a content type
    add_header X-Content-Type-Options "nosniff" always;
    # X-Frame-Options: pages may be framed by the same host only (APEX uses
    # frames of its own host)
    add_header X-Frame-Options "SAMEORIGIN" always;
    # Referrer-Policy: other sites see only the host, not the full URL with
    # its parameters
    add_header Referrer-Policy "strict-origin-when-cross-origin" always;

    # access_log / error_log: own files of this server, with the times
    access_log /var/log/nginx/ihw_access.log ihw_timing;
    error_log  /var/log/nginx/ihw_error.log warn;
    # Windows: outside the version directory, with forward slashes:
    #   access_log C:/srv/logs/nginx/ihw_access.log ihw_timing;
    #   error_log  C:/srv/logs/nginx/ihw_error.log warn;

    # client_max_body_size: largest request body (uploads, Reports output)
    client_max_body_size 100m;

    # gzip / gzip_types: compress text answers
    gzip on;
    gzip_types text/plain text/css application/javascript application/json
               application/xml text/xml image/svg+xml;

    # --- headers to WebLogic, inherited by every location below ------------
    # Inherited ONLY by a location that sets no proxy_set_header of its own.

    # proxy_http_version: HTTP/1.1 to the upstream, needed for keepalive
    proxy_http_version      1.1;
    # proxy_set_header Host: the host name the client asked for
    proxy_set_header        Host               $host;
    # X-Real-IP / X-Forwarded-For: the client address. X-Forwarded-For is
    # OVERWRITTEN, not appended: a client could fake its address otherwise
    proxy_set_header        X-Real-IP          $remote_addr;
    proxy_set_header        X-Forwarded-For    $remote_addr;
    # X-Forwarded-Proto: the upstream builds https links
    proxy_set_header        X-Forwarded-Proto  https;
    # Connection "": no "close" to the upstream, keepalive stays usable
    proxy_set_header        Connection         "";
    # proxy_connect_timeout / proxy_read_timeout / proxy_send_timeout: how long
    # Nginx waits for the connect, for the answer, for sending the request
    proxy_connect_timeout   60s;
    proxy_read_timeout      120s;
    proxy_send_timeout      120s;
    # WL-Proxy-Client-IP / WL-Proxy-SSL: set by the proxy for WebLogic
    # (client address, "the client used TLS")
    proxy_set_header        WL-Proxy-Client-IP $remote_addr;
    proxy_set_header        WL-Proxy-SSL       true;
    # WL-Proxy-* / WL-PATH-* / X-WebLogic-* / tyrus "": headers a CLIENT sends
    # with these names are dropped. With weblogic-plugin-enabled WebLogic
    # trusts them; only the proxy may set them (MOS KB559857).
    proxy_set_header        WL-Proxy-Client-Cert           "";
    proxy_set_header        WL-Proxy-Client-Keysize        "";
    proxy_set_header        WL-Proxy-Client-Secretkeysize  "";
    proxy_set_header        WL-Proxy-Client-Port           "";
    proxy_set_header        WL-PATH-TRIM                   "";
    proxy_set_header        WL-PATH-PREPEND                "";
    proxy_set_header        X-WebLogic-KeepAliveSecs       "";
    proxy_set_header        X-WebLogic-Force-JVMID         "";
    proxy_set_header        X-WebLogic-JVMID               "";
    proxy_set_header        X-WebLogic-Request-ClusterInfo "";
    proxy_set_header        X-WebLogic-Cluster-List        "";
    proxy_set_header        X-WebLogic-Cluster-Hash        "";
    proxy_set_header        tyrus-connection-id            "";

    # =========================================================================
    # Not routed: everything that has no location of its own
    # =========================================================================

    # location /: the shortest prefix, used only when nothing else matches;
    # return 404 = "not routed" for every path not listed below
    location / {
        return 404;
    }

    # location ~ /\.: regex for hidden files (.git, .htaccess); deny all = 403
    location ~ /\. {
        deny all;
        access_log off;
    }

    # =========================================================================
    # WebLogic
    # =========================================================================

    # location = /management: exact match; the REST Management API can deploy
    # and stop servers, it is never routed (the monitor calls 127.0.0.1:7001)
    location = /management { return 404; }
    location ^~ /management/ { return 404; }

    # /console, /em: class admin. "if" with nothing but "return" inside counts
    # as the safe use of if; the headers of the server block stay inherited.
    location /console {
        if ($ihw_admin = 0) { return 403; }
        proxy_pass http://wls_admin;
    }

    location /em {
        if ($ihw_admin = 0) { return 403; }
        proxy_pass http://wls_admin;
    }

    # =========================================================================
    # Forms
    # =========================================================================

    # proxy_pass: send the request to the upstream; proxy_cookie_path keeps
    # the session cookie on /forms
    location /forms/ {
        proxy_pass http://wls_forms;
        proxy_cookie_path /forms /forms;
    }

    location = /forms {
        return 301 /forms/;
    }

    # alias: static files of the Forms client bundle from disk, no upstream;
    # autoindex off = no directory listing
    location /formsWeb/ {
        alias /srv/formsWeb/;
        autoindex off;
        index index.html;
    }

    # =========================================================================
    # Reports
    # =========================================================================

    # Regex location (~* = case-insensitive): it wins over the prefix
    # /reports/ below. Admin web commands only for the maintenance network
    # and the host itself.
    location ~* ^/reports/rwservlet/(getserverinfo|showjobs|showenv|showmap|showauth|delauth|killjobid|parsequery|stopserver) {
        if ($ihw_admin = 0) { return 403; }
        proxy_pass http://wls_reports;
        proxy_cookie_path /reports /reports;
    }

    location /reports/ {
        # limit_req: at most "rate" of the zone per address, "burst" requests
        # may queue, nodelay answers them at once. Slows down guessing of
        # authid passwords - not tested
        limit_req zone=ihw_reports burst=20 nodelay;
        proxy_pass http://wls_reports;
        proxy_cookie_path /reports /reports;
        # longer timeouts for large or slow report output
        proxy_read_timeout 300s;
        proxy_send_timeout 300s;
    }

    location = /reports {
        return 301 /reports/;
    }

    # =========================================================================
    # ORDS and APEX
    # =========================================================================
    # The ORDS locations set their own proxy_set_header lines, so they inherit
    # none from the server block (no WebLogic headers to ORDS).

    # ^~: prefix that stops the regex search. /ords/_/ is ORDS itself (landing
    # page, REST-enabled SQL, statistics, Instance API): class internal -
    # not tested
    location ^~ /ords/_/ {
        if ($ihw_private = 0) { return 403; }
        proxy_pass         http://ords;
        proxy_set_header   Host              $host;
        proxy_set_header   X-Forwarded-For   $remote_addr;
        proxy_set_header   X-Real-IP         $remote_addr;
        proxy_set_header   X-Forwarded-Proto https;
        proxy_set_header   X-Forwarded-Port  443;
        proxy_set_header   X-Forwarded-Host  $host;
        proxy_set_header   Connection        "";
    }

    # APEX Builder on the maintenance network: an ASSUMPTION, see section 3 of
    # the concept page. Remove the comment signs only after a test with the
    # applications of the host.
    #location ^~ /ords/r/apex/ {
    #    if ($ihw_admin = 0) { return 403; }
    #    proxy_pass         http://ords;
    #    proxy_set_header   Host              $host;
    #    proxy_set_header   X-Forwarded-For   $remote_addr;
    #    proxy_set_header   X-Real-IP         $remote_addr;
    #    proxy_set_header   X-Forwarded-Proto https;
    #    proxy_set_header   X-Forwarded-Port  443;
    #    proxy_set_header   X-Forwarded-Host  $host;
    #    proxy_set_header   Connection        "";
    #}

    # /ords/: APEX applications and REST modules, class public
    location /ords/ {
        # limit_req: APEX pages load many files at once, so a large burst -
        # not tested
        limit_req zone=ihw_ords burst=100 nodelay;
        proxy_pass         http://ords;
        proxy_set_header   Host              $host;
        proxy_set_header   X-Forwarded-For   $remote_addr;
        proxy_set_header   X-Real-IP         $remote_addr;
        proxy_set_header   X-Forwarded-Proto https;
        # X-Forwarded-Port / X-Forwarded-Host: ORDS builds its redirects and
        # links with the outside port and host
        proxy_set_header   X-Forwarded-Port  443;
        proxy_set_header   X-Forwarded-Host  $host;
        proxy_set_header   Connection        "";
        proxy_read_timeout 300s;
        proxy_send_timeout 300s;
        # proxy_buffer_size / proxy_buffers / proxy_busy_buffers_size: room for
        # the large headers and pages of APEX
        proxy_buffer_size       128k;
        proxy_buffers           4 256k;
        proxy_busy_buffers_size 256k;
    }

    # /i/: static files of APEX (IMAGE_PREFIX) straight from disk
    location /i/ {
        alias /srv/apex/apex_1/;
        # expires: browsers may cache the files for 7 days
        expires 7d;
        access_log off;
    }

    # =========================================================================
    # Nginx itself
    # =========================================================================

    # health check of a load balancer: answered by Nginx, nothing proxied
    location = /nginx-health {
        access_log off;
        # default_type: content type for the answer of "return"
        default_type text/plain;
        return 200 "OK\n";
    }
}
```

## 10. Open points

- `/ords/_/`: switch `ORDS_N_INTERNAL_PATHS=true` on the test host with APEX
  Builder and one application, then decide the default; SQL Developer Web
  paths below `/<alias>/` are not covered by it ([TODO](https://github.com/gpipperr/IHateWeblogic/blob/main/TODO.md), "Hardening: ORDS landing page").
- Forms: which paths below `/forms/` are test or diagnostic pages only.
- APEX Builder on the admin network: can it be closed by path without hurting
  the applications.
- wlsmon: address rule yes or no.
- Layout of 5.1: live on the test host since 2026-12-09 (migration of the
  one-file layout by `04- --apply`); first run at a customer open.
- `authid` request limit for the Reports server.
