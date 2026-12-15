#!/bin/bash
# j2_interactive.sh - drive an interactive puku-cli in tmux, start `sleep 300`, press Esc,
# then report leftovers. Prints one result block. Needs tmux and systemd-run --user.
cd "$(dirname "$0")/.." || exit 1
tag=$$; sess=j2_$tag; marker="sleep 3$((RANDOM%90+10))"      # unique sleep length, easy to match
tmux new-session -d -s $sess -x 150 -y 45 -c "$PWD" \
  "systemd-run --user --scope -q env PUKU_CLI_TOOL_MEMORY_LIMIT=512m puku-cli"
for i in $(seq 20); do sleep 1; tmux capture-pane -t $sess -p | grep -q 'wants to use your browser' && { tmux send-keys -t $sess Enter; sleep 2; break; }; tmux capture-pane -t $sess -p | grep -q 'for commands' && break; done
sleep 3
tmux send-keys -t $sess "Use the Bash tool to run exactly: $marker"; sleep 1; tmux send-keys -t $sess Enter
for i in $(seq 40); do sleep 1; pgrep -f "^$marker\$" >/dev/null && break; done
pid=$(pgrep -f "^$marker\$" | head -1)
echo "marker:            $marker"
echo "sleep pid:         ${pid:-NOT STARTED}"
[ -n "$pid" ] && echo "its cgroup:        $(cut -d: -f3 /proc/$pid/cgroup)"
sleep 2; tmux send-keys -t $sess Escape; sleep 6
echo "message after Esc: $(tmux capture-pane -t $sess -p | grep -E 'Interrupted|rror|memory' | tail -2 | tr -s ' ' | tr '\n' '|')"
echo "leftover sleep:    [$(pgrep -af "^$marker\$" | grep -v pgrep | tr '\n' ';')]"
echo "leftover wrapper:  [$(pgrep -af "eval '$marker'" | grep -v pgrep | tr '\n' ';')]"
tmux send-keys -t $sess '/exit' Enter; sleep 2; tmux kill-session -t $sess 2>/dev/null
