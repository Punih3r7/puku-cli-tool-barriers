# Sign-off (guide template, filled in)

**Release version tested:** `1.8.70-staging-3 (puku-cli)`

**OS / RAM / A2 result:** Kali Linux (native), kernel 7.2.15, 7.1 GiB RAM, 7.3 GiB swap /
`CAN_MIGRATE` (after `systemd-run --user --scope -p Delegate=yes`; `PermissionError` in a plain login shell)

**Tester / date:** Punish3r7 / December 14–15, 2026

| Section | Pass | Fail | N/A | Qualifier |
|---|---|---|---|---|
| A Host eligibility | ✓ | | | needed a delegated scope |
| B Shell cgroup membership | ✓ | | | plain and nested |
| C memory.current charging | ✓ | | | 8,192 → ~88.1 MB → 8,192 |
| D Env modes | ✓ | | | `default` tested at 7.1 GiB only |
| E OOM + messaging | ✓ | | | **passes only with swap off**; with swap on, no kill. Error wording not captured from the CLI itself |
| F Missing LSP/MCP | ✓ (F2) | | F1 | F2 via `mcp list` / `mcp doctor`, not the `/mcp` screen |
| G LSP happy | | | ✓ | no LSP plugin installed |
| H MCP happy | ✓ | | | self-written minimal stdio server, run with `-p` |
| I Search regression | ✓ | | | single run each; timing is indicative only |
| J False OOM messaging | ✓ | | | J1 and J2 (interactive Esc). Separate edge case: SIGINT to the whole CLI in `-p` mode leaves orphans |
| K Other platforms | | | ✓ | Linux only |

**Notes / blockers:**
- Finding 1: with swap on, a 32m cap does not kill the tool (`memory.swap.max` unlimited).
- Finding 2 (Low): `sleep 300` processes survived SIGINT sent to the whole CLI in `-p` mode. Not seen with the interactive Esc cancel.
- Transient `API Error 500` and a required `/login` during testing; unrelated to the feature.
