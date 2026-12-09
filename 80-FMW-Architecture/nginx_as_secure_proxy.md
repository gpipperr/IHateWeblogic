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

![nginx-castle](diagrams/nginx-castle.svg?v=7bde1272)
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
   [public]                       [internal, planned]    [admin]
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
| **internal** | private address ranges only | address rule with the private ranges (section 4.2) | `/ords/_/` (planned) |
| **admin** | maintenance network only | `allow <ADMIN_IP_RANGE>; deny all;` | `/console`, `/em` |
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
| `/console` | admin | administration console | yes, `allow` + `deny all` | 403 |
| `/em` | admin | Fusion Middleware Control | yes, `allow` + `deny all` | 403 |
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
| `rwservlet/getserverinfo`, `showjobs`, `showenv`, `showmap`, `showauth`, `delauth`, `killjobid`, `parsequery`, `stopserver` | admin (+ `127.0.0.1`) | show server, job and environment details or change the state ([81-reports_rwservlet_security.md](../09-Install/docs/81-reports_rwservlet_security.md)) | yes, regex location with `allow` | `showjobs`: 499 |

499 is the answer of the Reports server itself to these requests from the
host; doc 81 expects 499 or 403 in its Nginx check. A brute force on `authid`
is not covered by the account lockout; a request limit in Nginx is planned
([reports_user_local_ldap.md §8](reports_user_local_ldap.md#8-account-lockout-does-not-cover-authid-test-host-2026-11-18)).

### ORDS

| Path | Class | Why | In the template | Answer from `127.0.0.1` |
|---|---|---|---|---|
| `/ords/_/` (landing page, `sql`, `conf`, `statistics`, `instance-api`) | internal or admin (planned) | ORDS itself, not needed by applications ([ords_architecture.md §6.2](ords_architecture.md#62-the-path-_-is-ords-itself)) | **no rule today**, open | `/ords/_/landing` 200, `/ords/_/sql` 401 |
| SQL Developer Web `/<alias>/_sdw/`, `/<alias>/_/sql`, `/<alias>/_/db-api/` | admin, or switched off in ORDS | SQL and database API per schema ([ords_rest_interface.md §3.1a](ords_rest_interface.md)) | no rule today | not tried |
| Instance API | not routed from outside | monitoring of ORDS ([ords_monitoring.md](ords_monitoring.md)) | lies below `/ords/_/`, open with it | not tried |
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

The template writes one `allow` line per entry of `ADMIN_IP_RANGE`, then
`deny all` ([04-root_nginx.md, admin network](../09-Install/docs/04-root_nginx.md#admin-network-admin_ip_range--optional)):

```nginx
location /console {
    allow 10.10.10.0/24;    # one line per entry of ADMIN_IP_RANGE
    deny  all;              # without it the location is open for everybody
    proxy_pass http://wls_admin;
}
```

Nginx checks the lines from top to bottom, the first match wins. `any` as the
value removes the `allow` line and the `deny all` of `/console` and `/em`;
then only the WebLogic login protects them. The Reports admin commands do not
open with `any`, they fall back to `allow 127.0.0.1; deny all;`.

### 4.2 Internal: the private ranges written once

Nginx has no keyword for "not from public addresses", but the private ranges
can be written once with `geo` and then used by name. A sketch, **not tested**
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

### 5.1 Files today

**confirmed (live)** test host 2026-12-09; the layout is "almost" what we want:

| File | Context | Written by | Holds |
|---|---|---|---|
| `/etc/nginx/conf.d/oracle-wls.conf` | http | `09-Install/04-root_nginx.sh` from [`nginx-wls.conf.template`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/nginx-wls.conf.template) | log format `ihw_timing`, `server_tokens off`, upstreams, the server on 443 with TLS, headers, Forms, Reports with the admin commands, `/console`, `/em`, Forms client, health check, `include /etc/nginx/oracle-wls.d/*.conf` |
| `/etc/nginx/conf.d/wlsmon_zone.conf` | http | `11-wlsmon/02-install-wlsmon_root.sh` | `limit_req_zone` of wlsmon |
| `/etc/nginx/oracle-wls.d/ords_1.conf` | server | `12-APEX-Ords/05-setup-nginx.sh` | `/ords/`, `/i/`; no address rule |
| `/etc/nginx/oracle-wls.d/wlsmon.conf` | server | `11-wlsmon` | `/wlsmon/` |

Files in `conf.d/` are read inside the `http` block of `nginx.conf`, files in
`oracle-wls.d/` inside the `server` block of `oracle-wls.conf`. Two gaps:
`04-` writes the addresses of `ADMIN_IP_RANGE` three times into the file, and
Forms, Reports and the WebLogic admin paths have no file of their own, while
ORDS and wlsmon have.

### 5.2 Target: one place for the addresses, one file per product

The better layout, **not built yet** (TODO "Nginx configuration split"):

```
/etc/nginx/
  conf.d/oracle-wls.conf            TLS, headers, upstreams, health, include
  ihw.d/allow_admin.inc             allow lines of ADMIN_IP_RANGE + "deny all"   <- the only place
  ihw.d/allow_internal.inc          allow lines of the private ranges + "deny all"
  oracle-wls.d/weblogic_admin.conf  /console, /em         include ihw.d/allow_admin.inc
  oracle-wls.d/forms.conf           /forms/, /formsWeb/
  oracle-wls.d/reports.conf         /reports/, admin commands with allow_admin.inc
  oracle-wls.d/ords_N.conf          /ords/, /i/, /ords/_/ with allow_internal.inc
  oracle-wls.d/wlsmon.conf          /wlsmon/
```

- Each script writes only its own file; a re-run of `04-` no longer touches the
  ORDS rules and the other way round.
- Changing the admin network is one file and `nginx -s reload`.
- The snippets keep the native `allow` / `deny`. `allow` cannot take a
  variable, so the `geo` way of section 4.2 needs `if` in every location; the
  snippet does not, and the wlsmon check `admin_locations` (it looks for
  `deny all`) keeps working.
- `.inc` and not `.conf`, so that no `include ...*.conf` loads the snippet in
  the wrong context.

### 5.3 The directives that matter

| Directive | What it does | Where in our files |
|---|---|---|
| `listen 443 ssl`, `server_name` | the only port of the stack on the network; the host name the certificate is for | `oracle-wls.conf` |
| `ssl_protocols TLSv1.2 TLSv1.3` | no older TLS | `oracle-wls.conf` |
| `server_tokens off` | no version in the `Server` header ([nginx_architecture.md §5.2](nginx_architecture.md#52-what-the-template-of-this-library-uses)) | `oracle-wls.conf`, http context |
| `proxy_pass http://127.0.0.1:<port>` | the upstreams listen on the loopback only; Nginx is the way in | every product location |
| `proxy_set_header X-Forwarded-For $remote_addr` | overwrites the header; appending would let a client fake its address in the WebLogic and ORDS logs | `oracle-wls.conf`, `ords_N.conf` |
| `proxy_set_header WL-Proxy-... ""` | strips WebLogic plug-in headers a client sends | `oracle-wls.conf` |
| inheritance of `proxy_set_header` | a location with one `proxy_set_header` of its own inherits none from the server block; never add a single one to a WebLogic location | comment in the template |
| `allow` / `deny` | address rule, first match wins | admin paths |
| `geo` | sets a variable from the client address, http context | sketch 4.2 |
| `return 403` / `return 404` | answer without asking the upstream | `if` of the sketch, wlsmon |
| `location` order | `=` exact first, then the longest prefix with `^~`, then regex in file order, then the longest plain prefix; this is why the rwservlet regex wins over `location /reports/` | Reports block |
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
| `/ords/_/landing` | 200 | 200 | 200 today, 403 after the rule of 4.2 |

```bash
curl -sk -o /dev/null -w "%{http_code}\n" https://<host>/console
```

## 8. Windows

The rules are the same; the files lie in `C:\srv\nginx\conf\` and `include`
paths are relative to that directory. Layout, service and log rotation:
[nginx_windows.md](nginx_windows.md); update procedure on a Forms & Reports 12c
host: [12c CSPU Nov 2026, Windows step 02](../70-Customer-Projects/FormsReports12_patch_cspu_2026-11/windows/02-nginx_update_link_windows.md).

## 9. Open points

- `/ords/_/` and SQL Developer Web: rule of 4.2 to test on the test host, then
  into `12-APEX-Ords/05-setup-nginx.sh` ([TODO](https://github.com/gpipperr/IHateWeblogic/blob/main/TODO.md), "Hardening: ORDS landing page").
- Forms: which paths below `/forms/` are test or diagnostic pages only.
- APEX Builder on the admin network: can it be closed by path without hurting
  the applications.
- wlsmon: address rule yes or no.
- Layout of 5.2 (snippets, one file per product): change of `04-`,
  `05-setup-nginx.sh` and the wlsmon installer, after the tests above.
- `authid` request limit for the Reports server.
