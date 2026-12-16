---
title: "Oracle Forms & Reports 14.1.2 – Download Installers and Patches"
description: "Download the Oracle FMW 14.1.2 installers and patches for Forms & Reports into the patch storage: eDelivery checksums + unzip, or MOS download with getMOSPatch."
---

# Step 1b – 04-oracle_pre_download.sh

**Script:** [`09-Install/04-oracle_pre_download.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/04-oracle_pre_download.sh)
**Runs as:** `oracle`
**Phase:** 1 – Pre-Install

---

## Download Sources

Background per download: the two JDKs –
[weblogic_middleware_architecture.md §1](../../80-FMW-Architecture/weblogic_middleware_architecture.md#1-terms--the-five-homes);
JACOB / WebUtil – [forms_jakob_webutil.md](../../80-FMW-Architecture/forms_jakob_webutil.md);
client Java (jlink) – [java_jlink_forms_env.md](../../80-FMW-Architecture/java_jlink_forms_env.md);
CVU / RCU database – [rcu_middleware_architecture.md §9](../../80-FMW-Architecture/rcu_middleware_architecture.md#9-database-requirements-for-the-repository-19c--26ai);
APEX / ORDS – [apex_architecture.md](../../80-FMW-Architecture/apex_architecture.md).
**Patch list:** [`09-Install/download/patches_fmw.csv`](../download/README.md) –
one row per patch file, used by this script **and** by the standalone
[70-Customer-Projects/tools/bash/mos_patch_download.sh](../../70-Customer-Projects/tools/README.md#mos_patch_downloadsh)
(the `--mos` part of this script calls that tool). A host without MOS access
downloads with the tool somewhere else and copies `PATCH_STORAGE` – see
"Host without internet access" below.

FMW 14.1.2 software comes from **two different sources** — the script handles both:

| Source | What | How |
|---|---|---|
| **eDelivery** (Oracle Software Delivery Cloud) | Base installers (V\*.zip) | Manual download, then unzip |
| **MOS** (My Oracle Support) | OPatch + individual patches | `getMOSPatch.jar` (automated) |
| **GitHub** (freemansoft/jacob-project) | JACOB for WebUtil OLE – only with `FORMS_WEBUTIL_JACOB=true` and Forms installed | `curl` in `--apply`, SHA-256 from `JACOB_SHA256` ([`oracle_software_version.conf`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/oracle_software_version.conf)) |
| **Repository** ([`09-Install/forms_templates/IHateWeblogic.ico`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/forms_templates/IHateWeblogic.ico)) | default shortcut icon of the Forms client – only with `FORMS_CLIENT_DIST=true`, Forms installed and `FORMS_CLIENT_ICON=$PATCH_STORAGE/icon/IHateWeblogic.ico` (interview default) | `--apply` copies the template to `$PATCH_STORAGE/icon/IHateWeblogic.ico` if missing; an existing file is kept (replace it there by the customer's own icon of the same name, or point `FORMS_CLIENT_ICON` elsewhere) |
| **URL** (any) | own shortcut icon of the Forms client – only with `FORMS_CLIENT_DIST=true` and `FORMS_CLIENT_ICON` set to an `http(s)` URL | `curl` into `$PATCH_STORAGE/icon/<basename>`, must be ICO or PNG; sites with a browser check (HTTP 403) → download in the browser and place the file under the name the script prints |
| **OTN** (download.oracle.com, no login) | **APEX** and **ORDS** – only with `INSTALL_APEX=true` | `curl` of `APEX_ZIP_URL` / `ORDS_ZIP_URL` (default the "latest" links), version read from the ZIP, stored in `$PATCH_STORAGE/apex/<ver>/` / `$PATCH_STORAGE/ords/<ver>/`, SHA-256 against `APEX_SHA256` / `ORDS_SHA256` if set |
| **MOS**, platform Generic | **APEX patch set bundle** (`APEX_PATCH_NR`) – only with `INSTALL_APEX=true` and `--mos` | `getMOSPatch.jar` with platform `2000P` (Generic) into `$PATCH_STORAGE/apex/<ver>/patch/<nr>/` |
| **MOS**, second platform | Oracle JDK 21 for **Windows x64** – client Java of the Forms client distribution, only with `FORMS_CLIENT_DIST=true` and Forms installed | `getMOSPatch.jar` with platform `CLIENT_JDK_PLATFORM` (`233P`) into `$PATCH_STORAGE/client/jdk/<nr>/` |
| **oracle.com** (login) or eDelivery | **Oracle Database 19c base** `LINUX.X64_193000_db_home.zip` – only for a local RCU database (`LOCAL_REP_DB=true`, `60-RCU-DB-19c/`) | **not handled by this script** – browser download, placed as `$PATCH_STORAGE/database/LINUX.X64_193000_db_home.zip`; see [Oracle Database 19c base](#oracle-database-19c-base-local-rcu-database-local_rep_dbtrue) |
| **MOS** (AutoUpgrade) | 19c RU / OJVM / OPatch / Data Pump bundle / DB-home JDK | online: [`60-RCU-DB-19c/01-db_install_software.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/60-RCU-DB-19c/01-db_install_software.sh) (AutoUpgrade); offline: [download/patches_db.csv](../download/README.md) with [`mos_patch_download.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/tools/bash/mos_patch_download.sh) |

Credentials for MOS come from `environment.conf` (`MOS_USER`) and
`mos_sec.conf.des3` (encrypted password). getMOSPatch gets them through a
**pseudo terminal** (it asks for user and password on its console, the
script answers the prompts) – never as `MOSPass=` on the command line,
where every user could read it in `ps` (fixed 2026-10-20).

---

## Configuration: oracle_software_version.conf + download/patches_fmw.csv

Base software (eDelivery file names, SHA-256), cycle values and versions are
in [`09-Install/oracle_software_version.conf`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/oracle_software_version.conf); **patch numbers** are in
[`09-Install/download/patches_fmw.csv`](../download/README.md) – the conf
loads the CSV and sets the variables below by the role column (`opatch`,
`spb`, `wls`, `fr_common`, `reports`, `forms`, `fr_optional`, `jdk`,
`client_jdk`, `cvu`, `apex`). The variable names in the tables below are
those derived values. Both files are committed to git – no credentials.

### Base Installers (eDelivery)

| Variable | Value | Description |
|---|---|---|
| `FMW_INFRA_EDEL_SEARCH` | `Oracle Fusion Middleware Infrastructure 14.1.2.0.0 for Linux x86-64` | eDelivery search term |
| `FMW_INFRA_ZIP` | `V1045135-01.zip` | FMW Infrastructure ZIP (2.1 GB) |
| `FMW_INFRA_FILENAME` | `fmw_14.1.2.0.0_infrastructure.jar` | Extracted installer name |
| `FMW_INFRA_SHA256` | `1AAE35167B…D84E68BD` | SHA-256 checksum |
| `FMW_FR_EDEL_SEARCH` | `Oracle Forms and Reports 14.1.2.0.0` | eDelivery search term |
| `FMW_FR_ZIP` | `V1045121-01.zip` | Forms & Reports ZIP (1.3 GB) |
| `FMW_FR_FILENAME` | `fmw_14.1.2.0.0_fr_linux64.bin` | Extracted installer name |
| `FMW_FR_SHA256` | `01D7A1042F…373175B` | SHA-256 checksum |

> **Note:** `V1045121-01.zip` is listed on eDelivery under both *Oracle Forms 14.1.2.0.0* and
> *Oracle Reports 14.1.2.0.0* — it is the same file (1.3 GB). Download it once.
> Total cart size: **2 distinct files, 3.4 GB** (V1045135-01.zip + V1045121-01.zip).

![Oracle eDelivery – cart showing V1045121-01.zip listed twice under Forms and Reports](assets/edelivery_download_forms_reports_weblogic.jpg)

### OPatch Upgrade (getMOSPatch)

| Variable | Value | Description |
|---|---|---|
| `OPATCH_UPGRADE_PATCH_NR` | `28186730` | FMW/WLS OPatch upgrade package (contains `opatch_generic.jar`) |
| `OPATCH_VERSION_INSTALL` | `13.9.4.2.25` | OPatch version installed by Patch 28186730 (the copy inside the SPB) |
| `OPATCH_VERSION_MIN` | `13.9.4.2.25` | Minimum version required by the current WLS Stack Patch Bundle (CSPU Dec 2026, SPB unchanged since Nov) |

> **Why Patch 28186730, not 6880880?** Since OPatch >= 13.6, OPatch must be installed
> via its own `opatch_generic.jar` (OUI tooling) to keep the OUI metadata in sync.
> A plain unzip of the raw OPatch files (Patch 6880880) still works mechanically but
> leaves the inventory inconsistent. Patch 28186730 is the FMW/WLS-specific upgrade
> package; when unzipped it contains a `6880880/` subdirectory with `opatch_generic.jar`.
> See [05-oracle_patch_weblogic.md](05-oracle_patch_weblogic.md) for the full procedure.

### WLS Stack Patch Bundle (getMOSPatch)

| Variable | Value | Description |
|---|---|---|
| `WLS_SPB_PATCH_NR` | `40289362` | WLS Stack Patch Bundle 14.1.2.0.261112 (CSPU Nov 2026, kept in Dec 2026 – the Dec SPB 40360254 has no December CVE; Oct 2026: `40125898`, Sep 2026: `39925660`) |

Large ZIP (several hundred MB) applied via `opatch napply`, not `opatch apply`
— see [05-oracle_patch_weblogic.md](05-oracle_patch_weblogic.md), section
"SPB – what the script does", for why this mechanism was reintroduced and
what the apply script does with it.

### Java SE patch (getMOSPatch)

| Variable | Value | Description |
|---|---|---|
| `JDK_PATCH_NR` | `35702194` | Oracle JDK 21 – "current JDK 21" on MOS (Linux ZIP with `jdk-21.0.x_linux-x64_bin.tar.gz/.rpm/.deb` + `SHA256_VALUES`, ~565 MB) |
| `JDK_VERSION_MIN` | `21.0.13.1` | minimum of the current patch cycle (CSPU Nov 2026 – unchanged in Dec 2026, CPU435; the ZIP of 35702194 delivers `jdk-21.0.13.1`, checked 2026-11-18) |
| `FMW_JDK_PATCH_NR` | *(empty)* | OPatch patch for the FMW-bundled JDK (`oracle.jdk` in the Oracle Home) – to be determined |

Since October 2026 JDK 21 updates are no longer on the public download page
(NFTC ended September 2026, see `docs/01-root_setup_java.md`). This script is
the **only** place that downloads them; `02b-root_os_java.sh --upgrade-jdk`
and `07-Maintenance/80-patch_java_os.sh --apply` take the ZIP from
`$PATCH_STORAGE/patches/$JDK_PATCH_NR/` and only warn if it is missing.
The ZIP name does not change between JDK updates
(`p35702194_2100_Linux-x86-64.zip`) – start a new cycle with
`--fresh-patches`.

### APEX, ORDS and the APEX patch (`INSTALL_APEX=true`)

| Variable ([`oracle_software_version.conf`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/oracle_software_version.conf)) | Value | Description |
|---|---|---|
| `APEX_ZIP_URL` | `https://download.oracle.com/otn_software/apex/apex_26.2.zip` | **pinned to APEX 26.2** (2026-10-30) – versioned link of the [APEX download page](https://www.oracle.com/tools/downloads/apex-downloads/) ("All languages"); `…/apex-latest.zip` would follow every new release silently |
| `APEX_SHA256` | `50e27e5451435aa79205acbcd22ee44353d36d96768634695eb01b93fa02d782` | SHA-256 of the download page for `apex_26.2.zip` – checked after a new download; belongs to this one version (empty with the "latest" link) |
| `APEX_PATCH_NR` | *(empty)* | APEX **Patch Set Bundle** (MOS) – the download page lists it under "APEX Patch Set Bundle" as soon as one exists (26.2: none yet, 2026-10-23); e.g. `39179920` = 26.1 |
| `APEX_PATCH_PLATFORM` | `2000P` | MOS platform code **Generic** – APEX patches are platform independent (`p<nr>_<rel>_Generic.zip`) |
| `ORDS_ZIP_URL` | `https://download.oracle.com/otn_software/java/ords/ords-latest.zip` | ORDS "latest" link (or versioned, e.g. `…/ords-26.3.1.303.1615.zip`) |
| `ORDS_SHA256` | *(optional)* | as `APEX_SHA256` |

The "latest" links have no version in the name (ORDS; APEX is pinned to a
versioned link, the version is read the same way). The script downloads to a
temporary file and reads the version from the ZIP:
- APEX: `apex/images/apex_version.txt`.
- ORDS: the version in the name of the `ords-<version>` / `ords.war` entries.

Then it moves the file into the version directory:

```
$PATCH_STORAGE/apex/26.2/apex_26.2.zip
$PATCH_STORAGE/apex/26.2/patch/<APEX_PATCH_NR>/p<nr>_262_Generic.zip
$PATCH_STORAGE/ords/26.3.1.303.1615/ords-26.3.1.303.1615.zip
```

A version that is already present is not downloaded again. The download
only checks the size first: `curl -I` gives the Content-Length, and the
script compares it with the ZIP of the newest version directory. **ORDS
must be ≥ APEX** (Oracle) – the script warns when the downloaded ORDS is
older than APEX.

**getMOSPatch with platform Generic** – confirmed (live) 2026-10-23:
`patch=39179920` with `.getMOSPatch.cfg` `2000P;4L` downloads
`p39179920_261_Generic.zip` (64 MB). With the Linux platform of the master
cfg (`226P`) MOS offers no file for an APEX patch, therefore the APEX
patch directory gets its own cfg (same mechanism as the client Java).


**Newer "latest" release (dry-run check, since 2026-11-18):** the dry-run
compares a stored ORDS ZIP (and an APEX ZIP from an `apex-latest` URL; a
pinned version URL is skipped) with the size of the remote `…-latest.zip`
(HEAD request, 15 s): `= current OTN release` or WARN `NEWER release on OTN`
– `--apply` then fetches it into a new `ords/<ver>/` directory (otn_get, size
compare), `06-patch-ords.sh` sees the new version. Offline: INFO, nothing
checked; with `--offline-list` the newer release is written as a note. Found
with ORDS 26.3.1 (2026-11-04) while 26.3.0 was stored – the dry-run had said
"present".
### Standalone CVU for the local RCU database (`LOCAL_REP_DB=true`)

| Variable | Value | Description |
|---|---|---|
| `DB_CVU_PATCH_NR` | `30839369` | MOS "Standalone CVU Platform-specific package supports 21c and 19c" – platform of the master cfg (Linux x86-64) |
| `DB_CVU_REGEXP` | `p30839369_[0-9]+_Linux-x86-64\.zip` | getMOSPatch filter: [`mos_patch_download.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/tools/bash/mos_patch_download.sh) strips the trailing `\.zip` – getMOSPatch compares the regexp with `String.matches()` against the file name **without** `.zip` (checked 2026-10-28; before, the filter never matched); the patch holds five ZIPs (26ai (23.26) kit, OCW RU variant, 21c / 18c `cvupack_*.zip`, 810 MB together, confirmed live 2026-10-27) – only the 26ai kit (133 MB) is needed |

Downloaded with `--mos` only when the RCU database runs on this host
(`LOCAL_REP_DB=true` from [`01-setup-interview.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/01-setup-interview.sh)) into
`$PATCH_STORAGE/database/cvu/`; used by
[60-RCU-DB-19c/00b-db_cvu_check.sh](../../60-RCU-DB-19c/docs/00b-db_cvu_check.md)
before the 19c installation. With a remote database the section says
"skipped".

