---
nav_title: "SQL checks"
title: "Oracle APEX and ORDS Database Checks before and after an Upgrade (SQL)"
description: "Read-only SQL*Plus checks for an Oracle APEX / ORDS upgrade: release, languages, tablespace size, invalid objects, network ACL and mail after the change to the new APEX schema."
permalink: /70-Customer-Projects/tools/sql/
---

# tools/sql – database checks for APEX and ORDS

Read-only SQL\*Plus scripts for an APEX or ORDS upgrade on a customer database.
They change nothing, send no mail and show no password. Both customer ZIPs carry
them, so they are on every host that has the tools:

| Host | Directory |
|---|---|
| Windows | `C:\tools\fmw_tools\tools\sql` |
| Linux | `$ORACLE_BASE/tools/sql` |

| Script | When | Question |
|---|---|---|
| [apex_db_status.sql](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/tools/sql/apex_db_status.sql) | before and after | Which releases, which languages, what became invalid? |
| [apex_space_check.sql](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/tools/sql/apex_space_check.sql) | directly before `apexins.sql` | Is there room for the second APEX schema, is there a way back? |
| [apex_acl_mail_check.sql](https://github.com/gpipperr/IHateWeblogic/blob/main/70-Customer-Projects/tools/sql/apex_acl_mail_check.sql) | after the upgrade | May the new APEX schema reach the mail server? |

## Call

As SYS in the PDB (or non-CDB) that holds APEX. The argument is the log file:

```sql
-- sqlplus "sys@<alias> as sysdba"
@apex_db_status.sql C:\temp\apex_before.txt
```

The scripts find the APEX schema in use by themselves (`dba_registry`), so they
work with every release.

## What to look at

- **Languages.** Only rows with `INSTALLED = 1` must be loaded again after the
  upgrade. The language map alone has a row for every language
  (`f4000.sql` creates nine of them).
- **Invalid objects.** Application schemas can become invalid, because the APEX
  synonyms point to a new schema. On one production upgrade 32 objects were
  invalid afterwards and 0 before. `exec sys.utl_recomp.recomp_serial('<SCHEMA>')`
  repaired all of them (**confirmed (live)** 2026-12-14, 24.2 to 26.2).
- **Space.** The check compares free space plus autoextend growth with the size of
  the APEX schema plus 2 GB. It cannot see whether the drive is full.
- **Network ACL.** The rights belong to the schema name. `apexins.sql` copies
  host and wallet ACLs to the new schema (`coreins3.sql`, log section "Upgrading
  Host ACL"), each line must end with `done` (**confirmed (live)** 2026-12-14).
- **Connection to the mail server.** Oracle's own test, it sends no mail:

  ```sql
  begin
    apex_instance_admin.validate_email_config;
  end;
  /
  ```

  `ORA-24247` means a missing ACL, `ORA-29278` / `ORA-29279` the mail server or a
  firewall, `ORA-29024` / `ORA-28759` the certificate or the wallet.

## Tested

The status and the mail queries ran on a 19.28 production database on
2026-12-14, in an earlier version with German texts. **Open:** the first run of
the three files in this form, the space check has not run at all yet.

Installation and upgrade with the library:
[12-APEX-Ords](../../../12-APEX-Ords/README.md). Windows cookbook:
[03-ords_apex_update_windows.md](../../FormsReports12_patch_cspu_2026-11/windows/03-ords_apex_update_windows.md).
Linux cookbook for an ORDS update + APEX patch from the application server
(German / English, uses `apex_db_status.sql` and `apex_acl_mail_check.sql`):
[OrdsApex_Patch_cspu_202612](../../OrdsApex_Patch_cspu_202612/README.md).
