# Findings

IDs in brackets are files in [`evidence/raw/`](../evidence/raw) unless noted. Severity is my own judgement.

## 1. shared-cgroup: concurrent sessions overwrite each other's limit (Medium)

All sessions of one user use the same cgroup path (`…/app.slice/puku-tool-memory`). Each new session
writes its own limit into `memory.max`; nobody restores the old value.

| Run | Session A (running) | Session B (started 12 s later) | A's limit at start → end |
|---|---|---|---|
| `CS-sessionA-512m`, `CS-sessionB-64m` | 512m | 64m | 536,870,912 → **67,108,864** |
| `CS2-strict-A-64m`, `CS2-loose-B-1g` | 64m | 1g | 67,108,864 → **1,073,741,824** |

- **Effect:** a second terminal with a larger limit silently **loosens** the cap of the first one;
  a smaller limit silently tightens it. The cap an operator chose is not guaranteed for the lifetime
  of the session.
- **Related:** the cgroup is never removed (it still existed, empty, after every session had ended, with
  the last-written limit), and detached children from a finished session stay in it (section 6), so
  they take on whatever limit the next session sets.
- **Suggested direction:** per-session (or per-PID) cgroup names, or refuse to change the limit while
  the cgroup is populated.

## 2. silent-disable: no cgroup under a login session, no visible warning (Medium)

Started from a plain login-session shell (`user.slice/user-1000.slice/session-2.scope`) with
`PUKU_CLI_TOOL_MEMORY_LIMIT=512m`, the CLI cannot create the cgroup. The tool ran in
`session-2.scope` with `memory.max=max` (`LC-login-512m`). The only trace is a debug-level line
(`A3-debug-log-cgroup-lines`):

```
tool cgroup: disabled (EACCES: permission denied, mkdir '/sys/fs/cgroup/user.slice/user-1000.slice/puku-tool-memory')
```

Normal output shows nothing. The same machine, launched from a user scope, works (`LC-app-512m`).
See [launch-context.md](launch-context.md). **Suggested direction:** one visible warning line when the
cap is requested but cannot be applied.

## 3. bad-value: unsupported limit syntax disables the cap (Medium)

| Value | Result (`memory.max`) |
|---|---|
| `64m`, `100M`, `1g`, `1m`, `33554432` | applied: 67,108,864 / 104,857,600 / 1,073,741,824 / 1,048,576 / 33,554,432 |
| `50%`, `abc`, `0` | **`max`: cap disabled** |

No warning appeared in the transcript for the last three (`CV-50_`, `CV-abc`, `CV-0`); I did not inspect the
debug log for them. The guide only documents `off`, unset, `default` and sizes.

## 4. swap-overflow: with swap on, the cap throttles and swaps (Low–Medium)

`memory.swap.max` on the tool cgroup is `max`, so pages pushed out by the cap go to swap.

| Cap | Allocation | Swap | Outcome |
|---|---|---|---|
| 32 MiB | 200 MB | on (7.3 GiB) | finished normally; `memory.events max` 693; swap peak 186,032,128; `oom_kill` 0 |
| 32 MiB | 200 MB | off | killed, exit 137, `oom_kill` 0 → 1 (screenshots 05, 06; stage E) |
| 512 MiB | 700 MiB | on | finished normally; `memory.current` 536,813,568 (at the cap), `memory.swap.current` **538,791,936** (`SW-alloc-700mb-cap512m`) |
| 512 MiB | 50 / 300 MiB | on | counters track the allocation: 58.8 MB / 322 MB (`SW-alloc-50mb…`, `SW-alloc-300mb…`) |

A runaway tool is slowed and swapped but not stopped on hosts with swap. Whether that is intended is
a product question. (That the unlimited swap setting is the cause is inferred from the counters.)

## 5. sigint-orphans: killing the whole CLI leaves the tool running (Low)

`puku-cli -p` running `sleep`, SIGINT sent to the CLI only: the `sleep` and its `bash -c … eval` wrapper were
still running afterwards in **3 of 3** runs (`J2-sigint-edge-run1..3`). They stayed **inside**
`puku-tool-memory`, so they remain capped. The guide's method, an interactive **Esc** cancel, left nothing
behind in **3 of 3** runs and the CLI said `Interrupted · What should puku-cli do instead?`
(`J2-esc-cancel-run2`, `run3`; the first run was observed live and not recorded).

## 6. Smaller observations

- **LSP spawn errors are debug-log only.** With a missing server binary the transcript just said `done`.
  The debug log has `LSP server plugin:mocklsp:mock failed to start: spawn /no/such/lsp-binary ENOENT`,
  26 ms after the start line (`F1-lsp-missing-binary`, `F1-lsp-missing-binary-debuglog`).
  The message ends with an internal fragment: `…/puku-tool-memory: 1: exec: /no/such/lsp-binary: not found`,
  which suggests tools are started through a shell wrapper that joins the cgroup then `exec`s the command.
- **A debug warning that looks like a false alarm.** In a delegated launch the log said
  `tool cgroup: pid 78918 is not in …/puku-tool-memory (in …/run-….scope); memory cap may not apply`
  shortly after spawn, yet the tool's own `/proc/self/cgroup` showed `puku-tool-memory`. It happened once;
  it may be a check that runs before the wrapper has moved the process.
- **Leftover cgroup.** After all sessions ended the cgroup still existed with `memory.max` at the last value
  and about 0.9 MB still charged to it (`memory.current` 962,560, empty `cgroup.procs`).
- **MCP:** `puku-cli mcp list` prints only `✗ Failed to connect`; the ENOENT reason is in `mcp doctor`
  (both ~1 s, `F2-*`).
- **`default` mode** applied MemTotal − 2 GiB exactly (5,483,859,968 of 7,631,343,616 bytes) and the keywords
  `default` / `off` are case-insensitive (`CV-mode-default`, `-DEFAULT`, `-Off`, `-OFF`). The rule is inferred from
  one host; on a machine near 2 GiB it would leave almost nothing, which fits the guide's remark about small VMs.
- **Detached children** started with `setsid` or `nohup` stay in the cgroup, and they outlive the CLI
  (`DT-detached-children`), which is consistent with how detached processes normally behave.

## 7. Guide and documentation notes

- **F1:** LSP servers are configured through plugins only (`.lsp.json` / `lspServers` in a plugin manifest);
  there is no user or project setting, so the guide step needs rewording. The plugin manifest must sit in
  `.puku-plugin/` (see [`fixtures/mock-lsp`](../fixtures/mock-lsp)).
- **A2:** the guide's probe crashes with `PermissionError` outside a user scope; `scripts/a2_probe.py` prints
  `NO_DELEGATION` instead. `Delegate=yes` is not needed, only a user scope (`A2-probe-*`).
- Test prompts should say "no cgroup edits and no systemd-run": the CLI's agent otherwise tried to move
  processes into the cgroup by hand and wrongly called it "orphaned".

## 8. Checked and not reproduced

- **Grep count mode** over a 300-file fixture (above the 250-file default limit): 300 of 300, twice
  (`GR-count-mode-300-files`). Only this size was tried.
- **`mcp list` / `mcp doctor` hang:** both returned in about 1 s, twice each.

## Not covered

macOS, WSL, a low-RAM host, third-party MCP servers or HTTP/SSE transport, a real language server, long-running
leak tests, and cgroup v1.
