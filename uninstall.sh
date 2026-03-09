#!/bin/bash
# claude-code-heartbeat uninstaller
# Removes heartbeat hooks from Claude Code settings.json
# Usage: ./uninstall.sh

set -e

SETTINGS_FILE="${HOME}/.claude/settings.json"

if [ ! -f "$SETTINGS_FILE" ]; then
    echo "Settings file not found. Nothing to uninstall."
    exit 0
fi

cp "$SETTINGS_FILE" "${SETTINGS_FILE}.bak"

python3 << 'PYEOF'
import json, os

settings_file = f"{os.environ['HOME']}/.claude/settings.json"

with open(settings_file, 'r') as f:
    settings = json.load(f)

hooks = settings.get('hooks', {})
removed = 0

for event_type in ['PostToolUse', 'Stop']:
    entries = hooks.get(event_type, [])
    for entry in entries:
        hook_list = entry.get('hooks', [])
        before = len(hook_list)
        entry['hooks'] = [h for h in hook_list if 'claude_heartbeat' not in h.get('command', '')]
        removed += before - len(entry['hooks'])

with open(settings_file, 'w') as f:
    json.dump(settings, f, indent=2, ensure_ascii=False)

print(f"Removed {removed} heartbeat hook(s).")
PYEOF

echo "Uninstall complete. Backup saved to ${SETTINGS_FILE}.bak"
