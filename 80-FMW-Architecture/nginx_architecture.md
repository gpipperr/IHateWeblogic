---
title: "Nginx in Front of WebLogic – Architecture, Linux vs Windows, Patching, Security"
description: "Nginx as the web tier of Oracle Forms & Reports on WebLogic: role, basics, the differences between the Linux package and the Windows build, who patches it, the security advisories of nginx.org and which directive makes them relevant."
---

# Nginx in front of WebLogic – architecture, Linux vs Windows, patching, security

Nginx is the web tier of every environment this library builds and of most
environments it analyses: TLS ends there, WebLogic stays on the loopback
interface. This page is the one place for the background. The install steps
are in [`09-Install/docs/04-root_nginx.md`](../09-Install/docs/04-root_nginx.md)
and [`05-root_nginx_ssl.md`](../09-Install/docs/05-root_nginx_ssl.md), the
security model of the whole stack in [security_overview.md](security_overview.md).

**The name and where it comes from.** "nginx" is read "engine x"; the product
is an open source web server and reverse proxy, originally written by Igor
Sysoev and distributed under the 2-clause BSD licence (**documented**,
nginx.org). The first public version 0.1.0 is of 2004-10-04 (**documented**,
nginx.org change log), and since the takeover announced on 2019-03-11 the
company behind it belongs to F5 (**documented**, F5 press release).

Statements are marked as described in [README.md](README.md)
(**confirmed (live)** = seen on the test host or at a customer, with date;
**documented** = nginx.org or the named source; **assumption** = to be checked).

---

## 1. Role in this library

```
 Browser / Forms client                                        one host
        |  https :443 (http :80 -> redirect)
        v
 +------------------------------------------------------------------------+
 |  Nginx  (TLS end, routing, access)                                     |
 +---+----------+-----------+----------------+---------------+------------+
     | /forms   | /reports  | /em /console   | /ords, /i/    | /formsWeb/
     |          |           | (admin         | (static)      | (static client
     |          |           |  networks only)|               |  bundle)
     v          v           v                v               v
  WLS_FORMS  WLS_REPORTS  AdminServer      ORDS            files on disk
  :9001      :9002        :7001            :8081

  all upstream ports on 127.0.0.1
```

