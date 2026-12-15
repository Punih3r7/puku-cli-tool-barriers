# puku-cli-tool-barriers

QA notes and evidence for **Puku CLI v1.8.70-staging-3**, tool-subprocess memory cgroup (issue **#558**).

- **Tested:** December  2026
- **Host:** Kali Linux (native, not WSL), kernel 7.2.15, 7.1 GiB RAM, 7.3 GiB swap, cgroup v2
- **Guide followed:** "QA: Memory cgroup (issue #558)", sections A–L

## Overall result: PASS, with notes

The tool cgroup `puku-tool-memory` is created and populated automatically, charges memory
correctly, and kills the process (exit 137) when the cap is exceeded. Two behaviours need the
team's attention (see [docs/findings.md](docs/findings.md)).

| Section | What | Result |
|---|---|---|
| A | Host eligibility (cgroup v2 + delegation) | Pass (needed a delegated `systemd-run` scope) |
| B | Shell and nested shell inside `puku-tool-memory` | Pass |
| C | `memory.current` is charged | Pass (8 KB → ~88 MB → 8 KB) |
| D | Env modes: `512m`, `off`, unset, `default` | Pass (all four) |
| E | OOM under a 32m cap | Pass with swap off; **no kill with swap on** |
| F | Missing LSP/MCP binary | F2 pass (~1 s, ENOENT); F1 N/A |
| G | LSP happy path | N/A (no LSP plugin installed) |
| H | MCP stdio happy path | Pass |
| I | Search/Grep regression | Pass |
| J | False "memory limit" messages | Pass (J1, J2 via Esc); `-p` SIGINT edge case in findings |
| K | Other platforms | N/A (Linux only) |

## Repository layout

| Path | Contents |
|---|---|
| [docs/stages.md](docs/stages.md) | Stage-by-stage notes: what I ran, what I saw |
| [docs/findings.md](docs/findings.md) | Issues, observations and caveats |
| [docs/signoff.md](docs/signoff.md) | The guide's sign-off table, filled in |
| [report/Puku-CLI-QA-Report.pdf](report/Puku-CLI-QA-Report.pdf) | PDF overview with screenshots |
| [evidence/screenshots/](evidence/screenshots) | Terminal screenshots |
| [evidence/logs/](evidence/logs) | Raw 1-second `memory.current` log for section C |
| [scripts/](scripts) | Delegation probe, cgroup logger, delegated-shell setup |

## Reproduce the core test (section C)

Run each line on its own. See [scripts/setup_delegated_shell.md](scripts/setup_delegated_shell.md).

```bash
systemd-run --user --scope -p Delegate=yes -p MemoryMax=infinity bash
python3 scripts/a2_probe.py          # RESULT: CAN_MIGRATE
export PUKU_CLI_TOOL_MEMORY_LIMIT=512m
puku-cli
```

In a second terminal, start `scripts/cgroup_logger.sh`, then ask puku-cli to run:

```
python3 -c "import time; b=bytearray(80*1024*1024); b[0]=1; time.sleep(120)"
```

`memory.current` should rise to about 88 MB and `cgroup.procs` should list the process.

## Observed vs inferred

- **Observed directly:** cgroup paths, `memory.current` values, exit codes (137), `oom_kill`
  counters, ENOENT messages, and the MCP tool result. Each is backed by a screenshot, log, or the
  exact command in [docs/stages.md](docs/stages.md).
- **Inferred, not proven:** that swap absorbed the overflow when swap was on (supported by
  `memory.swap.peak`, but I did not test alternative explanations); the cause of the leftover `sleep`
  processes after SIGINT (seen only when the whole CLI is killed; not seen with the Esc cancel).
- **Single runs:** timing comparisons (section I) were one run each and are indicative only.

## Limits

No LSP plugin, no macOS, no low-RAM host, no long-duration leak run. See
[docs/findings.md](docs/findings.md) for the full list and [docs/signoff.md](docs/signoff.md) for the
filled-in sign-off table.

## How the testing was done

Sections A–E and the setup were run by hand in the terminal. F2 (`puku-cli mcp list` / `mcp doctor`),
H, I and J1 were run non-interactively (`puku-cli -p`) from inside delegated scopes with the cap
set. J2 was run in an interactive session driven through `tmux`, with a real Esc keypress.
Where this differs from the guide's wording, the stage notes say so.
