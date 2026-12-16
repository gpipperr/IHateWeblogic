---
nav_title: "ORDS / APEX – CSPU Dec 2026"
title: "ORDS 26.3 update and APEX 26.2 patch (26.2.2) from the application server"
description: "Cookbook in German and English, valid for the CSPU November and December 2026: update a standalone ORDS 26.x (Jetty, systemd) to 26.3.2 and apply the APEX 26.2 Patch Set Bundle 40040466 (26.2.2) from the application server, step by step."
permalink: /70-Customer-Projects/OrdsApex_Patch_cspu_202612/
---

# ORDS update and APEX patch – CSPU December 2026

The CSPU December 2026 has no row for ORDS or APEX (risk matrices of the
advisory, read 2026-12-16). The current versions are ORDS 26.3.2 and APEX 26.2.2;
both are functional releases without a CVE, the security minimum of
November (ORDS 26.3.1, APEX 26.2.1) stays. The cookbook of November
already targets 26.3.2 / 26.2.2, so it is not copied: this folder was
renamed from `OrdsApex_Patch_cspu_202611` and the files from `..._Nov2026`
to `..._Dec2026` on 2026-12-16. The procedure is unchanged.

## Why the November cycle needed it

The CSPU November 2026 (Oracle CPU431, Database Products) marks
**ORDS 24.2.0 – 26.3.0** (up to CVSS 9.8) and **APEX 26.2.0**
(CVE-2026-114849 / -114850, 9.8) as affected. The fixes are
**ORDS 26.3.1** (`ords-latest.zip` since 2026-11-04) and the **APEX 26.2
Patch Set Bundle 40040466** (→ 26.2.1 or newer – Oracle re-issues it under the same number, download 2026-11-30: 26.2.2).

`ords-latest.zip` was already **26.3.2** on 2026-12-14; the cookbook names size
and SHA-256 of both. A release upgrade from APEX 24.2 is not covered here, see
[12-APEX-Ords §6](../../12-APEX-Ords/README.md#6-upgrade-ords-and-apex--and-the-second-version).

The cookbook is the short, manual way for an existing installation. It does
not use the IHateWeblogic scripts. The German file is the master, the English
one is a translation of the same procedure (2026-12-15):

- German: [ORDS_APEX_Patch_Kochbuch_CSPU_Dec2026_de.txt](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/OrdsApex_Patch_cspu_202612/ORDS_APEX_Patch_Kochbuch_CSPU_Dec2026_de.txt)
- English: [ORDS_APEX_Patch_Cookbook_CSPU_Dec2026_en.txt](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/OrdsApex_Patch_cspu_202612/ORDS_APEX_Patch_Cookbook_CSPU_Dec2026_en.txt)

Optional, if the customer tools are on the server: the read-only SQL checks of
[tools/sql](../tools/sql/README.md) – `apex_db_status.sql` before (1.8) and
after (9.4) the patch for a comparison, `apex_acl_mail_check.sql` when the mail
test of step 10 fails. `apex_space_check.sql` is only needed before a release
upgrade with `apexins.sql`, not for this patch.

## Starting point

- ORDS 26.x runs **standalone (Jetty)** as a systemd service on the
  application server. The paths (ORDS software, `--config`, Java, unit) are
  read from the running process.
- Apache or Nginx sits in front and serves `/i/` from the APEX images
  directory.
- APEX 26.2 runs in a PDB. Everything is done from the application server:
  SQL*Plus there, with the connection of the ORDS pool.

## Steps in short

1. Write down the current state: process, unit, `/i/`, versions in the DB.
2. Download `ords-latest.zip` (OTN) and the APEX patch (APEX download page →
   MOS login).
3. Back up the ORDS config, the unit file and the `/i/` directory.
4. Unpack the new ORDS next to the old one (`ords-<version>`).
5. Stop the service and change the path in the unit (or `/etc/ords.conf`), or - if the old ORDS home is a symlink - only repoint the link (case C).
6. `ords --config <existing> install --db-only --admin-user "SYS AS SYSDBA"`:
   this upgrades `ORDS_METADATA` with the existing pool connection.
7. Start the service and test APEX.
8. Unpack the APEX patch, stop ORDS, copy `images/` over the `/i/`
   directory.
9. `NLS_LANG=American_America.AL32UTF8`, connect as SYS to the PDB, run
   `@catpatch.sql`.
10. Start ORDS and test APEX (About → the version of the patch ZIP), count the
    invalid objects of all schemas, test the connection to the mail server.
11. Clean up after acceptance, and let the DBA drop the restore point (it
    holds flashback logs in the FRA).

The ORDS schema upgrade and the APEX patch cannot be undone in the database.
The only way back is a database backup or restore point, taken before the
window.

Known problem added 2026-12-15: App Builder or the workspace sign-in does not
start while `f?p=` applications run, ORDS logs ORA-00604 / ORA-00942 in the
handler lookup – seen once at a customer, a flush of the shared pool fixed it,
the cause is not proven (both cookbooks, section "Known problems").

State 2026-12-16: the CSPU December 2026 names neither ORDS nor APEX. APEX
26.2.2 was applied on our test host with `12-APEX-Ords/03-patch-apex.sh` on
2026-12-16 (sign-in page 200, two rows in `APEX_PATCHES`). `ords-latest.zip`
and patch 40040466 can still change without a new name, so compare size and
SHA-256 at the download (step 2.3).

## Related

- Scripted path on our own layout:
  - [12-APEX-Ords/06-patch-ords.sh](https://github.com/gpipperr/IHateWeblogic/blob/main/12-APEX-Ords/06-patch-ords.sh) (ORDS);
  - [12-APEX-Ords/03-patch-apex.sh](https://github.com/gpipperr/IHateWeblogic/blob/main/12-APEX-Ords/03-patch-apex.sh) (APEX);
  - [12-APEX-Ords/README.md](../../12-APEX-Ords/README.md) §6.
- Background: [ords_architecture.md](../../80-FMW-Architecture/ords_architecture.md).
- State before the window: customer tool `collect_ords_apex.sh`
  ([tools README](../tools/README.md)).
- Cycle overview: [09-Install/docs/00-patch-references.md](../../09-Install/docs/00-patch-references.md).
