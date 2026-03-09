#!/bin/bash
# claude-code-heartbeat installer
# Adds heartbeat hooks to Claude Code settings.json
# Usage: ./install.sh

set -e

SETTINGS_FILE="${HOME}/.claude/settings.json"

echo "claude-code-heartbeat installer"
echo "================================"
echo ""

# Check if settings.json exists
if [ ! -f "$SETTINGS_FILE" ]; then
    echo "Error: Claude Code settings not found at $SETTINGS_FILE"
    echo "Make sure Claude Code is installed and has been run at least once."
    exit 1
fi

# Check if already installed
if grep -q "claude_heartbeat" "$SETTINGS_FILE" 2>/dev/null; then
    echo "Heartbeat hooks are already installed."
    echo "To reinstall, run: ./uninstall.sh first"
    exit 0
fi

# Backup
cp "$SETTINGS_FILE" "${SETTINGS_FILE}.bak"
echo "Backed up settings to ${SETTINGS_FILE}.bak"

# Use python3 to safely modify JSON (available on macOS and most Linux)
python3 << 'PYEOF'
import json
import sys

settings_file = sys.argv[1] if len(sys.argv) > 1 else f"{__import__('os').environ['HOME']}/.claude/settings.json"

with open(settings_file, 'r') as f:
    settings = json.load(f)

hooks = settings.setdefault('hooks', {})

# PostToolUse heartbeat
post_hooks = hooks.setdefault('PostToolUse', [])
heartbeat_hook = {
    "type": "command",
    "command": "printf '{\"timestamp\":\"%s\",\"local_time\":\"%s\",\"status\":\"running\"}' \"$(date -u +%Y-%m-%dT%H:%M:%SZ)\" \"$(date '+%H:%M:%S')\" > .claude_heartbeat",
    "timeout": 5
}

# Find existing matcher:"*" entry or create one
found = False
for entry in post_hooks:
    if entry.get('matcher') == '*':
        entry.setdefault('hooks', []).append(heartbeat_hook)
        found = True
        break
if not found:
    post_hooks.append({
        "matcher": "*",
        "hooks": [heartbeat_hook]
    })

# Stop heartbeat (mark done)
stop_hooks = hooks.setdefault('Stop', [])
done_hook = {
    "type": "command",
    "command": "printf '{\"timestamp\":\"%s\",\"local_time\":\"%s\",\"status\":\"done\"}' \"$(date -u +%Y-%m-%dT%H:%M:%SZ)\" \"$(date '+%H:%M:%S')\" > .claude_heartbeat",
    "timeout": 5
}

if stop_hooks:
    stop_hooks[0].setdefault('hooks', []).append(done_hook)
else:
    stop_hooks.append({"hooks": [done_hook]})

with open(settings_file, 'w') as f:
    json.dump(settings, f, indent=2, ensure_ascii=False)

print("Hooks injected successfully.")
PYEOF

echo ""
echo "Installation complete!"
echo ""
echo "Usage:"
echo "  1. Start Claude Code in any project — heartbeat is automatic"
echo "  2. Open another terminal and run:"
echo "     claude-monitor          (if you added to PATH)"
echo "     # or"
echo "     /path/to/monitor.sh    (direct path)"
echo ""
echo "The heartbeat file (.claude_heartbeat) is written to your"
echo "project's working directory. Add it to .gitignore:"
echo "  echo '.claude_heartbeat' >> .gitignore"
