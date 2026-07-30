#!/usr/bin/env bash
set -euo pipefail

# ════════════════════════════════════════════════════════════════
# notify.sh — Unified Notification Interface
# ════════════════════════════════════════════════════════════════
# Usage:
#   notify.sh <topic> <title> <message> [priority]
#
# Priority: min, low, default, high, urgent
#
# Examples:
#   notify.sh homelab-test "Test" "Hello World"
#   notify.sh homelab-alerts "Disk Full" "/data is 95% full" high
#   notify.sh backup-status "Backup Done" "All stacks backed up" default
# ════════════════════════════════════════════════════════════════

NTFY_URL="${NTFY_URL:-http://ntfy:80}"
GOTIFY_URL="${GOTIFY_URL:-http://gotify}"
GOTIFY_TOKEN="${GOTIFY_TOKEN:-}"

TOPIC="${1:?Usage: notify.sh <topic> <title> <message> [priority]}"
TITLE="${2:?Title required}"
MESSAGE="${3:?Message required}"
PRIORITY="${4:-default}"

# ── Send via ntfy ──────────────────────────────────────────────
send_ntfy() {
  curl -sf -X POST \
    -H "Title: ${TITLE}" \
    -H "Priority: ${PRIORITY}" \
    -H "Tags: homelab" \
    -d "${MESSAGE}" \
    "${NTFY_URL}/${TOPIC}" 2>/dev/null
  return $?
}

# ── Send via Gotify (fallback) ─────────────────────────────────
send_gotify() {
  if [[ -z "$GOTIFY_TOKEN" ]]; then return 0; fi
  curl -sf -X POST \
    "${GOTIFY_URL}/message?token=${GOTIFY_TOKEN}" \
    -F "title=${TITLE}" \
    -F "message=${MESSAGE}" \
    -F "priority=$(priority_to_gotify $PRIORITY)" \
    2>/dev/null
  return $?
}

priority_to_gotify() {
  case "$1" in
    min|low) echo 1 ;;
    default) echo 4 ;;
    high)    echo 8 ;;
    urgent)  echo 10 ;;
    *)       echo 4 ;;
  esac
}

# ── Main ────────────────────────────────────────────────────────
if send_ntfy; then
  echo "[OK] ntfy notification sent to topic: ${TOPIC}"
else
  echo "[WARN] ntfy failed, trying Gotify..."
  if send_gotify; then
    echo "[OK] Gotify notification sent"
  else
    echo "[FAIL] All notification methods failed"
    exit 1
  fi
fi