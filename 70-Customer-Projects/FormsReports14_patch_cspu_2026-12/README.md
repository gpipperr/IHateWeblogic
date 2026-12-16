---
nav_title: "F&R 14 – CSPU Dec 2026"
title: "Forms & Reports 14.1.2 – CSPU December 2026 Patch Analysis"
description: "CSPU December 2026 for Oracle Forms & Reports 14.1.2 on Oracle Linux 9: Forms CVEs up to 9.9, delta to CSPU November 2026, README facts, order and manual guides."
permalink: /70-Customer-Projects/FormsReports14_patch_cspu_2026-12/
---

# Patch Analysis – Oracle Forms & Reports 14.1.2 – CSPU December 2026

Patch set **CSPU December 2026** (Critical Security Patch Update, released
2026-12-15) for the reference stack of this library: Oracle Forms & Reports
**14.1.2.0.0** on FMW / WebLogic 14.1.2, Oracle Linux 9, Nginx as frontend.
For the first time since this library tracks the cycles, **Oracle Forms
itself** has rows in the risk matrix: four CVEs up to **9.9**, two of them
without a login.

| | |
|---|---|
| What / why | [09-Install/docs/00-patch-references.md](../../09-Install/docs/00-patch-references.md) – patch list, KA1182 / CPU471 / CPU465 / CPU472, the CVE table of this cycle |
| How – by hand, any older level | [install_14c_patch_set_december_2026_manual_full.md](install_14c_patch_set_december_2026_manual_full.md) – the whole cumulative set |
| How – by hand, from CSPU November 2026 | [install_14c_patch_set_december_2026_manual_cumulativ_from_cspu112026.md](install_14c_patch_set_december_2026_manual_cumulativ_from_cspu112026.md) – only the five new patches (+ client bundle) |
| How – automated | [`07-Maintenance/80-patch_java_os.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/07-Maintenance/80-patch_java_os.sh) (JDK, unchanged), [`81-patch_weblogic.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/07-Maintenance/81-patch_weblogic.sh) (= `05-`, OWSM / UMS), [`82-patch_forms_reports.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/07-Maintenance/82-patch_forms_reports.sh) (= `06-`, OHS, Forms QPR, FMW JDK with `-jre`), [`60-RCU-DB-19c/09-db_patch_rcu.sh --mrp`](https://github.com/gpipperr/IHateWeblogic/blob/main/60-RCU-DB-19c/09-db_patch_rcu.sh) (DB MRP incl. the rollback of 40130806), [`12-APEX-Ords/03-patch-apex.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/12-APEX-Ords/03-patch-apex.sh) (APEX 26.2.2) with [`oracle_software_version.conf`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/oracle_software_version.conf) – **switched to this set 2026-12-16** with [docs/update_lib_to_act_cpu.md](../../docs/update_lib_to_act_cpu.md) (release `v1.0.202612`) |
| Previous cycle | [FormsReports14_patch_cspu_2026-11](../FormsReports14_patch_cspu_2026-11/README.md) |
| State | **2026-12-16: FMW home applied on the test host** by hand with the [cumulative guide](install_14c_patch_set_december_2026_manual_cumulativ_from_cspu112026.md) – all five OPatch runs rc=0, `lspatches` diff as expected, start + smoke test 32 OK, `90-oracle_validate.sh` 0 FAIL (5 known WARN), no new invalid RCU objects, `cve_inventory.sh` 0 FAIL, client bundle `40- --apply` with the new `frmsal.jar` (runtimes: section 8). Analysis: KA1182 (2026-12-15), CPU471, CPU465, CPU472, KA204. Forms session from a Windows PC with FSAL after the client update: **OK** (Gunther, 2026-12-16 – start, login, form opens). DB MRP 40384939 applied 2026-12-16 (section 3b). APEX 26.2.2 applied 2026-12-16 with the fixed `03-patch-apex.sh` (section 3b). Still open: Reports QPR addendum. **Lib switched 2026-12-16** (release `v1.0.202612`) |

Decisions for this cycle (Gunther, 2026-12-16):

- The customer cookbooks of all customer projects **stay at their current
  state** (CSPU November 2026) – the customers are still switching their
  environments. This cycle updates the lib only.