- Nginx is the **only** process of the middleware stack that listens on the
  network; WebLogic, ORDS and the Reports server bind to `127.0.0.1`
  ([weblogic_middleware_architecture.md §2](weblogic_middleware_architecture.md#2-big-picture)).
  Other services of the host, such as sshd, are outside this page.
  A WebLogic port reachable past Nginx is a finding of the checks and reports.
  Which path is open to whom: [nginx_as_secure_proxy.md](nginx_as_secure_proxy.md).
- It replaces the Oracle HTTP Server (OHS): the OHS binaries stay in the Oracle
  Home and are patched with the Oracle cycle, but no OHS instance runs
  ([weblogic_middleware_architecture.md §3.7](weblogic_middleware_architecture.md#37-infrastructure-components-in-every-home--installed-deployed-reachable)).
- Nginx is **not an Oracle product**: no Oracle patch, and no line in KA1182,
  the My Oracle Support note that lists the patches every Fusion Middleware
  home needs per patch cycle ([oracle_patch_basics.md §1](oracle_patch_basics.md#1-the-cycle)).
  Who patches it depends on how it was installed: section 3.

## 2. Basics

| Topic | What to know |
|---|---|
| Processes | one **master** (reads the configuration, owns the listen sockets, root / service account) and **worker** processes (handle the requests, unprivileged user on Linux) |
| Configuration | `nginx.conf` + `include` files; this library: `/etc/nginx/conf.d/oracle-wls.conf`, `/etc/nginx/oracle-wls.d/*.conf` (one file per product: WebLogic admin, Forms, Reports, ORDS, wlsmon) and `/etc/nginx/ihw.d/*.inc` (the addresses, [nginx_as_secure_proxy.md](nginx_as_secure_proxy.md) §5). `server` blocks are chosen by listen address + `server_name`, `location` blocks by the longest prefix / first matching regex |
| Inheritance trap | `proxy_set_header` of a `server` is inherited by a `location` **only if that location sets none itself**: one single line in a location drops all inherited headers ([04-root_nginx.md](../09-Install/docs/04-root_nginx.md)) |
| Test / show | `nginx -t` (syntax + files), `nginx -T` (the configuration with all includes), `nginx -V` (version, OpenSSL it was **built** with and **runs** with, modules) |
| Reload vs restart | `reload` starts new workers with the new configuration; a new **binary** or a new **OpenSSL library** needs a **restart**. After an OpenSSL update a reload keeps the old library in memory |
| Logs | `access.log` / `error.log`; the library's format adds upstream times (`urt`, `uct`), see [04-root_nginx.md](../09-Install/docs/04-root_nginx.md) |

## 3. Linux and Windows – two different products to operate

"Collector" on this page means the scripts `collect_fmw_env.sh` / `.ps1`
(section 6).

| | Linux (Oracle Linux 9, this library) | Windows (customer environments) |
|---|---|---|
| Source | OS package `nginx` (AppStream) | zip of nginx.org, unpacked by hand |
| Who patches | the OS: `dnf update` / `dnf update --security` | **nobody**, only when somebody replaces the directory |
| Version number | old on purpose: the distribution **backports** fixes. Test host 2026-12-07: `nginx-1.20.1-28.0.1.el9_8.6`. "1.20.1" says nothing about the patch level (**confirmed (live)**) | the version **is** the patch level |
| How to know it is safe | open security advisories of the OS for `nginx*` / `openssl*` (collector, `dnf updateinfo`) | compare the version with the fixed versions of nginx.org (section 5) |
| OpenSSL | shared library of the OS, patched with `openssl*`; Nginx needs a restart | **linked into `nginx.exe`**: an OpenSSL fix arrives only with a new Nginx build |
| Start | systemd unit `nginx.service` | no service of its own: a wrapper (NSSM, WinSW) that hides the program – setup, parameters and the traps: [nginx_windows.md §2](nginx_windows.md#2-autostart--nginx-as-a-service-with-nssm) |
| Log rotation | logrotate of the package (`/etc/logrotate.d/nginx`, timer) | **none** – a scheduled task under the account of the service has to do it: [nginx_windows.md §3](nginx_windows.md#3-log-files--nobody-rotates-them) |
| Account | master root, workers `nginx` | the service account, often `LocalSystem` (more than needed) |
| Layout | `/etc/nginx`, `/var/log/nginx`, `/usr/share/nginx` | one directory with `conf\`, `logs\`, `html\`, `temp\`; versioned directory and a link the service points to: [nginx_windows.md §1](nginx_windows.md#1-layout--a-versioned-directory-and-a-link) |
| Limits | – | nginx.org calls the Windows version a **beta**: only `select()` / `poll()`, only one worker does the work, **no UDP and so no QUIC / HTTP/3**; "high performance and scalability should not be expected" (**documented**, nginx.org "nginx for Windows") |
| Update | `dnf update 'nginx*' 'openssl*'`, `nginx -t`, `systemctl restart nginx` | side by side, see section 4 |

For a Forms / Reports environment with some hundred users the Windows build is
enough as a reverse proxy. The point is not the performance but that **nobody
notices when it gets old**.

**The test host shows it** (**confirmed (live)** 2026-12-07 – before and after
the update of that day; `dnf updateinfo list --security` / `info` from the dnf
cache, `rpm -q --changelog nginx`, `nginx -v` / `-V`):

| | Before (morning) | After `dnf update --security 'nginx*' 'openssl*'` + restart (11:02) |
|---|---|---|
| Package | `nginx-1.20.1-28.0.1.el9_8.6`, built 2026-09-11 | `nginx-1.20.1-32.0.2.el9_9.2`, built 2026-11-23 |
| `nginx -v` | `nginx/1.20.1` | `nginx/1.20.1` – **unchanged** |
| OpenSSL | `openssl-3.5.8-2.0.1.el9_8` | `openssl-3.5.9-1.0.1.el9_9`; `nginx -V`: OpenSSL 3.5.9 |
| Open advisories for nginx | **3**: ELSA-2026-98529 (Important, 2026-11-19), ELSA-2026-500651 (Important, 2026-11-20), ELSA-2026-100748 (**Critical**, 2026-11-23) | **none** |
| Open advisory for openssl | ELSA-2026-98484 (Moderate) | none |
| CVEs named in the package changelog | 15, none of October / November 2026 | 22 – added: CVE-2026-123007, -123633, -123634, -113425, -118899, -97205, -15176 |
| Forms URL through Nginx after the restart | – | HTTP 200 |

What the example says:

- **`nginx -v` is the same before and after** ("1.20.1"). Only the release part
  of the package (`-28…` / `-32…`), the advisories and the changelog tell a
  patched host from an unpatched one. A version compare against nginx.org
  would call both hosts hopelessly old – and both verdicts would be wrong in a
  different way.
- The host was **not** patched for the November fixes for two weeks although
  the package was in the repository: nobody ran the update. "The OS patches
  it" means "the OS *can* patch it" – the open advisories are what a check has
  to read (collector block *Nginx patch facts*, customer patch report).
- Not every advisory of nginx.org shows up in the package: the changelog does
  not name the HTTP/3, `ssl_early_data` or session-ticket CVEs – features
  that came after 1.20 (section 5.1, column "Vulnerable"). For the others
  that it does not name (CVE-2026-125283, -123640) no OS advisory is open
  either; whether the distribution rates 1.20.1 as not affected is not stated
  in the package (**assumption**).
- A **restart** after the update: the OpenSSL library changed (section 2).

## 4. Patching

**Release lines** (**documented**, nginx.org): *stable* = even minor version
(1.28, 1.30), gets only important fixes; *mainline* = odd minor (1.29, 1.31),
gets everything first. Production: stable. A stable line is **replaced** by the
next one (1.28 → 1.30) and the old line gets no more fixes: of the advisories of
October / November 2026 none was fixed in 1.28.x.

**Minimum versions** (state 2026-12-14, set per patch cycle in
[`09-Install/oracle_software_version.conf`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/oracle_software_version.conf):
`NGINX_VERSION_MIN_STABLE`, `NGINX_VERSION_MIN_MAINLINE`):

| Line | Minimum | Why |
|---|---|---|
| stable | **1.30.9** | 2026-12-09, closes six CVEs, one of them in TLS 1.3 keepalive connections; 1.30.8 (2026-11-23) CVE-2026-132779, 1.30.7 (2026-11-18) the ten CVEs of that day |
| mainline | **1.31.11** | same fixes |

The minimum versions apply only to a Windows zip and to an own build. For the
Linux package the advisories of the OS decide (section 3).

**Update on Windows** (administrator, maintenance window; all applications behind
Nginx are away for about a minute; the customer cookbooks carry the commands):

1. download the current stable zip **and its PGP signature** from nginx.org
   (link "pgp" next to the zip, `nginx-<version>.zip.asc`) and verify it with
   the nginx signing keys, for example with Gpg4win:
   `gpg --verify nginx-<version>.zip.asc nginx-<version>.zip`. There is no
   checksum file. After the verification note `Get-FileHash` of the zip; this
   hash is enough to check the copies for further hosts;
2. unpack it **next to** the old directory (`C:\srv\nginx-<version>`);
3. in the new directory rename the delivered `conf\` to `conf_default`, then
   copy the own `conf\`, the own pages of `html\` and own directories from the
   old directory (certificates only if they live inside);
4. `nginx.exe -t -p <new directory>\`: the configuration is valid with the
   new version, nothing is switched yet. Absolute paths in the configuration
   that go through the link (`C:\srv\nginx\...`) still point to the old
   directory in this test;
5. stop the service, switch the link (`cmd /c rmdir` + `mklink /D`, never
   `Remove-Item` on a link), start the service. The service wrapper stays
   untouched because it points to the link;
6. check: `nginx -v`, start time of the process, the Forms / Reports / ORDS
   URLs through Nginx, `error.log`. The new directory starts with an empty
   `logs\`; the logs up to the switch stay in the old directory;
7. way back: switch the link to the old directory. After the acceptance save
   the old `logs\` (archive or copy), then delete the old directory.

**Update on Linux:** `dnf update --security 'nginx*' 'openssl*'`, `nginx -t`,
`systemctl restart nginx` (restart, not reload, when `openssl` changed).

**Per patch cycle** (part of the cycle analysis,
[patch_cycle_analysis_skill.md](../10-Monitoring/patch_cycle_analysis_skill.md)):
read the advisory page of nginx.org, raise the two minimum variables and the
advisory list of the customer patch analysis when a new fixed version exists.

## 5. Security

### 5.1 Advisories of nginx.org, October to December 2026

Source: nginx.org security advisories (vulnerable range, fixed in), read
2026-12-14. The page gives neither date nor severity; the dates are from the
nginx.org news. "critical" = CVSS v4.0 **9.2** as rated by F5, quoted by SecPod
and Wiz. CERT-EU 2026-022 and Cisco give **8.1** for the same CVEs (Cisco:
CVSS v3.1) (**documented**). No advisory is Windows specific; the code base is
the same, so they apply to the Linux and the Windows build alike (except
QUIC / HTTP/3, which the Windows build does not have).

| Release | CVE | Topic | Vulnerable | Relevant when |
|---|---|---|---|---|
| 1.30.9 / 1.31.11 (2026-12-09) | CVE-2026-141128 | worker crash in TLS 1.3 keepalive connections | 1.13.0 – 1.31.10 | TLS 1.3 (default) |
| | CVE-2026-137663 | use-after-free when a subrequest starts while the request body is discarded | 0.8.21 – 1.31.10 | modules with subrequests, not visible in the collected directives |
| | CVE-2026-141133 | memory disclosure via `$document_root` | 0.7.44 – 1.31.10 | `root` / `alias` with variables |
| | CVE-2026-141132 | buffer overflow with `underscores_in_headers` | 1.23.0 – 1.31.10 | FastCGI, SCGI or uwsgi behind Nginx |
| | CVE-2026-141135 | use-after-free in HTTP/3 with OCSP | 1.25.0 – 1.31.10 | QUIC listener (not on Windows) |
| | CVE-2026-141138 | buffer overflow in the mp4 module | 1.21.4 – 1.31.10 | `mp4` |
| 1.30.8 / 1.31.10 (2026-11-23) | CVE-2026-132779 | CPU load in TLS 1.3 with `ssl_early_data` | 1.21.4 – 1.31.9 | `ssl_early_data on` |
| 1.30.7 / 1.31.9 (2026-11-18) | CVE-2026-123007 **critical** | memory corruption in HTTP/2 flow control | 1.9.5 – 1.31.8 | a listener with HTTP/2 |
| | CVE-2026-123633 **critical** | use-after-free in HTTP/2 | 1.19.7 – 1.31.8 | a listener with HTTP/2 |
| | CVE-2026-121810 **critical** | use-after-free in HTTP/3 | 1.25.0 – 1.31.8 | QUIC listener (not on Windows) |
| | CVE-2026-123634 **critical** | use-after-free in the resolver | 0.6.18 – 1.31.8 | `resolver` |
| | CVE-2026-113425 **critical** | use-after-free in the mail proxy | 0.5.33 – 1.31.8 | `mail { }` |
| | CVE-2026-118899 | endless loop reading a request body over TLS 1.3 | 1.13.0 – 1.31.8 | TLS 1.3 (default) |
| | CVE-2026-125283 | buffer overflow, `alias` with `try_files` | 0.9.6 – 1.31.8 | both in one location |
| | CVE-2026-120967 | SNI bypass with client certificates in `stream` | 1.25.5 – 1.31.8 | `stream { }` |
| | CVE-2026-123640 | validation in `ssl_preread` | 1.15.2 – 1.31.8 | `ssl_preread on` |
| | CVE-2026-120993 | NULL pointer with PROXY protocol v2 | 1.31.4 – 1.31.8 | mainline only, `proxy_protocol` |
| 1.30.6 / 1.31.7 (2026-10-14) | CVE-2026-15176 | buffer overflow, `alias` with `rewrite` | 0.1.29 – 1.31.6 | both in one location |
| | CVE-2026-93479 | buffer overflow in script evaluation | 1.30.0 – 1.30.5, 1.31.2 – 1.31.6 | `rewrite` / `if` / `set` (**assumption**) |
| | CVE-2026-95101 | request body injection in HTTP/3 | 1.25.0 – 1.31.6 | QUIC listener (not on Windows) |
| | CVE-2026-97629 | session forgery with TLS session tickets | 1.23.2 – 1.31.6 | session tickets (default on); the nginx.org news name the **key rotation** of the tickets. Whether the default alone is enough: **assumption**, read the F5 advisory |
| | CVE-2026-97205 | use-after-free with AIO | 0.8.11 – 1.31.6 | `aio`; the nginx.org news name it together with the SSI module (**assumption**: `aio` alone is enough) |

Reading the word "critical": for CVE-2026-123633 Unit 42 describes a denial of
service; code execution according to F5 only when ASLR is switched off or
bypassed (**documented**, Unit 42).

The advisory page lists more (21 further CVEs of 2026 before October, 43 in
2026 altogether). An Nginx **1.28.2**, a Windows build of February 2026, was
found on customer hosts in December 2026. The rule list of the customer patch
analysis (section 6: the advisories of nginx.org of 2024 – 2026 with their
ranges and the fix per release line) counts **38** open advisories for it
(**confirmed (live)** 2026-12-14, recounted with the list of that day):

- **37 of the 43 of 2026.** Not counted: CVE-2026-120993, -93479, -90439,
  -42530, -42926 (ranges of other release lines) and CVE-2026-1642 (fixed in
  1.28.2).
- **1 of 2025:** CVE-2025-53859 (buffer overread in the mail SMTP module,
  vulnerable 0.7.22 – 1.29.0). nginx.org names only the mainline fix
  (1.29.1+), no stable one, so by the range 1.28.2 is inside. Whether the 1.28
  line got the fix is not stated (**assumption** – it counts as open until
  nginx.org says otherwise); it needs the `mail` module, which a reverse proxy
  for WebLogic does not use.

The count is a pure version compare; which of them matter on a host depends on
the directives (column "Relevant when" above, section 5.2).

Workarounds until the update (**documented**, vendor advisories in section 7):
HTTP/2 off (`http2 off`, no `http2` on `listen`) for CVE-2026-123007 / -123633;
no QUIC listener for the HTTP/3 ones; `ssl_early_data off` (the default).

### 5.2 What the template of this library uses

[`09-Install/nginx-wls.conf.template`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/nginx-wls.conf.template)
(**confirmed (live)** 2026-12-07, feature scan of the collector on the test host).

The table says which feature opens a path. A CVE applies only when, in
addition, the version is inside its vulnerable range (Windows zip, own build)
or the OS advisory is open (Linux package, section 3).

| Feature | In the template | Consequence |
|---|---|---|
| HTTP/2, HTTP/3, `ssl_early_data`, `resolver`, `stream`, `mail`, `aio`, `ssi` | **not used** | the critical CVEs of November 2026 have no path here |
| TLS | `ssl_protocols TLSv1.2 TLSv1.3` | path for CVE-2026-118899 (TLS 1.3 request body) and CVE-2026-141128 (TLS 1.3 keepalive), both from 1.13.0 |
| `alias` | yes: Forms client bundle, static files (7 lines) | relevant only together with `try_files` / `rewrite` in the same location; none in the template |
| rewrite module (`return`, `if`, `set`) | yes | path for CVE-2026-93479, only in 1.30.0 – 1.30.5 and 1.31.2 – 1.31.6 |
| session tickets | default (on) | path for CVE-2026-97629 (from 1.23.2; see the assumption in 5.1) |
| Headers to WebLogic | `X-Forwarded-For` overwritten, `WL-Proxy-*` / `X-WebLogic-*` of the client stripped | a client cannot fake its address or WebLogic plug-in headers |
| Version in the answers | `server_tokens off` (http context, since 2026-12-07) | `Server: nginx` instead of `nginx/<version>`, also on Nginx's own error pages. Test host before: `Server: nginx/1.20.1` – after the update of that day a wrong hint, the package was patched (**confirmed (live)** 2026-12-07). It closes no hole, it only stops telling the patch level |
| Admin paths | `/console`, `/em`, Reports web commands only from `ADMIN_IP_RANGE` | [81-reports_rwservlet_security.md](../09-Install/docs/81-reports_rwservlet_security.md); all paths and their access class: [nginx_as_secure_proxy.md](nginx_as_secure_proxy.md) |

For the test host (OS package based on 1.20.1) this means: by the upstream
range CVE-2026-97629 and CVE-2026-93479 do not apply, the base version is older
than the first vulnerable one. CVE-2026-118899 is inside the range; there the
OS advisory decides – ELSA-2026-100748 names it; it was open on the test host
until the update of 2026-12-07 (section 3).

A customer configuration can differ. The collector reads the directives
(section 6) and the patch report says per CVE "relevant here: yes / no".

### 5.3 Windows extras

Operating Nginx on Windows (service with NSSM, log rotation, layout) has its
own page: [nginx_windows.md](nginx_windows.md). The security points in short:

- service account: not `LocalSystem`, but a normal account with read rights on
  the Nginx directory and write rights on `logs\` / `temp\`;
- the Nginx directory and the private key writable only for administrators and
  that account (the collector lists who may write);
- no second, older copy next to the active one after the acceptance: an old
  copy can be started by mistake and is never patched;
- `server_tokens off` in the `http` block (hides the version in error pages
  and the `Server` header). Not Windows specific – the template of this
  library sets it since 2026-12-07 (section 5.2); a hand-built `nginx.conf` on
  Windows usually does not.

## 6. What checks it

| Where | What |
|---|---|
| [`09-Install/04-root_nginx.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/04-root_nginx.sh) | installed configuration against the template (without `--apply`) |
| Collector `collect_fmw_env.sh` / `.ps1`, file `61_webserver.txt` | routes, TLS settings; block **Nginx patch facts** (version, release line, origin: OS package / own build / manual install Windows, OpenSSL, binary date, service, who may write, restart pending); blocks **Nginx service parameters** (Windows) and **Nginx log files** with the rotation state (since 2026-12-07.3, [nginx_windows.md §4](nginx_windows.md#4-update-hardening-checks)); block **Nginx feature directives** (since collector version 2026-12-07.2: `http2`, `http3_quic`, `ssl_early_data`, TLS 1.3, `resolver`, `alias`, `try_files`, rewrite module, session tickets, `aio`, `ssi`, `stream`, `mail` ...; yes / no, never a value) |
| Customer patch report, sections 6.2 and 8.4 | Linux package: open OS advisories for nginx / openssl. Installed by hand: the version against the advisory list of nginx.org (the "rule list"): a table "CVE, topic, fixed in, severity, relevant here" and the update steps for the platform |
| Environment report, "Architecture at a glance" | routes, certificates, which WebLogic port is reachable past Nginx |

[`04-root_nginx.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/04-root_nginx.sh)
also reports whether `server_tokens off` is active and warns about a second
line that would make `nginx -t` fail.

Open: the same version / directive check for library hosts under `02-Checks/`
and as a status field of `11-wlsmon`, see [TODO.md](https://github.com/gpipperr/IHateWeblogic/blob/main/TODO.md).

## 7. Sources

All links checked 2026-12-07 (HTTP 200, title matches).

**nginx.org (primary)**

- Name, author, licence: <https://nginx.org/en/>; first public version 0.1.0 of 2004-10-04: <https://nginx.org/en/CHANGES-1.0>
- Security advisories (vulnerable range, fixed in): <https://nginx.org/en/security_advisories.html>
- News (release dates): <https://nginx.org/>
- Download (current stable / mainline, Windows zip and PGP signature): <https://nginx.org/en/download.html>
- nginx for Windows (known issues, beta status): <https://nginx.org/en/docs/windows.html>

**CERTs and vendors (severity, workarounds)**

- CERT-EU Security Advisory 2026-022: <https://cert.europa.eu/publications/security-advisories/2026-022/>
- CIS Advisory 2026-136: <https://www.cisecurity.org/advisory/multiple-vulnerabilities-in-nginx-could-allow-for-remote-code-execution_2026-136>
- AhnLab ASEC: <https://asec.ahnlab.com/en/96662/>
- Cisco, nginx vulnerabilities November 2026: <https://sec.cloudapps.cisco.com/security/center/content/CiscoSecurityAdvisory/cisco-sa-nginx-nov-2026-e8jska2s>
- Wiz Research (CVE-2026-123633 / -123007): <https://www.wiz.io/blog/nginx-http2-rce-vulnerabilities>
- Palo Alto Unit 42 (CVE-2026-123633): <https://unit42.paloaltonetworks.com/cve-2026-123633-nginx-http2-vulnerability/>
- SecPod, overview November 2026 with workarounds: <https://www.secpod.com/learn/security-research/10-nginx-vulnerabilities-disclosed-in-november-2026-impact-exploit-status-and-remediation>
- F5 press release of 2019-03-11, "F5 Acquires NGINX to Bridge NetOps & DevOps": <https://www.f5.com/company/news/press-releases/f5-acquires-nginx-to-bridge-netops-devops>

**Related documents in this repository**

- [`09-Install/docs/04-root_nginx.md`](../09-Install/docs/04-root_nginx.md), [`05-root_nginx_ssl.md`](../09-Install/docs/05-root_nginx_ssl.md): install, template, log format, certificates
- [nginx_windows.md](nginx_windows.md): Nginx on Windows – service with NSSM, log rotation, layout
- [security_overview.md](security_overview.md): security model, hardening by layer
- [certificates_trust_stores.md](certificates_trust_stores.md): certificates of the web tier
- [ords_architecture.md](ords_architecture.md): ORDS / APEX behind the same Nginx
- [oracle_patch_basics.md](oracle_patch_basics.md): what the Oracle cycle patches (and what not)