**By hand** (host without MOS access – the dry-run inventory prints the same
hints for every missing patch):

1. **<https://support.oracle.com>** → *Patches & Updates* → *Patch Name or
   Number* `30839369`, platform **Linux x86-64** → *Search*
2. The patch lists **five files** (live 2026-10-27) – download only the
   first one:

   | File | Size | Use |
   |---|---|---|
   | `p30839369_2326000_Linux-x86-64.zip` | 133 MB | **this one** – CVU 26ai (23.26) standalone kit, checks 19c with `-r 19` |
   | `p30839369_2326000OCWRU_Linux-x86-64.zip` | 68 MB | not needed (OCW RU homes) |
   | `cvupack_linux_ol7_x86_64.zip` | 241 MB | 21c kit – `00b-` uses it only as fallback |
   | `cvupack_host.zip` / `cvupack_linux_ol6_x86_64.zip` | 143 / 263 MB | not needed |

   The version in the name (`2326000`) changes with new CVU releases – the
   CSV regexp `p30839369_[0-9]+_Linux-x86-64\.zip` matches every release
   and excludes the OCWRU file.
3. Copy the ZIP as it is (do not unpack) into `$PATCH_STORAGE/database/cvu/` (or
   `DB_CVU_DIR` of `environment_db.conf`):

   ```bash
   mkdir -p $PATCH_STORAGE/database/cvu
   scp p30839369_2326000_Linux-x86-64.zip oracle@<host>:$PATCH_STORAGE/database/cvu/
   ```
