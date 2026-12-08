---
title: "ORDS Monitoring with the Instance API – Pool State over HTTP"
description: "Monitoring Oracle REST Data Services 26.3 with the ORDS Instance API: switch it on, the calls for status and connection pools, which values to watch, and what the monitoring account opens besides."
---

# ORDS Monitoring with the Instance API – Pool State over HTTP

ORDS can report the state of its connection pools itself. The Instance API
answers two questions over HTTP: is every pool valid, and how many
connections are in use. It still works in ORDS 26.3 the way the author's wiki
article of 2023 describes it for ORDS 22.4. This page shows how to switch it
on, what to call and what the account for it opens besides.

ORDS (Oracle REST Data Services) is the Java web server between the web tier
and the database; its parts are in [ords_architecture.md](ords_architecture.md).
A pool is the set of database connections ORDS keeps open for one database.

Markers as in [README.md](README.md). Everything marked **confirmed (live)**
was measured on the test host on 2026-12-08, first with ORDS 26.3.1 and,
after the upgrade of the same day, again with ORDS 26.3.2.r3291616. Both
releases gave the same answers; where they differ the page says so. The
measurement ran in a second ORDS process on a copy of the configuration, own
port, bound to `127.0.0.1`, removed afterwards.

**confirmed (code)** was read from `ords-instance-api-26.3.1.303.1615.jar`
inside `ords.war`. The archive of 26.3.2 was compared file by file: the same
22 files with the same content apart from the manifest, and all 301 paths
that the archives of `ords.war` declare are the same as in 26.3.1.

---

## 1. What the Instance API is

