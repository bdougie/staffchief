#!/usr/bin/env bash
set -euo pipefail

# Local start script — runs inside stereOS VM via mb
# For production (direct on droplet), use: bash scripts/start-prod.sh

WORKSPACE="/workspace"
OPENCLAW_SKILLS="$(npm root -g)/openclaw/skills"

echo "=== Starting clawchief (local/stereOS) ==="

# Load secrets from stereOS tmpfs if available
if [ -d /run/stereos/secrets ]; then
  for f in /run/stereos/secrets/*; do
    export "$(basename "$f")=$(cat "$f")"
  done
fi

# Copy skills into OpenClaw
if [ -d "$WORKSPACE/skills" ] && [ -d "$OPENCLAW_SKILLS" ]; then
  cp -r "$WORKSPACE/skills"/* "$OPENCLAW_SKILLS/"
  echo "Skills copied to OpenClaw"
fi

# Initialize tapes
tapes init 2>/dev/null || true

# Start tapes proxy in background
tapes serve --sqlite ~/.tapes/tapes.db &
TAPES_PID=$!
echo "Tapes proxy started (PID: $TAPES_PID)"

# Start OpenClaw gateway
echo "Starting OpenClaw gateway..."
openclaw gateway run --verbose
