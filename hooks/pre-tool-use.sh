#!/usr/bin/env bash
# PreToolUse hook for MAS plugin
# Guards against accidental file overwrites when Claude uses the Write tool

set -euo pipefail

# Read hook data from stdin
hook_data=$(cat)

# Parse tool_name and file_path using python3
parsed=$(HOOK_DATA="$hook_data" python3 <<'PYEOF'
import json, sys, os

try:
    data = json.loads(os.environ["HOOK_DATA"])
except Exception:
    sys.exit(0)

tool_name = data.get("tool_name", "")
tool_input = data.get("tool_input", {})
file_path = tool_input.get("file_path", "")

print(tool_name)
print(file_path)
PYEOF
)

tool_name=$(echo "$parsed" | sed -n '1p')
file_path=$(echo "$parsed" | sed -n '2p')

# Only act if tool is Write and file already exists
if [ "$tool_name" != "Write" ] || [ -z "$file_path" ] || [ ! -e "$file_path" ]; then
    exit 0
fi

# Output warning JSON
GUARD_PATH="$file_path" python3 <<'PYEOF'
import json, os
file_path = os.environ["GUARD_PATH"]
msg = f"\u26a0\ufe0f GUARD: '{file_path}' already exists. Write overwrites completely. Use Edit for partial changes."
print(json.dumps({
    "hookSpecificOutput": {
        "hookEventName": "PreToolUse",
        "additionalContext": msg
    }
}))
PYEOF

exit 0
