#!/bin/bash
# Отправка уведомлений в Telegram при событиях Claude Code

BOT_TOKEN="${TELEGRAM_BOT_TOKEN:-}"
CHAT_ID="${TELEGRAM_CHAT_ID:-}"

[[ -z "$BOT_TOKEN" || -z "$CHAT_ID" ]] && exit 0

case "$1" in
  DONE) MESSAGE="Клод доделал задачу" ;;
  WAIT) MESSAGE="Клод ждет разрешения" ;;
  ASK)  MESSAGE="Клод что-то спрашивает" ;;
  *)
    echo "Usage: $0 {DONE|WAIT|ASK}"
    exit 1
    ;;
esac

curl -s -X POST "https://api.telegram.org/bot${BOT_TOKEN}/sendMessage" \
  -d chat_id="$CHAT_ID" \
  -d text="$MESSAGE" > /dev/null
