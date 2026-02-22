#!/usr/bin/env bash
set -euo pipefail

PLUGIN_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILLS_SRC="$PLUGIN_DIR/skills"
SKILLS_DST="$HOME/.claude/skills"

echo "MAS installer"
echo "Plugin dir: $PLUGIN_DIR"
echo ""

# Create destination if it doesn't exist
mkdir -p "$SKILLS_DST"

# Remove old symlinks pointing to this plugin's skills
for existing in "$SKILLS_DST"/mas*; do
    if [ -L "$existing" ]; then
        target="$(readlink "$existing")"
        if [[ "$target" == "$SKILLS_SRC"* ]]; then
            echo "Removing old symlink: $existing"
            rm "$existing"
        fi
    fi
done

# Create new symlinks for each skill directory
for skill_dir in "$SKILLS_SRC"/*/; do
    skill_name="$(basename "$skill_dir")"
    link="$SKILLS_DST/$skill_name"
    ln -s "$skill_dir" "$link"
    echo "Linked: $link -> $skill_dir"
done

echo ""
echo "----------------------------------------------------------------------"
echo "ACTION REQUIRED: Add hooks to ~/.claude/settings.json"
echo ""
echo "Claude Code does not allow automated edits to settings.json."
echo "Open ~/.claude/settings.json and merge in the following JSON."
echo ""
echo "If the file already has a \"hooks\" key, merge the inner keys."
echo "If the file is empty or missing, paste the entire block below."
echo ""
cat <<EOF
{
  "hooks": {
    "PreToolUse": [
      {
        "matcher": "Bash",
        "hooks": [
          {
            "type": "command",
            "command": "bash $PLUGIN_DIR/hooks/pre-tool-use.sh"
          }
        ]
      }
    ],
    "SessionStart": [
      {
        "matcher": "",
        "hooks": [
          {
            "type": "command",
            "command": "bash $PLUGIN_DIR/hooks/session-start.sh"
          }
        ]
      }
    ]
  }
}
EOF
echo ""
echo "----------------------------------------------------------------------"
echo ""
echo "MAS installed. Try: /mas <goal>"
