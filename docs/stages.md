# Stage notes

Release under test: `puku-cli --version` → `1.8.70-staging-3 (puku-cli)`. Raw records referred to as
`ID` live in [`../evidence/raw/ID.txt`](../evidence/raw).

## Setup

1. Backed up `~/.puku-cli`, removed the 1.8.69 install (a symlink in `/usr/local/bin` into
   `~/.local/share/puku-cli`; some files were root-owned so `sudo rm -rf` was needed), and installed the
   staging build as a normal user. Version check: `1.8.70-staging-3`.
2. Declined the optional sandbox host packages (not needed here).

## A. Host eligibility

- `stat -fc %T /sys/fs/cgroup/` → `cgroup2fs`.
- The guide's probe crashed with `PermissionError` on `mkdir` in a login shell. In any user scope it printed
  `CAN_MIGRATE`; with or without `Delegate=yes` (`A2-probe-login`, `-app`, `-deleg`). `Delegate=yes` is not needed.
- **A3 (debug log):** `tool cgroup: …/puku-tool-memory limit=536870912 bytes` appears on the first tool spawn
  (`A3-debug-log-cgroup-lines`).

## B. Shell cgroup membership

Through the CLI's Bash tool with `512m`, the plain and the nested `bash -c` command both printed
`…/app.slice/puku-tool-memory`. (In my own shell the same command shows my scope, as expected.)

## C. Memory is charged

80 MB allocation for 120 s; counter read from a second terminal and logged each second
(`evidence/logs/section-c-memory-current-log.txt`):

| Phase | `memory.current` | `cgroup.procs` |
|---|---|---|
| before | 8,192 | empty |
| during | 88,117,248 – 88,408,064 | two PIDs |
| after | 86,016, then 8,192 | empty |

The `pypid`/`pycg` columns in that log are empty because my matcher could not see the process; ignore them.
Earlier attempts were discarded: counter read after exit, an AI-service outage, a reboot that removed my
scope, and the CLI's agent trying to move processes by hand.

## D. Environment modes

`512m` and `default` (7.1 GiB RAM) → `puku-tool-memory`; `off` and unset → parent scope.

Extra: `default` applied `memory.max` = **5,483,859,968** on a host with MemTotal 7,631,343,616, which is exactly
MemTotal − 2 GiB (2,147,483,648). That rule is inferred from this one host. `DEFAULT`, `Off` and `OFF` behave like
`default` and `off`, so the keywords are case-insensitive (`CV-mode-*`).

## E. OOM under a 32m cap

With swap on the 200 MB allocation finished and `oom_kill` stayed 0 (swap peak 186,032,128). With swap off it
was killed with exit 137 and `oom_kill` went 0 → 1. See finding 4.

## F. Missing binary

- **F1 (LSP, via a mock plugin):** failure is only in the debug log, 26 ms after the start line, and carries a
  wrapper fragment (`F1-lsp-missing-binary`, `F1-lsp-missing-binary-debuglog`).
- **F2 (MCP):** `mcp list` → `✗ Failed to connect` in 0.99 s; `mcp doctor` → `ENOENT … posix_spawn` in 1.0 s.

## G. LSP happy path

A 40-line mock language server in a project plugin ([`fixtures/mock-lsp`](../fixtures/mock-lsp)) records its own
cgroup on start. Capped at `512m` it recorded `…/puku-tool-memory`; the uncapped control recorded the parent
`run-….scope` (`G-lsp-capped-512m`, `G-lsp-control-unset`).

## H. MCP happy path

A minimal stdio MCP server's `add` tool returned `42` for 17 + 25, and the server process was in
`puku-tool-memory`.

## I. Search regression

Same prompt with the cap on and off returned the same three files; one run each, so timing is indicative only.
Grep count mode over 300 files returned 300 twice (`GR-count-mode-300-files`).

## J. False messages and cancel

- `echo hello` → exit 0, no memory-limit text.
- Esc cancel of `sleep` in the interactive CLI: 3 of 3 clean (`J2-esc-cancel-run2/3` recorded).
- SIGINT to the whole `-p` process: 3 of 3 orphans, still inside the cap (`J2-sigint-edge-run1..3`).

## Extra experiments (not in the guide)

| ID | Experiment | Result |
|---|---|---|
| `LC-*` | launch contexts × limit | cap applies only under a user scope with a valid value ([launch-context.md](launch-context.md)) |
| `CV-*` | limit syntax | units and bytes work; `50%`, `abc`, `0` disable the cap (finding 3) |
| `CS-*`, `CS2-*` | two concurrent sessions | the later session rewrites the limit (finding 1) |
| `DT-detached-children` | `setsid sleep` and `nohup sleep` through the Bash tool | both inside `puku-tool-memory`; both outlive the CLI |
| `SW-*` | 50 / 300 / 700 MiB under 512 MiB | counters track; 700 MiB runs with ~514 MiB in swap (finding 4) |

## K. Other platforms

N/A: Linux only.
