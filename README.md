# Claude Code Heartbeat Monitor

Know if Claude Code is still running — without staring at the terminal.

A lightweight heartbeat system for [Claude Code](https://docs.anthropic.com/en/docs/claude-code). It injects a tiny hook that writes a timestamp on every tool call, so you can check activity from another terminal with a live dashboard.

## The Problem

You kick off a complex task in Claude Code, switch to another window, come back 10 minutes later and wonder: is it still working? Did it finish? Did it crash?

## The Solution

```
+--------------------------------------------------+
|        Claude Code Heartbeat Monitor              |
+--------------------------------------------------+

---- Sessions ----
  Session #1 [pid:42831] my-project
    Status:  ● Running  (3s ago)
    Beat:    14:32:07

  Session #2 [pid:43502] another-project
    Status:  ● Thinking  (45s ago)
    Beat:    14:31:22

---- Task Progress ----
  Task:    Refactor authentication module
  Progress: [===============...............] 50% (3/6)

  Pending:
    - [ ] Update tests
    - [ ] Add error handling
    - [ ] Update docs

  Completed:
    - [x] Extract auth middleware
    - [x] Add JWT validation
    - [x] Create user service

---- Recent Changes (5 min) ----
  14:32:05  src/auth/middleware.ts
  14:31:58  src/services/user.ts

  Ctrl+C to exit | Refresh every 2s | 14:32:09
```

## How It Works

```
Claude Code runs a task
    ↓ every tool call (Read, Edit, Bash, etc.)
PostToolUse hook → writes timestamp to .claude_heartbeats/<pid>.json
    ↓ task ends
Stop hook → marks status: "done"
```

Each session gets its own heartbeat file (keyed by process ID), so multiple concurrent sessions are tracked independently. Finished sessions are auto-cleaned after 1 hour.

## Install

```bash
git clone https://github.com/git-zyyang/claude-code-heartbeat.git
cd claude-code-heartbeat
chmod +x install.sh monitor.sh
./install.sh
```

That's it. The installer adds two tiny hooks to `~/.claude/settings.json`:
- **PostToolUse**: writes `{"timestamp":"...","status":"running","pid":"..."}` to `.claude_heartbeats/<pid>.json`
- **Stop**: writes `{"timestamp":"...","status":"done","pid":"..."}` to `.claude_heartbeats/<pid>.json`

## Usage

1. **Start Claude Code** in any project — heartbeat is automatic, zero config
2. **Open another terminal** and run the monitor:

```bash
# From your project directory
/path/to/claude-code-heartbeat/monitor.sh

# Or specify the project path
/path/to/claude-code-heartbeat/monitor.sh ~/my-project
```

**Tip**: Add to your PATH for convenience:

```bash
ln -s /path/to/claude-code-heartbeat/monitor.sh /usr/local/bin/claude-monitor
# Then just run:
claude-monitor
```

3. **Add `.claude_heartbeats/` to .gitignore**:

```bash
echo '.claude_heartbeats/' >> .gitignore
```

## Status Indicators

| Indicator | Time since last beat | Meaning |
|-----------|---------------------|---------|
| `● Running` (green) | < 30s | Actively calling tools |
| `● Thinking` (yellow) | 30s - 2min | Reasoning between tool calls |
| `○ Paused?` (yellow) | 2 - 5min | Might be waiting for user input |
| `○ Stopped?` (red) | > 5min | Probably finished or crashed |
| `● Done` (green) | - | Task completed normally |

## Task Progress

If your project has a `task.md` with checkboxes, the monitor shows a progress bar:

```markdown
# My Task
- [x] Step 1
- [x] Step 2
- [ ] Step 3
- [ ] Step 4
```

Shows: `Progress: [===============...............] 50% (2/4)`

This works with Claude Code's built-in TodoWrite tool and any `task.md` convention.

## Multiple Sessions

Run multiple Claude Code sessions in the same project — each gets tracked independently:

```
---- Sessions ----
  Session #1 [pid:42831] my-project
    Status:  ● Running  (3s ago)
    Beat:    14:32:07

  Session #2 [pid:43502] my-project
    Status:  ● Done
    Beat:    14:28:15
```

Sessions with status "done" are auto-cleaned after 1 hour.

## Uninstall

```bash
./uninstall.sh
```

Removes the heartbeat hooks from settings.json. Your other hooks are untouched.

## Requirements

- Claude Code (any version with hooks support)
- Python 3 (for JSON parsing in the monitor)
- macOS or Linux

## How It's Built

The entire system is ~6KB:
- `install.sh` — injects hooks via Python JSON manipulation (safe, no regex)
- `uninstall.sh` — removes only heartbeat hooks
- `monitor.sh` — pure bash dashboard, cross-platform (macOS + Linux)

No dependencies. No background daemons. No config files. Just hooks and a script.

## License

MIT