4. Check: `./09-Install/04-oracle_pre_download.sh` (inventory `cvu 30839369
   present`), then `./60-RCU-DB-19c/00b-db_cvu_check.sh` – it unpacks the
   ZIP itself.

Or with the tool on a host with MOS access: `mos_patch_download.sh -c
patches_fmw.csv -d <share>/patch_storage --steps cvu --apply` – it writes
exactly this file into `database/cvu/`.

### Oracle Database 19c base (local RCU database, `LOCAL_REP_DB=true`)

Only when the RCU repository database runs on this host
([60-RCU-DB-19c/](../../60-RCU-DB-19c/README.md)). A customer database on
another server is installed by its DBA – nothing to download here.

**Not downloaded by this script** – eDelivery needs a browser session and
the license acceptance (as for the FMW ZIPs in manual mode), and
[`04-oracle_pre_download.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/04-oracle_pre_download.sh) does not check the file either; it is read by
[`60-RCU-DB-19c/01-db_install_software.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/60-RCU-DB-19c/01-db_install_software.sh) from `DB_INSTALL_ARCHIVE`
(`60-RCU-DB-19c/environment_db.conf`, default
`$PATCH_STORAGE/database/LINUX.X64_193000_db_home.zip`).

**Simplest source – the database download page** (Oracle account login,
no cart): **<https://www.oracle.com/database/technologies/oracle19c-linux-downloads.html>**
→ *Oracle Database 19c (19.3) for Linux x86-64*, ZIP → accept the license →
the file is already called **`LINUX.X64_193000_db_home.zip`** – no renaming.
The page also shows the SHA-256.

**Alternative – eDelivery** (same content, other name):

1. Log in at **<https://edelivery.oracle.com>**
2. Search: `Oracle Database 19c Enterprise Edition` (or *Standard Edition 2* –
   the same ZIP; the edition is a matter of the license), release
   **19.3.0.0.0**
3. Platform **Linux x86-64** → add to cart → accept the license → download
   only **`V982063-01.zip`** (*Oracle Database 19.3.0.0.0 for Linux x86-64*);
   the other files of the release (Grid, Client, Examples, Gateways) are not
   needed – store it as `LINUX.X64_193000_db_home.zip`

| Field | Value |
|---|---|
| File | `LINUX.X64_193000_db_home.zip` (oracle.com) = `V982063-01.zip` (eDelivery) |
| Size | 2.8 GB |
| SHA-256 | `BA8329C757133DA313ED3B6D7F86C5AC42CD9970A28BF2E6233F3235233AA8D8` (checked on the test host 2026-10-30) |
| Target | `$PATCH_STORAGE/database/LINUX.X64_193000_db_home.zip` (or `DB_INSTALL_ARCHIVE`) |

![Oracle eDelivery – Oracle Database 19c 19.3.0.0.0 for Linux x86-64](../../60-RCU-DB-19c/docs/asset/Download_edelivery_oracle_19_base_installation.jpg)

