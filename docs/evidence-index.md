# Evidence index

Raw records are `evidence/raw/<id>.txt`: a header (command, exit status, seconds) then the exact output.

| Claim | File(s) |
|---|---|
| Tool lands in `puku-tool-memory` under a user scope; not under a login session | `LC-app-512m`, `LC-deleg-512m`, `LC-login-512m` |
| No cap when the variable is unset | `LC-deleg-unset`, `LC-login-unset` |
| Delegation probe per context | `A2-probe-login`, `A2-probe-app`, `A2-probe-deleg` |
| Debug log shows the limit, or says "disabled (EACCES …)" | `A3-debug-log-cgroup-lines` |
| Limit syntax | `CV-64m`, `CV-1g`, `CV-100M`, `CV-33554432`, `CV-1m`, `CV-50_`, `CV-abc`, `CV-0` |
| `default` limit value; keyword case | `CV-mode-default`, `CV-mode-DEFAULT`, `CV-mode-Off`, `CV-mode-OFF` |
| Later session rewrites the limit | `CS-sessionA-512m`, `CS-sessionB-64m`, `CS2-strict-A-64m`, `CS2-loose-B-1g` |
| Detached children stay in the cgroup and outlive the CLI | `DT-detached-children` |
| Allocation sweep under 512 MiB | `SW-alloc-50mb-cap512m`, `SW-alloc-300mb-cap512m`, `SW-alloc-700mb-cap512m` |
| Esc cancel leaves nothing | `J2-esc-cancel-run2`, `J2-esc-cancel-run3` |
| SIGINT to the whole CLI leaves orphans | `J2-sigint-edge-run1`, `-run2`, `-run3` |
| LSP placement and control | `G-lsp-capped-512m`, `G-lsp-control-unset` |
| LSP missing binary | `F1-lsp-missing-binary`, `F1-lsp-missing-binary-debuglog` |
| Grep count mode | `GR-count-mode-300-files` (copied from the terminal) |
| Section C charging | `../logs/section-c-memory-current-log.txt`, screenshots 01–04 |
| Swap on: no kill at 32m | screenshot 05; swap off needed (screenshot 06) |

Not recorded as raw files, observed live: the first interactive Esc cancel, sections B and D by hand,
the swap-off OOM kill (exit 137, `oom_kill` 0 → 1), the MCP happy path and search comparison.
