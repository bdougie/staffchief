#!/usr/bin/env bash
set -euo pipefail

# Production start script — runs directly on the droplet (no VM)
# For local dev with stereOS, use: mb up && mb ssh clawchief

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
OPENCLAW_SKILLS="$(npm root -g)/openclaw/skills"

echo "=== Starting clawchief (production) ==="

# Verify required env vars
if [ -z "${ANTHROPIC_API_KEY:-}" ]; then
  echo "ERROR: ANTHROPIC_API_KEY not set"
  exit 1
fi

# Copy skills into OpenClaw
if [ -d "$PROJECT_DIR/skills" ] && [ -d "$OPENCLAW_SKILLS" ]; then
  cp -r "$PROJECT_DIR/skills"/* "$OPENCLAW_SKILLS/"
  echo "Skills copied to OpenClaw"
fi

# Kill any stale tapes proxy from a previous run BEFORE starting a fresh one
pkill -9 tapes 2>/dev/null || true
sleep 1

# Initialize tapes only on first run — `tapes init` overwrites config.toml each
# time, which would clobber provider settings if we kept them there.
if [ ! -f "$PROJECT_DIR/.tapes/config.toml" ]; then
  tapes init 2>/dev/null || true
fi

# Start tapes proxy in background as an Anthropic proxy so OpenClaw traffic
# flows through tapes for capture. clawtel reads the `nodes` table from the
# same sqlite for token telemetry.
tapes serve \
  --sqlite ~/.tapes/tapes.db \
  --provider anthropic \
  --upstream https://api.anthropic.com \
  > /tmp/tapes.log 2>&1 &
TAPES_PID=$!
echo "Tapes proxy started (PID: $TAPES_PID, logs: /tmp/tapes.log)"

# Wait briefly for the proxy to bind :8080 before starting the gateway
for _ in 1 2 3 4 5; do
  if ss -tln 2>/dev/null | grep -q ':8080'; then break; fi
  sleep 1
done

# Run onboarding if first time (OpenClaw creates ~/.openclaw/agents during onboarding)
if [ ! -d "$HOME/.openclaw/agents" ]; then
  echo "Running OpenClaw onboarding (first run)..."
  openclaw onboard --install-daemon
fi

# Route OpenClaw's Anthropic calls through the tapes proxy so sessions get captured
export ANTHROPIC_BASE_URL="http://localhost:8080"

# Start OpenClaw gateway
# --allow-unconfigured lets the gateway run in local-only mode without
# explicit gateway.mode config (OpenClaw onboarding sets up agents but
# not the gateway itself)
echo "Starting OpenClaw gateway..."
openclaw gateway --allow-unconfigured
