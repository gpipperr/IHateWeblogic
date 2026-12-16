---
title: "Oracle Forms Standalone Launcher (FSAL) – 12c and 14c"
description: "Oracle Forms Standalone Launcher (FSAL) for Forms 12.2.1.19 and 14.1.2: frmsal.jar, client Java, TLS trust stores (formstruststore, -cert_truststore, -autoImportCert, Windows-ROOT), auto-update, proxy, cache, troubleshooting."
---

# Oracle Forms Standalone Launcher (FSAL) – 12c and 14c

> Certificates, keys and trust stores of the whole stack (terms, where what lives, who needs what, customer PKI / TLS interception): [certificates_trust_stores.md](certificates_trust_stores.md)

FSAL is the way Forms 14.1.2 is meant to be started: a small jar
(`frmsal.jar`) on the client PC that runs the Forms client in a plain Java
process, without browser and without Java Web Start. This page collects what
an administrator has to know about it – Java version, the jar itself, TLS
trust, code signing, proxy, cache, errors – and marks where 12c and 14c
differ. The server side of a session (servlet, `frmweb`) is in
[forms_runtime_architecture.md](forms_runtime_architecture.md); how this
library distributes the client is in
[40-forms_client_distribution.md](../09-Install/docs/40-forms_client_distribution.md).

Markers as in [README.md](README.md): **documented** (Oracle source, list at
the end: [PDF] = FSAL brief 12.2.1.19, [WF14] = *Working with Oracle Forms*
14.1.2, [RN14] = Forms 14.1.2 release notes), **confirmed (code)** = read from
Oracle's `formsweb.cfg` template of 14.1.2, **confirmed (live)** = test host or
customer case, **assumption**, **open**.

---

## 1. What FSAL is

FSAL is a Java application that loads the Forms client jars from the server and
runs the session in its own window:

```
java -jar frmsal.jar -url "https://<host>/forms/frmservlet?config=standaloneapp"
```

