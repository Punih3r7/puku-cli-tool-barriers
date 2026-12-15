# Sign-off (guide template, filled in)

**Release version tested:** `1.8.70-staging-3 (puku-cli)`

**OS / RAM / A2 result:** Kali Linux (native), kernel 7.2.15, 7.1 GiB RAM, 7.3 GiB swap /
`CAN_MIGRATE` under any user systemd scope; `NO_DELEGATION` in a plain login shell

**Tester:** Punish3r7

| Section | Pass | Fail | N/A | Qualifier |
|---|---|---|---|---|
| A Host eligibility | ✓ | | | any user scope works; login shell does not. A3 log line found |
| B Shell cgroup membership | ✓ | | | plain and nested |
| C memory.current charging | ✓ | | | 8,192 → ~88.1 MB → 8,192 |
| D Env modes | ✓ | | | `default` tested at 7.1 GiB only (applied MemTotal − 2 GiB = 5,483,859,968 B). Invalid values (`50%`, `abc`, `0`) disable the cap silently |
| E OOM + messaging | ✓ | | | **passes only with swap off**; with swap on, no kill. Error wording from the CLI itself not captured |
| F Missing LSP/MCP | ✓ | | | F1 via a mock plugin, error visible only in the debug log; F2 via `mcp list` / `mcp doctor` |
| G LSP happy | ✓ | | | mock language server, with an uncapped control |
| H MCP happy | ✓ | | | self-written stdio server |
| I Search regression | ✓ | | | single run each; timing indicative. Count mode over 300 files correct |
| J False OOM messaging | ✓ | | | J1 and J2 (Esc, 3 of 3). `-p` + SIGINT leaves orphans (3 of 3) |
| K Other platforms | | | ✓ | Linux only |

**Notes / blockers:**
- Findings 1–5 in [findings.md](findings.md): shared-cgroup, silent-disable, bad-value, swap-overflow,
  sigint-orphans. None blocks the feature working on an eligible launch, but findings 1–3 mean the operator
  is not told when the cap is not what they set.
- Transient `API Error 500` and a required `/login` during testing; unrelated to the feature.
- `swapoff` / `swapon` used once to reach the OOM path; swap restored afterwards.
