#!/usr/bin/env bash
# clawchief shell function — source this from your ~/.zshrc or ~/.bashrc.
# The GitHub repo is named `clawchief` but may be cloned under any local
# directory name. Point this at wherever you cloned it, e.g.:
#   source ~/code/papercomputeco/staffchief/scripts/clawchief.sh
#
# Then use:
#   clawchief                            # SSH into the droplet interactively
#   clawchief logs                       # tail the gateway log file
#   clawchief tmux                       # attach to the running tmux session
#   clawchief restart                    # restart the gateway in tmux
#   clawchief status                     # openclaw status
#   clawchief skills                     # list loaded skills
#   clawchief slack-test "hello"         # send a test DM from clawchief to you
#   clawchief auth-sync                  # refresh gws creds on droplet (handles RAPT expiry)
#   clawchief connections-sync           # scp ./Connections.csv to droplet (CSV is gitignored)
#   clawchief "openclaw models"          # run any openclaw command
#   clawchief "<any shell command>"      # run any command on the droplet

# Set CLAWCHIEF_HOST in your shell profile, e.g.:
#   export CLAWCHIEF_HOST=root@<droplet-ip>
: "${CLAWCHIEF_TMUX:=clawchief}"

clawchief() {
  if [ -z "${CLAWCHIEF_HOST:-}" ]; then
    echo "clawchief: set CLAWCHIEF_HOST to your droplet ssh target (e.g. root@<droplet-ip>)" >&2
    return 1
  fi
  if [ $# -eq 0 ]; then
    ssh "$CLAWCHIEF_HOST"
    return
  fi

  # Intercept commands that cannot work on the headless droplet and run them
  # on the laptop instead. The droplet has no browser, and scripts/install-droplet.sh
  # deliberately omits gcloud + the Google Cloud OAuth client, so the entire
  # `gws auth` family (login, setup, status, logout, export) only has meaningful
  # state on the laptop. See clawchief/TOOLS.md § RAPT Expiry Recovery for the
  # full laptop-side refresh flow.
  #
  # Patterns are ordered most-specific first: --force (not a real gws flag, but
  # common muscle memory) is translated to `gws auth logout && gws auth login`
  # before the generic `gws auth *` handler would catch it.
  #
  # Implementation notes:
  #   * We normalize whitespace in $* before pattern matching so embedded
  #     newlines/tabs/runs of spaces (e.g. from zsh multi-line quoted input
  #     like `clawchief "gws auth login --force<ENTER>"`) don't break the
  #     match. tr collapses runs, sed trims ends.
  #   * We deliberately do NOT use `eval` anywhere on the input — `eval "cmd $*"`
  #     would re-execute command substitutions (`$(...)`, backticks) embedded
  #     in the user's string, turning a quoted clawchief arg into an injection
  #     vector.
  #   * `set --` with an unquoted parameter expansion word-splits on IFS but
  #     does NOT re-execute command substitutions, so it's the safe primitive
  #     for turning a single $* string back into a $@ array.
  #   * zsh does not word-split on parameter expansion by default; `${=var}`
  #     forces it. bash word-splits unquoted expansions automatically.
  #   * macOS bash 3.2.57 has a bug where `${var//--force/}` mangles the
  #     output with a spurious DEL byte, so we use sed for the --force strip
  #     instead of bash parameter expansion.
  local _nw
  _nw=$(printf '%s' "$*" | tr -s '[:space:]' ' ' | sed 's/^ //; s/ $//')
  case "$_nw" in
    "gws auth login --storage plaintext"|"gws auth login --storage plaintext "*)
      cat >&2 <<'EOF'
clawchief: '--storage plaintext' is not a gws auth login flag. gws always stores
           credentials encrypted at ~/.config/gws/credentials.enc. For a
           plaintext export (e.g. to scp to the droplet), run
           'gws auth export --unmasked > creds.json' AFTER login finishes.
           Stripping the flag and running 'gws auth login' now…
EOF
      local _rest
      _rest=$(printf '%s' "$_nw" | sed 's/^gws auth login --storage plaintext *//')
      if [ -n "${ZSH_VERSION:-}" ]; then
        set -- ${=_rest}
      else
        # shellcheck disable=SC2086
        set -- $_rest
      fi
      command gws auth login "$@"
      return
      ;;
    "gws auth login --force"|"gws auth login --force "*)
      cat >&2 <<'EOF'
