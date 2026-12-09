---
title: "Nginx Reverse Proxy for WebLogic 14.1.2 – Oracle Forms & Reports"
description: "Install Nginx as the only external entry point for Oracle Forms & Reports 14.1.2: reverse proxy to the WebLogic managed servers on 127.0.0.1, SSL ends at Nginx."
---

# Step 04 – 04-root_nginx.sh

> Certificates, keys and trust stores of the whole stack (terms, where what lives, who needs what, customer PKI / TLS interception): [certificates_trust_stores.md](../../80-FMW-Architecture/certificates_trust_stores.md)

**Script:** [`09-Install/04-root_nginx.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/04-root_nginx.sh)
**Templates:** [`nginx-wls.conf.template`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/nginx-wls.conf.template) (main file),
[`nginx-weblogic_admin.conf.template`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/nginx-weblogic_admin.conf.template),
[`nginx-forms.conf.template`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/nginx-forms.conf.template),
[`nginx-reports.conf.template`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/nginx-reports.conf.template) (one file per product, since 2026-12-09)
**Runs as:** `root` or `oracle` with sudo
**Phase:** 0 – OS Preparation

---

## Purpose

Install Nginx and generate a reverse proxy configuration that forwards external HTTPS requests
to WebLogic managed servers (Forms, Reports, AdminServer).

Background – role of Nginx, Linux package vs Windows build, who patches it, the security
advisories of nginx.org and which directive makes them relevant:
[nginx_architecture.md](../../80-FMW-Architecture/nginx_architecture.md).

WebLogic listens **only on `127.0.0.1`** — Nginx is the sole external entry point.
SSL termination happens at Nginx; WebLogic sees plain HTTP internally.

This script **does not start Nginx** — SSL certificates must be in place first.
Start happens in [`05-root_nginx_ssl.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/05-root_nginx_ssl.sh).

