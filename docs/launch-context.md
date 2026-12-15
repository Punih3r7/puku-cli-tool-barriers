# Launch context decides whether the cap applies

The cap is not a property of the CLI alone. Whether tool processes end up in `puku-tool-memory`
depends on **where the CLI itself runs** and on **whether the variable reaches the CLI process**.

## The matrix (same probe each time, through the CLI's Bash tool)

Probe: print the tool's own cgroup and the `memory.max` of that cgroup.

| Launch context | `PUKU_CLI_TOOL_MEMORY_LIMIT` | Tool process cgroup | `memory.max` | Evidence |
|---|---|---|---|---|
| plain login-session shell (`session-N.scope`) | `512m` | `…/session-2.scope` | `max` (**no cap**) | `LC-login-512m` |
| user scope, no `Delegate=yes` | `512m` | `…/app.slice/puku-tool-memory` | 536,870,912 | `LC-app-512m` |
| user scope with `Delegate=yes` | `512m` | `…/app.slice/puku-tool-memory` | 536,870,912 | `LC-deleg-512m` |
| user scope with `Delegate=yes` | unset | `…/run-….scope` (parent) | `max` | `LC-deleg-unset` |
| plain login-session shell | unset | `…/session-2.scope` | `max` | `LC-login-unset` |

The delegation probe agrees:

| Context | `a2_probe.py` | Evidence |
|---|---|---|
| plain login-session shell | `NO_DELEGATION` (mkdir denied) | `A2-probe-login` |
| user scope, no `Delegate=yes` | `CAN_MIGRATE` | `A2-probe-app` |
| user scope with `Delegate=yes` | `CAN_MIGRATE` | `A2-probe-deleg` |

## What this means

1. **`Delegate=yes` is not required.** Any process under `user@UID.service` (a `systemd-run --user`
   scope, or a terminal started from the desktop) can create and use `…/app.slice/puku-tool-memory`.
   My first notes said `Delegate=yes` was needed; that was wrong.
2. **A login session is different.** A shell in `user.slice/user-UID.slice/session-N.scope` (SSH, a
   text console, some IDE terminals) has no user-owned cgroup to create the child in. The CLI's debug
   log then says:
   `tool cgroup: disabled (EACCES: permission denied, mkdir '/sys/fs/cgroup/user.slice/user-1000.slice/puku-tool-memory')`
   but nothing appears in normal output. The user sees a capped-looking setup that is not capped.
3. **The variable must reach the CLI process.** A shell that never exported it launches an uncapped
   CLI. Reading the variable from the shell instead of from `/proc/<cli-pid>/environ` is a common way to
   draw the wrong conclusion.

## How to tell which one you are in

```bash
cat /proc/self/cgroup                        # contains user@<uid>.service/ → eligible
tr '\0' '\n' < /proc/<cli-pid>/environ | grep PUKU_CLI_TOOL_MEMORY_LIMIT
export PUKU_CLI_DEBUG_LOG_LEVEL=debug        # then look for "tool cgroup:" in the log
```

Tools that report tool processes sitting in a parent scope (for example an editor's app scope) with an
empty `puku-tool-memory` are consistent with the "variable not set for that CLI process" row, not with
the cap being broken. That reading needs checking against the environment of the exact process, which
is why the second command above matters.
