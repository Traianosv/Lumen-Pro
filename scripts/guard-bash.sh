#!/usr/bin/env bash
# PreToolUse hook: blocks dangerous Bash commands and access to secrets.
# Hook input/exit-code contract: https://code.claude.com/docs/en/hooks
# Exit code 2 blocks the tool call and shows stderr to Claude.
set -euo pipefail
cmd=$(python3 -c 'import json,sys; print(json.load(sys.stdin).get("tool_input",{}).get("command",""))')
for pat in 'rm -rf /' 'git push --force' 'git push -f' 'git reset --hard' 'secrets/' '.p12' '.mobileprovision'; do
  if [[ "$cmd" == *"$pat"* ]]; then
    echo "Blocked by scripts/guard-bash.sh: command contains '$pat'. Ask the user to run it themselves." >&2
    exit 2
  fi
done
exit 0