It "does not rely on the Java Deployment technologies (e.g. Plug-in, Web
Start, etc.)" and needs only a Java runtime on the user's machine
(**documented**, [PDF] p.4). The `config=` section of `formsweb.cfg` must carry
the FSAL keys of Oracle's `[standaloneapp]` (`baseSAAfile=basesaa.txt`); for
WebUtil the section needs `baseSAAfile=webutilsaa.txt`, as in
`[webutil_standaloneapp]` – a `WebUtilArchive` in `[default]` alone loads no
WebUtil jar into FSAL (**confirmed (code)**, template; checked by
[`40-oracle_forms_client_bundle.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/40-oracle_forms_client_bundle.sh)).

Oracle does not intend FSAL for unattended use: "not intended and not
recommended to be used for non-interactive purposes (e.g. unattended load
testing)" (**documented**, [PDF] p.7) – load tests:
[fmw_load_test.md](fmw_load_test.md).

## 2. 12c and 14c side by side

| Topic | 12c (12.2.1.x) | 14c (14.1.2) | Evidence |
|---|---|---|---|
| FSAL available | since 12.2.1.0 | yes – the preferred client | documented [PDF] p.4, [WF14] |
| Client Java | Oracle Java 8 (brief assumes 8u341+), 8 as 32 / 64 bit, 11+ only 64-bit JDK; certified version per Forms release | Java 17 or newer, 64 bit only | documented [PDF] p.6, [WF14] |
| Own runtime (`jdeps` / `jlink`) | mentioned from Java 11 | "Custom JRE Support", Java 17+ | documented [PDF] p.6, [WF14]; ours: [java_jlink_forms_env.md](java_jlink_forms_env.md) |
| Certificate importer, `formstruststore`, `-cert_truststore`, `-autoImportCert` | from **12.2.1.19** ("Beginning with Forms 12.2.1.19, FSAL provides two options …") | yes | documented [PDF] p.12, [WF14] |
| `-bypassHostnameVerification` | – | new, "strongly discouraged for production cases" | documented [RN14], [WF14] |
| `-clearcache` | listed in the 12.2.1.19 brief | listed as new in the 14.1.2 release notes (`-clearCache`) | documented [PDF] p.20, [RN14] – the two sources disagree on the version |
| Self-update of `frmsal.jar` (`fsalEnableAutoUpdate`, update dialog `fsalUpdateDialogText`) | – | new: "auto-updating within the same major release (for example, for patch updates)" | documented [RN14]; keys **confirmed (code)** in the template comments |
| `restrictedURLparams=ALL` in `formsweb.cfg` (only `config=` in the URL) | FSAL fixed by the QPR 39888613 (bug 37623466) | FSAL fixed by the QPR 39842516 (Sep 2026), in 40313904; tested 2026-12-16: `form=` in the URL → FRM-93150 | documented (patch READMEs); 14c **confirmed (live)**, [forms_runtime_architecture.md §2.2](forms_runtime_architecture.md#22-url-parameters--restrictedurlparams) |
| Server-side minimum Java (`fsalJavaVersion`) | yes | yes – but Oracle's template still sets `java_version=1.8+` / `fsalJavaVersion=%java_version%`, so nothing is enforced | **confirmed (code)** template + deployed file of the test host |
| Protocol handler `fsal://` / `fsals://` | from 12.2.1.19 (registry entries in `HKCR`, administrator) | not mentioned in the 14.1.2 sources read | documented [PDF] p.10; 14c **open** |
| Single sign-on with FSAL (`ssoMode`, `ssoSaa*`) | from 12.2.1.4 | yes | documented [PDF] p.5 / p.17 |
| JavaScript integration | add-on WJSI from 12.2.1.3 | not checked | documented [PDF] p.5; 14c **open** |
| Signer check via `java.policy` + `-Djava.security.manager` | "for legacy purposes only", deprecated after Java 11 | desupported from Oracle Java 24 | documented [PDF] p.16, [WF14] |
| Audio | Java 11+ needs JavaFX (Gluon) | Java 8 builds from April 2025 without JavaFX → audio only with FSAL + Java 17 + third-party JavaFX | documented [PDF] p.9, [RN14] |
| `sign_webutil` script | shipped | desupported – sign with `jarsigner` | documented [RN14]; [forms_jakob_webutil.md §8](forms_jakob_webutil.md#8-signing--how-oracle-intends-it) |
| Java Web Start / browser applet | Web Start with Java 8 `javaws`; applet with the Java Plug-in | Java Plug-in desupported, embedded applet "no longer recommended"; Web Start still needs Java 8 `javaws` or OpenWebStart | documented [RN14], [forms_jakob_webutil.md §10](forms_jakob_webutil.md#10-who-checks-the-signature--and-against-what) |

## 3. `frmsal.jar` – one jar per server

- **Version specific.** "it is not supported to use frmsal.jar from one
  installation against another"; a checksum binds the jar to the server and
  its Forms version – a jar downloaded from a Windows server does not run
  against a Linux server and the other way round (**documented**, [PDF] p.5).
  The client platform does not matter.
- **Where from.** Every installation serves a usage page with a download
  link: `https://<host>/forms/html/fsal.htm` (**documented**, [PDF] p.5).
- **Checksum check.** `fsalcheck=true` (Oracle default in `[default]` and the
  FSAL sections) compares the client's jar with the one on the server;
  "Setting to false will also disable automatic updating of the launcher" –
  Oracle: setting it to false "is not recommended" (**confirmed (code)**,
  template comment).
- **After a Forms patch.** A Forms QPR can replace `frmsal.jar` on the server.
  A PC that keeps an old local copy then failed with "signer information does
  not match" – `fsalcheck=true` did not catch it (**confirmed (live)**,
  customer case 12c, 2026-11-02). 14c updates the jar itself within the same
  major release (**documented**, [RN14]); where it writes the new jar and how
  that works with a read-only or versioned jar location: **open** (client
  test). Before a Forms QPR: know how the jar gets to the PCs. CSPU December
  2026: Forms QPR 40313904 ships a new `frmsal.jar` (`bdd10648…` →
  `7fa5db30…`); with this library's client bundle `40- --apply` switched the
  manifest and the Windows client updated itself – Forms start, login and
  form OK (**confirmed (live)** 2026-12-16).

## 4. TLS trust – four variants

FSAL needs the CA of the server certificate in "the Java TrustStore that is
being used by FSAL", for a chain possibly more than the root (**documented**,
[PDF] p.12, [WF14]). A certificate of a public CA is already known to the
client's Java; an own or company CA is not. Which CA to use (public, company,
self-signed) is decided in
[forms_jakob_webutil.md §9](forms_jakob_webutil.md#9-which-certificates-are-needed);
Nginx has to send the full chain, and a TLS-intercepting proxy brings its own
CA ([certificates_trust_stores.md §6](certificates_trust_stores.md#6-customer-case-own-pki-and-a-tls-interception-firewall)).

| Variant | How | 12c | 14c | Evidence | Assessment |
|---|---|---|---|---|---|
| **A – certificate importer** (default, `-cert_truststore forms`) | unknown certificate → dialog, the user clicks *OK* → FSAL stores it in `C:\Users\<user>\Oracle\forms\formstruststore`; "Changing the name of the generated TrustStore is not supported"; password `changeit`; `keytool` works on it | from 12.2.1.19 | yes | documented [PDF] p.12–13, [WF14] | works without preparation, but per user and per profile, and it teaches users to click *OK* on certificates – a manipulated connection gets the same dialog |
| **B – `-autoImportCert true`** | like A, without the dialog | from 12.2.1.19 | yes | documented: "This option is not recommended and is provided mostly for testing purposes"; "ignored if cert_truststore is set" | **never in production** – FSAL then trusts any certificate silently, also that of a man in the middle; with WebUtil the session can run commands on the PC ([forms_jakob_webutil.md §10.1](forms_jakob_webutil.md#101-what-the-session-can-do-on-the-client--threat-model)) |
| **C – Java trust store** (`-cert_truststore java`) | FSAL uses "the Java default KeyStore" = `lib/security/cacerts` of the runtime; certificates must be imported "before running any SSL/TLS application"; another file with `-Djavax.net.ssl.trustStore=<file>` | yes (manual way of the brief) | yes | documented [PDF] p.13–14, [WF14] | good when the CA travels **with** the runtime: a Java update replaces `cacerts` and loses a manual import – our bundle builds the CA into every runtime (§8) |
| **D – Windows certificate store** (`-Djavax.net.ssl.trustStoreType=Windows-ROOT`) | Java reads the Windows root store (GPO-managed); needs the module `jdk.crypto.mscapi` in the runtime | – | – | **not in any Oracle FSAL source** – a Java mechanism; whether FSAL honours it with the default `-cert_truststore forms`: **open** (**assumption**: only with `java`) | attractive with a company CA distributed by GPO; test before use (§9) |

Rules for all variants:

- `-D…` options are options of the Java VM: they stand **before**
  `-jar frmsal.jar`, FSAL's own arguments (`-url`, `-cert_truststore`, …)
  after it.
- The JSSE property names are `javax.net.ssl.trustStore` /
  `javax.net.ssl.keyStore`. The brief and the 14.1.2 page write them in lower
  case (`javax.net.ssl.truststore`) – Java system properties are
  case-sensitive, so that spelling most likely has no effect (**assumption**,
  not tested).
- No trust store password on the command line or in a shortcut: it is visible
  in the process list. Oracle itself: "there is little reason to set a
  password for the truststore on a user's machine unless it contains private
  key/certificate information" (**documented**, [PDF] p.19).
- A separate trust store file (variant C with `-Djavax.net.ssl.trustStore`)
  must be read-only for the users – otherwise anybody adds a CA. PKCS12 is the
  default format since Java 9; JKS is the old one.
- `-bypassHostnameVerification` (14c) is for tests with Oracle's demo
  certificate only (**documented**, "strongly discouraged").

## 5. Code signing

FSAL does not check who signed the jars. "running native Java applications
like FSAL do not have the same level of built-in security checks found in the
Java Plug-in and Java Web Start"; a limited check with `keytool` imports, a
`java.policy` with `grant signedBy` and `-Djava.security.manager` exists "for
legacy purposes only" and is gone from Oracle Java 24 (**documented**, [PDF]
p.16, [WF14]). Oracle still requires custom jars such as `jacob.jar` to be
signed ("Signing JARs not provided by Oracle is the customer's
responsibility"). Signing, certificates and who checks:
[forms_jakob_webutil.md §8–10](forms_jakob_webutil.md#8-signing--how-oracle-intends-it).

## 6. Start, cache and proxy

- **Start.** A shortcut or a script with the full URL; `javaw` instead of
  `java` starts without a console window, with `java` closing the console ends
  the session (**documented**, [PDF] p.7). URL redirects or rewrites are "not
  supported" – FSAL wants the fully qualified Forms URL.
- **Cache.** FSAL keeps the downloaded jars in
  `%TEMP%\frmsal\<server>\<version>` (Windows); another place with
  `-Djava.io.tmpdir=…`, useful on shared Unix clients. Always download fresh:
  `ignoreSaaCache=%ignoreSaaCache%` in `basesaa.txt` / `webutilsaa.txt` plus
  `ignoreSaaCache=TRUE` in the section; empty the cache: `-clearcache`
  (**documented**, [PDF] p.8, p.20).
- **Proxy.** FSAL does not see the proxy settings of the browser or of
  PowerShell. Either `-Djava.net.useSystemProxies=true` (may not work with
  automatic configuration scripts such as `wpad.dat`) or explicit
  `-Dhttps.proxyHost=… -Dhttps.proxyPort=… -Dhttps.nonProxyHosts=…`
  (**documented**, [PDF] p.9). The bundle of this library passes such options
  with `FORMS_CLIENT_JAVA_OPTIONS` (§8). FSAL through a proxy had a bug
  (37464441), fixed in the Forms QPRs 39842516 (14c, September 2026, contained
  in 40313904) and 39888613 (12c) (**documented**, patch READMEs): on an older
  home patch first before searching the proxy settings.
- **Protocol handler** (12.2.1.19). A link `fsals://<host>/forms/frmservlet?…`
  on a web page starts FSAL once `fsal` / `fsals` are registered in
  `HKEY_CLASSES_ROOT` – needs administrator rights. Oracle's sample writes
  `UseOriginalUrlEncoding` for `fsals` into the key `HKCR\fsal` – a copy
  error, the value belongs to `HKCR\fsals` (**documented**, [PDF] p.10–11).

## 7. Troubleshooting

| Symptom | Meaning | Check |
|---|---|---|
| `java.security.cert.CertificateException: No subject alternative names present` / `No name matching <server> found` | host name of the URL not in the certificate | URL = name in the certificate (SAN); no IP address in the URL |
| `javax.net.ssl.SSLHandshakeException: … ValidatorException` | CA not in the trust store FSAL uses | which variant (§4)? `keytool -list` on that store; full chain from Nginx |
| `FRM-92490: Unable to fetch applet parameters from server.` | follows one of the errors above – no secure connection | the first error in the output |
| update dialog at the start (14c) | `frmsal.jar` on the PC differs from the server | was the server patched? distribution of the jar (§3) |
| `FRM-93150: The following restricted parameters cannot be specified in the URL:` + names | `restrictedURLparams` forbids these URL parameters (with `ALL` everything but `config=`) | move the value (e.g. `form=`) into the section, start URL with `config=` only ([forms_runtime_architecture.md §2.2](forms_runtime_architecture.md#22-url-parameters--restrictedurlparams)) |
| certificate host name error although the name is right | FSAL bug 37459811 (certificate host name) on homes before the Forms QPR 39842516 (14c) / 39888613 (12c) | patch the server (**documented**, patch READMEs) |

Rows 1–3 **documented**, [PDF] p.12; row 4 see §3; row 5 **confirmed (live)** 2026-12-16. Diagnosis switches: `-showDetails 1` (where
the resources come from), `-showDetails 2` (TLS details when the certificate is
not in the FSAL trust store), `-showDetails 99` (all), `-showConfig` (web
configuration parameters), and as Java option `-Djavax.net.debug=all` before
`-jar` (TLS handshake). After a manual import check that the **right** store
changed (file date of `cacerts` or `formstruststore`).

## 8. How this library does it

[`40-oracle_forms_client_bundle.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/40-oracle_forms_client_bundle.sh)
builds a client bundle on the server, a PowerShell installer keeps it current
in the user profile ([40-forms_client_distribution.md](../09-Install/docs/40-forms_client_distribution.md)):

- own `jlink` runtime of Oracle JDK 21 (Java 17+ as 14c demands) with the CA of
  the server certificate inside its `cacerts` – variant C of §4 without the
  "lost at the next Java update" problem, no dialog, no per-user store, no
  password;
- FSAL start `javaw -jar frmsal-<version>.jar -url "…" -t 30000 -cert_truststore java`;
  never `-autoImportCert`, never `-bypassHostnameVerification`;
- `frmsal.jar` always the server's own file, rebuilt after every Forms patch
  (`40- --apply`);
- optional JVM options for the start (proxy) in `FORMS_CLIENT_JAVA_OPTIONS`
  (manifest `start.javaOptions`, setup script 1.0.3, since 2026-12-15);
- optional minimum Java in `FORMS_FSAL_JAVA_VERSION`, written by
  [`14-oracle_setup_forms.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/14-oracle_setup_forms.sh)
  as `fsalJavaVersion` into the start section (`FORMS_CLIENT_CONFIG`), not into
  `[default]` – `java_version` there also steers Java Web Start, which needs
  Java 8 (since 2026-12-15).

The runtime has no JavaFX: Forms audio does not work with it (§2).

## 9. Open points

- Variant D (`Windows-ROOT`): FSAL session with the CA only in the Windows
  store, once with `-cert_truststore forms`, once with `java`
  ([java_jlink_forms_env.md §8](java_jlink_forms_env.md#8-open-points)).
- 14c self-update of `frmsal.jar`: where FSAL writes the new jar, and what our
  installer does with it (it compares only its `state.json`, not the file).
- Value format of `fsalJavaVersion` with a four-part Java version
  (`21.0.13.1*`).
- `fsal://` protocol handler and WJSI on 14c.
- `-clearcache`: 12.2.1.19 brief or 14.1.2 release notes – which is right.

## 10. Sources

Checked 2026-12-15.

- [PDF] Oracle, "Oracle Forms Standalone Launcher (FSAL) – Running
  Applications with FSAL", Business / Technical Brief, Version 12.2.1.19 Rev 0,
  February 2023 – read from a local copy; the URL answers HTTP 403 to scripts:
  <https://oracle.com/a/tech/docs/fsal-usage-v12.2.1.19.pdf>
- [WF14] *Working with Oracle Forms* 14.1.2 – Oracle Forms Standalone Launcher
  (certificate importer, `formstruststore`, command-line arguments, Custom JRE
  Support, signed code):
  <https://docs.oracle.com/en/middleware/developer-tools/forms/14.1.2/working-forms/oracle-forms-standalone-launcher.html>
- [RN14] Forms 14.1.2 release notes – "Forms Standalone Launcher Improvements
  and New Features" (auto-update, `-bypassHostnameVerification`,
  `-clearCache`):
  <https://docs.oracle.com/en/middleware/developer-tools/forms/14.1.2/releasenotes-fnr/whats-new-this-release.html#GUID-4BF68A6F-A2F6-430D-8AC6-AC3D5FF50E4C>
  and "Deprecated and Desupported Features" (Java Plug-in, `sign_webutil`,
  JavaFX / audio):
  <https://docs.oracle.com/en/middleware/developer-tools/forms/14.1.2/releasenotes-fnr/deprecated-and-desupported-features.html>
- Oracle's `formsweb.cfg` template of 14.1.2:
  `$ORACLE_HOME/forms/templates/config/formsweb.cfg` (`fsalcheck`,
  `fsalEnableAutoUpdate`, `fsalUpdateDialogText`, `java_version`,
  `fsalJavaVersion`).
