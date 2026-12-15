# Findings and observations

## Issues for the Puku team

### 1. With swap enabled, a low cap does not kill the tool (Low / Medium)

- **Setup:** `PUKU_CLI_TOOL_MEMORY_LIMIT=32m`, host with 7.3 GiB swap, 200 MB allocation.
- **Expected (guide E):** command fails, often exit 137, `oom_kill` increases.
- **Actual:** command completed. `memory.max` was 32 MiB and the limit was hit 693 times, but
  the overflow (about 177 MiB) went to swap. `oom_kill` stayed 0.
- **Cause:** the tool cgroup leaves `memory.swap.max` at `max`, so the cap limits resident memory
  only.
- **Check:** with swap off the same test gave exit 137 and `oom_kill` = 1.
- **Question for the team:** should the cap also bound swap (`memory.swap.max`), or is
  swap-backed overflow intended?

### 2. Killing the whole CLI (SIGINT, `-p` mode) leaves tool processes running (Low)

- `sleep 300` started through the Bash tool, then SIGINT sent to the `puku-cli -p` process after 25 s.
- Two `sleep 300` processes with their `bash -c` wrappers were still running inside
  `puku-tool-memory` afterwards, until killed manually.
- **Not reproduced with the guide's method:** the interactive Esc cancel leaves nothing behind
  (verified with `pgrep` and an empty `cgroup.procs`). So this only affects killing the CLI itself,
  not cancelling a command.

## Guide / documentation mismatches

- **F1:** the guide says to configure an LSP server in user/project settings. The CLI reports LSP
  config is plugin-only, so that step cannot be followed as written.
- **A2:** on a normal Kali login shell the guide's probe crashes with `PermissionError` instead of
  printing `NO_DELEGATION`. It would be friendlier to catch that error.
- **Delegation:** a `systemd-run --user --scope -p Delegate=yes` step is needed on hosts where the
  login session is not delegated. Worth adding to the guide.

## Minor observations

- `puku-cli mcp list` shows only "Failed to connect"; the ENOENT reason appears in
  `mcp doctor`.
- The cap works as intended for explicit `512m`; `default` on a 7.1 GiB host also applied the cap.
- The cgroup sits at `app.slice/puku-tool-memory`, next to (not inside) the user's delegated scope.
- Install needed `/login` before the first prompt. The AI service returned one transient
  `API Error 500` during testing. Neither is related to the cgroup feature.
- The CLI's AI agent sometimes tried to "fix" the cgroup by writing to `cgroup.procs` or using
  `systemd-run`, and wrongly called `puku-tool-memory` an "orphaned cgroup". Test prompts should say
  "no cgroup edits and no systemd-run".

## Not covered

- G (LSP happy path) and F1: no LSP plugin available.
- D `default` on a low-RAM machine, and K (macOS): not available.
- Long-duration leak testing beyond the individual test runs.
