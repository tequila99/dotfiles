#!/bin/bash

# Usage: claude-usage.sh [5h|7d|all]
# 5h  - показать только 5-часовой лимит
# 7d  - показать только недельный лимит
# all - показать оба (по умолчанию)

source "$HOME/.claude/shared-config.sh"

MODE="${1:-all}"

CACHE_DIR="$HOME/.cache"
API_CACHE_FILE="$CACHE_DIR/claude-api-response.json"
LOCK_FILE="$CACHE_DIR/claude-usage.lock"

# Tunable constants
CACHE_TTL=600         # seconds before cache is considered stale (10 min)
RATE_LIMIT=300        # minimum seconds between API requests (5 min)
CURL_TIMEOUT=5        # max seconds for curl request
API_URL="https://api.anthropic.com/api/oauth/usage"
[[ ! -d "$CACHE_DIR" ]] && mkdir -p "$CACHE_DIR"

get_pct_color() {
  local pct="$1"
  if [[ $pct -gt $THRESHOLD_RED ]]; then
    echo "$C_RED"
  elif [[ $pct -gt $THRESHOLD_YELLOW ]]; then
    echo "$C_YELLOW"
  else
    echo "$C_GREEN"
  fi
}

make_bar() {
  local pct="$1"
  local color="$2"
  local width=$BAR_WIDTH
  local filled=$((pct * width / 100))
  local empty=$((width - filled))
  [[ $filled -gt $width ]] && filled=$width
  [[ $filled -lt 0 ]] && filled=0
  [[ $empty -lt 0 ]] && empty=0
  local bar_filled="" bar_empty="" i
  for ((i=0; i<filled; i++)); do bar_filled+="▓"; done
  for ((i=0; i<empty; i++)); do bar_empty+="░"; done
  printf "${C_GRAY}[${C_RESET}${color}${bar_filled}${C_GRAY}${bar_empty}]${C_RESET}"
}

get_file_age() {
  local file="$1"
  local mod_time=$(stat -c '%Y' "$file" 2>/dev/null)
  local now=$(date +%s)
  echo $((now - mod_time))
}

format_remaining_time() {
  local seconds="$1"
  if [[ $seconds -le 0 ]]; then
    echo "0m"
    return
  fi
  local hours=$((seconds / 3600))
  local mins=$(((seconds % 3600) / 60))
  if [[ $hours -gt 0 ]]; then
    echo "${hours}h${mins}m"
  else
    echo "${mins}m"
  fi
}

format_remaining_time_days() {
  local seconds="$1"
  if [[ $seconds -le 0 ]]; then
    echo "0m"
    return
  fi
  local days=$((seconds / 86400))
  local hours=$(((seconds % 86400) / 3600))
  local mins=$(((seconds % 3600) / 60))
  if [[ $days -gt 0 ]]; then
    echo "${days}d${hours}h"
  elif [[ $hours -gt 0 ]]; then
    echo "${hours}h${mins}m"
  else
    echo "${mins}m"
  fi
}

parse_iso_to_seconds_left() {
  local iso_date="$1"
  local clean_date=$(echo "$iso_date" | sed 's/\.[0-9]*//; s/+00:00//; s/Z$//')
  local reset_ts=$(date -u -d "$clean_date" "+%s" 2>/dev/null)
  if [[ -n "$reset_ts" ]]; then
    local now=$(date +%s)
    echo $((reset_ts - now))
  else
    echo ""
  fi
}

