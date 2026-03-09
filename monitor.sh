#!/bin/bash
# Claude Code Heartbeat Monitor
# Run in a separate terminal to watch Claude Code's activity
#
# Usage:
#   ./monitor.sh [project_dir]
#
# Supports multiple concurrent sessions. Each session writes to
# .claude_heartbeats/<pid>.json, and this monitor shows them all.

set -e

PROJECT_DIR="${1:-$(pwd)}"
HEARTBEAT_DIR="${PROJECT_DIR}/.claude_heartbeats"
TASK_FILE="${PROJECT_DIR}/task.md"
REFRESH=2

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
BOLD='\033[1m'
DIM='\033[2m'
NC='\033[0m'

# Cross-platform date diff (macOS + Linux)
elapsed_seconds() {
    local ts="$1"
    if date --version >/dev/null 2>&1; then
        local beat_epoch=$(date -u -d "$ts" "+%s" 2>/dev/null || echo "0")
    else
        local beat_epoch=$(date -j -u -f "%Y-%m-%dT%H:%M:%SZ" "$ts" "+%s" 2>/dev/null || echo "0")
    fi
    local now_epoch=$(date -u "+%s")
    echo $(( now_epoch - beat_epoch ))
}

file_mod_time() {
    if stat --version >/dev/null 2>&1; then
        stat -c "%Y" "$1" 2>/dev/null || echo "0"
    else
        stat -f "%m" "$1" 2>/dev/null || echo "0"
    fi
}

format_elapsed() {
    local secs=$1
    if [ "$secs" -lt 60 ]; then
        echo "${secs}s"
    elif [ "$secs" -lt 3600 ]; then
        echo "$((secs / 60))m $((secs % 60))s"
    else
        echo "$((secs / 3600))h $((secs % 3600 / 60))m"
    fi
}

status_indicator() {
    local elapsed=$1
    local status=$2

    if [ "$status" = "done" ]; then
        echo -e "${GREEN}● Done${NC}"
    elif [ "$elapsed" -lt 30 ]; then
        echo -e "${GREEN}● Running${NC}  ($(format_elapsed $elapsed) ago)"
    elif [ "$elapsed" -lt 120 ]; then
        echo -e "${YELLOW}● Thinking${NC}  ($(format_elapsed $elapsed) ago)"
    elif [ "$elapsed" -lt 300 ]; then
        echo -e "${YELLOW}○ Paused?${NC}  ($(format_elapsed $elapsed) idle)"
    else
        echo -e "${RED}○ Stopped?${NC}  ($(format_elapsed $elapsed) idle)"
    fi
}

show_sessions() {
    if [ ! -d "$HEARTBEAT_DIR" ]; then
        echo -e "  ${DIM}No sessions detected. Start Claude Code to begin.${NC}"
        echo ""
        return
    fi

    local count=0
    local now_epoch=$(date -u "+%s")

    for hb_file in "$HEARTBEAT_DIR"/*.json; do
        [ -f "$hb_file" ] || continue

        local data=$(python3 -c "
import json, sys
try:
    d = json.load(open('$hb_file'))
    print(d.get('timestamp',''), d.get('local_time','?'), d.get('status','?'), d.get('pid','?'), d.get('cwd','?'))
except: print('' '?' '?' '?' '?')
" 2>/dev/null)

        local ts=$(echo "$data" | awk '{print $1}')
        local local_time=$(echo "$data" | awk '{print $2}')
        local status=$(echo "$data" | awk '{print $3}')
        local pid=$(echo "$data" | awk '{print $4}')
        local cwd=$(echo "$data" | awk '{$1=$2=$3=$4=""; print}' | sed 's/^ *//')

        local elapsed=99999
        if [ -n "$ts" ]; then
            elapsed=$(elapsed_seconds "$ts")
        fi

        # Auto-clean: remove heartbeats older than 1 hour with status "done"
        if [ "$status" = "done" ] && [ "$elapsed" -gt 3600 ]; then
            rm -f "$hb_file"
            continue
        fi

        count=$((count + 1))

        # Session header
        local short_cwd="${cwd##*/}"
        [ -z "$short_cwd" ] && short_cwd="$cwd"

        echo -e "  ${BOLD}Session #${count}${NC} [pid:${pid}] ${DIM}${short_cwd}${NC}"
        echo -e "    Status:  $(status_indicator $elapsed $status)"
        echo -e "    Beat:    ${local_time}"
        echo ""
    done

    if [ "$count" -eq 0 ]; then
        echo -e "  ${DIM}No active sessions.${NC}"
        echo ""
    fi
}

