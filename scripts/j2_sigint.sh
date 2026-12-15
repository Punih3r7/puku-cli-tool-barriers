#!/bin/bash
# j2_sigint.sh - start `sleep <unique>` via `puku-cli -p`, send SIGINT to the CLI only, report orphans, kill them.
cd "$(dirname "$0")/.." || exit 1
marker="sleep 2$((RANDOM%80+10))"
setsid systemd-run --user --scope -q env PUKU_CLI_TOOL_MEMORY_LIMIT=512m timeout -s INT 22 \
  puku-cli -p --output-format text --allowedTools "Bash" -- "Use the Bash tool to run exactly: $marker" < /dev/null > /dev/null 2>&1 &
for i in $(seq 40); do sleep 1; pgrep -f "^$marker\$" >/dev/null && break; done
pid=$(pgrep -f "^$marker\$" | head -1); echo "marker: $marker  sleep pid: ${pid:-NOT STARTED}  cgroup: $( [ -n "$pid" ] && cut -d: -f3 /proc/$pid/cgroup)"
sleep 26
left=$(pgrep -f "^$marker\$"); wrap=$(pgrep -f "eval '$marker'")
echo "after SIGINT to the CLI -> leftover sleep: [${left:-none}]  leftover wrapper: [${wrap:-none}]"
for p in $left $wrap; do echo "  orphan $p parent=$(ps -o ppid= -p $p | tr -d ' ') cgroup=$(cut -d: -f3 /proc/$p/cgroup)"; kill $p 2>/dev/null; done
