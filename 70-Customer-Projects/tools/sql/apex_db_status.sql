-- =============================================================================
-- Script   : apex_db_status.sql
-- SCRIPT_VERSION="2026-12-14.1"
-- Purpose  : State of APEX and ORDS in the database, READ-ONLY. Run it before and
--            after an upgrade and compare the two files: versions, languages,
--            tablespaces, invalid objects, accounts, proxy grants, sessions.
-- Call     : sqlplus "sys@<alias> as sysdba"
--            @apex_db_status.sql <log file>
--            e.g. @apex_db_status.sql C:\temp\apex_before.txt
-- Notes    : in the PDB (or non-CDB) where APEX is installed. An error in one
--            query does not stop the others, e.g. ORA-00942 in "ORDS repository"
--            when there is no ORDS.
-- Author   : Gunther Pipperr | https://pipperr.de
-- License  : Apache 2.0
-- =============================================================================
set define on verify off echo off feedback on
set linesize 190 pagesize 200 trimspool on
col value format a80
col name format a32
col con_name format a30
col comp_id format a8
col version format a22
col version_full format a22
col version_no format a22
col image_prefix format a60
col status format a10
col schema format a14
col language format a10
col owner format a28
col username format a28
col account_status format a24
col default_tablespace format a20
col tablespace_name format a20
col file_name format a80
col proxy format a24
col client format a30
col program format a44
col machine format a36
col apx_schema new_value APX noprint
spool &1

-- schema of the APEX release in use, e.g. APEX_260200
select nvl(min(schema), 'NO_APEX') apx_schema from dba_registry where comp_id = 'APEX';

prompt === 1 Database
select banner_full value from v$version;
select name, cdb, log_mode, flashback_on, open_mode from v$database;
select sys_context('USERENV', 'CON_NAME') con_name from dual;
select property_name name, property_value value from database_properties
 where property_name in ('DEFAULT_TEMP_TABLESPACE', 'LOCAL_UNDO_ENABLED', 'NLS_CHARACTERSET')
 order by 1;

prompt === 2 APEX release and ORDS repository
select comp_id, version, status, schema from dba_registry where comp_id = 'APEX';
select version_no from apex_release;
select version from ords_metadata.ords_version;
select apex_instance_admin.get_parameter('IMAGE_PREFIX') image_prefix from dual;

prompt === 3 Full installation (1: apexins.sql) or runtime only (0: apxrtins.sql)
select count(*) app_builder from &&APX..wwv_flows where id = 4000;

prompt === 4 Languages of the APEX user interface: INSTALLED = 1 must be loaded again after an upgrade
-- the map alone says nothing, APEX always creates a row for every language
select m.translation_flow_language_code language, count(f.id) installed
  from &&APX..wwv_flow_language_map m
  left join &&APX..wwv_flows f on f.id = m.translation_flow_id
 where m.primary_language_flow_id = 4000
 group by m.translation_flow_language_code
 order by 2 desc, 1;

prompt === 5 Tablespaces: parameters of apexins.sql, size of every APEX schema (old ones as well)
select username, default_tablespace from dba_users
 where username in ('&&APX', 'FLOWS_FILES') order by 1;
select owner, tablespace_name, round(sum(bytes)/1024/1024) mb from dba_segments
 where regexp_like(owner, '^APEX_[0-9]{6}$') or owner in ('FLOWS_FILES', 'ORDS_METADATA')
 group by owner, tablespace_name order by owner;

prompt === 6 Invalid objects per schema: compare before / after
select owner, count(*) objects from dba_objects where status = 'INVALID'
 group by owner order by owner;
prompt More than before?  exec sys.utl_recomp.recomp_serial('<SCHEMA>')  and count again

prompt === 7 Accounts and proxy grants of ORDS
select username, account_status from dba_users
 where username like 'APEX%' or username like 'ORDS%' order by 1;
select proxy, client from proxy_users order by proxy, client;

prompt === 8 Who works in this database (a flashback takes back their changes as well)
select username, program, machine, count(*) sessions from v$session
 where type = 'USER' and username is not null
 group by username, program, machine order by 1, 2, 3;

prompt === 9 Restore points
select name, guarantee_flashback_database guaranteed, time from v$restore_point;

spool off
undefine 1
undefine APX
