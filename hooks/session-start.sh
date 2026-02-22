#!/usr/bin/env bash
# SessionStart hook for MAS (Multi-Agent System) plugin

set -euo pipefail

# Determine plugin root directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"
PLUGIN_ROOT="${CLAUDE_PLUGIN_ROOT:-$(cd "${SCRIPT_DIR}/.." && pwd)}"

# Escape string for JSON embedding using bash parameter substitution.
escape_for_json() {
    local s="$1"
    s="${s//\\/\\\\}"
    s="${s//\"/\\\"}"
    s="${s//$'\n'/\\n}"
    s="${s//$'\r'/\\r}"
    s="${s//$'\t'/\\t}"
    printf '%s' "$s"
}

# Read SKILL.md content, handle missing file gracefully
skill_file="${PLUGIN_ROOT}/skills/mas/SKILL.md"
if [ -f "$skill_file" ]; then
    skill_content=$(cat "$skill_file")
else
    skill_content="(MAS SKILL.md not found at ${skill_file})"
fi

skill_escaped=$(escape_for_json "$skill_content")

# Output context injection as JSON
cat <<EOF
{
  "hookSpecificOutput": {
    "hookEventName": "SessionStart",
    "additionalContext": "MAS plugin active. Use /mas <goal> to start SDLC automation.\n\n${skill_escaped}"
  }
}
EOF

exit 0