clawchief: '--force' is not a gws auth login flag. Translating to
           'gws auth logout && gws auth login' — clears the cached token and
           runs a fresh browser flow. Running locally now…
EOF
      local _rest
      _rest=$(printf '%s' "$_nw" | sed 's/^gws auth login --force *//')
      if [ -n "${ZSH_VERSION:-}" ]; then
        # zsh: ${=var} forces word-splitting on parameter expansion
        set -- ${=_rest}
      else
        # bash: unquoted expansion word-splits by default
        # shellcheck disable=SC2086
        set -- $_rest
      fi
      command gws auth logout && command gws auth login "$@"
      return
      ;;
    "gws auth"|"gws auth "*)
      cat >&2 <<'EOF'
clawchief: 'gws auth' subcommands must run on the laptop, not the droplet.
           The droplet has no browser and install-droplet.sh deliberately omits
           gcloud + the OAuth client, so credentials, tokens, and the keyring
           backend only exist locally. See clawchief/TOOLS.md § RAPT Expiry
           Recovery for the full refresh flow. Running locally now…
EOF
      if [ -n "${ZSH_VERSION:-}" ]; then
        set -- ${=_nw}
      else
        # shellcheck disable=SC2086
        set -- $_nw
      fi
      shift  # drop the leading "gws"
      command gws "$@"
      return
      ;;
  esac

  case "$1" in
    logs)
      ssh "$CLAWCHIEF_HOST" "tail -f /var/log/clawchief.log"
      ;;
    journal)
      ssh "$CLAWCHIEF_HOST" "journalctl -u clawchief -f"
      ;;
    tmux|attach)
      TERM=xterm-256color ssh -t "$CLAWCHIEF_HOST" "tmux attach -t $CLAWCHIEF_TMUX"
      ;;
    restart)
      ssh "$CLAWCHIEF_HOST" "systemctl restart clawchief && sleep 4 && systemctl status clawchief --no-pager | head -10"
      ;;
    stop)
      ssh "$CLAWCHIEF_HOST" "systemctl stop clawchief"
      ;;
    start)
      ssh "$CLAWCHIEF_HOST" "systemctl start clawchief && sleep 4 && systemctl status clawchief --no-pager | head -10"
      ;;
    status)
      ssh "$CLAWCHIEF_HOST" "openclaw status 2>&1 | head -25"
      ;;
    skills)
      ssh "$CLAWCHIEF_HOST" "openclaw skills 2>&1"
      ;;
    config)
      ssh "$CLAWCHIEF_HOST" "cat /root/.openclaw/openclaw.json"
      ;;
    pull)
      ssh "$CLAWCHIEF_HOST" "cd /root/clawchief && git pull"
      ;;
    auth-sync)
      # Refresh gws credentials on the droplet from the laptop.
      # If the laptop's token is invalid (RAPT expired), runs `gws auth login`
      # first to re-auth via browser. Then exports the decrypted creds and
      # ships them to /root/.config/gws/credentials.json on the droplet.
      # See clawchief/TOOLS.md § RAPT Expiry Recovery for the manual flow.
      if ! command -v gws >/dev/null 2>&1; then
        echo "clawchief auth-sync: gws not found on PATH" >&2
        return 1
      fi
      if ! command gws auth status 2>/dev/null | grep -q '"token_valid": true'; then
        echo "Laptop gws token invalid or missing — running 'gws auth login' (browser will open)…"
        command gws auth login || return 1
        if ! command gws auth status 2>/dev/null | grep -q '"token_valid": true'; then
          echo "clawchief auth-sync: token still invalid after login — bailing" >&2
          return 1
        fi
      fi
      local _tmp
      _tmp="$(mktemp -t gws-creds.XXXXXX.json)"
      chmod 600 "$_tmp"
      if ! command gws auth export --unmasked > "$_tmp"; then
        echo "clawchief auth-sync: 'gws auth export --unmasked' failed" >&2
        rm -f "$_tmp"
        return 1
      fi
      if ! scp -q "$_tmp" "$CLAWCHIEF_HOST:/root/.config/gws/credentials.json"; then
        echo "clawchief auth-sync: scp to $CLAWCHIEF_HOST failed" >&2
        rm -f "$_tmp"
        return 1
      fi
      rm -f "$_tmp"
      ssh "$CLAWCHIEF_HOST" "chmod 600 /root/.config/gws/credentials.json"
      echo "✓ creds synced → $CLAWCHIEF_HOST:/root/.config/gws/credentials.json"
      echo "Verifying with gmail probe…"
      ssh "$CLAWCHIEF_HOST" "gws gmail +triage --max 1" | head -20
      ;;
    slack-test)
      shift
      if [ -z "${CLAWCHIEF_SLACK_USER:-}" ]; then
        echo "clawchief: set CLAWCHIEF_SLACK_USER to your Slack member ID (Slack profile → ⋯ → Copy member ID)" >&2
        return 1
      fi
      local msg="${*:-clawchief test message}"
      ssh "$CLAWCHIEF_HOST" "curl -sS -H \"Authorization: Bearer \$(jq -r .channels.slack.botToken /root/.openclaw/openclaw.json)\" -H 'Content-Type: application/json' -d '{\"channel\":\"$CLAWCHIEF_SLACK_USER\",\"text\":\"$msg\"}' https://slack.com/api/chat.postMessage" | head -c 200
      echo
      ;;
    db-sync)
      # Renamed to connections-sync (Apr 2026): the SQLite snapshot path was
      # retired in favor of Connections.csv. Translate so muscle memory works.
      cat >&2 <<'EOF'
