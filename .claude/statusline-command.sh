#!/bin/bash

source "$HOME/.claude/shared-config.sh"

USAGE_SCRIPT_NAME="$HOME/.claude/executable_claude-usage.sh"

# --- Tunable constants ---
AUTOCOMPACT_PERMILLE=835   # autocompact triggers at 83.5% of context window (per-mille value)
K_SUFFIX_THRESHOLD=1000    # token count above which 'k' suffix is used in display

# Detect if running inside tmux — usage limits are already shown in tmux statusbar
if [ -n "$TMUX" ]; then
    SHOW_USAGE_LIMITS=0
else
    SHOW_USAGE_LIMITS=1
fi

# Read JSON input from stdin
input=$(cat)

# Extract current directory
current_dir=$(echo "$input" | jq -r '.workspace.current_dir')

# Git information
git_branch=""
git_status=""
if git -C "$current_dir" rev-parse --git-dir > /dev/null 2>&1; then
    git_branch=$(git -C "$current_dir" --no-optional-locks branch --show-current 2>/dev/null)
    if [ -n "$git_branch" ]; then
        if git -C "$current_dir" --no-optional-locks diff-index --quiet HEAD 2>/dev/null; then
            git_status="✓"
        else
            git_status="✗"
        fi
    fi
fi

# Shorten directory path and split for coloring
short_dir=$(echo "$current_dir" | awk -F'/' '{n = NF; if (n <= 3) print $0; else printf "…/%s/%s/%s", $(n-2), $(n-1), $n}')
# Split into parent path (gray) and current dir (purple)
dir_parent=$(dirname "$short_dir")
dir_name=$(basename "$short_dir")

# Context window usage and available before autocompaction
# Autocompact buffer is 16.5% of context window (33k for 200k model)
context_part=""
usage=$(echo "$input" | jq '.context_window.current_usage')
size=$(echo "$input" | jq '.context_window.context_window_size')

if [ "$usage" != "null" ]; then
    current=$(echo "$usage" | jq '.input_tokens + .cache_creation_input_tokens + .cache_read_input_tokens')
else
    # Zero state - no messages yet
    current=0
fi

# Autocompact triggers at 83.5% (100% - 16.5% buffer)
autocompact_threshold=$((size * $AUTOCOMPACT_PERMILLE / 1000))
# Percentage of usable context (before autocompact)
pct=$((current * 100 / autocompact_threshold))
# Remaining before autocompaction
remaining=$((autocompact_threshold - current))
if [ $remaining -lt 0 ]; then
    remaining=0
    pct=100
fi
# Format remaining tokens (e.g., 110k)
if [ $remaining -ge $K_SUFFIX_THRESHOLD ]; then
    remaining_fmt="$((remaining / 1000))k"
else
    remaining_fmt="$remaining"
fi
# Format current tokens
if [ $current -ge $K_SUFFIX_THRESHOLD ]; then
    current_fmt="$((current / 1000))k"
else
    current_fmt="$current"
fi
# Dynamic color based on percentage
if [ $pct -gt $THRESHOLD_RED ]; then
    pct_color="$C_RED"
elif [ $pct -gt $THRESHOLD_YELLOW ]; then
    pct_color="$C_YELLOW"
else
    pct_color="$C_GREEN"
fi

# Progress bar (10 chars wide)
bar_width=$BAR_WIDTH
filled=$((pct * bar_width / 100))
empty=$((bar_width - filled))
# Clamp values
[ $filled -gt $bar_width ] && filled=$bar_width
[ $filled -lt 0 ] && filled=0
[ $empty -lt 0 ] && empty=0

bar_filled="" bar_empty=""
for ((i=0; i<filled; i++)); do bar_filled+="▓"; done
for ((i=0; i<empty; i++)); do bar_empty+="░"; done
progress_bar="${pct_color}${bar_filled}${C_GRAY}${bar_empty}${C_RESET}"

context_part=$(printf " ${C_GRAY}│${C_RESET} ${pct_color}${pct}%%${C_RESET}: ${current_fmt}${C_GRAY}[${C_RESET}${progress_bar}${C_GRAY}]${C_RESET}${remaining_fmt}")

# Build status line components
dir_part=$(printf "${C_GRAY}${dir_parent}${C_PURPLE}/${dir_name}${C_RESET}")

if [ -n "$git_branch" ]; then
    if [ "$git_status" = "✓" ]; then
        git_part=$(printf " ${C_GRAY}│${C_CYAN} ${git_branch} ${C_GREEN}${git_status}${C_RESET}")
    else
        git_part=$(printf " ${C_GRAY}│${C_CYAN} ${git_branch} ${C_RED}${git_status}${C_RESET}")
    fi
else
    git_part=""
fi

# Session cost
cost=$(echo "$input" | jq -r '.cost.total_cost_usd // 0')
if [ "$cost" != "0" ] && [ "$cost" != "null" ]; then
    cost_fmt=$(LC_NUMERIC=C printf "%.2f" "$cost")
    cost_part=$(printf " ${C_GRAY}│ \$${cost_fmt}${C_RESET}")
else
    cost_part=""
fi

# Claude rate limits
usage_part=""
if [ "$SHOW_USAGE_LIMITS" = "1" ]; then
    usage_output=$(bash "$USAGE_SCRIPT_NAME" 2>/dev/null)
    if [ -n "$usage_output" ]; then
        usage_part=$(printf " ${C_GRAY}│${C_RESET} %s" "$usage_output")
    fi
fi

# Print complete status line
printf '%s' "${dir_part}${git_part}${context_part}${cost_part}${usage_part}"
