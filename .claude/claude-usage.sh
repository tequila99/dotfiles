#!/usr/bin/env bash
# claude-usage.sh — Query claude.ai usage API
#
# Usage:
#   SSID="..." DEVICE_ID="..." ./claude-usage.sh
#   or edit the variables below directly.
#
# How to get cookie values:
#   1. Open https://claude.ai in your browser
#   2. Open DevTools → Application → Cookies → claude.ai
#   3. Copy __ssid and anthropic-device-id values

ORG_ID="${ORG_ID:-75cc8fec-85ff-45b9-8008-e71c914d25a3}"
SSID="${SSID:-7aa9acb8-6205-4f86-b2cb-9985161ee2b1}"
DEVICE_ID="${DEVICE_ID:-e9df4afc-9fdd-41c0-80b7-826ec596cdd5}"

if [[ "$SSID" == "<your __ssid cookie value>" || "$DEVICE_ID" == "<your anthropic-device-id cookie value>" ]]; then
  echo "Error: Set SSID and DEVICE_ID environment variables before running." >&2
  echo "  export SSID='your-ssid-value'" >&2
  echo "  export DEVICE_ID='your-device-id-value'" >&2
  exit 1
fi

curl -s "https://claude.ai/api/organizations/${ORG_ID}/usage" \
  -H "Cookie: __ssid=${SSID}; anthropic-device-id=${DEVICE_ID}" \
  -H "Accept: application/json" \
  -H "Referer: https://claude.ai/settings/usage" \
  -H "User-Agent: Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