| | |
|---|---|
| Base path | `/ords/_/instance-api/stable/` (**confirmed (code)**, `plugin.json`: `basePath` `_/instance-api/`). The path `/_/` belongs to ORDS itself, see [ords_architecture.md §6.2](ords_architecture.md#62-the-path-_-is-ords-itself) |
| Switch | `instance.api.enabled`, a **global** setting, default `false` (**confirmed (live)**, `ords config info`) |
| Off | every call answers 404 (**confirmed (live)**, the normal instance of the test host) |
| On, without a login | every call answers 401 (**confirmed (live)**) |
| Who may call | a user with the role `System Administrator` (**confirmed (code)**, `instanceapi_privileges.json`: this role for the pattern `/*`) |
| Calls | four `GET` calls, nothing that changes ORDS (**confirmed (code)**, the OpenAPI document of the archive) |
| Since | ORDS 20.2 according to the archive (`introducedSince`); the author's article names 22.4 as the first release where the pools were listed correctly (MOS Doc ID 2910068.1, title only) |

---

## 2. Switch it on

1. Set the switch. It is global, so it holds for every pool of this ORDS:

   ```bash
   ords --config <config> config set --global instance.api.enabled true
   ```

2. Create the account. The password comes from standard input, never from
   the command line:

   ```bash
   ords --config <config> config user add --password-stdin <user> "System Administrator" < <file with the password>
   ```

   ORDS answers "Created user <user> in file <config>/global/credentials".

3. Close the file. Its mode follows the umask of the shell: with umask
   `0022` ORDS 26.3.2 created it with mode `644` (**confirmed (live)**).

   ```bash
   chmod 600 <config>/global/credentials
   ```

4. Restart ORDS. A running ORDS does not read the switch: 90 seconds after
   both commands every call still answered 404, after the restart 401
   (**confirmed (live)**, ORDS 26.3.2).

5. Check:

   ```bash
   curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:<port>/ords/_/instance-api/stable/status
   # 401 = the API is on and asks for a login; 404 = still off
   ```

Way back: `ords --config <config> config set --global instance.api.enabled false`,
remove the account with `ords --config <config> config user delete <user>`,
restart. The check then answers 404 again (**confirmed (live)**, ORDS
26.3.2). The two commands do not take effect at the same moment: the removed
account was refused by the running ORDS within 20 seconds (401), the switch
closed the API only with the restart.

---

## 3. The calls

All four are `GET`. `-K` lets curl read the login from a file with mode
`600` (one line `user = "<user>:<password>"`), so the password is not in the
process list.

```bash
curl -s -K <file> http://127.0.0.1:<port>/ords/_/instance-api/stable/status

curl -s -K <file> http://127.0.0.1:<port>/ords/_/instance-api/stable/database-pools-cache/

curl -s -K <file> http://127.0.0.1:<port>/ords/_/instance-api/stable/database-pools-cache/default,lo

curl -s -K <file> http://127.0.0.1:<port>/ords/_/instance-api/stable/metadata-catalog/openapi.json
```

| Call | Answer on the test host (**confirmed (live)**, 26.3.1 and 26.3.2) |
|---|---|
| `status` | `invalid_pools_count: 0`, `valid_pools_count: 1`, links to the other calls |
| `database-pools-cache/` | one item per pool: `id` (`\|default\|lo\|`), `created`, `validity` (`valid`), `borrowedConnectionsCount`, `availableConnectionsCount`, and the link to the pool |
| `database-pools-cache/<pool>,<type>` | the same plus `lifecycleState` (`running`) and `statistics` with 34 values |
| `metadata-catalog/openapi.json` | the OpenAPI description of these calls |

The id of a pool is `<pool>,<type>`; a third part `<service>` exists for
pools with a service name (**confirmed (code)**, OpenAPI document; not
called here). The pool `default` of a standard installation is `default,lo`.

---

## 4. What to watch

| Value | Where | Healthy on the test host | Meaning |
|---|---|---|---|
| `invalid_pools_count` | `status` | `0` | number of pools ORDS could not build; anything above 0 is an alarm |
| `valid_pools_count` | `status` | `1` | must equal the number of configured pools |
| `validity` | pool | `valid` | state of this pool |
| `lifecycleState` | pool detail | `running` | state of the pool inside ORDS |
| `borrowedConnectionsCount` | pool | `0` at rest | connections in use right now |
| `availableConnectionsCount` | pool | `10` | idle connections; with `borrowed` it gives the current size |
| `totalConnectionsCount` | `statistics` | `10` | current size of the pool (10 = `jdbc.InitialLimit` of this installation) |
| `remainingPoolCapacityCount` | `statistics` | `40` | how many connections the pool may still open; 0 means the pool is at its limit |
| `pendingRequestsCount` | `statistics` | `0` | requests waiting for a connection |
| `cumulativeFailedConnectionWaitCount` | `statistics` | `0` | requests that gave up waiting, counted since the start |
| `averageConnectionWaitTime`, `peakConnectionWaitTime` | `statistics` | `0` | how long requests wait for a connection |

The meaning of the statistics values is taken from their names (they are the
counters of the Oracle connection pool UCP); it was not checked against the
UCP documentation and is an **assumption**. Limits for an alarm were not
derived: the test host had no load. A sensible start is to alarm on the
first two rows and on `validity`, and to record the others over time before
setting limits.

A value of the API replaces no check from outside. Whether a user gets a
page still needs a call through the web tier; ORDS answers `/ords/` with 302
when it is up ([ords_architecture.md §8](ords_architecture.md#8-operations-and-risks)).
The API adds what that call cannot see: a pool that is valid but full.

---

## 5. What the account opens besides

The role `System Administrator` is more than a monitoring role. With the
account of section 2 the test instance also answered
`/ords/_/statistics/` with 200, a path of the PL/SQL gateway that has
nothing to do with the Instance API (**confirmed (live)**, 26.3.1 and
26.3.2). Which further
paths the role opens was not listed (**open**, closes with the privilege
files of the other archives in `ords.war`).

So treat the account like an administrator account:

- ORDS listens on `127.0.0.1` only, and the monitoring calls it there, not
  through the web tier.
- `/ords/_/` is closed in Nginx for addresses from outside
  ([ords_architecture.md §6.2](ords_architecture.md#62-the-path-_-is-ords-itself));
  the Instance API lies below that path.
- The password is in a file with mode `600` of the monitoring user. It is
  never part of a command line or of a script in git.
- Switch the API on only where somebody reads the values.

An access token instead of an account would be the better way, and the code
has one: the settings `instance.api.token` (default `ORDS_INSTANCE_AUTH_TOKEN`,
the name of an environment variable) and `instance.api.header` (default
`X-ORDS-Instance-Auth-Token`), minimum length 16 characters
(**confirmed (code)**; `ords config info` calls both "not documented"). On
the test host it did not work: ORDS started with the variable set to a
32-character value (48 characters in the run with 26.3.2), and a call with
that value in the header got 401 (**confirmed (live)**, 26.3.1 and 26.3.2).
The same value as `Authorization: Bearer` also got 401 on 26.3.2.
**Open:** what else the token needs.
Closes with the ORDS documentation or a support request.

---

## 6. What changed since the article of 2023

The author's wiki article "Oracle ORDS 22 - Monitoring mit der ORDS Instance
API" (last change 2023-03-03, ORDS 22.4 in Tomcat) against ORDS 26.3.1 and
26.3.2:

| Article | ORDS 26.3.1 and 26.3.2 |
|---|---|
| `config set --global instance.api.enabled true` reported "not a recognized configuration setting" | the setting is known: `ords config info instance.api.enabled` describes it, global, default `false` |
| `config user add manager "Listener Administrator,System Administrator,SQL Administrator"`, password at the prompt | only `System Administrator` is needed; `--password-stdin` exists |
| `status`, `database-pools-cache/`, `database-pools-cache/default,lo`, `metadata-catalog/openapi.json` | unchanged, same paths and the same fields |
| 29 statistics values listed | 34 values |
| ORDS in Tomcat, restart of Tomcat | tested with ORDS standalone; the restart is still needed for the switch |

---

## 7. Open

- The access token (section 5).
- Which other paths the role `System Administrator` opens (section 5).
- Limits for the statistics values under load, and the exact meaning of each
  value (section 4).
- A check script for this library and the values in the runtime monitor
  `11-wlsmon`: open item in the
  [TODO](https://github.com/gpipperr/IHateWeblogic/blob/main/TODO.md).
- Not tested on Windows and not with ORDS in Tomcat.

---

## 8. Sources

- Gunther Pipperr, "Oracle ORDS 22 - Monitoring mit der ORDS Instance API"
  (last change 2023-03-03), read 2026-12-08:
  <https://www.pipperr.de/dokuwiki/doku.php?id=prog:ords_instance_api>
- Installed software on the test host, read 2026-12-08:
  `ords-instance-api-26.3.1.303.1615.jar` inside `ords.war` (`plugin.json`,
  `instanceapi_privileges.json`, the OpenAPI document, class constants) and
  `ords config info <setting>` of ORDS 26.3.1 and 26.3.2.
- MOS Doc ID 2910068.1 and 2890153.1 are named in the wiki article; the notes
  themselves were not read.
