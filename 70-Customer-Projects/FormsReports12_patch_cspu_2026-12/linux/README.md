---
nav_title: "F&R 12 – CSPU Dec 2026 (Linux)"
title: "Oracle Forms & Reports 12.2.1.19 – CSPU December 2026 Patch Analysis"
description: "CSPU December 2026 for an Oracle Forms & Reports 12.2.1.19 home on Linux: delta to the CSPU November 2026, full patch list, the new FMW JDK patch for oracle_common/jdk, order and two German cookbooks."
permalink: /70-Customer-Projects/FormsReports12_patch_cspu_2026-12/linux/
---

# Patch Analysis – Oracle Forms & Reports 12.2.1.19 – CSPU December 2026

The CSPU December 2026 brings seven new patches for a Forms & Reports
12.2.1.19 home (FMW Infrastructure / WebLogic Server 12.2.1.4), and the
Forms QPR among them closes three Forms CVEs up to CVSS 9.9. This page
lists only what changed against the
[CSPU November 2026 analysis](../../FormsReports12_patch_cspu_2026-11/linux/README.md)
(frozen). The README facts of every unchanged patch, the KB187736 review
of the OHS and the client JRE table stay there and are linked, not copied.

| | |
|---|---|
| Sources | MOS KA1182 "CPU Patch Advisor for Oracle Fusion Middleware – LATEST for DECEMBER 2026" (tabs Forms and Reports 12.2.1.19, FMW Infrastructure 12.2.1.4, WebLogic Server 12.2.1.4, WLS Proxy Plug-In 12.2.1.4; document history 2026-12-15), MOS CPU471 (FMW Patch Availability Document of the cycle, patch to CVE), KA204 (Forms / Reports QPR), README of UMS 40300672, public advisory [CSPU Dec 2026](https://www.oracle.com/security-alerts/cspudec2026.html) |
| State | read 2026-12-16, READMEs of all new patches read online the same day (the README inside the ZIP is authoritative) |
| Evidence | nothing of the December set has run on a 12c host. Every statement below is **documented** (named source) or **assumption**; the cookbooks mark what only a run shows with `PRUEFEN:` |
| Previous cycle | [FormsReports12_patch_cspu_2026-11](../../FormsReports12_patch_cspu_2026-11/README.md): CSPU November 2026, README details per patch, open points 1 to 23 |
| Counterpart for 14.1.2 | [FormsReports14_patch_cspu_2026-12](../../FormsReports14_patch_cspu_2026-12/README.md) (ran on our test host 2026-12-16) |
| Windows | [../windows/](../windows/README.md) |

**Cookbooks for the patch run (German, plain text):**

| Cookbook | For | Steps |
|---|---|---|
| [Patch_Kochbuch_CSPU_Dec2026_full_de.txt](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/FormsReports12_patch_cspu_2026-12/linux/Patch_Kochbuch_CSPU_Dec2026_full_de.txt) | **way A, full run**: home not on the November state (up to a never patched home) | 0 to 12 plus 9a, all patches of section 2 |
| [Patch_Kochbuch_CSPU_Dec2026_kumulativ_auf_cspu112026_de.txt](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/FormsReports12_patch_cspu_2026-12/linux/Patch_Kochbuch_CSPU_Dec2026_kumulativ_auf_cspu112026_de.txt) | **way B, on top of CSPU November 2026**: a November cookbook ran completely | 0 to 13, only the new patches; step 0.2 checks the November state first |

Both use the same full download list
[patches_cspu_forms_reports_12c_dec2026.csv](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/FormsReports12_patch_cspu_2026-12/linux/patches_cspu_forms_reports_12c_dec2026.csv)
(rows new since November marked `[delta]`), read by
[tools/bash/mos_patch_download.sh](../../tools/README.md#mos_patch_downloadsh).
The December file names in it are taken from the patch pages and the MOS
download dialog (2026-12-16): UMS 40300672 is `_122130_`, the Forms QPR
40384992 `_1221190_`.

---

## 0. What is new against CSPU November 2026

| Area | CSPU Nov 2026 | **CSPU Dec 2026** | Why (CPU471 / KA1182) |
|---|---|---|---|
| Forms QPR 12.2.1.19 | 39888613 | **40384992** (available 2026-12-14, Linux and Windows x64) | CVE-2026-127468 (9.8, HTTP, no login), -127470 (9.9, low-privileged login), -127469 (8.1, same network segment) |
| Reports QPR 12.2.1.19 | 39600813 | **40357906** in KA1182, **not on MOS** (2026-12-16) | CVE-2026-127483 (4.7, local) – 39600813 stays until the addendum |
| WLS SPB 12.2.1.4 | 40213323 (.261027) | **40360171** (.261125) | no CVE of this cycle; brings the Third-Party BP **40330187** (.261119) instead of 39988961; WLS PSU 40205342 unchanged |
| OWSM BP | 40047683 | **40357395** (.261124) | CVE-2026-91776 (jackson-databind, 7.5) |
| UMS BP (12.2.1.3) | 40132160 | **40300672** (12.2.1.3.261113) | CVE-2026-127430 (9.9, T3 / IIOP, login), -127432 (8.6, SOAP, no login), -127433, -127431 |
| OHS DB19c BP | 40176880 (.261019) | **40307479** (.261116) | CVE-2026-45447 (OpenSSL in the OSSL module, up to 8.8) |
| FMW JDK SPU `oracle_common/jdk` | no patch (open point 14 since October) | **40350247** (12.2.1.4.261130) | no CVE row in CPU471; first patch for the JDK inside the home |
| Server JDK 8u513, client JRE 8u513 | 18143322 / 40239638, 40239650 | unchanged | no Java matrix in December |
| Everything else | | unchanged | OPatch .25, ADF 40081766 + 34809489, OPSS 40154178, WebCenter Core, FMW Control, OAMCLIENT, LibOVD, DB client 19.31, PERL, WebGate, LIBDMS2 / LIBIAU, WLS Proxy Plug-In |

A home on the **November state** needs the six available new patches
(cookbook way B). A home that is older gets the full list of section 2
(way A).

The **Forms rows** are the reason not to wait for the Reports QPR:
CVE-2026-127468 needs only HTTP access to `/forms/` and no login
(**documented**, advisory). Until the patch, the only measure that Oracle
names is to restrict the network path; in practice: `/forms/` only from
known client networks at the web server in front, the WLS_FORMS port not
reachable from outside.

---

## 1. Check the installation first

Same as in November, see
[November section 1](../../FormsReports12_patch_cspu_2026-11/linux/README.md#1-check-the-installation-first).
New for December:

```bash
# JDK inside the home - target of the FMW JDK SPU
$ORACLE_HOME/oracle_common/jdk/bin/java -version

# glibc - decides whether the Forms QPR may follow the Reports QPR (section 3)
ldd --version | head -1

# FSAL clients: value of the current frmsal.jar, to compare after the QPR
sha256sum $ORACLE_HOME/forms/java/frmsal.jar
```

---

## 2. Patch list – Forms & Reports 12.2.1.19 home (KA1182, December 2026)

Stop all processes of the home first, back up the Oracle Home, the
inventory and the domain. Bold = new in December.

| Step (full cookbook) | Patch | Description | Note |
|---|---|---|---|
| 4 | 18143322 or 40239638 | JDK 8u513 server | unchanged |
| 5 | 28186730 | OPatch 13.9.4.2.25 | unchanged |
| 6 | **40360171** | WLS SPB 12.2.1.4.261125 (`opatch napply`), marker 40360263 | only Third-Party BP and marker new |
| 7 | 40081766 + 34809489, 40022647, **40357395**, 39995014, 40059055, 40154178, **40300672**, 39726402 | FMW infrastructure bundles | OWSM and UMS new |
| 8 | 39425385, 39951739, **40384992**, 39600813 | DB client 19.31, PERL, Forms QPR, Reports QPR | Forms before Reports |
| 9 | **40307479**, 39114058, 38098858, 38832179 | OHS set, only with OHS in the home | KB187736 has no December section |
| 9a | **40350247** | FMW JDK SPU for `oracle_common/jdk` | last; `opatch apply -jre`, OPatch 13.9.4.2.20 |

### 2.1 From the READMEs (read online 2026-12-16)

| Patch | What the source says | For the run |
|---|---|---|
| **40384992** Forms QPR | merge of 40313968 (QPR of 2026-11-25) and 39375251; platforms Linux x86-64, Windows x64, AIX, Solaris; the README names neither a relink nor `frmsal.jar` (**documented**, MOS patch page and README, 2026-12-16) | KA204 asks for the new `frmsal.jar` on FSAL clients, so the client step stays in both cookbooks |
| **40300672** UMS BP | 12.2.1.3.261113, Generic, 2.5 MB; OPatch 13.9.4.2.17 or newer; `opatch apply` with the home stopped; no post-install step; names all four UMS CVEs (**documented**, README) | CPU471 maps 127433 only to the 14c patch, the README of 40300672 names it: covered for 12c |
| **40360171** WLS SPB | Generic, 1.0 GB, same ZIP for Linux and Windows; 12 parts, against November only the marker (**40360263**, interim 40360177) and the Third-Party BP (**40330187**, one new entry 40119750 without a CVE) are new; PSU 40205342 unchanged; Java 1.8.0_211 or newer; OPatch 13.9.4.2.13; SPBAT officially only for FMW Infrastructure / standalone WLS homes (**documented**) | `napply` on Linux as in November; KB694158 is still the November edition. Directory name after unpacking: check with `ls` |
| **40357395** OWSM BP | 12.2.1.4.261124, Generic, 11.3 MB, README 2026-12-01; CVE-2026-91776 plus three fixes without a description; `opatch apply`, OPatch 13.9.4.2.17, no extra post-install step (**documented**). KA1182 adds that it contains the fix of CVE-2026-21992 (KB878741) | IDM patches of the README only for IDM homes |
| **40307479** OHS BP | 12.2.1.4.261116, Linux 21.5 MB, Windows x64 25.7 MB; only CVE-2026-45447 (bug 39818367), no httpd or OpenSSL version named; only for homes with DB client 19c (KB585169); OPatch 13.9.4.2.13 (**documented**) | KB187736 unchanged since 2026-10-20, no December section |
| **40350247** FMW JDK SPU | 12.2.1.4.261130; Linux x86-64 (125.0 MB) and Windows x64 (108.4 MB), also AIX / Solaris; `opatch apply -jre <external JDK>`, never with `oracle_common/jdk` itself; OPatch 13.9.4.2.20; rollback also with `-jre`; one fix entry (40236027), no CVE; **no target Java version named**; title and text say "14.1.2.0.0", patch page and ZIP name (`_122140_`) say 12.2.1.4 (**documented**) | see 2.2 |

### 2.2 The FMW JDK SPU 40350247

The home has a second JDK: `$ORACLE_HOME/oracle_common/jdk`, JDK 8u341 on
the customer home of October. The Reports engines and tools run on it,
and the switch of the server JDK link does not reach it. Oracle says not
to replace it by hand. Since December KA1182 names an OPatch patch for it.

The README gives the call: `opatch apply -jre <external JDK>`, here the
server JDK 8u513 (**documented**). This is the same method as for the 14c
counterpart 40348873, which ran on our 14c test host on 2026-12-16
(**confirmed (live)** for 14c): nothing may run on the bundled JDK during
the apply, and the new JDK shipped `securerandom.source=file:/dev/random`,
which the cookbooks set to `file:/dev/./urandom`.

The README names no target Java version. The ZIPs for Linux and Windows were
unpacked and read on 2026-12-16, not applied; both checksums match the MOS
values (**confirmed (code)**, files named below):

| Question | Finding | File in the ZIP |
|---|---|---|
| Java version | 1.8.0_513-b04 on Linux and Windows | `files/oracle_common/jdk.zip` -> `jdk/release` |
| How it is applied | deletes the whole directory `oracle_common/jdk` and unpacks the new one; OPatch keeps the old directory as a ZIP for the rollback | `etc/config/actions.xml` |
| Component | `oracle.jdk` 1.8.0.341.10, marked optional | `etc/config/inventory.xml` |
| OPatch minimum | 13.9.4.2.20 | `etc/config/inventory.xml` |
| `cacerts` | shipped, JKS, 107 entries, all aliases with `[jdk]`, no emSign / eMudhra; Linux and Windows file identical | `jdk/jre/lib/security/cacerts` |
| `java.security` | shipped, `securerandom.source=file:/dev/random`, TLS 1.0 / 1.1 in `jdk.tls.disabledAlgorithms` | `jdk/jre/lib/security/java.security` |

Consequences in both cookbooks (step 9a full, step 10 cumulative):

- Own certificates and own changes in `java.security` are lost with the
  patch. The step backs up the directory, lists the `cacerts` entries
  before and after with `keytool`, shows the entries that existed only
  before, and re-imports only those without `[jdk]` one by one. The old
  `cacerts` is never copied back whole.
- `securerandom.source` is set to `file:/dev/./urandom` again; a `diff` of
  the old and new `java.security` shows own changes such as TLS 1.0 / 1.1
  switched on again by hand.
- The component is optional with version 1.8.0.341.10. If the inventory
  holds another version, OPatch may skip the action and still report
  success (**assumption**, from the optional flag). The step therefore
  checks `java -version` after the patch, not only `lspatches`, and reads
  the component from `lsinventory -details` before.
- A link or a hand-replaced JRE in `oracle_common/jdk` stops the step: what
  the delete action does with a link is **open**.
- Free space: about 1 GB in the home file system (**assumption**: 350 MB
  unpacked plus the OPatch backup).

KB175049 allowed a hand-copied newer JRE in this directory; with the patch
OPatch is the official way, and a JRE copied by hand may conflict: restore
the original first (**documented**, KB175049 and README notes). The step is
the last OPatch call before the first start and stays `PRUEFEN:` until a
first run.

---

## 3. Order of work

**Way A, full run** (`..._full_de.txt`): as in November (inventory,
backup, JDK 8u513, OPatch, SPB, FMW bundles, DB client, PERL, Forms QPR,
Reports QPR, OHS set), then step 9a FMW JDK SPU, start and test, client
side (JRE 8u513 where still missing, new `frmsal.jar` for FSAL).

**Way B, on top of CSPU November 2026** (`..._kumulativ_auf_cspu112026_de.txt`):
check the November state, back up, SPB 40360171, OWSM 40357395, UMS
40300672, Forms QPR 40384992, OHS 40307479, FMW JDK SPU 40350247, start
and test, new `frmsal.jar` for FSAL clients.

In way B the Forms QPR comes **after** the Reports QPR that is already in
the home. On glibc 2.34 or newer (OL9) this order breaks the Forms relink
with rc=73: MOS KB873815, bug 38892485, seen live on 14.1.2 / OL9 on
2026-10-14 (**confirmed (live)** for 14c). On the known customer home
(glibc 2.28, OL8) it does not apply (**assumption**, same mechanism).
The cumulative cookbook therefore checks glibc in step 8.1 and stops on
2.34 or newer.

---

## 4. CVEs of the CSPU December 2026 for a 12.2.1.4 home

From the Fusion Middleware risk matrix of the advisory (rows with
12.2.1.19.0 / 12.2.1.4.0 / 12.2.1.3.0, products of a Forms & Reports
home), mapped to the patch by CPU471. CVSS 3.1 as rated by Oracle.

| CVE | Product / component | Protocol | Remote without auth | CVSS 3.1 | Patch |
|---|---|---|---|---|---|
| CVE-2026-127470 | Forms / Forms Services | HTTP | no (low privileges) | **9.9** | Forms QPR 40384992 |
| CVE-2026-127468 | Forms / Forms Services | HTTP | yes | **9.8** | Forms QPR 40384992 |
| CVE-2026-127469 | Forms / Forms Services | HTTP | yes (same segment) | 8.1 | Forms QPR 40384992 |
| CVE-2026-127467 | Forms / Forms Services | HTTP | yes | 7.5 | matrix names 12.2.1.19, CPU471 maps it only to the 14c QPR: **open** |
| CVE-2026-127483 | Reports Developer / Runtime and Engine | local | no | 4.7 | Reports QPR 40357906 (not on MOS) |
| CVE-2026-127430 | Service Delivery Platform (UMS) / Messaging Enabler | T3, IIOP | no (low privileges) | **9.9** | UMS BP 40300672 |
| CVE-2026-127432 | UMS / Messaging Enabler | SOAP | yes | 8.6 | UMS BP 40300672 |
| CVE-2026-127433, -127431 | UMS / Messaging Enabler | SSH (adjacent) / local | no | 7.9 / 6.7 | UMS BP 40300672 (named in the README) |
| CVE-2026-45447 (+ 20 OpenSSL CVEs) | Oracle HTTP Server / OSSL Module | HTTPS | yes | 8.8 | OHS BP 40307479, only with OHS in the home |
| CVE-2026-91776 | OWSM / Third Party (jackson-databind) | HTTP | yes | 7.5 | OWSM BP 40357395 |

UMS in a Forms & Reports domain: on our 14c test host only the client
libraries are deployed and the UMS endpoints answer 404 (**confirmed
(live)**, 14c, 2026-11-18). For a 12c domain this is **assumption**; the
cookbooks contain the read-only check (`grep -c usermessagingserver
config.xml`). T3 / IIOP should not be reachable from outside in any case.

Not processed here, but listed in the matrix for products that customers
run next to Forms & Reports: Oracle Access Manager server (CVE-2026-91777,
OAM 12.2.1.4 bundle 40343724) and BI Publisher / Oracle Analytics. They
get a patch recommendation, no guide.

---

## 5. Client side

The client JRE stays 8u513 (patch 40239650); the table of
[November section 5](../../FormsReports12_patch_cspu_2026-11/linux/README.md#5-client-side-the-jre-of-the-forms-users)
holds unchanged. New is the `frmsal.jar` of the Forms QPR: an FSAL client
that keeps its old local copy fails with "signer information does not
match" (seen at a customer after the October QPR, 2026-11-02). Both
cookbooks compare the SHA-256 of `frmsal.jar` before and after the QPR
and have the client step.

---

## 6. Open points

| # | Question | Closes with |
|---|---|---|
| 1 | Reports QPR 40357906 not released (2026-12-16): the number is right (KA1182, CPU471, and MOS marks 39600813 as "Superseded" by 40357906), but the patch search shows "No items to display" and KA204 does not list it. Same for 14c 40357873. The Oracle AI assistant first gave a release date of 30-Nov-2026 and then withdrew it; it is not in the visible KA204 | do not plan it; service request or check MOS again, then an addendum to both cookbooks |
| 2 | READMEs read online; only the ZIPs of 40350247 were unpacked (section 2.2) | compare with `README.txt` in the other ZIPs at the download |
| 3 | FMW JDK SPU on 12c: version and `cacerts` are known from the ZIP (section 2.2); open are the run itself, whether OPatch skips the optional component on a home with another `oracle.jdk` version, and what the delete action does with a link | first run |
| 4 | CVE-2026-127467 (Forms, 7.5): the matrix lists 12.2.1.19, CPU471 maps it to the 14c patch only | SR at Oracle |
| 5 | Way B on glibc 2.34 or newer: Forms QPR after the Reports QPR | test on a copy, or KB873815 / SR; until then the cumulative cookbook stops in 8.1 |
| 6 | No run of the December set on a 12c host yet | first customer run, then replace the expected output |
| 7 | Premier Support for 12.2.x ends December 2026: this is the last cycle without Extended Support (November open point 23) | contract status at the customer |
