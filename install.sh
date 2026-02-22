#!/usr/bin/env bash
set -euo pipefail

PLUGIN_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILLS_SRC="$PLUGIN_DIR/skills"
SKILLS_DST="$HOME/.claude/skills"
SETTINGS="$HOME/.claude/settings.json"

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

# Register MAS as a Claude Code plugin in ~/.claude/settings.json
python3 - "$SETTINGS" "$PLUGIN_DIR" <<'PYEOF'
import sys
import json
import os

settings_path = sys.argv[1]
plugin_path = sys.argv[2]

# Read existing settings or start fresh
if os.path.exists(settings_path):
    with open(settings_path, 'r') as f:
        try:
            settings = json.load(f)
        except json.JSONDecodeError:
            settings = {}
else:
    settings = {}

# Ensure "plugins" key exists as a list
if "plugins" not in settings:
    settings["plugins"] = []

if not isinstance(settings["plugins"], list):
    settings["plugins"] = []

# Append plugin path if not already present (idempotent)
if plugin_path not in settings["plugins"]:
    settings["plugins"].append(plugin_path)
    changed = True
else:
    changed = False

# Write back with consistent formatting
os.makedirs(os.path.dirname(settings_path), exist_ok=True)
with open(settings_path, 'w') as f:
    json.dump(settings, f, indent=2)
    f.write('\n')

if changed:
    print(f"Added {plugin_path} to plugins in {settings_path}")
else:
    print(f"Plugin already registered in {settings_path} (no change)")
PYEOF

# Create local .mas/skills/ directory for project-local overrides
MAS_LOCAL="$PLUGIN_DIR/.mas"
mkdir -p "$MAS_LOCAL/skills"

# Add .mas/ to .gitignore if not already present
GITIGNORE="$PLUGIN_DIR/.gitignore"
if [ ! -f "$GITIGNORE" ] || ! grep -qxF ".mas/" "$GITIGNORE"; then
    echo ".mas/" >> "$GITIGNORE"
    echo "Added .mas/ to .gitignore"
fi

# Ensure required tools are in allowedTools
python3 - "$SETTINGS" <<'PYEOF'
import sys
import json
import os

settings_path = sys.argv[1]
required_tools = ["Read", "Write", "Edit", "Bash", "Glob", "Grep", "Task", "WebSearch", "Skill"]

# Read existing settings or start fresh
if os.path.exists(settings_path):
    with open(settings_path, 'r') as f:
        try:
            settings = json.load(f)
        except json.JSONDecodeError:
            settings = {}
else:
    settings = {}

# Ensure "allowedTools" key exists as a list
if "allowedTools" not in settings or not isinstance(settings["allowedTools"], list):
    settings["allowedTools"] = list(required_tools)
else:
    # Merge: add missing tools, don't remove existing ones
    existing = set(settings["allowedTools"])
    for tool in required_tools:
        if tool not in existing:
            settings["allowedTools"].append(tool)

# Write back with consistent formatting
os.makedirs(os.path.dirname(settings_path), exist_ok=True)
with open(settings_path, 'w') as f:
    json.dump(settings, f, indent=2)
    f.write('\n')

print("✅ allowedTools configured (Task tool enabled for subagents)")
PYEOF

echo ""
echo "MAS installed. Try: /mas <goal>"
echo ""
echo "Plugin registered in ~/.claude/settings.json"
echo "Hooks will fire automatically on next Claude Code session"