show_dashboard() {
    printf '\033[2J\033[H'
    echo -e "${BOLD}+--------------------------------------------------+${NC}"
    echo -e "${BOLD}|        Claude Code Heartbeat Monitor              |${NC}"
    echo -e "${BOLD}+--------------------------------------------------+${NC}"
    echo ""

    # ---- Sessions ----
    echo -e "${BOLD}---- Sessions ----${NC}"
    show_sessions

    # ---- Task Progress ----
    echo -e "${BOLD}---- Task Progress ----${NC}"
    if [ -f "$TASK_FILE" ]; then
        local title=$(head -5 "$TASK_FILE" | grep -m1 "^#" | sed 's/^#* *//')
        [ -n "$title" ] && echo -e "  Task:     ${BOLD}${title}${NC}"

        local done_count=$(grep -cE '^\s*-\s*\[x\]|^\s*-\s*\[X\]' "$TASK_FILE" 2>/dev/null || echo "0")
        local todo_count=$(grep -cE '^\s*-\s*\[ \]' "$TASK_FILE" 2>/dev/null || echo "0")
        local total=$((done_count + todo_count))

        if [ "$total" -gt 0 ]; then
            local pct=$((done_count * 100 / total))
            local bar_width=30
            local filled=$((pct * bar_width / 100))
            local empty=$((bar_width - filled))
            local bar=""
            for ((i=0; i<filled; i++)); do bar+="="; done
            for ((i=0; i<empty; i++)); do bar+="."; done

            echo -e "  Progress: [${GREEN}${bar}${NC}] ${pct}% (${done_count}/${total})"
        fi
        echo ""

        local pending=$(grep -E '^\s*-\s*\[ \]' "$TASK_FILE" 2>/dev/null | head -5)
        if [ -n "$pending" ]; then
            echo -e "${BOLD}  Pending:${NC}"
            echo "$pending" | while read -r line; do
                echo -e "    ${line}"
            done
        fi

        local completed=$(grep -E '^\s*-\s*\[x\]|^\s*-\s*\[X\]' "$TASK_FILE" 2>/dev/null | tail -3)
        if [ -n "$completed" ]; then
            echo ""
            echo -e "${BOLD}  Completed:${NC}"
            echo "$completed" | while read -r line; do
                echo -e "    ${DIM}${line}${NC}"
            done
        fi
    else
        echo -e "  ${DIM}(no task.md found)${NC}"
    fi

    echo ""

    # ---- Recent File Changes ----
    echo -e "${BOLD}---- Recent Changes (5 min) ----${NC}"
    local now_epoch=$(date -u "+%s")
    local five_min_ago=$((now_epoch - 300))

    local found=0
    while IFS= read -r f; do
        local mod_epoch=$(file_mod_time "$f")
        if [ "$mod_epoch" -gt "$five_min_ago" ] 2>/dev/null; then
            local rel_path="${f#$PROJECT_DIR/}"
            if date --version >/dev/null 2>&1; then
                local mod_time=$(date -d "@$mod_epoch" '+%H:%M:%S' 2>/dev/null || echo "?")
            else
                local mod_time=$(date -r "$mod_epoch" '+%H:%M:%S' 2>/dev/null || echo "?")
            fi
            echo -e "  ${mod_time}  ${CYAN}${rel_path}${NC}"
            found=$((found + 1))
            [ "$found" -ge 5 ] && break
        fi
    done < <(find "$PROJECT_DIR" -maxdepth 3 \( -name "*.md" -o -name "*.py" -o -name "*.ts" -o -name "*.js" -o -name "*.tex" \) -not -path "*/.claude_heartbeats/*" -type f 2>/dev/null | head -50)

    [ "$found" -eq 0 ] && echo -e "  ${DIM}(none)${NC}"

    echo ""
    echo -e "${DIM}  Ctrl+C to exit | Refresh every ${REFRESH}s | $(date '+%H:%M:%S')${NC}"
}

# Main loop
trap 'echo -e "\n${NC}Monitor stopped."; exit 0' INT

while true; do
    show_dashboard
    sleep $REFRESH
done
