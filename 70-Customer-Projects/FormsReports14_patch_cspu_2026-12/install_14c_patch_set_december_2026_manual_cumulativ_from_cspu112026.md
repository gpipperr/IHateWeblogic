---
nav_title: "Manual guide – from Nov 2026"
title: "CSPU December 2026 on top of CSPU November 2026 – F&R 14.1.2"
description: "Manual install of the CSPU December 2026 on a Forms & Reports 14.1.2 home that is on CSPU November 2026: OWSM, UMS, OHS, Forms QPR, FMW JDK, verify."
---

# CSPU December 2026 on top of CSPU November 2026 – Forms & Reports 14.1.2 (manual)

Manual, step-by-step installation of the **CSPU December 2026** on an Oracle
Forms & Reports 14.1.2.0.0 home that is **on the CSPU November 2026 state**
(FMW / WebLogic 14.1.2, Oracle Linux 9, Nginx frontend) – without the
IHateWeblogic scripts. Only the patches newer than November. A home on an
older level: [full guide](install_14c_patch_set_december_2026_manual_full.md).
Every step names the script that automates it (doc-as-master).

| | |
|---|---|
| Cycle | CSPU December 2026 (2026-12-15) |
| Starting point | **CSPU November 2026** – check in step 1 (the test host, [README](README.md) section 1a) |
| Sources | KA1182 (2026-12-15), CPU471, CPU465, KA204, the portal READMEs ([README](README.md) section 3a – read online, ZIP check open), [00-patch-references.md](../../09-Install/docs/00-patch-references.md) |
| Status | **confirmed (live) 2026-12-16** – applied on the test host step by step with this guide: all OPatch runs rc=0 (Forms QPR "completed with warnings" = compiler warnings of the relink), `lspatches` diff as expected, start + smoke test 32 OK, `90-oracle_validate.sh` 0 FAIL, no new invalid RCU objects; patch work ~19 min, downtime ~31 min ([README](README.md) section 8). Section 12: DB MRP and APEX 26.2.2 confirmed live 2026-12-16 |
| Automated (lib switched 2026-12-16, conf = this set) | [`07-Maintenance/80-patch_java_os.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/07-Maintenance/80-patch_java_os.sh) (JDK, unchanged), [`81-patch_weblogic.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/07-Maintenance/81-patch_weblogic.sh) (= `05-`, OWSM / UMS), [`82-patch_forms_reports.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/07-Maintenance/82-patch_forms_reports.sh) (= `06-`, OHS, Forms QPR, FMW JDK with `-jre`), [`60-RCU-DB-19c/09-db_patch_rcu.sh --mrp`](https://github.com/gpipperr/IHateWeblogic/blob/main/60-RCU-DB-19c/09-db_patch_rcu.sh) (DB MRP incl. the rollback of 40130806), [`12-APEX-Ords/03-patch-apex.sh`](https://github.com/gpipperr/IHateWeblogic/blob/main/12-APEX-Ords/03-patch-apex.sh) (APEX 26.2.2) |
| Markers | **documented** (README / KA1182), **confirmed (live)** (test host, date), **assumption** |

Target state:

| Component | Before (CSPU Nov 2026) | After (CSPU Dec 2026) |
|---|---|---|
| JDK at `JDK_HOME`, OPatch, WLS SPB | 21.0.13.1, 13.9.4.2.25, 40289362 | unchanged |
| OWSM / UMS | 40024749 / 40145610 | **40352802** / **40301110** |
| ADF, OPSS, WebCenter Core, FMW Control, OAMCLIENT, LibOVD | November / October bundles | unchanged |
| OHS (binaries) | 40181911 | **40247005** |
| Forms QPR | 39842516 | **40313904** |
| Reports QPR | 39600348 | unchanged – 40357873 not on MOS yet (addendum) |
| PERL, WebGate | 39951765, 39100536 | unchanged |
| Bundled JDK `oracle_common/jdk` | 17.0.12 | **40348873** (version: from step 9) |

---

## 0. Prerequisites

```bash
# as the software owner (oracle) – values of this library's layout
export ORACLE_HOME=/u01/app/oracle/fmw
export DOMAIN_HOME=/u01/app/oracle/domains/fr_domain
export JDK_HOME=/u01/app/oracle/java/jdk-21            # link -> jdk-21.0.13.1, used as external JRE for OPatch
export PATCH_STORAGE=/srv/patch_storage                 # downloaded ZIPs (before the lib switch: staging_cspudec2026/)
export STAGE=/u01/app/oracle/stage/cspu_dec2026         # unpack (>= 1 GB, outside ORACLE_HOME)
export BACKUP=/u01/app/oracle/backup/cspu_dec2026       # under ORACLE_BASE – /u01 itself belongs to root
export INV_PTR=/etc/oraInst.loc
export LOGDIR=$STAGE/logs
export IHW=/path/to/IHateWeblogic                     # checkout of this library
mkdir -p $STAGE $BACKUP $LOGDIR
```

Rules for the whole run:
- the installation owner, never root; all processes of the home stopped
  from step 3 on;
- `STAGE` and `PATCH_STORAGE` outside `ORACLE_HOME`;
- "OPatch succeeded" alone proves nothing – read every output for
  "Prerequisite check ... failed", "skipped", "make", "error";
- `opatch` without a TTY needs `-silent`.

Downloads (five ZIPs): 40352802, 40301110 (Generic), 40247005, 40313904,
40348873 (Linux x86-64). Read the README **inside** every ZIP and compare it
with [README](README.md) section 3a – the analysis read the portal texts only.

---

## 1. Inventory before – is the home on CSPU November 2026?

```bash
$ORACLE_HOME/OPatch/opatch version                      # 13.9.4.2.25
$ORACLE_HOME/OPatch/opatch lspatches | tee $LOGDIR/01_lspatches_before.txt
for P in 40289390 40205408 40288205 40155248 40035984 40024749 39995927 40057999 40145610 40154045 39726399 39951765 40181911 39100536; do
    grep -q "^$P;" $LOGDIR/01_lspatches_before.txt || echo "MISSING: $P"
done
$ORACLE_HOME/OPatch/opatch lsinventory -bugs_fixed > $LOGDIR/01_bugs_before.txt
sha256sum $ORACLE_HOME/forms/java/frmsal.jar | tee $LOGDIR/01_frmsal.txt
$ORACLE_HOME/oracle_common/jdk/bin/java -version 2>&1 | tee $LOGDIR/01_bundled_jdk.txt   # 17.0.12
$IHW/07-Maintenance/rcu_repository_check.sh | tee $LOGDIR/01_rcu_check.txt
```

Expected: no "MISSING" line (OHS / WebGate only if those components are in
the home), bundled JDK 17.0.12. Test host 2026-12-16: `frmsal.jar`
`bdd10648...f7179baf`. **A MISSING line → STOP**, take the
[full guide](install_14c_patch_set_december_2026_manual_full.md).

---

## 2. Stage the patches

```bash
cd $STAGE
for P in 40352802 40301110 40247005 40313904 40348873; do
    unzip -q -o $PATCH_STORAGE/patches/$P/p${P}_*.zip -d $STAGE
done
ls -d $STAGE/40352802 $STAGE/40301110 $STAGE/40247005 $STAGE/40313904 $STAGE/40348873
```

Expected: the five directories. Check: no `*MSWIN*` / ARM64 ZIP unpacked
(40247005, 40313904 and 40348873 exist for several platforms).

---

## 3. Stop everything

```bash
$IHW/01-Run/startStop.sh stop-all --apply              # also stops ORDS
ps -ef | grep -E "$ORACLE_HOME|$DOMAIN_HOME|$JDK_HOME" | grep -v grep   # expected: empty
```

The bundled JDK (step 9) is used by the Reports engines and tools – `ps`
must show no process from `$ORACLE_HOME/oracle_common/jdk`.

---

## 4. Backup + VM snapshot

```bash
INVENTORY=$(sed -n 's/^inventory_loc=//p' $INV_PTR)
tar -czpf $BACKUP/oracle_home.tgz  -C $(dirname $ORACLE_HOME) $(basename $ORACLE_HOME)
tar -czpf $BACKUP/oraInventory.tgz -C $(dirname $INVENTORY)   $(basename $INVENTORY)
tar -czpf $BACKUP/domain_home.tgz  -C $(dirname $DOMAIN_HOME) $(basename $DOMAIN_HOME)
$IHW/07-Maintenance/backup_config.sh --apply
```

**VM snapshot now** (everything stopped). The home backup also holds the old
bundled JDK – the safest way back for step 9.

---

## 5. (no JDK / OPatch / SPB step)

JDK 21.0.13.1, OPatch 13.9.4.2.25 and SPB 40289362 stay – decision of this
cycle ([README](README.md)). The new SPB 40360254 is not applied.

---

## 6. OWSM 40352802, UMS 40301110

```bash
for P in 40352802 40301110; do
    echo "===== $P =====" | tee -a $LOGDIR/06_infra.txt
    cd $STAGE/$P || break
    $ORACLE_HOME/OPatch/opatch prereq CheckConflictAgainstOHWithDetail -ph ./ -invPtrLoc $INV_PTR \
        2>&1 | tee -a $LOGDIR/06_infra.txt
    read -p "prereq of $P passed, no conflict? [y/n] " A; [ "$A" = y ] || { cd -; break; }
    $ORACLE_HOME/OPatch/opatch apply -silent -invPtrLoc $INV_PTR 2>&1 | tee -a $LOGDIR/06_infra.txt
    cd -
done
```

Expected (**confirmed live 2026-12-16**, ~3.7 min each): "Sub-set patch
[40024749 / 40145610] has become inactive". A conflict prompt
for anything else → answer `n`, merge patch from Support. Post-install:
none.

Automated: `05-oracle_patch_weblogic.sh --apply`
(`INSTALL_PATCHES`).

---

## 7. OHS 40247005 (binaries)

```bash
cd $STAGE/40247005
$ORACLE_HOME/OPatch/opatch prereq CheckConflictAgainstOHWithDetail -ph ./ -invPtrLoc $INV_PTR
$ORACLE_HOME/OPatch/opatch apply -silent -invPtrLoc $INV_PTR 2>&1 | tee $LOGDIR/07_ohs.txt
cd -
$ORACLE_HOME/ohs/bin/httpd -v 2>&1 | tee $LOGDIR/07_httpd_version.txt
```

Replaces 40181911 (live 2026-12-16: ~3.4 min, 40181911 inactive; `httpd -v`
= `Oracle-HTTP-Server-14.1.2.0.0/2.4.62`, needs `$ORACLE_HOME/oracle_common/lib`
in `LD_LIBRARY_PATH` for `libdms2.so`). Post-install **KB559857** (unchanged since 2026-10-20) –
nothing to do without an OHS instance. Record the httpd version: the README
names none, and the Apache 2.4.72 CVEs (mod_http2 / mod_ssl) are not in the
README ([README](README.md) open point 7). If `httpd -v` needs the library
path: `LD_LIBRARY_PATH=$ORACLE_HOME/lib:$ORACLE_HOME/ohs/lib`.

Automated: `06-oracle_patch_forms_reports.sh --apply`.

---

## 8. Forms QPR 40313904

The Forms QPR fixes CVE-2026-127467 ... -127470 (up to 9.9). It is a merge on
top of 14.1.2.0.0 that contains the September QPR 39842516. Before the
apply, the `libzrc` check of the lib (glibc ≥ 2.34, KB873815) – a Forms
relink fails with `dlsym@GLIBC_2.34` otherwise:

```bash
nm -D $ORACLE_HOME/lib/libzrc.so.0 | grep -w dlsym     # expected: dlsym@GLIBC_2.2.5 (fixed earlier)
```

If it shows `@GLIBC_2.34`: rebuild against the stubs as in the
[full guide step 9](install_14c_patch_set_december_2026_manual_full.md#9-perl-forms-qpr-reports-qpr).

```bash
cd $STAGE/40313904
$ORACLE_HOME/OPatch/opatch prereq CheckConflictAgainstOHWithDetail -ph ./ -invPtrLoc $INV_PTR \
    2>&1 | tee $LOGDIR/08_forms_prereq.txt
```

Expected (**confirmed live 2026-12-16**): 39842516 is a subset of 40313904
→ prereq passed, OPatch deactivates it ("Sub-set patch [39842516] has become
inactive"). If the check reports a **conflict** with 39842516:
roll it back first (the lib does the same for older QPRs – `SUPERSEDES` map
of `06-`):

```bash
$ORACLE_HOME/OPatch/opatch rollback -id 39842516 -silent -invPtrLoc $INV_PTR   # only on a conflict
```

```bash
$ORACLE_HOME/OPatch/opatch apply -silent -invPtrLoc $INV_PTR 2>&1 | tee $LOGDIR/08_forms_apply.txt
cd -
grep -iE 'make|relink|error' $LOGDIR/08_forms_apply.txt
sha256sum $ORACLE_HOME/forms/java/frmsal.jar | tee $LOGDIR/08_frmsal.txt
diff <(cut -d' ' -f1 $LOGDIR/01_frmsal.txt) <(cut -d' ' -f1 $LOGDIR/08_frmsal.txt) && echo "frmsal.jar unchanged"
```

The README has no relink step, but OPatch relinks (`frmweb`, `frmcmp_batch`).
Live 2026-12-16: ~4 min, only compiler warnings (`tempnam`, `-z lazyload
ignored`) → "OPatch completed with warnings", rc=0; `frmsal.jar` changed to
`7fa5db30...`. KA204:
after a Forms QPR every FSAL client needs the new `frmsal.jar` – step 10.

Automated: `06-oracle_patch_forms_reports.sh --apply`
(`INSTALL_PATCHES_FORMS`, `libzrc` fix built in; `SUPERSEDES` entry
40313904 → 39842516 per `update_plan.md`).

---

## 9. FMW JDK SPU 40348873 (`oracle_common/jdk`)

New patch type: it replaces the bundled JDK of the home. **OPatch must run
with an external JDK** (README) – here `JDK_HOME`; never with
`oracle_common/jdk` itself. OPatch ≥ 13.9.4.2.20 (ours: .25).

```bash
$ORACLE_HOME/oracle_common/jdk/bin/java -version 2>&1 | tee $LOGDIR/09_bundled_jdk_before.txt
cd $STAGE/40348873
$ORACLE_HOME/OPatch/opatch prereq CheckConflictAgainstOHWithDetail -ph ./ -invPtrLoc $INV_PTR -jre $JDK_HOME
$ORACLE_HOME/OPatch/opatch apply -silent -invPtrLoc $INV_PTR -jre $JDK_HOME 2>&1 | tee $LOGDIR/09_fmw_jdk.txt
cd -
$ORACLE_HOME/oracle_common/jdk/bin/java -version 2>&1 | tee $LOGDIR/09_bundled_jdk_after.txt
grep '^securerandom.source' $ORACLE_HOME/oracle_common/jdk/conf/security/java.security
```

Expected (**confirmed live 2026-12-16**): `17.0.21.1+4-LTS-14` (the README
names no version; the ZIP holds `files/oracle_common/jdk.zip`). ~4 min. Like every new Oracle JDK it ships
`securerandom.source=file:/dev/random` (confirmed) – the lib sets
`file:/dev/./urandom` only for `JDK_HOME`; whether the Reports engines need
the fix in the bundled JDK: check the start time of the engines in step 10.

Rollback: `opatch rollback -id 40348873 -silent -invPtrLoc $INV_PTR -jre $JDK_HOME`.

Automated: `06-oracle_patch_forms_reports.sh --apply` (role `fmw_jdk`, applied
last with `-jre $JDK_HOME`, process gate, SecureRandom fix of the new JDK).

---

## 10. Start and verify

```bash
$ORACLE_HOME/OPatch/opatch lspatches | tee $LOGDIR/10_lspatches_after.txt
diff $LOGDIR/01_lspatches_before.txt $LOGDIR/10_lspatches_after.txt
$IHW/01-Run/startStop.sh start-all --apply                     # ORDS last
until $IHW/01-Run/rwserver_status.sh | grep -q 'Connection pool OK'; do sleep 10; done   # Reports server ready
$IHW/09-Install/15-deploy-test-report-forms_template.sh --apply # smoke test
$IHW/09-Install/90-oracle_validate.sh
$IHW/07-Maintenance/rcu_repository_check.sh | tee $LOGDIR/10_rcu_check.txt
diff <(grep -A20 '6. Invalid' $LOGDIR/01_rcu_check.txt) <(grep -A20 '6. Invalid' $LOGDIR/10_rcu_check.txt)
$IHW/10-Monitoring/cve_inventory.sh                            # patch level vs. cycle
```

Expected `diff` of `lspatches` (**confirmed live 2026-12-16**): −40024749 −40145610
−40181911 −39842516, +40352802 +40301110 +40247005 +40313904 +40348873.

Live 2026-12-16: `start-all` 2 min, Reports server ready ~20 s later (no
effect of `file:/dev/random` in the bundled JDK), smoke test 32 OK,
`90-oracle_validate.sh` 0 FAIL / 5 known WARN (Reports engines now on the
bundled 17.0.21.1), RCU check 37 OK, no `<Error>` in the server logs,
`cve_inventory.sh` 0 FAIL.

Functional: EM login (`/em`), a report via `rwservlet` (`15-` – Reports
engines now on the new bundled JDK), a **Forms session from a Windows PC**
with FSAL – live 2026-12-16 after `40- --apply`: start, login and form OK.

Forms client bundle with the new `frmsal.jar` – also when step 8 showed
"unchanged", KA204 asks for it after every QPR:

```bash
$IHW/09-Install/40-oracle_forms_client_bundle.sh               # read-only: shows the frmsal change
$IHW/09-Install/40-oracle_forms_client_bundle.sh --apply
```

A client with an old local copy of `frmsal.jar` fails with a signer error
until it updated itself (setup script) – [forms_fsal.md](../../80-FMW-Architecture/forms_fsal.md).

`cve_inventory.sh` before the lib switch: FAIL "MISSING – configured for
CSPU Nov 2026" for the superseded November patches is expected until the
conf is switched.

---

## 11. Rollback

| What | How |
|---|---|
| Everything | stop, restore `oracle_home.tgz`, `oraInventory.tgz`, `domain_home.tgz` of step 4 (or the VM snapshot) |
| FMW JDK | `opatch rollback -id 40348873 -silent -jre $JDK_HOME` |
| Forms QPR | `opatch rollback -id 40313904 -silent`, then 39842516 again if it was rolled back in step 8; old `frmsal.jar` → `40- --apply` again |
| OWSM / UMS / OHS | `opatch rollback -id <patch> -silent` (reverse order) – the November bundle is **not** re-applied automatically: apply 40024749 / 40145610 / 40181911 again |

November level by hand: [00-patch-references_november_2026.md](../../09-Install/docs/00-patch-references_november_2026.md)
and the [November guide](../FormsReports14_patch_cspu_2026-11/install_14c_patch_set_november_2026_manual_cumulativ_from_cpu102026.md).

---

## 12. Repository DB and APEX (own windows)

**DB MRP 40384939** (19.33.0.0.261215) on the 19c repository DB – DB home,
own `ORACLE_HOME`, domain stopped:

```bash
export ORACLE_HOME=<db home 19.33>                     # never the FMW home
$ORACLE_HOME/OPatch/opatch version                     # >= 12.2.0.1.52
$ORACLE_HOME/OPatch/opatch lspatches | grep -E '40130806|40196156'
cd <stage>/40384939
cd <stage>
$ORACLE_HOME/OPatch/opatch prereq CheckConflictAgainstOHWithDetail -phBaseDir ./40384939
```

Expected (**confirmed live 2026-12-16**): ZOP-40, the only conflict
40087469 ↔ 40130806 – the README (from the ZIP) demands the rollback of
**40130806** (Oracle Text one-off of the November MRP, replaced by 40087469).
Back up the DB home before the stop (root-owned files → `sudo tar`). Then,
with DB and listener stopped:

```bash
sudo systemctl stop oracle-db oracle-listener          # after startStop.sh stop-all (domain, ORDS)
$ORACLE_HOME/OPatch/opatch rollback -id 40130806 -silent
$ORACLE_HOME/OPatch/opatch napply -silent ./40384939    # in <stage>
$ORACLE_HOME/OPatch/opatch lspatches                   # +40087469, 40130806 gone
sudo systemctl start oracle-listener oracle-db
sqlplus / as sysdba <<< "alter pluggable database all open;"
$ORACLE_HOME/OPatch/datapatch -verbose
```

Then check `cdb_registry_sqlpatch` and the invalid objects, start the
domain. Live 2026-12-16: rollback 1.5 min, `napply` 4 min (only 40087469 new,
the other sub-patches skipped as duplicates), `datapatch` "No interim patches
need to be applied", 0 invalid objects, smoke 32 OK, RCU check 37 OK; DB
downtime ~11 min. Not online-installable as a whole → downtime. Automated:
`60-RCU-DB-19c/09-db_patch_rcu.sh --mrp` – rolls back the one-offs named
as `rollback=` in `patches_db.csv` (here 40130806) before the `napply`.

**APEX 26.2.2** (40040466 PATCH_VERSION 2, same number and file name as
26.2.1): put the new ZIP into `$PATCH_STORAGE/apex/patch/40040466/` (rename
the old one so that it no longer matches `*.zip`), then

```bash
$IHW/12-APEX-Ords/03-patch-apex.sh             # read-only: "PATCH_VERSION ZIP 2 / database 1 ... re-release"
$IHW/12-APEX-Ords/03-patch-apex.sh --apply     # stops ORDS, catpatch.sql, images ..._v2, link, starts ORDS
```

Needs the `03-patch-apex.sh` of 2026-12-16 or newer – the older one reads
`APEX_PATCHES` wrongly (`update_plan.md` (local)). By hand: stop
ORDS, `@catpatch.sql` as SYS in the PDB, copy the images of the ZIP over a
copy of the current images, switch the link, start ORDS. Live 2026-12-16:
~40 s, `dba_registry` 26.2.2 VALID, two rows in `APEX_PATCHES`, images
26.2.2, sign-in page 200. ORDS 26.3.2: already on the test host.

---

## 13. Known problems / references

| Problem | Cause / fix |
|---|---|
| FSAL client: "signer information does not match" after the patch | old local `frmsal.jar` – `40- --apply`, client updates itself |
| Forms relink rc=73, `dlsym@GLIBC_2.34` in `libzrc.so` | `libzrc` not rebuilt against the stubs – KB873815, step 8 |
| OPatch for 40348873 fails or patches its own JDK | `-jre $JDK_HOME` missing, or `oui/.globalEnv.properties` points into the home (KB175049) |
| Reports engines start slowly after step 9 | new bundled JDK with `file:/dev/random` – **assumption**, check `java.security` of `oracle_common/jdk` |
| "OPatch succeeded" but patch missing | prereq failed or component missing ("skipped") – read the output |
| `cve_inventory.sh` FAIL "MISSING – configured for CSPU Nov 2026" | conf not yet switched |
| `03-patch-apex.sh` (before 2026-12-16) runs `catpatch.sql` but keeps the 26.2.1 images, or lists no installed patch | ORA-01722 on `APEX_PATCHES.INSTALLED_ON` (VARCHAR2) and no PATCH_VERSION check – use the fixed script |

MOS: KA1182, CPU471, CPU465, KA204, KB559857, KB873815, KB175049, KA961.
Background: [00-patch-references.md](../../09-Install/docs/00-patch-references.md).