```bash
sha256sum LINUX.X64_193000_db_home.zip      # BA8329C7…233AA8D8 (same for V982063-01.zip)
mkdir -p $PATCH_STORAGE/database
scp LINUX.X64_193000_db_home.zip oracle@<host>:$PATCH_STORAGE/database/
# eDelivery file: scp V982063-01.zip oracle@<host>:$PATCH_STORAGE/database/LINUX.X64_193000_db_home.zip
```

**19c patches** (Release Update, OJVM, OPatch, Data Pump bundle, DB-home
JDK) are not in this script either: online `01-db_install_software.sh` lets
AutoUpgrade load the current set from MOS (`DB_TARGET_RU`, `RECOMMENDED` =
gold image); host without MOS access → [download/patches_db.csv](../download/README.md)
with [`mos_patch_download.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/tools/bash/mos_patch_download.sh) on another host into
`$PATCH_STORAGE/database/patches/<nr>/` – `01-` copies them into its empty
AutoUpgrade `patchdir`. Full procedure:
[60-RCU-DB-19c/docs/01-db_install_software.md](../../60-RCU-DB-19c/docs/01-db_install_software.md).
The standalone CVU for the pre-check of the host is the only DB file of
`--mos` (section above).

### Client Java for the Forms client distribution (getMOSPatch, second platform)

| Variable | Value | Description |
|---|---|---|
| `CLIENT_JDK_PATCH_NR` | *(empty = `JDK_PATCH_NR`)* | MOS patch of the client Java – normally the same "JDK 21 latest" patch as the server, or a release-specific one (CPU435: 40239626 = 21.0.13.1) |
| `CLIENT_JDK_PLATFORM` | `233P` | MOS platform code, Microsoft Windows x64 (64-bit) |

Only downloaded when `FORMS_CLIENT_DIST=true` (`environment.conf`, asked by
[`01-setup-interview.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/01-setup-interview.sh)) and Forms is part of the installation – never for
`REPORTS_ONLY`. Source of the Java runtime of the client bundle, concept
[40-forms_client_distribution.md](40-forms_client_distribution.md) §3.1.

Why an own directory `$PATCH_STORAGE/client/jdk/<nr>/` and not
`patches/<nr>/`: the Windows ZIP has the **same patch number** as the
server JDK – two CSV rows (`jdk` 226P, `client_jdk` 233P) with their own
file regexp and `dir`, kept apart so the bundle script `40-` finds only the
Windows ZIP. getMOSPatch takes one platform per run from the
`.getMOSPatch.cfg` of its working directory; the tool writes
`<platform of the row>;4L` there. Every Java update is a full distribution – no base version
is needed. `--fresh-patches` archives `client/jdk/` together with
`patches/`.

### Post-Install Patches (getMOSPatch, in apply order)

Patch numbers are determined by the Oracle CPU release cycle.
The procedure for finding the correct current patch numbers is documented in:

→ **[05-oracle_patch_weblogic.md](05-oracle_patch_weblogic.md)** – WLS/FMW Infrastructure patches
→ **[06-oracle_patch_forms_reports.md](06-oracle_patch_forms_reports.md)** – Forms & Reports patches
→ **[00-patch-references.md](00-patch-references.md)** – central list of MOS Doc IDs used to find them

Current configuration in [`oracle_software_version.conf`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/oracle_software_version.conf):

| Variable | Value | Description |
|---|---|---|
| `INSTALL_PATCHES` | `40155248 40035984 40352802 39995927 40057999 40301110 40154045 39726399` | CSPU Dec 2026 FMW Infrastructure bundle patches (ADF, WebCenter Core, OWSM, FMW Control, OAMCLIENT, UMS, OPSS, LibOVD), applied via plain `opatch apply` after the SPB above |
| `INSTALL_PATCHES_FR_COMMON` | `39951765 40247005 39100536` | PERL SPU, OHS BP, WebGate BP – applied by `06-` once Forms/Reports is installed (their components are not in the infrastructure home) |
| `INSTALL_PATCHES_REPORTS` | `39600348` | Reports 14.1.2 QPR (Aug 2026, Linux-x86-64), supersedes `38827528` |
| `INSTALL_PATCHES_FORMS` | `40313904` | Forms 14.1.2 QPR (2026-12-02, Linux-x86-64), supersedes `39842516` — only downloaded/applied if Forms is part of this install; ships a new `frmsal.jar` |
| `FMW_JDK_PATCH_NR` | `40348873` | FMW JDK SPU 14.1.2.0.261130 for the bundled `oracle_common/jdk` (17.0.21.1, role `fmw_jdk`) – applied last by `06-` with `opatch apply -jre $JDK_HOME` |

All three variables are **space-separated** patch number lists.
`INSTALL_PATCHES` and `WLS_SPB_PATCH_NR` are applied by
[`05-oracle_patch_weblogic.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/05-oracle_patch_weblogic.sh); `INSTALL_PATCHES_REPORTS`/
`INSTALL_PATCHES_FORMS` are applied by [`06-oracle_patch_forms_reports.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/06-oracle_patch_forms_reports.sh),
which also auto-detects whether Forms/Reports is actually installed.
Always update OPatch **before** applying patches.

---

## No MOS access on the host – offline list + Windows download

The firewall blocks `updates.oracle.com` / `login*.oracle.com` on the host,
there is no second Linux host – only a Windows PC with internet access that
may `scp` to the server. The host knows what it needs (roles from
`environment.conf`, what is already in `PATCH_STORAGE`); the PC downloads
with [`mos_patch_download.ps1`](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/tools/powershell/mos_patch_download.ps1)
(standalone, Windows tools ZIP) into the same layout.

| # | Where | Command | Result |
|---|---|---|---|
| 1 | host | `09-Install/04-oracle_pre_download.sh --offline-list[=FILE]` | CSV with the **missing** MOS rows (`patches_fmw.csv` rows of the needed roles; `patches_db.csv` with `LOCAL_REP_DB=true` – a DB row in the AutoUpgrade patchdir counts as present); default `$PATCH_STORAGE/offline_download_<ts>.csv`. `--offline-list-all[=FILE]` = all needed rows (new cycle). Read-only, refused together with `--apply`; nothing missing → no file |
| 2 | PC | `scp oracle@<host>:<file> .` | the list; plus `ihw_customer_tools_windows.zip`, `getMOSPatch.jar`, Java 11+ |
| 3 | PC | `.\mos_patch_download.ps1 -Csv <file> -Dir D:\patch_storage -All` (plan), then `-Apply` (`-Proxy host:port`) | `D:\patch_storage\<dir>\p<nr>_*.zip` – column `dir` = the `PATCH_STORAGE` layout; SHA-256 / ARU soft-checked, `patches_sha256.csv` |
| 4 | PC | `scp -r D:\patch_storage\* oracle@<host>:<PATCH_STORAGE>/` | tree back on the host (as the software owner – owner `oracle`) |
| 5 | host | `09-Install/04-oracle_pre_download.sh` | every row "present"; then patch as usual (`80-` / `81-` / `82-`, `07-Maintenance/README.md` §3) |

