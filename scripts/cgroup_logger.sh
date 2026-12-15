#!/bin/bash
# Samples the Puku tool cgroup once a second for 5 minutes.
# Start it BEFORE sending the 80 MB allocation prompt to puku-cli.
P=/sys/fs/cgroup/user.slice/user-$(id -u).slice/user@$(id -u).service/app.slice/puku-tool-memory
OUT=${1:-cgroup_log.txt}; : > "$OUT"
for i in $(seq 300); do
  echo "$(date +%T) mem=$(cat $P/memory.current 2>&1) procs=[$(tr '\n' ' ' < $P/cgroup.procs 2>&1)]" >> "$OUT"
  sleep 1
done
