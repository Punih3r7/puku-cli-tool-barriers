#!/bin/bash
# in_context.sh <login|app|deleg> <limit|unset> <command...>
# Runs a command from three kinds of launch context so the placement of puku-cli's
# tool processes can be compared:
#   login  - whatever cgroup the current shell is in (no systemd-run)
#   app    - a user scope without Delegate=yes (like a desktop app scope)
#   deleg  - a user scope with Delegate=yes
ctx=$1; lim=$2; shift 2
if [ "$lim" = unset ]; then envp=(env -u PUKU_CLI_TOOL_MEMORY_LIMIT); else envp=(env PUKU_CLI_TOOL_MEMORY_LIMIT=$lim); fi
case $ctx in
  login) exec "${envp[@]}" "$@" ;;
  app)   exec systemd-run --user --scope --quiet "${envp[@]}" "$@" ;;
  deleg) exec systemd-run --user --scope --quiet -p Delegate=yes -p MemoryMax=infinity "${envp[@]}" "$@" ;;
esac
