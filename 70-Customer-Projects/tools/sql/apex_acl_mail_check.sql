-- =============================================================================
-- Script   : apex_acl_mail_check.sql
-- SCRIPT_VERSION="2026-12-14.1"
-- Purpose  : Network ACL, wallet and mail of APEX, READ-ONLY. After a release
--            upgrade the mails are sent by a new schema: it needs the network
--            rights of the old one. apexins.sql copies them ("Upgrading Host
--            ACL" in its log), this script shows whether something is missing.
--            Sends no mail, shows no password, no recipient and no subject.
-- Call     : sqlplus "sys@<alias> as sysdba"
--            @apex_acl_mail_check.sql <log file>
-- Then     : test the connection to the mail server (sends no mail either):
--            begin apex_instance_admin.validate_email_config; end;
--            /
--            ORA-24247 = ACL missing, ORA-29278 / 29279 = mail server or
--            firewall, ORA-29024 / 28759 = certificate or wallet
-- Author   : Gunther Pipperr | https://pipperr.de
-- License  : Apache 2.0
-- =============================================================================
set define on verify off echo off feedback on
set linesize 190 pagesize 200 trimspool on
col principal format a24
col host format a50
col ports format a13
col privilege format a14
col grant_type format a10
col wallet_path format a60
col name format a24
col value format a70
col owner format a24
col table_name format a32
col grantee format a14
col job_name format a30
col enabled format a8
col state format a12
col last_run format a20
col last_try format a20
col mail_from format a40
col result format a90
col apx_schema new_value APX noprint
spool &1

select nvl(min(schema), 'NO_APEX') apx_schema from dba_registry where comp_id = 'APEX';

prompt === 1 All network rights of this database
select principal, host, lower_port || '-' || upper_port ports, privilege, grant_type
  from dba_host_aces order by host, lower_port, privilege, principal;

prompt === 2 Rights of older APEX schemas that &&APX does not have.  Expected: no rows selected
select host, lower_port || '-' || upper_port ports, privilege, grant_type
  from dba_host_aces
 where regexp_like(principal, '^APEX_[0-9]{6}$') and principal <> '&&APX'
minus
select host, lower_port || '-' || upper_port, privilege, grant_type
  from dba_host_aces where principal = '&&APX';

prompt === 3 Wallet rights
select principal, wallet_path, privilege, grant_type from dba_wallet_aces order by 2, 1;

prompt === 4 Mail and wallet parameters of the APEX instance
select name, value from &&APX..wwv_flow_platform_prefs
 where name in ('SMTP_HOST_ADDRESS', 'SMTP_HOST_PORT', 'SMTP_TLS_MODE', 'SMTP_USERNAME',
                'SMTP_FROM', 'WALLET_PATH')
 order by name;

prompt === 5 Mail jobs: owner must be &&APX, ENABLED = TRUE
select owner, job_name, enabled, state,
       to_char(last_start_date, 'YYYY-MM-DD HH24:MI:SS') last_run
  from dba_scheduler_jobs
 where owner like 'APEX%' and job_name like '%MAIL%' order by 1, 2;

prompt === 6 Queue: mails that were not sent yet
select flow_id app, to_char(mail_message_created, 'YYYY-MM-DD HH24:MI') created, mail_send_count tries,
       to_char(last_updated_on, 'YYYY-MM-DD HH24:MI:SS') last_try, substr(mail_send_error, 1, 90) result
  from &&APX..wwv_flow_mail_queue order by mail_message_created;

prompt === 7 The last 10 mails
select * from (
  select to_char(last_updated_on, 'YYYY-MM-DD HH24:MI:SS') last_try, flow_id app,
         substr(mail_from, 1, 40) mail_from, substr(nvl(mail_send_error, 'sent'), 1, 90) result
    from &&APX..wwv_flow_mail_log order by last_updated_on desc)
 where rownum <= 10;

prompt === 8 Object rights that applications gave to an OLD APEX schema.  Expected: no rows selected
select owner, table_name, privilege, grantee from dba_tab_privs
 where regexp_like(grantee, '^APEX_[0-9]{6}$') and grantee <> '&&APX'
   and owner not in (select username from dba_users where oracle_maintained = 'Y')
   and owner not like 'APEX%' and owner not like 'ORDS%' and owner <> 'FLOWS_FILES'
 order by 1, 2;

spool off
undefine 1
undefine APX
