#!/usr/bin/env bash
set -euo pipefail

WRAPPER="$HOME/.local/bin/claude-ollama"
ALIAS_FILE="$HOME/.bash_aliases"
PROXY_URL="http://localhost:8082"
CLAUDE_BIN="$HOME/.local/bin/claude"

function status() {
  echo "=== Claude CLI Local Proxy Status ==="
  echo "Wrapper: $WRAPPER"
  echo "Alias file: $ALIAS_FILE"
  echo "Proxy URL: $PROXY_URL"
  echo

  if [ -f "$WRAPPER" ]; then
    echo "[OK] Wrapper exists"
  else
    echo "[FAIL] Wrapper missing"
    exit 1
  fi

  if [ -f "$ALIAS_FILE" ]; then
    if grep -qE '^alias claude-ollama=' "$ALIAS_FILE" && grep -qE '^alias claude=' "$ALIAS_FILE"; then
      echo "[OK] Aliases present in $ALIAS_FILE"
    else
      echo "[WARN] Aliases missing or incomplete in $ALIAS_FILE"
    fi
  else
    echo "[WARN] Alias file not found: $ALIAS_FILE"
  fi

  if [ -f "$CLAUDE_BIN" ]; then
    echo "[OK] Installed claude binary exists"
  else
    echo "[FAIL] Installed claude binary missing: $CLAUDE_BIN"
    exit 1
  fi

  if [ -f "./.vscode/settings.json" ]; then
    echo "[OK] Workspace VS Code settings file exists"
    if grep -q 'claudeCode.claudeProcessWrapper' ./.vscode/settings.json; then
      echo "[OK] claudeCode.claudeProcessWrapper is configured"
    else
      echo "[WARN] claudeCode.claudeProcessWrapper is missing in .vscode/settings.json"
    fi
    if grep -q 'ANTHROPIC_API_KEY' ./.vscode/settings.json && grep -q 'OPENAI_API_KEY' ./.vscode/settings.json; then
      echo "[OK] proxy auth env vars present in .vscode/settings.json"
    else
      echo "[WARN] proxy auth env vars missing in .vscode/settings.json"
    fi
  else
    echo "[WARN] Workspace VS Code settings file missing: ./.vscode/settings.json"
  fi

  if [ -f "./.claude/settings.json" ]; then
    echo "[OK] Workspace Claude config file exists"
  else
    echo "[WARN] Workspace Claude config missing: ./.claude/settings.json"
  fi

  if command -v curl >/dev/null 2>&1; then
    status_code=$(curl -m5 -sS -o /dev/null -w "%{http_code}" "$PROXY_URL" || true)
    if [ "$status_code" = "200" ] || [ "$status_code" = "404" ] || [ "$status_code" = "400" ]; then
      echo "[OK] Proxy reachable at $PROXY_URL (HTTP $status_code)"
    else
      echo "[WARN] Proxy did not respond cleanly at $PROXY_URL (HTTP $status_code)"
    fi
  else
    echo "[WARN] curl not installed; cannot test proxy HTTP status"
  fi

  echo
  echo "To use the wrapper now, run: source ~/.bash_aliases"
  echo "Then use: claude --help or claude-ollama --help"
}

function revert() {
  echo "=== Reverting local proxy wrapper changes ==="
  if [ -f "$WRAPPER" ]; then
    rm -f "$WRAPPER"
    echo "Removed wrapper: $WRAPPER"
  else
    echo "Wrapper not found: $WRAPPER"
  fi

  if [ -f "$ALIAS_FILE" ]; then
    cp "$ALIAS_FILE" "$ALIAS_FILE.bak"
    grep -vE '^alias claude-ollama=|^alias claude=' "$ALIAS_FILE.bak" > "$ALIAS_FILE"
    echo "Removed aliases from $ALIAS_FILE (backup at $ALIAS_FILE.bak)"
  else
    echo "Alias file not found: $ALIAS_FILE"
  fi

  echo "Revert complete. Open a new shell or run: source ~/.bash_aliases"
}

function usage() {
  cat <<EOF
Usage: $0 <command>
Commands:
  status   Check wrapper, aliases, and proxy connectivity
  revert   Remove the wrapper and alias entries
EOF
}

if [ $# -ne 1 ]; then
  usage
  exit 1
fi

case "$1" in
  status)
    status
    ;;
  revert)
    revert
    ;;
  *)
    usage
    exit 1
    ;;
esac