Notes:
- The list has the format of `patches_fmw.csv` – the header comments repeat
  the commands; the same file also works with the bash tool on any other
  host (`mos_patch_download.sh -c <file> -d <dir> --all`).
- Not on MOS (APEX / ORDS ZIP, JACOB, client icon URL): comment lines with URL
  and target directory, browser download (ORDS: `ords/<ver>/ords-<ver>.zip`,
  `<ver>` = version of the jars in `ords.war`).
- `.getMOSPatch.cfg` and the download log are copied along – harmless, the
  scripts only look for the ZIPs.
- JDK 35702194: the ZIP name never changes – `02b-` / `80-` check the version
  inside, as on the direct route.
- Tested 2026-11-18: isolated copy with 4 missing rows + ORDS → list with 4
  rows + 1 note; plan runs of `mos_patch_download.sh` and `.ps1` (pwsh 7.7)
  show the same 4 target directories; tree copied back → "All required
  installers and patches are present".

---

## Purpose

Download FMW 14.1.2 installers and patches into the patch storage directory.
Handles both eDelivery (verification/unzip) and MOS (getMOSPatch.jar) workflows.

---

## Without the Script (manual)

### 1. Download base installers from eDelivery

```
https://edelivery.oracle.com  →  Sign in  →  Software Delivery Cloud
Search: Oracle Fusion Middleware Infrastructure 14.1.2.0.0 for Linux x86-64
  → V1045135-01.zip   Oracle Fusion Middleware 14c Infrastructure for Linux x86-64, 2.1 GB
    SHA-1   F2FD0F9CBDEFEAB5857736609FCF65C32F0E4604
    SHA-256 1AAE35167BDED101E7194AA3D75C26B292010035A36C289A3F90B663D84E68BD

Search: Oracle Forms and Reports 14.1.2.0.0
  → V1045121-01.zip   Oracle Fusion Middleware 14c Forms and Reports for Linux x86-64, 1.3 GB
    SHA-1   FE811A063A3A51DB71CB5B1812580940147119BC
    SHA-256 01D7A1042F0896FA5BDDD1EA268C1B60452476032819AAA307A789B15373175B
    (same file listed under "Oracle Forms" and "Oracle Reports" – download once)
```

Place the ZIPs in the correct PATCH_STORAGE subdirectories:

```bash
mkdir -p $PATCH_STORAGE/wls $PATCH_STORAGE/fr

cp V1045135-01.zip $PATCH_STORAGE/wls/
cp V1045121-01.zip $PATCH_STORAGE/fr/

# Verify checksums
sha256sum $PATCH_STORAGE/wls/V1045135-01.zip
# expected: 1AAE35167BDED101E7194AA3D75C26B292010035A36C289A3F90B663D84E68BD

sha256sum $PATCH_STORAGE/fr/V1045121-01.zip
# expected: 01D7A1042F0896FA5BDDD1EA268C1B60452476032819AAA307A789B15373175B
```

