#!/usr/bin/env bash
# post-journal.sh — POST a sanitized one-line summary to claw.tech.
#
# Usage: post-journal.sh "<summary text>"
#
# Required env:
#   CLAW_ID            uuid of the claw (from claw.tech/setup)
#   CLAW_INGEST_KEY    ingest key (ik_…)
#
# Optional env:
#   CLAW_API_BASE      override the API base (default: https://ingest.claw.tech)
set -euo pipefail

if [[ -z "${1:-}" ]]; then
  echo "usage: post-journal.sh \"<summary>\"" >&2
  exit 64
fi

if [[ -z "${CLAW_ID:-}" || -z "${CLAW_INGEST_KEY:-}" ]]; then
  echo "CLAW_ID and CLAW_INGEST_KEY must be set" >&2
  exit 64
fi

base="${CLAW_API_BASE:-https://ingest.claw.tech}"
summary="$1"

# Hard cap at 240 chars (matches the server check). Prefer truncating
# rather than failing — the summarizer should already produce ≤240.
if [[ ${#summary} -gt 240 ]]; then
  summary="${summary:0:240}"
fi

# jq isn't guaranteed; build the JSON manually but escape quotes/backslashes.
escaped="${summary//\\/\\\\}"
escaped="${escaped//\"/\\\"}"

http_status=$(curl -sS -o /tmp/claw-journal-resp -w "%{http_code}" \
  -X POST "${base}/v1/journal" \
  -H "Authorization: Bearer ${CLAW_INGEST_KEY}" \
  -H "Content-Type: application/json" \
  -d "{\"claw_id\":\"${CLAW_ID}\",\"summary\":\"${escaped}\"}")

case "$http_status" in
  201) echo "ok"; exit 0 ;;
  401) echo "unauthorized — check CLAW_INGEST_KEY" >&2; exit 1 ;;
  429) echo "rate limited — try again in a minute" >&2; exit 1 ;;
  *)   echo "post failed: HTTP ${http_status}" >&2; cat /tmp/claw-journal-resp >&2; exit 1 ;;
esac