Background: [how the parts are joined](../../80-FMW-Architecture/weblogic_middleware_architecture.md#6-how-the-parts-are-joined),
[consoles – who provides what](../../80-FMW-Architecture/weblogic_middleware_architecture.md#5-consoles--who-provides-what)
(`/console`, `/em` behind `ADMIN_IP_RANGE`), [loopback-only layout](../../80-FMW-Architecture/clone_golden_image.md),
Reports web commands – [doc 81](81-reports_rwservlet_security.md), ORDS / APEX
include directory `oracle-wls.d/` – [apex_architecture.md](../../80-FMW-Architecture/apex_architecture.md).

---

## Without the Script (manual)

### 1. Install Nginx

```bash
dnf install -y nginx
systemctl enable nginx
```

### 2. Create the proxy configuration

Create `/etc/nginx/conf.d/oracle-wls.conf` (main file) and one file per product in
`/etc/nginx/oracle-wls.d/`; the addresses of the admin network go into
`/etc/nginx/ihw.d/*.inc` (section [Files written](#files-written)). The templates are the
reference; a single-file example with every directive commented:
[nginx_secure_proxy_example.conf](https://github.com/gpipperr/IHateWeblogic/blob/main/80-FMW-Architecture/examples/nginx_secure_proxy_example.conf).

Key design decisions to apply manually:

- `proxy_http_version 1.1` + `proxy_set_header Connection ""` → enable upstream keep-alive
- `proxy_set_header WL-Proxy-Client-IP $remote_addr` → WebLogic identifies the real client
- `proxy_set_header WL-Proxy-SSL true` → tells WLS the request came in via HTTPS
- `proxy_set_header X-Forwarded-Proto https` → used by WLS URL rewriting
- `proxy_set_header X-Forwarded-For $remote_addr` → overwrite, not append
- log rotation comes with the OS package (`/etc/logrotate.d/nginx`: daily, `rotate 10`, `postrotate`
  sends USR1 to Nginx; run by `logrotate.timer`) – nothing to set up, but check it after an install:
  `systemctl is-active logrotate.timer` and `sudo logrotate -d /etc/logrotate.d/nginx` (dry run).
  On Windows there is no such thing: [nginx_windows.md](../../80-FMW-Architecture/nginx_windows.md)
- `server_tokens off` (http context, since 2026-12-07) → no version in the `Server` header and
  on Nginx's own error pages; only one such line per context – a second one in `nginx.conf`
  makes `nginx -t` fail ("directive is duplicate")
  (`$proxy_add_x_forwarded_for` would keep a client-supplied chain)
- **Strip client-supplied WebLogic headers** (`proxy_set_header <name> "";`):
  `WL-Proxy-Client-Cert/-Keysize/-Secretkeysize/-Port`, `WL-PATH-TRIM/-PREPEND`,
  the known `X-WebLogic-*` control headers, `tyrus-connection-id` – the Nginx
  counterpart of the OHS / mod_wl hardening of CPU Oct 2026 (MOS KB559857);
  with `weblogic-plugin-enabled` WebLogic trusts these headers
- **No `proxy_set_header` inside a WebLogic `location`** – Nginx inherits the
  server-level headers only if the location sets none; one line drops all of
  them (the `/console` location had this bug until 2026-10-26: `Host` =
  upstream name, client-supplied `WL-Proxy-Client-IP` passed through)
- `/console` and `/em` locations: restrict to the admin network with `include /etc/nginx/ihw.d/allow_admin.inc;` (the file holds `allow 10.10.10.0/24; deny all;`)
- `/forms/` cookie path rewriting: `proxy_cookie_path /forms /forms;` (session tracking)
- `/reports/` extended timeouts: `proxy_read_timeout 300s;` (large job output)

### 3. Disable default.conf (if present)

OL9 nginx ships a `default.conf` that creates a conflicting server block on port 80:

```bash
mv /etc/nginx/conf.d/default.conf /etc/nginx/conf.d/default.conf.disabled
```

### 4. Verify nginx.conf includes conf.d

The `/etc/nginx/nginx.conf` must contain (standard OL9 nginx package includes this):

```nginx
include /etc/nginx/conf.d/*.conf;
```

Note: conf.d files must **not** contain an `http {}` block — they are already inside
the `http {}` block of `nginx.conf`.

### 5. Validate config (after SSL certs are in place)

```bash
nginx -t
# Expected: syntax is ok / test is successful
```

---

## What the Script Does

1. Reads `environment.conf` for port and hostname values
2. Renders the whole file set into a stage directory: the main file, the
   product files of the installed components (`INSTALL_COMPONENTS`:
   `REPORTS_ONLY` gets no `forms.conf`, `FORMS_ONLY` no `reports.conf`) and the
   three address snippets from `ADMIN_IP_RANGE` ([Files written](#files-written))
3. Keeps the optional block `#@FORMS_CLIENT_BEGIN@` … `#@FORMS_CLIENT_END@`
   (Forms client bundle) of `forms.conf` only when `FORMS_CLIENT_DIST=true` –
   otherwise the whole block is removed
4. Checks for any unresolved `##PARA##` placeholders (warns if found)
5. Lists every file with its state (`new`, `changed`, `same`) and shows
   `allow_admin.inc`; `--render-only <dir>` writes the set below `<dir>` and
   stops (review, test – nothing else changed, no root needed)
6. Installs Nginx via `dnf` if missing (asks for confirmation with `--apply`)
7. Enables Nginx for autostart (`systemctl enable nginx`) — does NOT start it
8. Creates `/etc/nginx/ssl/` directory (mode 700) for certificate storage
9. Backs up every file that changes before overwriting (as root – the
   directories are root-owned; a failed backup stops the run): the main file
   as `oracle-wls.conf.bak_<ts>`, the files in `oracle-wls.d/` and `ihw.d/` as
   dot files `.<name>.bak_<ts>` (no `*.conf` / `*.inc` glob loads them).
   Unchanged files are not touched
10. Deploys the set and creates `/etc/nginx/oracle-wls.d/` and `/etc/nginx/ihw.d/`.
    The main file includes `/etc/nginx/oracle-wls.d/*.conf` **inside the 443
    server block**; ORDS (`ords_N.conf`,
    [`12-APEX-Ords/05-setup-nginx.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/12-APEX-Ords/05-setup-nginx.sh)) and wlsmon (`wlsmon.conf`) add their
    own files there. Not below `conf.d/` – those files are loaded at `http{}`
    level, where `location` is not allowed. A product file of a component that
    is not installed is moved to its dot backup. An installation with the old
    one-file layout (before 2026-12-09) is migrated by the same run
11. `nginx -t` if the SSL certs are in place (checked as root – `/etc/nginx/ssl`
    is mode 700), then **reloads a running Nginx**; a failed `nginx -t`
    restores **every file of this run** at once (new files removed, moved
    files back; Nginx keeps running unchanged). Without
    certs (first installation) validation and reload follow with
    [`05-root_nginx_ssl.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/05-root_nginx_ssl.sh). Fixed 2026-10-23: run as oracle with sudo, the
    cert check and the backup failed silently and the new configuration was
    written but never loaded
12. Detects and disables conflicting `/etc/nginx/conf.d/default.conf`

---

## Template Variables

| Placeholder | Source | Default |
|---|---|---|
| `##SERVER_NAME##` | `WLS_SERVER_FQDN` (public name) + `hostname -f` if different (cloud / DNS alias – both names answer, the certificate needs the public one) | `hostname -f` (WARN when `WLS_SERVER_FQDN` is unset) |
| `##WLS_FORMS_PORT##` | `WLS_FORMS_PORT` | `9001` |
| `##WLS_REPORTS_PORT##` | `WLS_REPORTS_PORT` | `9002` |
| `##WLS_ADMIN_PORT##` | `WLS_ADMIN_PORT` | `7001` |
| `##SSL_CERT##` | derived | `/etc/nginx/ssl/fullchain.pem` |
| `##SSL_KEY##` | derived | `/etc/nginx/ssl/privkey.pem` |
| `##FORMS_CLIENT_URL_PATH##` | `FORMS_CLIENT_URL_PATH` (only `FORMS_CLIENT_DIST=true`) | `/formsWeb` |
| `##FORMS_CLIENT_DIR##` | `FORMS_CLIENT_DIR` (only `FORMS_CLIENT_DIST=true`) | `/srv/formsWeb` |

### Files written

| File | Context | Content |
|---|---|---|
| `/etc/nginx/conf.d/oracle-wls.conf` | http | `log_format ihw_timing`, `server_tokens off`, every `upstream`, port 80 redirect, the 443 server: TLS, `server_name`, `access_log`, proxy headers, start page, health check, `include /etc/nginx/oracle-wls.d/*.conf`, hidden files. Other scripts read `server_name`, `ssl_*` and `ihw_timing` here, so these stay in this file |
| `/etc/nginx/oracle-wls.d/weblogic_admin.conf` | server | `/console`, `/em` with `include /etc/nginx/ihw.d/allow_admin.inc` |
| `/etc/nginx/oracle-wls.d/forms.conf` | server | `/forms/`, Forms client bundle (not with `REPORTS_ONLY`) |
| `/etc/nginx/oracle-wls.d/reports.conf` | server | rwservlet admin commands with `include /etc/nginx/ihw.d/allow_admin_cmds.inc`, `/reports/` (not with `FORMS_ONLY`) |
| `/etc/nginx/ihw.d/allow_admin.inc` | in a location | one `allow` per `ADMIN_IP_RANGE` entry + `deny all`; `any` = `allow all` |
| `/etc/nginx/ihw.d/allow_admin_cmds.inc` | in a location | `allow 127.0.0.1` + the admin networks + `deny all`; `any` = `127.0.0.1` only |
| `/etc/nginx/ihw.d/allow_internal.inc` | in a location | loopback, the private ranges (`10/8`, `172.16/12`, `192.168/16`, `fc00::/7`) and the admin networks + `deny all`; used by `ORDS_N_INTERNAL_PATHS=true` |

The three snippets are the only place where addresses are written. Changing the
admin network: `04-root_nginx.sh --apply --admin-range <list>`. Why three and
not one: `any` has to open `/console` and `/em`, but never the Reports admin
commands. Concept and path list:
[nginx_as_secure_proxy.md](../../80-FMW-Architecture/nginx_as_secure_proxy.md). `include`
stands alone on its line, because the collectors expand only such lines.

### Admin network (`ADMIN_IP_RANGE`) – optional

`/console`, `/em` and the Reports admin web commands can be limited to the
admin network. That only helps where the admin PCs really sit in their own
network – many customer networks have no clean separation, so the
restriction is **optional**. It is asked by `04-` itself (not in the
interview, which stays short) and saved in `environment.conf`:

```bash
./09-Install/04-root_nginx.sh --apply                                   # ADMIN_IP_RANGE not set → menu
./09-Install/04-root_nginx.sh --apply --admin-range 10.10.10.0/24,10.10.10.50  # set / change directly
./09-Install/04-root_nginx.sh --apply --admin-range any                 # no IP restriction
```

| Menu choice | `ADMIN_IP_RANGE` | Effect |
|---|---|---|
| 1 Host network only (default) | network(s) of the interface with the default route, e.g. `10.10.10.0/24` | admin URLs only from the server's own subnet |
| 2 Own list | `CIDR/IP,CIDR/IP` (IPv4 / IPv6) | one `allow` line per entry in the snippets |
| 3 `any` | `any` | `/console`, `/em`: `allow all` (WebLogic login only) – WARN; Reports admin web commands: **localhost only** (`allow 127.0.0.1; deny all`) |

Without `--apply` the preview uses the host network (or the stored value).
An invalid value (not CIDR / IP / `any`) stops the script. Installations
before 2026-10-29 had the silent default `10.0.0.0/8` – a re-run of
`04- --apply` asks once and stores the answer.

All paths of the stack and their access class (public, internal, admin, not
routed): [nginx_as_secure_proxy.md](../../80-FMW-Architecture/nginx_as_secure_proxy.md).

### Reports admin web commands – not from outside

`/reports/` is proxied as a whole (report URLs of the users), but the admin
web commands of `rwservlet` are limited to localhost and `ADMIN_IP_RANGE` (with `any`: localhost only)
(test series of [81-reports_rwservlet_security.md](81-reports_rwservlet_security.md):
with `webcommandaccess=L2` they answered **without login through Nginx**;
with `L1` they still show server, job and environment details to anyone
who knows a password):

```nginx
# /etc/nginx/oracle-wls.d/reports.conf
location ~* ^/reports/rwservlet/(getserverinfo|showjobs|showenv|showmap|showauth|delauth|killjobid|parsequery|stopserver) {
    include /etc/nginx/ihw.d/allow_admin_cmds.inc;   # allow 127.0.0.1; allow <admin networks>; deny all;
    proxy_pass http://wls_reports;
}
```

- `getjobid`, `showjobid`, `showmyjobs` stay open – users fetch the output of
  their own jobs with them.
- Our status checks ([`01-Run/rwserver_status.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/01-Run/rwserver_status.sh), `05-ReportsPerformance/`,
  cookbooks) call `http://localhost:<WLS_REPORTS_PORT>` directly, not through
  Nginx – not affected.
- Existing installations: re-run `09-Install/04-root_nginx.sh --apply` (root);
  check from outside: `curl -k https://<host>/reports/rwservlet/getserverinfo`
  → HTTP 403.

### Start page `https://<host>/` (since 2026-11-05)

`04-` writes `/usr/share/nginx/ihw-html/index.html` from
[`09-Install/nginx-index.html.template`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/nginx-index.html.template). The server block serves it with an
exact-match location:

```nginx
location = / {
    root /usr/share/nginx/ihw-html;
    try_files /index.html =404;
    default_type text/html;
    charset utf-8;
    add_header Cache-Control "no-cache" always;
}
```

- **Own directory:** the package directory `/usr/share/nginx/html` is not
  used – its `index.html` is an RPM symlink to the Oracle Linux test page,
  and a package update could put it back.
- **Content:** the server name, a card "Forms client" with a link to
  `FORMS_CLIENT_URL_PATH` (only with `FORMS_CLIENT_DIST=true`), a card
  Oracle Reports ("started from the application"), and a card APEX with
  `/ords/` (only when `/etc/nginx/oracle-wls.d/ords*.conf` exists). There are
  **no** links to `/console` / `/em`.
- **Rewrite:** only when the content changed (apart from the date).
  Self-contained HTML (no external resources); edit the template.
- **Tested** in a private Nginx: `/` 200 `text/html; charset=utf-8`,
  `/nginx-health` unchanged. Live as root at a customer on 2026-11-06.

### Forms client bundle location (`FORMS_CLIENT_DIST=true`)

Static, read-only delivery of the client bundle (concept
[40-forms_client_distribution.md](40-forms_client_distribution.md)) in the
same HTTPS server block as `/forms/`:

```nginx
location /formsWeb/ {                        # FORMS_CLIENT_URL_PATH
    alias /srv/formsWeb/;                    # FORMS_CLIENT_DIR (oracle:oinstall 755)
    autoindex off;                           # no directory listing
    index index.html;                        # landing page written by 40- (else 403)
    types { application/json json; application/zip zip;
            application/java-archive jar; text/plain ps1;
            text/html html; image/x-icon ico; }
    charset utf-8;
    default_type application/octet-stream;   # dll, cmd (the browser downloads
                                             # FormsWeb-Install.cmd instead of showing it)
}
location = /formsWeb/manifest.json {         # checked on every client start
    alias /srv/formsWeb/manifest.json;
    default_type application/json;
    add_header Cache-Control "no-cache" always;   # revalidate; ETag -> HTTP 304
}
location = /formsWeb { return 301 /formsWeb/; }
```

- `manifest.json` has its own exact-match location instead of a nested
  regex location – `alias` and nested regex locations do not combine
  reliably in Nginx.
- Nginx sends `ETag` / `Last-Modified` for static files by default, so an
  unchanged manifest is answered with HTTP 304.
- Nginx only reads; the bundle is written by `40-` as oracle. SELinux
  enforcing (customer hosts): `httpd_sys_content_t` on `FORMS_CLIENT_DIR`.

---

### Access log with times (`ihw_timing`, since 2026-11-03)

The template defines `log_format ihw_timing` (http context, conf.d is
included inside `http{}`) and the HTTPS server writes
`access_log /var/log/nginx/access.log ihw_timing;` – the same file and
rotation as before, the `main` format of `nginx.conf` plus three fields at
the end:

```
... "curl/7.76.1" "-" rt=0.232 urt=0.232 uct=0.000
```

| Field | Variable | Meaning (seconds) |
|---|---|---|
| `rt` | `$request_time` | whole request as Nginx sees it (incl. sending to the client) |
| `urt` | `$upstream_response_time` | WebLogic answer; `-` = not proxied (redirect, static file) |
| `uct` | `$upstream_connect_time` | TCP connect to WebLogic; `0.000` with keepalive |

`rt` − `urt` = client / network side; `urt` ≈ `time-taken` of WebLogic. Use:
[forms_performance_analyse_tuning.md](../../80-FMW-Architecture/forms_performance_analyse_tuning.md).
The port-80 redirect server keeps the `main` format. Tested with a private
Nginx in front of WLS_FORMS (`nginx -t` + real requests); an existing host
gets it with `04-root_nginx.sh --apply` (re-render, backup, `nginx -t`,
reload).

By hand: the `log_format` block and the `access_log` line from the template
into `/etc/nginx/conf.d/oracle-wls.conf`, `nginx -t`, `systemctl reload nginx`.

## Flags

| Flag | Description |
|---|---|
| (none) | Show substituted config preview, make no changes |
| `--apply` | Install Nginx, deploy config, enable service |
| `--admin-range <list>\|any` | set `ADMIN_IP_RANGE` (saved in `environment.conf`), see [Admin network](#admin-network-admin_ip_range--optional) |
| `--render-only <dir>` | write the rendered file set below `<dir>` (tree of `/etc/nginx`) and stop; no root, nothing else changed, not together with `--apply` |
| `--help` | Show usage |

---

## Verification

```bash
# Config syntax (only after SSL certs are deployed by 05-root_nginx_ssl.sh)
nginx -t

# Verify ports and server_name match environment.conf
grep -E "server_name|upstream|proxy_pass|ssl_certificate" /etc/nginx/conf.d/oracle-wls.conf

# Product files and address snippets
ls /etc/nginx/oracle-wls.d/ /etc/nginx/ihw.d/
grep -v '^#' /etc/nginx/ihw.d/allow_admin.inc
# Expected: one allow line per ADMIN_IP_RANGE entry and "deny  all;"

# Effective configuration with every include resolved
nginx -T 2>/dev/null | grep -A3 "location /console"

# Way back: the backups of the run
ls -a /etc/nginx/conf.d/oracle-wls.conf.bak_* /etc/nginx/oracle-wls.d/.*.bak_* /etc/nginx/ihw.d/.*.bak_*

# Service enabled for autostart
systemctl is-enabled nginx
# Expected: enabled

# No conflicting default config
ls /etc/nginx/conf.d/
# Should NOT contain default.conf (only oracle-wls.conf)
```

---

## Notes

- Nginx is **not started** by this script — SSL certificates must be deployed first
- Run `05-root_nginx_ssl.sh --apply` to deploy certificates, validate, and start Nginx
- WebLogic `WL-Proxy-*` headers are required for correct client IP tracking and
  SSL-aware URL generation inside WebLogic (forms redirect URLs, cookie domains)
- Live test 2026-10-26 (spoofed headers via `curl`, `tcpdump -i lo` on the
  upstream ports): before the change every client-supplied `WL-*` /
  `X-WebLogic-*` / `tyrus-connection-id` header reached WebLogic and
  `X-Forwarded-For` was `6.6.6.6, <client>`; after it only `Host`,
  `WL-Proxy-Client-IP`, `WL-Proxy-SSL`, `X-Forwarded-For`, `X-Real-IP` with the
  real client address arrive on `/forms`, `/reports`, `/console`, `/em`.
- AdminServer `weblogic-plugin-enabled` (set 2026-10-26, domain template +
  live): `/console` / `/em` now redirect to `https://<FQDN>/…` directly –
  before, the AdminServer ignored `WL-Proxy-SSL` and redirected to `http://`
  first ([docs/08](08-oracle_setup_domain.md#adminserver-weblogic-plugin-enabled-since-2026-10-26))
- `HSTS` header is commented out in the template — enable only after verifying SSL works
  to avoid locking out users if the cert is replaced incorrectly

---

## References

| Topic | URL |
|---|---|
| Oracle APEX + Nginx + Tomcat proxy config (Windows, template concept) | <https://www.pipperr.de/dokuwiki/doku.php?id=prog:oracle_apex_nginx_tomcat_ords_install_windows_server> |
| GitLab on Oracle Linux 9 – Nginx reverse proxy + SSL handling | <https://www.pipperr.de/dokuwiki/doku.php?id=prog:gitlab_oracle_linux_9> |
| Easy-RSA CA on Oracle Linux 9 – SSL certificate creation with simple tools | <https://www.pipperr.de/dokuwiki/doku.php?id=linux:ca_on_oracle_linux_9> |
