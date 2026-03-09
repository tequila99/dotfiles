#!/bin/bash
# tmux status-right script — CPU, MEM, git branch, claude usage, time
# Usage: status-right.sh <pane_current_path>
# NOTE: Uses tmux color format #[fg=#RRGGBB] instead of ANSI escapes

# Retro Legends palette (tmux format)
T_RED="#[fg=#de5454]"
T_YELLOW="#[fg=#f7bf2b]"
T_GREEN="#[fg=#45eb45]"
T_GRAY="#[fg=#4c594c]"
T_CYAN="#[fg=#40d9e6]"
T_PURPLE="#[fg=#bf4cf2]"
T_RESET="#[fg=#45eb45]"

# Thresholds
THRESHOLD_RED=80
THRESHOLD_YELLOW=60

PANE_PATH="${1:-$HOME}"

# --- CPU load (1-min avg as % of cores) ---
read load_1m _ < /proc/loadavg
nproc=$(nproc)
cpu_pct=$(awk "BEGIN { printf \"%.0f\", ($load_1m / $nproc) * 100 }")
if [[ $cpu_pct -gt $THRESHOLD_RED ]]; then
  cpu_color="$T_RED"
elif [[ $cpu_pct -gt $THRESHOLD_YELLOW ]]; then
  cpu_color="$T_YELLOW"
else
  cpu_color="$T_GREEN"
fi
cpu_out="${cpu_color}CPU:${cpu_pct}%"

# --- Free memory ---
mem_avail=$(awk '/MemAvailable/ {printf "%.1f", $2/1048576}' /proc/meminfo)
mem_total=$(awk '/MemTotal/ {printf "%.0f", $2/1048576}' /proc/meminfo)
mem_used=$(awk "BEGIN { printf \"%.1f\", $mem_total - $mem_avail }")
mem_pct=$(awk "BEGIN { printf \"%.0f\", ($mem_used / $mem_total) * 100 }")
if [[ $mem_pct -gt $THRESHOLD_RED ]]; then
  mem_color="$T_RED"
elif [[ $mem_pct -gt $THRESHOLD_YELLOW ]]; then
  mem_color="$T_YELLOW"
else
  mem_color="$T_GREEN"
fi
mem_out="${mem_color}MEM:${mem_used}G"

# --- Git branch ---
git_out=""
if git -C "$PANE_PATH" rev-parse --is-inside-work-tree &>/dev/null; then
  branch=$(git -C "$PANE_PATH" symbolic-ref --short HEAD 2>/dev/null || git -C "$PANE_PATH" rev-parse --short HEAD 2>/dev/null)
  git_out="${T_PURPLE}⎇ ${branch}"
fi

# --- Claude usage (5h, compact, strip ANSI and re-color for tmux) ---
claude_out=""
if [[ -x "$HOME/.claude/executable_claude-usage.sh" ]]; then
  raw=$("$HOME/.claude/executable_claude-usage.sh" 5h 2>/dev/null)
  if [[ -n "$raw" ]]; then
    # Strip ANSI escape codes, keep plain text
    plain=$(echo "$raw" | sed 's/\x1b\[[0-9;]*m//g')
    claude_out="${T_CYAN}${plain}"
  fi
fi

# --- Time ---
time_out="${T_GRAY}$(date +'%H:%M')"

# --- Assemble ---
parts=("$cpu_out" "$mem_out")
[[ -n "$git_out" ]] && parts+=("$git_out")
[[ -n "$claude_out" ]] && parts+=("$claude_out")
parts+=("$time_out")

sep="${T_GRAY} │ "
result=""
for i in "${!parts[@]}"; do
  [[ $i -gt 0 ]] && result+="$sep"
  result+="${parts[$i]}"
done
echo -ne "$result"