clawchief: 'db-sync' was renamed to 'connections-sync' — the linked-connections
           SQLite path was retired in favor of Connections.csv at the staffchief
           repo root. Running 'clawchief connections-sync' now…
EOF
      clawchief connections-sync
      return $?
      ;;
    connections-sync)
      # scp ./Connections.csv from $PWD to /root/clawchief/Connections.csv on
      # the droplet. The CSV is gitignored (contains emails) so it can't ride
      # the normal `git pull` deploy path. Run this from the staffchief repo
      # root after dropping a fresh LinkedIn export there.
      local src="${PWD}/Connections.csv"
      if [ ! -f "$src" ]; then
        echo "clawchief connections-sync: no Connections.csv in $PWD" >&2
        echo "  cd into the staffchief repo root and try again." >&2
        return 1
      fi
      if ! scp -q "$src" "$CLAWCHIEF_HOST:/root/clawchief/Connections.csv"; then
        echo "clawchief connections-sync: scp failed" >&2
        return 1
      fi
      local size
      size="$(du -h "$src" | awk '{print $1}')"
      echo "✓ synced ${size} → ${CLAWCHIEF_HOST}:/root/clawchief/Connections.csv"
      ;;
    -h|--help|help)
      cat <<EOF
clawchief — operate the clawchief droplet from your laptop

Usage:
  clawchief                       SSH in interactively
  clawchief logs                  Tail /var/log/clawchief.log (gateway)
  clawchief journal               Tail systemd journal for clawchief.service
  clawchief tmux                  Attach to a tmux session named clawchief (legacy)
  clawchief start                 systemctl start clawchief
  clawchief stop                  systemctl stop clawchief
  clawchief restart               systemctl restart clawchief
  clawchief status                openclaw status
  clawchief skills                List loaded skills
  clawchief config                Print openclaw.json (contains secrets)
  clawchief pull                  git pull on the droplet
  clawchief slack-test "msg"      Send a test DM from clawchief to bdougie
  clawchief connections-sync      scp ./Connections.csv (\$PWD) to /root/clawchief/Connections.csv
  clawchief auth-sync             Refresh gws credentials on the droplet (handles RAPT expiry —
                                  runs 'gws auth login' on the laptop if needed, then exports +
                                  scps the decrypted creds to /root/.config/gws/credentials.json)
  clawchief "<command>"           Run any command on the droplet

Notes:
  All 'gws auth' subcommands (login, setup, status, logout, export) are
  auto-redirected to the laptop — the droplet has no browser, no gcloud OAuth
  client, and no local credential keyring. See clawchief/TOOLS.md § RAPT
  Expiry Recovery for the full refresh flow.
  'gws auth login --force' is translated to 'gws auth logout && gws auth login'
  (the CLI has no --force flag; logout+login is the canonical fresh re-auth).

Environment:
  CLAWCHIEF_HOST        ssh target, e.g. root@<droplet-ip> (required)
  CLAWCHIEF_SLACK_USER  your Slack member ID, for slack-test (required for slack-test)
  CLAWCHIEF_TMUX        tmux session name (default: clawchief)
EOF
      ;;
    *)
      ssh "$CLAWCHIEF_HOST" "$@"
      ;;
  esac
}
