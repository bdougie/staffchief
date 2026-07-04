#!/usr/bin/env bash
set -euo pipefail

echo "=== Installing clawchief dependencies ==="

# Node.js (for OpenClaw and gws)
if ! command -v node &>/dev/null; then
  curl -fsSL https://deb.nodesource.com/setup_22.x | bash -
  apt-get install -y nodejs
fi
echo "Node: $(node --version)"

# OpenClaw
if ! command -v openclaw &>/dev/null; then
  curl -fsSL https://openclaw.ai/install.sh | bash
fi
echo "OpenClaw: $(openclaw --version)"

# Tapes
if ! command -v tapes &>/dev/null; then
  curl -fsSL https://download.tapes.dev/install | bash
fi
echo "Tapes: $(tapes version)"

# gws (Google Workspace CLI)
if ! command -v gws &>/dev/null; then
  npm install -g @googleworkspace/cli
fi
echo "gws: $(gws --version 2>/dev/null || echo 'installed')"

# gh (GitHub CLI)
if ! command -v gh &>/dev/null; then
  echo "WARNING: gh not installed. GitHub triage will not work."
fi

echo "=== Installation complete ==="