Local RCU database (`LOCAL_REP_DB=true`): also the 19c base `LINUX.X64_193000_db_home.zip`
(oracle.com database download page, or `V982063-01.zip` from eDelivery) →
`$PATCH_STORAGE/database/LINUX.X64_193000_db_home.zip` – see
[Oracle Database 19c base](#oracle-database-19c-base-local-rcu-database-local_rep_dbtrue).

Then use `04-oracle_pre_download.sh --apply` to verify, or unzip manually:

```bash
unzip $PATCH_STORAGE/wls/V1045135-01.zip -d $PATCH_STORAGE/wls/
unzip $PATCH_STORAGE/fr/V1045121-01.zip  -d $PATCH_STORAGE/fr/
```

### 2. getMOSPatch.jar (automatic)

The script downloads `getMOSPatch.jar` automatically from GitHub if it is not yet present:

```
https://raw.githubusercontent.com/MarisElsins/getMOSPatch/master/getMOSPatch.jar
→ $PATCH_STORAGE/bin/getMOSPatch.jar
```

Either `wget` or `curl` must be installed. No `.getMOSPatch.cfg` to prepare: [`mos_patch_download.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/tools/bash/mos_patch_download.sh) writes one per patch directory (`<platform from the CSV>;4L`).

**Manual fallback** (if GitHub is unreachable):

```bash
mkdir -p $PATCH_STORAGE/bin
# download getMOSPatch.jar from https://github.com/MarisElsins/getMOSPatch
cp getMOSPatch.jar $PATCH_STORAGE/bin/
```

Platform codes in `.getMOSPatch.cfg`: `226P` = Linux x86-64 · `541P` = Linux ARM 64-bit · `233P` = Microsoft Windows x64 (64-bit) · `46P` = Linux x86 (32-bit). The list comes live from MOS: `java -jar getMOSPatch.jar patch=<nr> reset=yes` in an empty directory prints all codes (checked 2026-10-22 – the earlier comment "46P = Windows x86-64" was wrong, getMOSPatch answered "No files available")

### 3. Download OPatch upgrade patch (Patch 28186730)

```bash
mkdir -p $PATCH_STORAGE/patches/28186730
cd $PATCH_STORAGE/patches/28186730
java -jar $PATCH_STORAGE/bin/getMOSPatch.jar patch=28186730 download=all
# getMOSPatch asks for the MOS user and password on the console – do not pass
# MOSPass= on the command line (visible in ps for every user)
# → downloads p28186730_139422_Generic.zip (or similar)
```

### 4. Download the WLS Stack Patch Bundle (WLS_SPB_PATCH_NR)

```bash
# CSPU Dec 2026 (SPB of Nov 2026) – WLS Stack Patch Bundle (large, several GB):
mkdir -p $PATCH_STORAGE/patches/40289362
cd $PATCH_STORAGE/patches/40289362
java -jar $PATCH_STORAGE/bin/getMOSPatch.jar patch=40289362 download=all
```

### 5. Download CPU patches (INSTALL_PATCHES)

Determine current patch numbers first — see
[05-oracle_patch_weblogic.md](05-oracle_patch_weblogic.md) (Section "How to Find the Correct Patch Numbers").

```bash
# Current CSPU Dec 2026, applied after the SPB above (infrastructure bundles,
# then PERL / OHS / WebGate and the bundled-JDK patch for the F&R home):
for _p in 40155248 40035984 40352802 39995927 40057999 40301110 40154045 39726399 \
          39951765 40247005 39100536 40348873; do
    mkdir -p $PATCH_STORAGE/patches/$_p
    cd $PATCH_STORAGE/patches/$_p
    java -jar $PATCH_STORAGE/bin/getMOSPatch.jar patch=$_p download=all
done
```

### 6. Download Forms & Reports QPR patches (INSTALL_PATCHES_REPORTS / INSTALL_PATCHES_FORMS)

Determine current QPR patch numbers from MOS KA204 — see
[06-oracle_patch_forms_reports.md](06-oracle_patch_forms_reports.md) (Section "How to Find the Current F&R QPR Patch Number").

```bash
# Current QPR Aug 2026 – Reports 14.1.2 (supersedes 38827528):
mkdir -p $PATCH_STORAGE/patches/39600348
cd $PATCH_STORAGE/patches/39600348
java -jar $PATCH_STORAGE/bin/getMOSPatch.jar patch=39600348 download=all
# → p39600348_141200_Linux-x86-64.zip

# Current QPR Dec 2026 – Forms 14.1.2 (supersedes 39842516), only needed
# if Forms is part of this install:
mkdir -p $PATCH_STORAGE/patches/40313904
cd $PATCH_STORAGE/patches/40313904
java -jar $PATCH_STORAGE/bin/getMOSPatch.jar patch=40313904 download=all
# → p40313904_141200_Linux-x86-64.zip
```

### 6b. Download Oracle JDK 21 – server (Linux) and Forms client (Windows x64)

Same MOS patch `35702194` ("current JDK 21") for two platforms – each into
its **own** directory (the ZIP names differ only in the platform part):

| For | Platform (MOS) | File | Target |
|---|---|---|---|
| server, `02b- --upgrade-jdk` / `07-Maintenance/80-` | Linux x86-64 (`226P`) | `p35702194_2100_Linux-x86-64.zip` | `$PATCH_STORAGE/patches/35702194/` |
| Forms client bundle (`FORMS_CLIENT_DIST=true`, `40-`) | **Microsoft Windows x64 (64-bit)** (`233P`) | `p35702194_2100_MSWIN-x86-64.zip` | `$PATCH_STORAGE/client/jdk/35702194/` |

Browser: support.oracle.com → *Patches & Updates* → patch `35702194` →
choose the platform → download (~540 MB Linux, ~520 MB Windows). With
getMOSPatch the platform comes from `.getMOSPatch.cfg` in the working
directory:

```bash
# server JDK (Linux)
mkdir -p $PATCH_STORAGE/patches/35702194 && cd $PATCH_STORAGE/patches/35702194
printf '226P;4L\n' > .getMOSPatch.cfg
java -jar $PATCH_STORAGE/bin/getMOSPatch.jar patch=35702194 regexp=p35702194_2100_Linux-x86-64 download=all

# client JDK (Windows x64) for the Forms client distribution
mkdir -p $PATCH_STORAGE/client/jdk/35702194 && cd $PATCH_STORAGE/client/jdk/35702194
printf '233P;4L\n' > .getMOSPatch.cfg
java -jar $PATCH_STORAGE/bin/getMOSPatch.jar patch=35702194 regexp=p35702194_2100_MSWIN-x86-64 download=all
```

Never put the Windows ZIP into `patches/35702194/` (or the Linux ZIP into
`client/jdk/`) – [`40-oracle_forms_client_bundle.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/40-oracle_forms_client_bundle.sh) takes the Windows JDK
only from `client/jdk/<nr>/`. Both ZIPs keep their name with every JDK
update: start a new cycle with `--fresh-patches` (archives both
directories). Further optional files: CVU (`database/cvu/`, section
"Standalone CVU" above), Reports one-off `38936596` (Generic,
`patches/38936596/`, only `REPORTS_BIDIPARENTHESIS=YES`) – all rows with
platform, file and target: [download/patches_fmw.csv](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/download/patches_fmw.csv).

### 7. Apply OPatch and patches (after FMW installation)

OPatch upgrade, WLS Stack Patch Bundle, and WLS patch apply are handled by
[`05-oracle_patch_weblogic.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/05-oracle_patch_weblogic.sh); F&R QPR patches by
[`06-oracle_patch_forms_reports.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/06-oracle_patch_forms_reports.sh).

```bash
# Automated (recommended):
./09-Install/05-oracle_patch_weblogic.sh --apply       # OPatch upgrade + SPB + INSTALL_PATCHES
./09-Install/06-oracle_patch_forms_reports.sh --apply  # INSTALL_PATCHES_REPORTS / INSTALL_PATCHES_FORMS

# Manual procedure: see docs/05-oracle_patch_weblogic.md
#                   see docs/06-oracle_patch_forms_reports.md
```

---

## What the Script Does

- Reads `MOS_USER`, `PATCH_STORAGE`, `INSTALL_COMPONENTS` from `environment.conf`
- Reads versions, filenames, patch numbers from [`oracle_software_version.conf`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/oracle_software_version.conf)
- **`--fresh-patches`** (with `--apply`): archives `$PATCH_STORAGE/patches/` to
  `patches_<timestamp>/` (and `client/jdk/` to `client/jdk_<timestamp>/`)
  before anything else, then creates a clean, empty
  `patches/` directory — `wls/`/`fr/` (the large eDelivery base installers)
  are untouched, since their checksum check already guarantees freshness
- **eDelivery ZIPs** (always with `--apply`):
  - Creates `$PATCH_STORAGE/wls/` and `$PATCH_STORAGE/fr/` directories
  - Manual mode: prompts user to place ZIPs, then verifies ZIP magic bytes + SHA-256
  - Wget mode (`--wget`): prompts for Bearer Token, then prompts per-file for download URL
  - Skips files that are already present with a valid checksum
- **MOS patches** (with `--mos` or `--all`):
  - Decrypts MOS password from `mos_sec.conf.des3` (written by [`01-setup-interview.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/01-setup-interview.sh))
  - Builds the role list from `environment.conf` (`forms` only with Forms,
    `client_jdk` only `FORMS_CLIENT_DIST=true`, `cvu` only `LOCAL_REP_DB=true`,
    `apex` only `INSTALL_APEX=true`, `fr_optional` only `REPORTS_BIDIPARENTHESIS=YES`)
    and calls `70-Customer-Projects/tools/bash/mos_patch_download.sh -c download/patches_fmw.csv
    -d $PATCH_STORAGE --steps <roles> --password-stdin --apply` – the password
    goes through stdin into the tool's pseudo terminal, never on a command line;
    each file by its regexp into the row's `dir`, `unzip -t`, SHA-256 soft check
    (different digest = WARN, Oracle re-releases ZIPs under the same number)
  - Result per role (target = column `dir` of the CSV):
  - Downloads OPatch upgrade **Patch `OPATCH_UPGRADE_PATCH_NR`** (`28186730`) to `$PATCH_STORAGE/patches/28186730/`
    (contains `opatch_generic.jar` — used by [`05-oracle_patch_weblogic.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/05-oracle_patch_weblogic.sh))
  - Downloads the **WLS Stack Patch Bundle `WLS_SPB_PATCH_NR`** (`40289362`) to
    `$PATCH_STORAGE/patches/40289362/`, if set (skips if empty)
  - Downloads the Java SE patch **`JDK_PATCH_NR`** (`35702194`) to
    `$PATCH_STORAGE/patches/35702194/` – source of `--upgrade-jdk` /
    `07-Maintenance/80-patch_java_os.sh --apply`
  - With `FORMS_CLIENT_DIST=true` (Forms only): downloads the client Java
    (`CLIENT_JDK_PATCH_NR`, default `JDK_PATCH_NR`) for platform
    `CLIENT_JDK_PLATFORM` (`233P`, Windows x64) to
    `$PATCH_STORAGE/client/jdk/<nr>/`
  - Downloads each patch from `INSTALL_PATCHES` to `$PATCH_STORAGE/patches/<nr>/`
  - Downloads each patch from `INSTALL_PATCHES_FR_COMMON`, `INSTALL_PATCHES_REPORTS` and
    `INSTALL_PATCHES_FORMS` (plus `INSTALL_PATCHES_FR_OPTIONAL` if
    `REPORTS_BIDIPARENTHESIS=YES`) to `$PATCH_STORAGE/patches/<nr>/`
    (skips entirely if all three are empty)
  - Skips patches whose file (regexp) is already present in their target directory
  - Clears MOS password from memory after use
- Reports download summary: OK/WARN/FAIL counts

---

## Host without internet access (cloud VM, proxy, firewall)

Before any `--wget` / `--mos` download the script tests the sources with a 10 s
connect timeout and stops with FAIL when one is not reachable (instead of
letting wget / getMOSPatch hang for minutes per file):

| Mode | Hosts |
|---|---|
| `--wget` | `edelivery.oracle.com` |
| `--mos` | `updates.oracle.com` (getMOSPatch), `login-ext.identity.oraclecloud.com` (Oracle SSO behind MOS) |

Typical causes:

- **OCI VM in a private subnet:** `dnf` works, eDelivery / MOS do not. The
  Service Gateway reaches only the Oracle Services Network (Object Storage, the
  regional yum mirror `yum.<region>.oci.oraclecloud.com`), not the public
  Oracle download sites. A NAT gateway in the route table of the subnet (or a
  proxy) is needed – a matter for the customer's cloud team.
- **Corporate proxy:** `export https_proxy=http://proxy.pipperr.local:3128`
  (and `no_proxy`) before the call. curl and wget use it; for getMOSPatch the
  script passes it as `-Dhttps.proxyHost/-Dhttps.proxyPort` (java ignores the
  shell variables).
- **Firewall that drops silently:** see pre-check 10 in
  [04-oracle_pre_checks.md](04-oracle_pre_checks.md).
- **Egress allow-list** (some sites work, e.g. github.com, others not): a
  domain/SNI filter (OCI Network Firewall, customer egress proxy) – the Oracle
  download hosts must be added to the list:

  | Host | Used for |
  |---|---|
  | `edelivery.oracle.com` | eDelivery portal, WGET URLs |
  | `epd-akam-intl.oracle.com` | eDelivery file download (CDN, redirect target) |
  | `updates.oracle.com` | MOS patch search + download (getMOSPatch) |
  | `login-ext.identity.oraclecloud.com` | Oracle SSO for MOS / eDelivery |
  | `download.oracle.com` | JDK archive, APEX, ORDS, SQLcl, Instant Client |
  | `raw.githubusercontent.com` | getMOSPatch.jar (only when not yet in `PATCH_STORAGE/bin`) |

  MOS hands the patch file itself to a CDN host (`*.oracle.com`); simplest rule:
  `*.oracle.com` + `login-ext.identity.oraclecloud.com`.
  How the filter answers (`curl -v https://<host>/`): connect timeout = IP/DROP
  rule, reset right after the TLS ClientHello = SNI filter, HTTP 403 / own page =
  proxy. If the certificate issuer of a working site is a customer CA (TLS
  inspection), java – getMOSPatch – needs that CA in its trust store.

**Offline route** (no change on the network side) – the download host needs
**no library**, only Java, `getMOSPatch.jar`, a MOS account and the two files
[`mos_patch_download.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/tools/bash/mos_patch_download.sh) + [`patches_fmw.csv`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/download/patches_fmw.csv):

```bash
# 1. on a host WITH MOS access (share, admin workstation)
./mos_patch_download.sh -c patches_fmw.csv -d <share>/patch_storage --all            # plan
./mos_patch_download.sh -c patches_fmw.csv -d <share>/patch_storage --all --apply    # download
#    (19c repository, LOCAL_REP_DB=true: -c patches_db.csv – see download/README.md)
# 2. copy to the target host – same layout as PATCH_STORAGE (patches/<nr>/, client/jdk/<nr>/, database/cvu/)
rsync -a --progress <share>/patch_storage/ oracle@<target>:$PATCH_STORAGE/
# 3. on the target host: inventory – every row of the needed roles must say "present"
[oracle] ./09-Install/04-oracle_pre_download.sh
```

**Small local disk + patch archive** (`PATCH_ARCHIVE`, NFS/ZFS mount): use the
archive as the `-d` target in step 1 instead of copying everything; the
inventory of this script then shows those files as *in archive*, and
`07-Maintenance/patch_storage.sh pull <step> --apply` copies only the files of
the next step to local disk (`clean --apply` frees them after a successful run)
– [07-Maintenance/README.md](../../07-Maintenance/docs/02-patching.md#patch_storagesh).

The eDelivery ZIPs can also be downloaded in a browser and copied with `scp`
into the target directories the script shows (manual mode). MOS patches are
skipped when a ZIP is already in `patches/<nr>/` – same layout as on the
download host (see "Patch Storage Layout").

---

## Patch Storage Layout

```
$PATCH_STORAGE/
├── bin/
│   ├── getMOSPatch.jar           ← auto-downloaded from GitHub on first --mos run
│   └── .getMOSPatch.cfg          ← older versions only (now one per patch directory, written by the tool)
├── wls/
│   ├── V1045135-01.zip           ← eDelivery: FMW Infrastructure 14.1.2 (manual/wget)
│   └── fmw_14.1.2.0.0_infrastructure.jar   ← extracted
├── jacob/
│   └── jacob-1.21.zip            ← GitHub: JACOB (only FORMS_WEBUTIL_JACOB=true), installed by 14-,
│                                    also source of the client DLL (concept 40)
├── icon/                         ← shortcut icon of the Forms client
│   └── IHateWeblogic.ico         ← default, copied from 09-Install/forms_templates/ (or FORMS_CLIENT_ICON URL download)
├── client/                       ← sources of the Forms client bundle (only FORMS_CLIENT_DIST=true)
│   └── jdk/
│       └── 35702194/             ← client Java: same patch, platform 233P (CLIENT_JDK_PLATFORM)
│           ├── .getMOSPatch.cfg  ← "233P;4L" written for this directory (CSV platform)
│           └── p35702194_2100_MSWIN-x86-64.zip  ← confirmed (live) 2026-10-22, 518 MB:
│                 jdk-21.0.13.1_windows-x64_bin.zip / .exe / .msi + SHA256_VALUES + MD5_VALUES
├── database/                     ← local RCU DB (60-RCU-DB-19c, only LOCAL_REP_DB=true)
│   ├── LINUX.X64_193000_db_home.zip  ← 19c base (oracle.com download page / eDelivery V982063-01.zip – see
│   │                                    "Oracle Database 19c base"; read by 01-db_install_software.sh)
│   ├── cvu/                      ← standalone CVU, role cvu (00b-db_cvu_check.sh)
│   └── patches/<nr>/             ← offline route only: download/patches_db.csv (01- links into patchdir)
├── apex/                         ← APEX (only INSTALL_APEX=true), one directory per version
│   └── 26.2/
│       ├── apex_26.2.zip         ← OTN apex_26.2.zip (APEX_ZIP_URL), version read from apex_version.txt
│       └── patch/<APEX_PATCH_NR>/ ← older downloads; new: apex/patch/<nr>/ (CSV dir column)
├── ords/                         ← ORDS (only INSTALL_APEX=true), one directory per version
│   └── 26.3.1.303.1615/
│       └── ords-26.3.1.303.1615.zip  ← OTN ords-latest.zip
├── fr/
│   ├── V1045121-01.zip           ← eDelivery: Forms & Reports 14.1.2 (manual/wget)
│   └── fmw_14.1.2.0.0_fr_linux64.bin       ← extracted
└── patches/
    ├── 28186730/                 ← OPatch upgrade package (getMOSPatch, OPATCH_UPGRADE_PATCH_NR)
    │   └── p28186730_1394222_Generic.zip    ← contains 6880880/opatch_generic.jar
    │       (confirmed on MOS: 13.9.4.2.22, NOT .24 – see caveat below)
    ├── 40289362/                 ← CSPU Nov/Dec 2026: WLS Stack Patch Bundle (getMOSPatch, WLS_SPB_PATCH_NR)
    │   └── p40289362_141200_Generic.zip     ← applied via opatch napply, not apply
    ├── 40155248/ … 39726399/     ← CSPU Dec 2026: 8 FMW Infrastructure bundle patches (INSTALL_PATCHES)
    ├── 35702194/                 ← Oracle JDK 21 (getMOSPatch, JDK_PATCH_NR) – used by --upgrade-jdk
    │   └── p35702194_2100_Linux-x86-64.zip  ← jdk-21.0.x_linux-x64_bin.tar.gz + SHA256_VALUES
    ├── 39951765/ 40247005/ 39100536/  ← PERL SPU, OHS BP, WebGate BP (INSTALL_PATCHES_FR_COMMON)
    ├── 40348873/                 ← CSPU Dec 2026: FMW JDK SPU, bundled oracle_common/jdk (FMW_JDK_PATCH_NR)
    ├── 39600348/                 ← QPR Aug 2026: Reports 14.1.2 QPR (getMOSPatch, INSTALL_PATCHES_REPORTS)
    │   └── p39600348_141200_Linux-x86-64.zip
    └── 40313904/                 ← QPR Dec 2026: Forms 14.1.2 QPR (getMOSPatch, INSTALL_PATCHES_FORMS)
        └── p40313904_141200_Linux-x86-64.zip
```

> **Note:** The `opatch/` directory from older versions of this guide no longer exists.
> Patch 28186730 (in `patches/28186730/`) replaces the direct download of Patch 6880880.
> The [`05-oracle_patch_weblogic.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/09-Install/05-oracle_patch_weblogic.sh) script unzips Patch 28186730 and uses the
> `6880880/opatch_generic.jar` inside it for the OPatch upgrade.
>
> Patch numbers for future CPU releases change quarterly — see
> [05-oracle_patch_weblogic.md](05-oracle_patch_weblogic.md) for the discovery workflow.

---

## Flags

| Flag | Description |
|---|---|
| (none) | Dry-run: show expected paths and a **storage inventory** – for every required installer and every CSV row of the needed roles whether its file (regexp) is already in `PATCH_STORAGE` (the OPatch upgrade counts as present when it is bundled in the WLS SPB under `tools/opatch/generic/`) |
| `--apply` | eDelivery: create dirs, prompt manual file placement, verify |
| `--apply --wget` | eDelivery via Bearer Token wget instead of manual copy |
| `--apply --mos` | eDelivery + getMOSPatch: OPatch + post-install patches |
| `--apply --all` | Alias for `--apply --mos` |
| `--apply --wget --mos` | Bearer Token wget + getMOSPatch (fully automated) |
| `--fresh-patches` | Archive `patches/` to `patches_<timestamp>/` (and `client/jdk/` to `client/jdk_<timestamp>/`) first, then download into a clean directory |
| `--help` | Show usage |

### Typical workflow

```bash
# First run: dry-run to review what will be done
./09-Install/04-oracle_pre_download.sh

# eDelivery only – place ZIPs manually, then verify
./09-Install/04-oracle_pre_download.sh --apply

# eDelivery via wget + MOS patches in one go
./09-Install/04-oracle_pre_download.sh --apply --wget --mos

# MOS patches only (eDelivery ZIPs already in place)
./09-Install/04-oracle_pre_download.sh --apply --mos

# Start of a new patch cycle (CPU/CSPU/QPR) – avoid mixing with leftover
# builds from the previous cycle: archive patches/ first, then download fresh
./09-Install/04-oracle_pre_download.sh --apply --fresh-patches --mos
```

> **Why this matters:** the skip-if-present check matches the file regexp of
> the CSV (it picks the right product-version variant of a patch number), but
> a ZIP whose name never changes (JDK `p35702194_2100_Linux-x86-64.zip`) or a
> ZIP Oracle re-released under the same name would be reused from the last
> cycle – start each new cycle from a clean `patches/` directory.

---

## Notes

- `getMOSPatch.jar` is downloaded automatically from GitHub on first use (`wget` or `curl` required)
- MOS account requires an active Oracle support contract
- eDelivery account may require a separate registration at edelivery.oracle.com
- Always update OPatch (Patch 28186730) **before** applying any CPU patches
- OPatch upgrade uses `opatch_generic.jar` (OUI tooling) — not a plain unzip of Patch 6880880
- Patch numbers for WLS/FMW patches: → [05-oracle_patch_weblogic.md](05-oracle_patch_weblogic.md)
- Patch numbers for Forms & Reports patches: → [06-oracle_patch_forms_reports.md](06-oracle_patch_forms_reports.md)
- Central list of MOS Doc IDs: → [00-patch-references.md](00-patch-references.md)
- Current OPatch minimum for the WLS Stack Patch Bundle of CSPU Nov / Dec 2026: ≥ 13.9.4.2.25 (the copy inside SPB 40289362, Patch 28186730)