# Получаем данные API (с кэшированием)
fetch_api_data() {
  # Используем кэш если < 60 секунд
  if [[ -f "$API_CACHE_FILE" ]]; then
    local age=$(get_file_age "$API_CACHE_FILE")
    if [[ $age -lt $CACHE_TTL ]]; then
      cat "$API_CACHE_FILE"
      return 0
    fi
  fi

  # Rate limit: раз в 30 секунд
  if [[ -f "$LOCK_FILE" ]]; then
    local lock_age=$(get_file_age "$LOCK_FILE")
    if [[ $lock_age -lt $RATE_LIMIT ]]; then
      [[ -f "$API_CACHE_FILE" ]] && cat "$API_CACHE_FILE"
      return 0
    fi
  fi
  touch "$LOCK_FILE"

  # Получаем credentials
  local credentials_file="$HOME/.claude/.credentials.json"
  [[ ! -f "$credentials_file" ]] && { [[ -f "$API_CACHE_FILE" ]] && cat "$API_CACHE_FILE"; return 0; }

  local token=$(jq -r '.claudeAiOauth.accessToken // empty' "$credentials_file" 2>/dev/null)
  [[ -z "$token" ]] && { [[ -f "$API_CACHE_FILE" ]] && cat "$API_CACHE_FILE"; return 0; }

  local response=$(curl -s --max-time "$CURL_TIMEOUT" "$API_URL" \
    -H "Authorization: Bearer $token" \
    -H "anthropic-beta: oauth-2025-04-20" 2>/dev/null)

  if [[ -n "$response" ]] && echo "$response" | jq -e 'has("five_hour") or has("seven_day")' > /dev/null 2>&1; then
    echo "$response" | tee "$API_CACHE_FILE"
  else
    [[ -f "$API_CACHE_FILE" ]] && cat "$API_CACHE_FILE"
  fi
}

# Форматирование 5-часового лимита
format_5h() {
  local response="$1"
  local session=$(echo "$response" | jq -r '.five_hour.utilization // empty' 2>/dev/null)
  [[ -z "$session" ]] && return

  local session_int=${session%.*}
  local session_color=$(get_pct_color "$session_int")
  local session_bar=$(make_bar "$session_int" "$session_color")
  local reset_at=$(echo "$response" | jq -r '.five_hour.resets_at // empty' 2>/dev/null)

  local time_fmt="5h"
  if [[ -n "$reset_at" ]]; then
    local secs_left=$(parse_iso_to_seconds_left "$reset_at")
    time_fmt=$(format_remaining_time "$secs_left")
  fi

  printf "%s: %s %s%s%%%s" "$time_fmt" "$session_bar" "$session_color" "$session_int" "$C_RESET"
}

# Форматирование недельного лимита
format_7d() {
  local response="$1"
  local weekly=$(echo "$response" | jq -r '.seven_day.utilization // empty' 2>/dev/null)
  [[ -z "$weekly" ]] && return

  local weekly_int=${weekly%.*}
  local weekly_color=$(get_pct_color "$weekly_int")
  local weekly_bar=$(make_bar "$weekly_int" "$weekly_color")
  local reset_at=$(echo "$response" | jq -r '.seven_day.resets_at // empty' 2>/dev/null)

  local time_fmt="7d"
  if [[ -n "$reset_at" ]]; then
    local secs_left=$(parse_iso_to_seconds_left "$reset_at")
    time_fmt=$(format_remaining_time_days "$secs_left")
  fi

  printf "%s%s:%s %s %s%s%%%s" "$C_GRAY" "$time_fmt" "$C_RESET" "$weekly_bar" "$weekly_color" "$weekly_int" "$C_RESET"
}

# Основная логика
RESPONSE=$(fetch_api_data)
[[ -z "$RESPONSE" ]] && exit 0

# Проверка max подписки
session=$(echo "$RESPONSE" | jq -r '.five_hour.utilization // empty' 2>/dev/null)
weekly=$(echo "$RESPONSE" | jq -r '.seven_day.utilization // empty' 2>/dev/null)
if [[ -z "$session" && -z "$weekly" ]]; then
  echo "${C_GRAY}∞ Max${C_RESET}"
  exit 0
fi

case "$MODE" in
  5h)
    format_5h "$RESPONSE"
    ;;
  7d)
    format_7d "$RESPONSE"
    ;;
  all|*)
    output_5h=$(format_5h "$RESPONSE")
    output_7d=$(format_7d "$RESPONSE")
    echo -ne "${C_GRAY}Осталось: ${C_RESET}"
    if [[ -n "$output_5h" && -n "$output_7d" ]]; then
      echo "${output_5h} ${C_GRAY}│${C_RESET} ${output_7d}"
    elif [[ -n "$output_5h" ]]; then
      echo "${output_5h} ${C_GRAY}${C_RESET}"
    elif [[ -n "$output_7d" ]]; then
      echo "${output_7d} ${C_GRAY}${C_RESET}"
    fi
    ;;
esac