- WLS SPB **40289362 stays** – the new SPB 40360254 closes no December CVE
  (only a new Third-Party BP inside, section 3a).
- The new **FMW JDK patch 40348873** (bundled `oracle_common/jdk`) goes into
  the lib – new patch type, script change in `update_plan.md`.
- The **Reports QPR 40357873** is listed in KA1182 but not on MOS: the set
  starts without it, the QPR follows as an addendum.
- **APEX 26.2.2** (re-release of 40040466) and **ORDS 26.3.2** go into this
  switch, together with the fix of `12-APEX-Ords/03-patch-apex.sh`.
- Products outside the scope of the lib (OAM server, BI Publisher / Oracle
  Analytics Server) are named in section 5 as a recommendation, without a
  patch guide.

---

## 0. What is new against CSPU November 2026

| Area | CSPU Nov 2026 (test host today) | **CSPU Dec 2026** | Why (CPU471 / README) |
|---|---|---|---|
| **Forms QPR** | 39842516 (Sep 2026) | **40313904** (2026-12-02) | CVE-2026-127470 (**9.9**, low-privileged login), 127468 (**9.8**, no login), 127469 (8.1, same network segment), 127467 (7.5, no login) |
| Reports QPR | 39600348 (Aug 2026) | 40357873 – **not on MOS yet** (2026-12-16) | CVE-2026-127483 (4.7, local) – stays open until the addendum |
| OHS BP (Linux) | 40181911 (.261020) | **40247005** (.261103) | CVE-2026-45447 (OpenSSL module, 8.8) + 20 OpenSSL CVEs; the Apache httpd 2.4.72 CVEs are **not** named (section 6) |
| OWSM BP | 40024749 (.260914) | **40352802** (.261124) | CVE-2026-91776 (jackson-databind, 7.5); contains the fix of the Alert CVE-2026-21992 (March 2026) |
| UMS BP | 40145610 (.261012) | **40301110** (.261113) | CVE-2026-127430 (**9.9**, T3/IIOP), 127432 (8.6, SOAP, no login), 127433 (7.9), 127431 (6.7) |
| Bundled JDK `oracle_common/jdk` | 17.0.12, no patch since 2024 | **40348873** FMW JDK SPU (.261130) | first FMW patch for the bundled JDK – no CVE of this cycle, closes the open point "bundled JDK" (target version from the live run) |
| Forms client (FSAL) | `frmsal.jar` of 39842516 | new `frmsal.jar` **expected** (KA204) | after the Forms QPR the FSAL clients need the new jar → `40- --apply` |
| Unchanged | | JDK 21.0.13.1, OPatch .25, SPB 40289362 (PSU 40205408, Third-Party 40288205), ADF, OPSS, WebCenter Core, FMW Control, OAMCLIENT, LibOVD, PERL, WebGate | WebLogic, OPSS, ADF and Java SE have no row in December |
| Repository DB 19.33 | RU 19.33 + MRP 40196156 (.261117) | **MRP 40384939** (19.33.0.0.261215) | CVE-2026-127506 (Oracle Text, **9.9**, only `CREATE SESSION`), 127507 (XML DB, 9.8, 19.32 and lower) |
| APEX / ORDS | 26.2.1 / 26.3.2 (test host: ORDS 26.3.2 since 2026-12-08) | **APEX 26.2.2** (40040466 PATCH_VERSION 2) / ORDS 26.3.2 | no CVE – functional fixes; the lib still holds PATCH_VERSION 1 |

---

## 1. Check the installation first

