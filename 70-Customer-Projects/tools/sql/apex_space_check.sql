-- =============================================================================
-- Script   : apex_space_check.sql
-- SCRIPT_VERSION="2026-12-14.1"
-- Purpose  : Is there enough space for an APEX release upgrade? READ-ONLY.
--            The new schema is created NEXT TO the old one. Needed = size of the
--            APEX schema in use + 2048 MB reserve. A full tablespace stops
--            apexins.sql halfway.
-- Call     : sqlplus "sys@<alias> as sysdba"
--            @apex_space_check.sql <log file>
-- Notes    : the database knows only the configured limits. Check the free space
--            of the drives / file systems of the data files on the host as well.
-- Author   : Gunther Pipperr | https://pipperr.de
-- License  : Apache 2.0
-- =============================================================================
set define on verify off echo off feedback on
set linesize 190 pagesize 100 trimspool on
col tablespace_name format a20
col file_name format a90
col result format a18
col name format a32
col autoextend format a10
col apx_schema new_value APX noprint
spool &1

select nvl(min(schema), 'NO_APEX') apx_schema from dba_registry where comp_id = 'APEX';

prompt === 1 Tablespace of APEX (MB): RESULT must be OK
select d.tablespace_name, d.mb size_mb, nvl(f.mb, 0) free_mb, d.growth growth_mb,
       nvl(f.mb, 0) + d.growth available_mb, s.mb + 2048 needed_mb,
       case when nvl(f.mb, 0) + d.growth >= s.mb + 2048
            then 'OK' else '*** TOO SMALL ***' end result
  from (select tablespace_name, round(sum(bytes)/1024/1024) mb,
               round(sum(case when autoextensible = 'YES'
                              then greatest(maxbytes - bytes, 0) else 0 end)/1024/1024) growth
          from dba_data_files group by tablespace_name) d
  left join (select tablespace_name, round(sum(bytes)/1024/1024) mb
               from dba_free_space group by tablespace_name) f
    on f.tablespace_name = d.tablespace_name
 cross join (select round(nvl(sum(bytes), 0)/1024/1024) mb from dba_segments
              where owner = '&&APX') s
 where d.tablespace_name in (select default_tablespace from dba_users
                              where username in ('&&APX', 'FLOWS_FILES'));

prompt === 2 Data files: the drives / file systems need this space as well
select tablespace_name, file_name, round(bytes/1024/1024) size_mb, autoextensible autoextend,
       round(maxbytes/1024/1024) max_mb
  from dba_data_files
 where tablespace_name in ('SYSTEM', 'SYSAUX') or tablespace_name like 'UNDO%'
    or tablespace_name in (select default_tablespace from dba_users
                            where username in ('&&APX', 'FLOWS_FILES'))
 order by tablespace_name, file_name;

prompt === 3 Temporary tablespace (MB)
select tablespace_name, round(tablespace_size/1024/1024) size_mb,
       round(free_space/1024/1024) free_mb from dba_temp_free_space;

prompt === 4 Fast recovery area (GB): archive logs, and flashback logs of a restore point
select name, round(space_limit/1024/1024/1024) limit_gb, round(space_used/1024/1024/1024) used_gb,
       round((space_limit - space_used + space_reclaimable)/1024/1024/1024) free_gb
  from v$recovery_file_dest;

prompt === 5 Way back: guaranteed restore point (Enterprise Edition) or a backup
select name, guarantee_flashback_database guaranteed, time from v$restore_point;

spool off
undefine 1
undefine APX
