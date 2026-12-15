# Stage-by-stage testing notes

Release under test: `puku-cli --version` → `1.8.70-staging-3 (puku-cli)`.

## Stage 0: Clean install

1. Found the old build (1.8.69) with `puku-cli --version`.
2. Backed up config: `cp -r ~/.puku-cli ~/.puku-cli.bak`.
3. Removed the symlink `/usr/local/bin/puku-cli` (it pointed into
   `~/.local/share/puku-cli/versions/1.8.69`) and the old `~/.local/share/puku-cli` and
   `~/.puku-cli` folders. Some files were root-owned from the earlier install, so `sudo rm -rf`
   was needed.
4. Installed as a normal user:
   `curl -fsSL https://puku-cli.pkgs.puku.sh/install.sh | PUKU_VERSION=v1.8.70-staging-3 bash`
5. Declined the optional sandbox host packages (bubblewrap, socat, ripgrep); not needed for the
   cgroup tests.
6. Verified: version prints `1.8.70-staging-3`; symlink points to `versions/1.8.70-staging-3`.

## Stage A: Host eligibility

- **A1:** `stat -fc %T /sys/fs/cgroup/` → `cgroup2fs`.
- **A2 (plain login shell):** the guide's probe crashed with
  `PermissionError: [Errno 13]` on `probe.mkdir()`, meaning no delegation for this user.
- **A2 (after `systemd-run --user --scope -p Delegate=yes -p MemoryMax=infinity bash`):**
  `RESULT: CAN_MIGRATE`. All sections became testable.
- Tip: run the lines one at a time. Pasting them together loses the lines after `systemd-run`.

## Stage B: Shell cgroup membership

Run through puku-cli's Bash tool with `PUKU_CLI_TOOL_MEMORY_LIMIT=512m`:

```
python3 -c "print(open('/proc/self/cgroup').read().strip())"
bash -c 'python3 -c "print(open(\"/proc/self/cgroup\").read().strip())"'
```

Both print `0::/user.slice/user-1000.slice/user@1000.service/app.slice/puku-tool-memory`.
Running the same commands in my own shell (not through puku-cli) shows my delegated scope
instead, which is expected. Only processes Puku spawns are moved. **Pass.**

## Stage C: Memory is charged to the cap

80 MB allocation for 120 s through the Bash tool, with `memory.current` watched from a second
terminal and logged once a second (`evidence/logs/section-c-memory-current-log.txt`):

| Phase | `memory.current` | `cgroup.procs` |
|---|---|---|
| Before | 8,192 | empty |
| During (~2 min) | 88,117,248 – 88,408,064 | two PIDs |
| After | 86,016, then 8,192 | empty |

In the raw log, the `pypid` and `pycg` columns are always empty or `-`: my process matcher could not
see the Python process, so ignore them. The `mem=` and `procs=` columns are the evidence.

The jump is about 84 MiB, which matches the 80 MB buffer plus interpreter overhead. The process was
placed in the cgroup automatically with no manual cgroup edits. **Pass.**
Screenshots: `02-…88117248`, `04-…8192`.

Earlier attempts were not valid and are not counted: one read the counter only after the process
had exited, one was during an API 500 outage, one ran after a reboot had destroyed the delegated
scope, and one was derailed when the CLI's agent tried to move processes by hand.

## Stage D: Environment modes

Each in a delegated shell, same cgroup print command as B:

| `PUKU_CLI_TOOL_MEMORY_LIMIT` | Cgroup line | Result |
|---|---|---|
| `512m` | `…/puku-tool-memory` | Pass |
| `off` | `…/run-…scope` (no `puku-tool-memory`) | Pass |
| unset | `…/run-…scope` (no `puku-tool-memory`) | Pass |
| `default` (7.1 GiB RAM) | `…/puku-tool-memory` | Pass |
| `default` on a small VM (<3 GiB) | not tested | N/A |

## Stage E: OOM under a low cap

`PUKU_CLI_TOOL_MEMORY_LIMIT=32m`, then a 200 MB allocation.

- **Swap on (7.3 GiB):** the command **finished normally**. `memory.max` = 33,554,432,
  `memory.events` `max` = 693, `memory.swap.peak` = 186,032,128, but `oom_kill` = 0. Pages were
  swapped out instead of the process being killed. (Screenshot `05`.)
- **Swap off (`sudo swapoff -a`):** the command was killed with **exit 137**. `oom_kill` went
  0 → 1 and `oom` = 1. This confirms the cap triggers a real cgroup OOM kill.
- Swap was turned back on afterwards (`sudo swapon -a`).

## Stage F: Missing binary

- **F2 (MCP):** `.mcp.json` pointing at `/no/such/mcp-binary`, run with the cap on.
  `puku-cli mcp list` → `✗ Failed to connect` in **0.99 s**.
  `puku-cli mcp doctor broken-mcp` → `ENOENT: no such file or directory, posix_spawn
  '/no/such/mcp-binary'` in **1.0 s**. **Pass.**
- **F1 (LSP):** N/A. The CLI reports that LSP servers are configured only through plugins
  (`<plugin>/.lsp.json` or `plugin.json` → `lspServers`), so the guide's "user/project settings"
  step cannot be followed.

## Stage G: LSP happy path

N/A: no LSP plugin installed.

## Stage H: MCP happy path

Wrote a minimal stdio MCP server with an `add` tool and ran
`puku-cli -p … "Call the add tool … a=17 b=25"` with the cap on. Result `42`. The server's
`/proc/self/cgroup` was `…/app.slice/puku-tool-memory`. **Pass.**

## Stage I: Search regression

Same prompt (find files containing `NEEDLE_FOUND`) with the cap on and off: both returned the same
three files. 8.3 s vs 6.5 s, which is within model-latency noise on a single run. **Pass.**

## Stage J: False "memory limit" messages

- **J1:** `echo hello` → `hello`, `exit=0`, tool in `puku-tool-memory`, no memory-limit text. **Pass.**
- **J2 (interactive, the guide's method):** ran the CLI in a terminal with the cap on, asked it to
  run `sleep 300` (process confirmed in `puku-tool-memory`), then pressed **Esc**. The CLI showed
  `Interrupted · What should puku-cli do instead?`, with no memory-limit or OOM wording. No
  `sleep 300` remained, `cgroup.procs` was empty, and `oom_kill` stayed at 1 (the earlier kill from
  stage E). **Pass.**
- **J2 (edge case, `-p` print mode):** sending SIGINT to the whole CLI process while `sleep 300`
  ran left the `sleep` processes and their bash wrappers running inside `puku-tool-memory` after
  the CLI exited (killed manually). No false OOM message appeared. See findings.

## Stage K: Other platforms

N/A: Linux only.