Read-only, as the software owner – identical to the
[October analysis section 1](../FormsReports14_patch_cpu_2026-10/README.md#1-check-the-installation-first).

### 1a. Test host before the patch run (read 2026-12-16)

| Check | Result |
|---|---|
| Patch level | **CSPU November 2026** – `.patch_storage` holds marker 40289390, PSU 40205408, Third-Party 40288205, ADF 40155248, OPSS 40154045, UMS 40145610, OWSM 40024749, OHS 40181911, Forms QPR 39842516, Reports QPR 39600348, WebGate 39100536, PERL 39951765 |
| OPatch | 13.9.4.2.25 – enough for every patch of this cycle (FMW JDK patch: ≥ 13.9.4.2.20) |
| Bundled JDK | `oracle_common/jdk` **17.0.12** (`release`) |
| `frmsal.jar` | `$ORACLE_HOME/forms/java/frmsal.jar` sha256 `bdd10648d79db2de6bd1213969a464f2120fd1c9e63223ab1774f6d0f7179baf` – compare after the Forms QPR |
| ORDS | 26.3.1.303.1615 and **26.3.2.329.1616** under `product/ords` (26.3.2 since 2026-12-08) |

→ The test host is on the November state: **cumulative guide** applies.

---

## 2. Patch list (KA1182 December 2026, decisions above)

| Area | Patches | Applied by |
|---|---|---|
| Java | JDK 21.0.13.1 – 35702194 (unchanged, KA961 / patch pages: no re-issue since 2026-11-17) | `80-` |
| OPatch | 28186730 = 13.9.4.2.25 (unchanged) | `05-` |
| WLS SPB | 40289362 (unchanged – decision; new SPB 40360254 not taken) | `05-` |
| Infrastructure | ADF 40155248, WebCenter Core 40035984, **OWSM 40352802**, FMW Control 39995927, OAMCLIENT 40057999, **UMS 40301110**, OPSS 40154045, LibOVD 39726399 | `05-` |
| Forms & Reports | PERL 39951765, **Forms QPR 40313904**, Reports QPR 39600348 (40357873 as addendum) | `06-` |
| OHS / WebGate | **OHS BP 40247005**, WebGate BP 39100536 | `06-` |
| Bundled JDK | **FMW JDK SPU 40348873** | new – `06-` after the change of `update_plan.md` |
| Optional | 38936596 (Reports BiDi, only with `REPORTS_BIDIPARENTHESIS=YES`) | `06-` |

Download of 2026-12-16 (`mos_patch_download.sh`, staging list
`10-Monitoring/Patch-Doku/2026-12_cspudec2026/download_cspudec2026.csv`, local,
not in Git) → `/srv/patch_storage/staging_cspudec2026/`: 20 OK / 0 WARN / 0
FAIL, every ZIP `unzip -t` OK. The live patch storage stays on November until
the switch.

| ZIP | Size | SHA-256 (first 16) | ARU (`unique_patch_id`) |
|---|---|---|---|
| `p40352802_141200_Generic.zip` (OWSM) | 5.5 MB | `04584aebd7e37463` | 29610978 |
| `p40301110_141200_Generic.zip` (UMS) | 12 MB | `dec1959821dc95d4` | 29581095 |
| `p40247005_141200_Linux-x86-64.zip` (OHS) | 19 MB | `3dcc5d0ab39cb127` | 29556968 |
| `p40313904_141200_Linux-x86-64.zip` (Forms QPR) | 7.3 MB | `f812d059a792c6e9` | 29589883 |
| `p40348873_141200_Linux-x86-64.zip` (FMW JDK) | 177 MB | `08e16030e720af49` | 29613686 |
| `p40040466_262_Generic.zip` (APEX, PATCH_VERSION 2) | 11 MB | `58c531c9b50cfebf` = value of the customer cookbook | – |
| `p40384939_1933000DBRU_Linux-x86-64.zip` (DB MRP) | 98 MB | `cc121037a495dc8e` | – (container) |

Full values: `patches_sha256.csv` of the staging run → `download/patches_fmw.csv`
/ `patches_db.csv` at the switch.

Read from the ZIPs 2026-12-16 (read-only, nothing applied):

- **Forms QPR 40313904 ships a new `frmsal.jar`** (`files/oracle.developer.forms.runtime/.../forms/java/frmsal.jar`,
  sha256 `7fa5db30856bcc6e...`; home today `bdd10648d79db2de...`) → after the
  patch `40- --apply` is mandatory, not only KA204 advice.
- **FMW JDK 40348873** carries `files/oracle_common/jdk.zip` with
  **JDK 17.0.21.1** (`JAVA_RUNTIME_VERSION="17.0.21.1+4-LTS-14"`, 2026-11-17 =
  the Java 17 build of the November Java CPU) and
  `securerandom.source=file:/dev/random`. README in the ZIP (`README.html`
  dated 2026-12-07) = portal text: `opatch apply -jre <custom-jdk>`, "do not
  use `oracle_common/jdk`", OPatch ≥ 13.9.4.2.20, rollback with `-jre`.

---

## 3a. Facts from the patch READMEs

Read **online** on 2026-12-16 (MOS patch pages and portal READMEs) – the
README in the ZIP is authoritative and is compared at the download (Nov 2026:
no difference). Unchanged patches: see the
[November analysis 3a](../FormsReports14_patch_cspu_2026-11/README.md#3a-facts-from-the-patch-readmes).

| Patch | Method | Before | Post-install | Rollback | Notes / CVE |
|---|---|---|---|---|---|
| **40313904** Forms QPR 14.1.2.0 (README 2026-12-02, readme ARU 29589883 Linux) | `opatch apply -silent` | OPatch 13.9.4.2.x; home stopped | KA204: distribute the new `frmsal.jar` to all FSAL clients; with FADS run `updateHostPort` (FADS not used here) | `opatch rollback -id 40313904`, then 39842516 again | merge on top of 14.1.2.0.0 for 39842516, 39375242, 39375250, 39375251 → contains the September QPR; **no relink step** in the README; 21 entries "Fix for Bug 393752xx", no CVE named (mapping only in CPU471); FSAL fixes 37459811, 37464441, **37623466** (`restrictedURLparams=all` broke FSAL). Linux + Windows x64 available |
| 40357873 Reports QPR 14.1.2.0 | – | – | – | – | in KA1182 and CPU471 (release 2026-12-15), patch search "No items to display" (four tries 2026-12-16), KA204 still names 39600348 → **addendum** |
| **40247005** OHS (native) BP 14.1.2.0.261103 (README 2026-11-05) | platform ZIP, `opatch apply -silent` | OPatch ≥ 13.9.4.2.17; home stopped | KB559857 (2026-10-20, no December change) – nothing without an OHS instance | `opatch rollback -id 40247005` | new only 39818367 = CVE-2026-45447; the README names **neither httpd nor OpenSSL version** and none of the Apache 2.4.72 CVEs; cumulative incl. 40181911. Read for Windows x64 (Linux file exists) |
| **40352802** OWSM BP 14.1.2.0.261124 (README 2026-11-24) | `opatch apply -silent` | OPatch ≥ 13.9.4.2.17 | none | `opatch rollback -id 40352802` | new 40317089 = CVE-2026-91776 + 39333771, 39328670, 39327409 (unnamed); cumulative incl. 40024749; KA1182: includes CVE-2026-21992 (KB878741) |
| **40301110** UMS BP 14.1.2.0.261113 (README 2026-11-13) | `opatch apply -silent` | OPatch ≥ 13.9.4.2.17 | none | `opatch rollback -id 40301110` | CVE-2026-127430, -127431, -127432, -127433 + 40253371; cumulative incl. 40145610 |
| **40348873** FMW JDK SPU 14.1.2.0.261130 (README 2026-11-30) | **`opatch apply -jre <external JDK>`** – never with `oracle_common/jdk` itself; same for the rollback | OPatch ≥ **13.9.4.2.20**; every process that uses the bundled JDK stopped (Reports engines / tools, `reports.sh`) | compare `java -version` before / after | `opatch rollback -id 40348873 -jre <external JDK>` | single bug 40236027, no CVE, no PAD row; the README names **no target version**. Linux x86-64, Linux ARM64, Windows x64 (README read for ARM64) |
| 40360254 WLS SPB 14.1.2.0.261125 (not taken) | – | – | – | – | content = November SPB except marker 40360362 and Third-Party BP **40324132** (.261118: 40119750, 40113058 – "Fix for Bug", no CVE); PSU 40205408 unchanged; no PAD row |

### 3b. Repository DB / APEX / ORDS (own cycles)

| Patch | Facts |
|---|---|
| **40384939** DB MRP 19.33.0.0.261215 (Linux x86-64, 97 MB, readme ARU 29639435) | on RU 19.33.0.0.261020 (39915792), cumulative incl. MRP .261117; new 40087469 = Outside In Technology 8.5.8 BP4 (security); **40087469 replaces 40130806** of the November MRP – roll 40130806 back first (README); not online-installable → downtime; `opatch napply` (or `-security_patches`), then `datapatch` with all PDBs open; DB OPatch ≥ 12.2.0.1.52; CPU465: CVE-2026-127506 / -127507 |
| **40040466** APEX 26.2 Patch Set Bundle **PATCH_VERSION 2** (README 2026-11-20, MOS 2026-11-23) | same number and ZIP name as November (PATCH_VERSION 1 = 26.2.1) → **26.2.2**; cumulative for every 26.2.x; 29 new fixes, no CVE (e.g. 40204041 page items lose column attributes on import, 40182833 SAML login and CSP); method unchanged (`catpatch.sql`, images, ORDS stopped); sha256 of version 2 `58c531c9...54d208`. **`03-patch-apex.sh` skips it** on a 26.2.1 host (identifies by number only) – fix in `update_plan.md`, plan in `Patch-Doku/.../readmes/README_apex_patch_rerelease.md` |
| ORDS **26.3.2.329.1616** | no CVE (changelog: expired OAuth bearer token → invalid-token instead of HTTP 500, JWK host suffixes, MCP scopes); `ORDS_VERSION_MIN=26.3.1` stays the security minimum; test host already on 26.3.2 |

**DB window live 2026-12-16 (test host, in-place on the 19.33 home
`/u01/app/oracle/product/19.33.0/db_home1`, CDB FMWCDB / PDB FMWPDB):** README
from the ZIP read first – rollback of 40130806 before the MRP, `napply`
offline, `datapatch` with all PDBs open (portal facts confirmed). Conflict
check while the DB was running: **ZOP-40, the only conflict 40087469 ↔
40130806** – exactly the case of the README. DB home backup before the stop
(`sudo tar`, 5.5 GB, ~9 min, root-owned files need root). Domain + ORDS
`stop-all`, `systemctl stop oracle-db oracle-listener` (both clean this time,
`reset-failed` as a precaution); `opatch rollback -id 40130806 -silent`
~1.5 min; `opatch napply -silent ./40384939` ~4 min – only **40087469**
applied, the other sub-patches (40096495, 40127726, 40180925, 33566299)
skipped as duplicates of the November MRP; DB + listener start, PDBs open;
**`datapatch -verbose`: nothing to apply** (binary-only, no new row in
`cdb_registry_sqlpatch`), FMWPDB 0 invalid objects; domain start, smoke test
32 OK, `rcu_repository_check.sh` 37 OK, ORDS through Nginx 302. `lspatches`
diff: −40130806 +40087469. Downtime 13:17:22–13:28:11 (~11 min).

**APEX window live 2026-12-16 (test host, PDB FMWPDB):** first the fix of
`12-APEX-Ords/03-patch-apex.sh` (re-release by PATCH_VERSION, see
`update_plan.md` C) – two more defects showed up in the read-only run:
`APEX_PATCHES.INSTALLED_ON` is **VARCHAR2(19)**, the old
`to_char(installed_on,'YYYY-MM-DD')` failed with ORA-01722, so the state list
was always empty and the database part would have run again **without** new
images; and `PATCH_VERSION` is only the counter (1, 2), the version lives in
`IMAGES_VERSION` – the old final check compared the wrong column. Dry-run
with the November ZIP: "ZIP 1 / database 1 – already installed"; with the
December ZIP (sha256 `58c531c9...`, old ZIP kept as
`p40040466_262_Generic.zip.patch_version1_20261118`): "ZIP 2 / database 1 –
re-release". `--apply` 13:36:46–13:37:28 (~40 s, 14 OK / 0 FAIL): ORDS
stopped, `catpatch.sql` 27 s, version 2 in `APEX_PATCHES`, APEXlang
26.2.0+3479 ≤ compiler 26.2.0.239.1920 in ORDS 26.3.2, registry VALID, 0
invalid objects; images `APEX_26.2_p40040466_v2`, link `apex_1` switched
(rollback `ln -sfn APEX_26.2_p40040466 /srv/apex/apex_1`), images 26.2.2 =
database; ORDS started, sign-in page HTTP 200 (direct and through Nginx).
Afterwards: `dba_registry` APEX **26.2.2 VALID**, two rows in `APEX_PATCHES`
(v1 2026-11-18, v2 2026-12-16), `gApexVersion` 26.2.2; a second dry-run says
"version 2 already installed".

Java: no Java SE matrix in December; the patch pages of 35702194 / 40239626 /
33181589 / 18143322 still show 2026-11-17 (no silent re-issue). JDK 8u513
**b31** (40301827 ff.) is a Bundled Patch Release with one C2 fix – not
taken, 8u513-b04 stays the client target.

---

## 4. CVE assessment for a Forms & Reports domain

| CVE | Reachable in our layout? | Note |
|---|---|---|
| Forms 127468 (9.8) / 127467 (7.5) | **yes** – HTTP to `/forms/` without login | Oracle names no servlet or parameter and no workaround except network restriction; until the patch: `/forms/` only from known networks in Nginx, WLS_FORMS port only on 127.0.0.1 |
| Forms 127470 (9.9) | yes, for every user with a Forms login | internal users are not stopped by a network rule – patch |
| Forms 127469 (8.1) | from the same network segment | patch |
| UMS 127430 (9.9) / 127432 (8.6) | **not reachable** on the test host: only the UMS client libraries are deployed, no `usermessagingserver` (checked 2026-11-18, `/ucs/messaging/webservice` → 404); T3 / IIOP not published by Nginx | patch anyway (in the home, scanner); urgent only where a UMS server is deployed |
| OHS 45447 (8.8) | no OHS instance – binaries only | patch (in every home) |
| OWSM 91776 (7.5) | OWSM policies not used by Forms / Reports | patch |
| Reports 127483 (4.7) | local only | addendum |
| DB 127506 (9.9) | every account with `CREATE SESSION` on the repository DB | MRP; only defensible to defer with Oracle Text / INSO filter verifiably unused and the November MRP installed – documented risk decision |

---

## 5. Recommendation outside the lib (shown, not guided)

These products run at customers next to Forms & Reports in their own homes or
domains. The lib has no tests for them – patch number and README facts only.

| Product | Patch | CVEs | Note |
|---|---|---|---|
| Oracle Access Manager 14.1.2.1 | OAM BP **40343056** (.261123) or IDM SPB 40410673 | 91777 (7.5) | needs one-offs 38181053 + 40290479 and Third-Party BP 40324132; OAM server ≥ WebGate level; SSO down during the patch |
| Oracle Access Manager 12.2.1.4 | OAM BP **40343724** or IDM SPB 40390705 + 34809489 | 91777 | README not read |
| Oracle Analytics Server 26.01 (contains BI Publisher) | **SPB 40382230** (recommended – contains OAS BP 40330645 + the FMW bundles incl. OWSM 40352802 / UMS 40301110) | 127488 ... 127501 (CPU472) | **CVE-2026-127566 (9.1), -127511, -144304 are mapped to no patch in CPU472** – do not tell a customer the 9.1 is closed before Oracle confirms it |
| OBIEE 12.2.1.4 | SPB 40390840 / BP 40330737 | 127491, 127492, 127496, 127499 | – |

---

## 6. Order of work

Cumulative from CSPU November 2026 (the test host):

1. Inventory (incl. `frmsal.jar` checksum, bundled JDK version), backup, VM snapshot.
2. OWSM 40352802, UMS 40301110 (the other infrastructure bundles stay).
3. OHS 40247005.
4. Forms QPR 40313904 (`libzrc` check first – rule of the lib).
5. FMW JDK SPU 40348873 with `-jre $JDK_HOME`.
6. Start, smoke test, Forms session, `90-oracle_validate.sh`, `cve_inventory.sh`.
7. Forms client bundle `40- --apply` (new `frmsal.jar`), FSAL client test.
8. Own windows: repository DB (roll back 40130806, MRP 40384939, `datapatch`), APEX 26.2.2 (after the `03-` fix).
9. Addendum: Reports QPR 40357873 when it is on MOS.

Details: [cumulative guide](install_14c_patch_set_december_2026_manual_cumulativ_from_cspu112026.md),
for an older home the [full guide](install_14c_patch_set_december_2026_manual_full.md).

---

## 7. Open points

| # | Question | Answer |
|---|---|---|
| 1 | READMEs from the ZIPs = portal READMEs? | FMW JDK 40348873: **same** (ZIP `README.html` 2026-12-07, checked 2026-12-16); the other four READMEs not compared line by line – the live run showed nothing that contradicts the portal facts |
| 2 | Forms QPR 40313904: does OPatch treat 39842516 as a subset or report a conflict? | **subset – confirmed live 2026-12-16:** prereq passed, "Sub-set patch [39842516] has become inactive"; no rollback needed. `SUPERSEDES` entry in `06-` only as a safeguard |
| 3 | Does `frmsal.jar` change with 40313904? | **yes – confirmed from the ZIP 2026-12-16:** new `frmsal.jar` (`7fa5db30...` vs. home `bdd10648...`) → `40- --apply` after the patch, FSAL clients update themselves |
| 4 | Forms relink: does OPatch relink and does it fail on glibc 2.34? | **confirmed live 2026-12-16:** OPatch relinks (`frmweb`, `frmcmp_batch` new), only compiler warnings (`tempnam`, `-z lazyload ignored`) → "OPatch completed with warnings", rc=0; `libzrc.so.0` keeps `dlsym@GLIBC_2.2.5` (fixed 2026-10-14) – no relink problem |
| 5 | Target version of the bundled JDK after 40348873 | **17.0.21.1+4-LTS-14 – from the ZIP 2026-12-16** (`jdk.zip/release`); the new JDK has `securerandom.source=file:/dev/random` → live run: engine start time, decide whether the lib sets `file:/dev/./urandom` there too. Prove with `java -version` after the patch |
| 6 | Which processes use the bundled JDK and must be stopped for 40348873? | **confirmed live 2026-12-16:** after the start only the Reports server / engines run on `oracle_common/jdk` (now 17.0.21.1, `90-` lists them); `stop-all` covers it. `securerandom.source=file:/dev/random` in the new bundled JDK: Reports server ready ~20 s after `start-all` – no slowdown on kernel 5.15 |
| 7 | OHS 40247005: httpd version, Apache 2.4.72 CVEs | **confirmed live 2026-12-16:** `httpd -v` = `Oracle-HTTP-Server-14.1.2.0.0/2.4.62`, built 2026-11-03 → the CVEs fixed in Apache 2.4.72 (CVE-2026-137827 mod_http2, CVE-2026-130807 mod_ssl, ...) are **open** in OHS until Oracle ships a newer httpd. Not reachable here (no OHS instance, Nginx frontend) – relevant for customers with an OHS instance. `httpd -v` needs `LD_LIBRARY_PATH=$ORACLE_HOME/lib:$ORACLE_HOME/ohs/lib:$ORACLE_HOME/oracle_common/lib` (`libdms2.so`) |
| 8 | Reports QPR 40357873 / 12c 40357906 | not on MOS 2026-12-16 – check KA204 / patch search again, then addendum |
| 9 | CVE-2026-127467 (Forms): advisory names 12.2.1.19 as affected, CPU471 maps it only to the 14c patch | 12c only – recorded for the 12c blueprint, ask in an SR |
| 10 | CVE-2026-127566 / -127511 / -144304 (Oracle Analytics) without a patch in CPU472 | outside the scope – recorded in section 5 |
| 11 | Bundled-JDK caveat of the Java4Shell note (`00-patch-references.md`) | re-assess after 40348873 with the version of #5 |

---

## 8. Runtimes on the test host

Applied by hand with the
[cumulative guide](install_14c_patch_set_december_2026_manual_cumulativ_from_cspu112026.md)
(the scripts still read the November conf). Times from
`$STAGE/logs/runtimes.txt`, test host: one VM, local disk.

| Step | What | Start – end | Duration |
|---|---|---|---|
| 1 | inventory (`lspatches`, `-bugs_fixed`, `frmsal.jar`, bundled JDK), RCU check 37 OK | 11:41:32 – 11:42:26 | ~1 min |
| 2 | unpack the five patches | 11:42:26 – 11:42:29 | 3 s |
| – | conflict check of all five **while the domain was running** (read-only) – all passed | 11:42:35 – 11:46:16 | ~4 min |
| 3 | `startStop.sh stop-all --apply` (ORDS, 2 managed, Admin, NM) | 11:46:21 – 11:47:00 | < 1 min |
| 4 | tar backup home (4.1 GB) / inventory / domain (0.8 GB) + `backup_config.sh` (74 OK) | 11:47:08 – 11:52:52 | ~6 min |
| 4 | VM snapshot (by Gunther) | – 11:55:31 | (pause) |
| 6 | OWSM 40352802 / UMS 40301110 | 11:55:31 – 12:02:54 | 3.7 / 3.7 min |
| 7 | OHS 40247005 | 12:03:00 – 12:06:24 | 3.4 min |
| 8 | Forms QPR 40313904 (incl. relink) | 12:06:36 – 12:10:31 | 4 min |
| 9 | FMW JDK 40348873 (`-jre $JDK_HOME`) | 12:10:41 – 12:14:36 | 4 min |
| 10 | `startStop.sh start-all --apply` | 12:15:05 – 12:17:08 | 2 min |
| 10 | Reports server ready, smoke test `15-` **32 OK** | 12:17:31 – 12:17:35 | 4 s |
| 10 | `90-oracle_validate.sh` **0 FAIL** / 5 known WARN, RCU check 37 OK | 12:17:39 – 12:18:30 | < 1 min |
| 10 | `40-oracle_forms_client_bundle.sh --apply` (new `frmsal-14.1.2.0.0-7fa5db30.jar`, 23 OK) | 12:20:38 – 12:20:45 | 7 s |

**Patch work** (five OPatch runs) ~19 min; **downtime** (stop 11:46 → start
12:17) ~31 min incl. ~3 min snapshot pause. The conflict checks before the
stop saved ~4 min of downtime.

Findings of the live run:

- **Forms QPR on top of a QPR:** OPatch deactivates 39842516 itself (subset) –
  no rollback; relink with compiler warnings only.
- **`frmsal.jar` changed** (`bdd10648...` → `7fa5db30...`) – `40- --apply` read-only
  showed "frmsal.jar: copy", `--apply` switched the manifest; clients see it at
  their next start.
- **Bundled JDK 17.0.12 → 17.0.21.1** with OPatch `-jre $JDK_HOME`; the
  Reports engines run on it after the start (`90-` WARN "NOT the JAVA_HOME
  JDK" as before, now with 17.0.21.1). Its `java.security` has
  `file:/dev/random` – no measurable effect.
- **OHS is Apache 2.4.62** after the December bundle.
- `lspatches` diff (confirmed): −40181911 −40145610 −40024749 −39842516,
  +40348873 +40313904 +40247005 +40301110 +40352802.
- Server logs after the start: no `<Error>` / `<Critical>` in AdminServer /
  WLS_FORMS / WLS_REPORTS; EM 302, Forms servlet 200, ORDS through Nginx 302;
  `cve_inventory.sh` 0 FAIL (2 known WARN: OHS / WebGate binaries in the home).

DB window (repository DB, own window, details section 3b):

| Step | What | Start – end | Duration |
|---|---|---|---|
| – | conflict check of 40384939 while the DB was running → only 40087469 ↔ 40130806 | 13:07:15 – 13:07:54 | 40 s |
| – | DB home backup `sudo tar` (5.5 GB), still without downtime | 13:08:05 – 13:17:17 | ~9 min |
| 1 | `stop-all` (domain, ORDS) + `systemctl stop oracle-db oracle-listener` | 13:17:22 – 13:18:27 | ~1 min |
| 2 | `opatch rollback -id 40130806` | 13:18:32 – 13:20:04 | 1.5 min |
| 3 | `opatch napply ./40384939` (only 40087469 new) | 13:20:04 – 13:24:02 | 4 min |
| 4 | DB + listener start, PDBs open, `datapatch -verbose` (nothing to apply) | 13:24:23 – 13:25:40 | ~1.5 min |
| 5 | `start-all`, smoke test 32 OK, RCU check 37 OK | 13:25:50 – 13:28:35 | ~3 min |

**DB downtime** ~11 min (13:17 → 13:28).

APEX window: `03-patch-apex.sh --apply` 13:36:46 – 13:37:28 (~40 s, ORDS down
~30 s; details section 3b).

