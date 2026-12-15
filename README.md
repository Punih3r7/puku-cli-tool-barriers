# puku-cli-tool-barriers

Hands-on QA of the **tool-subprocess memory cap** in **Puku CLI v1.8.70-staging-3** (issue #558):
does `PUKU_CLI_TOOL_MEMORY_LIMIT` really fence in the processes the CLI starts for Bash, LSP and MCP?

- **Host:** Kali Linux (native), kernel 7.2.15, 7.1 GiB RAM, 7.3 GiB swap, cgroup v2
- **Guide followed:** "QA: Memory cgroup (issue #558)", sections A–L, plus extra experiments (below)
- **Every claim here points at a file in [`evidence/`](evidence/)** (screenshots, a 1 Hz log, or a raw
  command record). Anything I did not observe directly is marked as inferred.

## Verdict: the cap works, but only under conditions the CLI does not tell you about

When `puku-cli` runs under a systemd **user** scope and the variable holds a valid size, every tool
process (shell, nested shell, detached child, MCP server, language server) lands in
`…/app.slice/puku-tool-memory`, its memory is charged there, and a runaway is OOM-killed with exit 137.
All of the following were measured, not assumed.

### What can go wrong (details in [docs/findings.md](docs/findings.md))

| Finding | Severity | One-line evidence |
|---|---|---|
| **shared-cgroup**: every session of a user shares one cgroup, and the last session to start rewrites the limit of the others, even while they run | Medium | a session started at 512m ended at **64m**; a 64m session was raised to **1g** by a later session (`CS-*`, `CS2-*`) |
| **silent-disable**: if the CLI is not under `user@.service` (e.g. a plain login session) the cap is switched off with no warning in normal output | Medium | tool stayed in `session-2.scope`; debug log says `tool cgroup: disabled (EACCES …)` (`LC-login-512m`, `A3-…`) |
| **bad-value**: `50%`, `abc` and `0` also disable the cap silently | Medium | `memory.max=max` for all three (`CV-*`) |
| **swap-overflow**: with swap on, the cap throttles and swaps instead of killing | Low–Medium | 700 MiB under a 512 MiB cap finished with 514 MiB in swap and no kill; with swap off the same limit killed (exit 137) (`SW-*`, stage E) |
| **sigint-orphans**: killing the whole CLI (`-p` mode, SIGINT) leaves the running tool and its wrapper behind (still inside the cap) | Low | 3 of 3 runs (`J2-sigint-edge-*`); the interactive Esc cancel left nothing, 3 of 3 (`J2-esc-cancel-*`) |

Smaller observations: the shared cgroup is never removed and keeps the last limit; LSP spawn errors are
shown only in the debug log and carry an internal wrapper fragment; one spawn-time "pid is not in the
cgroup" debug warning appeared although the tool did end up inside it.

## Results against the guide

| Section | What | Result |
|---|---|---|
| A | Host eligibility, delegation, log line | Pass. `cgroup2fs`; `CAN_MIGRATE` under any user scope; log line `tool cgroup: …limit=…` found |
| B | Shell and nested shell | Pass |
| C | `memory.current` is charged | Pass: 8 KB → ~88 MB → 8 KB |
| D | `512m`, `off`, unset, `default` | Pass (all four); `default` = MemTotal − 2 GiB here, keywords case-insensitive |
| E | OOM under 32m | Pass **with swap off**; with swap on no kill |
| F | Missing binary | F1 (LSP) pass, error in debug log only; F2 (MCP) pass in ~1 s |
| G | LSP happy path | Pass with a mock language server plugin |
| H | MCP happy path | Pass |
| I | Search regression | Pass (Grep count mode also checked) |
| J | False "memory limit" messages | Pass |
| K | Other platforms | N/A (Linux only) |

## Beyond the guide

| ID prefix | Experiment |
|---|---|
| `LC-` | same probe from four launch contexts × limit set/unset |
| `A2-probe-` | delegation probe per launch context |
| `CV-` | limit syntax: units, bytes, percentages, junk |
| `CS-`, `CS2-` | two concurrent sessions with different limits (both directions) |
| `DT-` | detached children (`setsid`, `nohup`) |
| `SW-` | allocation sweep 50 / 300 / 700 MiB under a 512 MiB cap |
| `J2-` | Esc cancel and SIGINT edge case, repeated |
| `G-`, `F1-` | mock language server: placement, control, missing binary |

## Repository layout

| Path | Contents |
|---|---|
| [docs/launch-context.md](docs/launch-context.md) | The launch-context matrix and how to tell which you are in |
| [docs/findings.md](docs/findings.md) | The findings above in full, with reproduction steps |
| [docs/stages.md](docs/stages.md) | Chronological notes for sections A–K and the extra experiments |
| [docs/signoff.md](docs/signoff.md) | The guide's sign-off table, filled in |
| [docs/evidence-index.md](docs/evidence-index.md) | Which file proves which claim |
| [report/Puku-CLI-QA-Report.pdf](report/Puku-CLI-QA-Report.pdf) | PDF overview with screenshots |
| [evidence/](evidence/) | `screenshots/`, `logs/` (1 Hz section C log), `raw/` (one record per command) |
| [scripts/](scripts/) | `capture.sh` (evidence recorder), `in_context.sh`, `ask.sh`, probes, tmux driver |
| [fixtures/mock-lsp/](fixtures/mock-lsp/) | The mock language server plugin |

## Reproduce the headline result in a few commands

```bash
systemd-run --user --scope bash            # any user scope works; Delegate=yes is not needed
export PUKU_CLI_TOOL_MEMORY_LIMIT=512m
puku-cli -p --allowedTools "Bash" -- 'Use the Bash tool to run exactly: cat /proc/self/cgroup'
# expect: …/app.slice/puku-tool-memory
```

Run the same `puku-cli -p` line from a plain login shell and the path stays in `session-N.scope`.

## How the testing was done

I ran the guide's sections A–E and the setup by hand in a terminal. The extra experiments, F, G, H, I,
J1 and the repeated J2 runs were scripted: `puku-cli -p` for single turns and a `tmux`-driven
interactive session for the Esc cancel. `scripts/capture.sh` stores the command, exit status, duration
and output of each scripted run in `evidence/raw/`. Each scripted turn costs a small amount of
model usage, and model wording is not treated as evidence, only the cgroup counters and files.

## Observed vs inferred

- **Observed:** every cgroup path, counter, exit code and file content quoted in these notes.
- **Inferred:** that the CLI starts tools through a shell wrapper that joins the cgroup before `exec`
  (suggested by the error text `…/puku-tool-memory: 1: exec: … not found`); that overflow went to swap
  because `memory.swap.max` is unlimited (supported by `memory.swap.current`, no other cause tested).
- **Single observations:** the spawn-time "pid is not in the cgroup" warning, and all timings.

## Limits

One host and one distribution; no macOS, no WSL, no low-RAM machine; only a self-written mock language
server and a self-written MCP server; no long-duration leak run; `swapoff`/`swapon` was used once to reach
the OOM path.
