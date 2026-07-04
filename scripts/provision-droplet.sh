#!/usr/bin/env bash
set -euo pipefail

# DigitalOcean droplet provisioning for clawchief
# Installs OpenClaw + tapes + gws + gh directly on the droplet (no VM layer)
# Prerequisites: doctl CLI authenticated (doctl auth init)

DROPLET_NAME="clawchief"
REGION="sfo3"
SIZE="s-1vcpu-2gb"  # $12/mo — 1 vCPU, 2GB RAM
IMAGE="ubuntu-24-04-x64"

echo "=== Provisioning clawchief droplet ==="

# Check doctl
if ! command -v doctl &>/dev/null; then
  echo "ERROR: doctl not installed. Install with: brew install doctl"
  exit 1
fi

# Check for SSH key
SSH_KEYS=$(doctl compute ssh-key list --format ID --no-header | head -1)
if [ -z "$SSH_KEYS" ]; then
  echo "ERROR: No SSH keys found. Add one with: doctl compute ssh-key import"
  exit 1
fi

echo "Creating droplet..."
echo "  Name:   $DROPLET_NAME"
echo "  Region: $REGION"
echo "  Size:   $SIZE (2GB RAM, 1 vCPU)"
echo "  Image:  $IMAGE"
echo ""

DROPLET_IP=$(doctl compute droplet create "$DROPLET_NAME" \
  --region "$REGION" \
  --size "$SIZE" \
  --image "$IMAGE" \
  --ssh-keys "$SSH_KEYS" \
  --wait \
  --format PublicIPv4 \
  --no-header)

echo "Droplet created at: $DROPLET_IP"
echo ""
echo "=== Running initial setup ==="

# Wait for SSH to be ready
echo "Waiting for SSH..."
for i in $(seq 1 30); do
  if ssh -o StrictHostKeyChecking=no -o ConnectTimeout=5 "root@$DROPLET_IP" "echo ready" 2>/dev/null; then
    break
  fi
  sleep 5
done

# Remote setup — installs everything directly on the droplet
ssh "root@$DROPLET_IP" bash <<'REMOTE'
set -euo pipefail

# System update
apt-get update && apt-get upgrade -y

# Add swap (2GB for memory headroom)
fallocate -l 2G /swapfile
chmod 600 /swapfile
mkswap /swapfile
swapon /swapfile
echo '/swapfile none swap sw 0 0' >> /etc/fstab

# Install Node.js 22
curl -fsSL https://deb.nodesource.com/setup_22.x | bash -
apt-get install -y nodejs git

# Install OpenClaw
curl -fsSL https://openclaw.ai/install.sh | bash

# Install tapes
curl -fsSL https://download.tapes.dev/install | bash

# Install gh CLI
curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg | dd of=/usr/share/keyrings/githubcli-archive-keyring.gpg
echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" | tee /etc/apt/sources.list.d/github-cli.list > /dev/null
apt-get update && apt-get install -y gh

# Install gws (Google Workspace CLI)
npm install -g @googleworkspace/cli

# Create config directories
mkdir -p ~/.config/gws

echo "=== Setup complete ==="
node --version
openclaw --version 2>/dev/null || echo "openclaw installed"
tapes version
gh --version
echo "gws installed: $(command -v gws)"
REMOTE

echo ""
echo "========================================="
echo "  Droplet ready: $DROPLET_IP"
echo "========================================="
echo ""
echo "NEXT STEPS — run these in order:"
echo ""
echo "--- Step 1: SSH into the droplet ---"
echo ""
echo "  ssh root@$DROPLET_IP"
echo ""
echo "--- Step 2: Clone clawchief ---"
echo ""
echo "  git clone https://github.com/papercomputeco/clawchief"
echo "  cd clawchief"
echo ""
echo "--- Step 3: Set API key ---"
echo ""
echo "  export ANTHROPIC_API_KEY='sk-ant-...'"
echo "  echo 'export ANTHROPIC_API_KEY=\"sk-ant-...\"' >> ~/.bashrc"
echo ""
echo "--- Step 4: Authenticate GitHub ---"
echo ""
echo "  gh auth login"
echo "  (select GitHub.com → HTTPS → paste a personal access token)"
echo ""
echo "--- Step 5: Authenticate Google Workspace (headless) ---"
echo ""
echo "  On your LOCAL machine (has a browser):"
echo "    gws auth login"
echo "    gws auth export --unmasked > /tmp/gws-credentials.json"
echo "    scp /tmp/gws-credentials.json root@$DROPLET_IP:~/.config/gws/credentials.json"
echo "    rm /tmp/gws-credentials.json"
echo ""
echo "  Then on the DROPLET:"
echo "    export GOOGLE_WORKSPACE_CLI_CREDENTIALS_FILE=~/.config/gws/credentials.json"
echo "    echo 'export GOOGLE_WORKSPACE_CLI_CREDENTIALS_FILE=~/.config/gws/credentials.json' >> ~/.bashrc"
echo "    gws gmail +triage --max 1   # verify it works"
echo ""
echo "--- Step 6: Start clawchief ---"
echo ""
echo "  cd ~/clawchief"
echo "  bash scripts/start-prod.sh"
echo ""
echo "--- Optional: Persistent access via Tailscale ---"
echo ""
echo "  curl -fsSL https://tailscale.com/install.sh | sh"
echo "  tailscale up"
echo ""
echo "--- Optional: Access dashboard via SSH tunnel ---"
echo ""
echo "  ssh -L 18789:localhost:18789 root@$DROPLET_IP"
echo "  open http://localhost:18789"
echo ""
