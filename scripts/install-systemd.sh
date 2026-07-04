#!/usr/bin/env bash
set -euo pipefail

# Install clawchief as a systemd service so it survives reboots.
# Run on the droplet as root.
#
# Usage:
#   bash scripts/install-systemd.sh
#
# After install:
#   systemctl status clawchief
#   journalctl -u clawchief -f

UNIT_SRC="/root/clawchief/scripts/clawchief.service"
UNIT_DST="/etc/systemd/system/clawchief.service"

if [ "$(id -u)" -ne 0 ]; then
  echo "ERROR: must run as root"
  exit 1
fi

if [ ! -f "$UNIT_SRC" ]; then
  echo "ERROR: $UNIT_SRC not found. Run from a clawchief checkout."
  exit 1
fi

echo "=== Installing clawchief systemd unit ==="

# 1. Stop any running tmux gateway from manual setup
if tmux has-session -t clawchief 2>/dev/null; then
  echo "--- Stopping existing tmux session ---"
  tmux kill-session -t clawchief
fi

# 2. Stop any running gateway/tapes from manual setup
echo "--- Stopping any running gateway processes ---"
openclaw gateway stop 2>/dev/null || true
pkill -9 -f openclaw-gateway 2>/dev/null || true
pkill -9 -f 'tapes serve' 2>/dev/null || true
sleep 2

# 3. Install the unit file
echo "--- Installing unit file ---"
cp "$UNIT_SRC" "$UNIT_DST"
chmod 644 "$UNIT_DST"

# 4. Reload systemd, enable, and start
echo "--- Enabling and starting clawchief.service ---"
systemctl daemon-reload
systemctl enable clawchief.service
systemctl restart clawchief.service

# 5. Wait for startup and report status
sleep 5
echo ""
echo "=== systemctl status clawchief ==="
systemctl status clawchief --no-pager || true
echo ""
echo "=== Recent gateway log ==="
tail -20 /var/log/clawchief.log 2>/dev/null || echo "(no logs yet)"
echo ""
echo "=== Done ==="
echo ""
echo "Useful commands:"
echo "  systemctl status clawchief       - check status"
echo "  systemctl restart clawchief      - restart"
echo "  systemctl stop clawchief         - stop"
echo "  journalctl -u clawchief -f       - tail systemd logs"
echo "  tail -f /var/log/clawchief.log   - tail gateway logs"
