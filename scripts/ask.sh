#!/bin/bash
# ask.sh "<prompt>"  - one non-interactive puku-cli turn with only the Bash tool allowed.
# Option order matters: --allowedTools is variadic, so the prompt goes after "--".
cd "$(dirname "$0")/.." || exit 1
timeout "${ASK_TIMEOUT:-150}" puku-cli -p --output-format text --allowedTools "Bash" -- "$1" < /dev/null 2>&1 \
  | grep -v -E 'Sandbox disabled|Commands will run WITHOUT|^$'
