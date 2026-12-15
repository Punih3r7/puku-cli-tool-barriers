# Delegated shell setup (run each line ONE AT A TIME)

A plain Kali login shell cannot create child cgroups (`PermissionError` in A2).
Ask systemd for a delegated scope first:

    systemd-run --user --scope -p Delegate=yes -p MemoryMax=infinity bash
    python3 scripts/a2_probe.py            # expect: RESULT: CAN_MIGRATE
    export PUKU_CLI_TOOL_MEMORY_LIMIT=512m
    puku-cli

Pasting all lines at once does not work: after the first line a new shell starts
and the pasted lines never reach it.
The scope does not survive a reboot.
