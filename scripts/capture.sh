#!/bin/bash
# capture.sh <id> <command...>
# Runs a command and stores it as evidence/raw/<id>.txt with a small header:
# the command line, its exit status, and how many seconds it took.
# The recorded output is exactly what the command printed (stdout and stderr merged).
set -u
id=$1; shift
out="$(dirname "$0")/../evidence/raw/${id}.txt"
start=$(date +%s.%N)
body=$("$@" 2>&1); rc=$?
secs=$(echo "$(date +%s.%N) - $start" | bc)
{
  echo "id:      $id"
  echo "command: $*"
  echo "exit:    $rc"
  printf 'seconds: %.2f\n' "$secs"
  echo "----- output -----"
  echo "$body"
} > "$out"
echo "$body"
exit $rc
