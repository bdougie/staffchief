#!/usr/bin/env bash
set -euo pipefail

# Self-contained droplet bootstrap for clawchief
# Run this on a fresh Ubuntu 24.04 droplet:
#   scp scripts/install-droplet.sh root@<IP>:/tmp/install.sh
#   ssh root@<IP> "bash /tmp/install.sh"

echo "=== clawchief droplet bootstrap ==="

# 1. System update
echo "--- Updating system ---"
apt-get update
DEBIAN_FRONTEND=noninteractive apt-get upgrade -y

# 2. Add 2GB swap (memory headroom for Node + agent processes)
if ! swapon --show | grep -q swapfile; then
  echo "--- Adding 2GB swap ---"
  fallocate -l 2G /swapfile
  chmod 600 /swapfile
  mkswap /swapfile
  swapon /swapfile
  echo '/swapfile none swap sw 0 0' >> /etc/fstab
fi

# 3. Base packages
echo "--- Installing base packages ---"
apt-get install -y curl git ca-certificates gnupg

# 4. Node.js 22 (for OpenClaw and gws)
if ! command -v node &>/dev/null; then
  echo "--- Installing Node.js 22 ---"
  curl -fsSL https://deb.nodesource.com/setup_22.x | bash -
  apt-get install -y nodejs
fi
echo "Node: $(node --version)"

# 5. OpenClaw
if ! command -v openclaw &>/dev/null; then
  echo "--- Installing OpenClaw ---"
  curl -fsSL https://openclaw.ai/install.sh | bash
fi

# 6. Tapes
if ! command -v tapes &>/dev/null; then
  echo "--- Installing tapes ---"
  curl -fsSL https://download.tapes.dev/install | bash
fi

# 7. GitHub CLI
if ! command -v gh &>/dev/null; then
  echo "--- Installing gh CLI ---"
  curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg \
    | dd of=/usr/share/keyrings/githubcli-archive-keyring.gpg
  echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" \
    | tee /etc/apt/sources.list.d/github-cli.list > /dev/null
  apt-get update
  apt-get install -y gh
fi

# 8. Google Workspace CLI (gws)
if ! command -v gws &>/dev/null; then
  echo "--- Installing gws (Google Workspace CLI) ---"
  npm install -g @googleworkspace/cli
fi

# 9. ClawHub CLI (community skill marketplace)
if ! command -v clawhub &>/dev/null; then
  echo "--- Installing clawhub CLI ---"
  npm install -g clawhub
fi

# 10. Slack SDKs (required if you wire up the slack channel later)
#     Bolt is needed by the openclaw slack extension's plugin loader,
#     installed into openclaw's local node_modules so it resolves correctly.
if [ -d /usr/lib/node_modules/openclaw ]; then
  echo "--- Installing @slack/bolt into openclaw node_modules ---"
  ( cd /usr/lib/node_modules/openclaw && npm install @slack/bolt --no-save 2>&1 | tail -2 )
fi

# 11. Linear CLI (required by the openclaw-linear skill)
if ! command -v linear &>/dev/null; then
  echo "--- Installing linear CLI ---"
  apt-get install -y -qq xz-utils
  curl -fsSL https://github.com/schpet/linear-cli/releases/download/v2.0.0/linear-x86_64-unknown-linux-gnu.tar.xz -o /tmp/linear.tar.xz
  mkdir -p /tmp/linear-extract
  tar -xJf /tmp/linear.tar.xz -C /tmp/linear-extract
  install -m 0755 /tmp/linear-extract/linear-x86_64-unknown-linux-gnu/linear /usr/local/bin/linear
  rm -rf /tmp/linear.tar.xz /tmp/linear-extract
fi

# 12. Python requests (used by the granola sync script)
if ! python3 -c 'import requests' 2>/dev/null; then
  echo "--- Installing python3-requests ---"
  apt-get install -y -qq python3-requests
fi

# 13. Config directories
mkdir -p ~/.config/gws
mkdir -p "/root/Library/Application Support/Granola"  # granola sync expects mac-style path

# 14. Verify
echo ""
echo "=== Bootstrap complete ==="
echo "Node:     $(node --version)"
echo "OpenClaw: $(command -v openclaw && echo 'installed')"
echo "tapes:    $(tapes version 2>&1 | head -1)"
echo "gh:       $(gh --version | head -1)"
echo "gws:      $(command -v gws && echo 'installed')"
echo "clawhub:  $(command -v clawhub && echo 'installed')"
echo "linear:   $(linear --version 2>&1 | head -1)"
echo ""
echo "Next steps (run as the user, not via this script):"
echo "  1. export ANTHROPIC_API_KEY='sk-ant-...'"
echo "  2. gh auth login"
echo "  3. (from local machine) scp gws credentials to ~/.config/gws/credentials.json"
echo "  4. git clone https://github.com/bdougie/clawchief && cd clawchief"
echo "  5. bash scripts/start-prod.sh"
