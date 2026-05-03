#!/usr/bin/env bash
set -euo pipefail

# Claude Code Local Proxy Setup Script
# This script sets up Claude Code to work with a local Ollama backend via proxy
# Run this on a fresh system to avoid the configuration struggles we had

# Configuration
PROXY_REPO_URL="https://github.com/nielspeter/claude-code-proxy.git"
PROXY_DIR="$HOME/Documents/claude/claude-code-proxy"
PROXY_PORT="8082"
OLLAMA_MODEL="qwen2.5:14b"
OLLAMA_URL="http://localhost:11434/v1"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

check_prerequisites() {
    log_info "Checking prerequisites..."

    # Check if ollama is installed and running
    if ! command -v ollama &> /dev/null; then
        log_error "Ollama is not installed. Please install it first:"
        log_error "  curl -fsSL https://ollama.ai/install.sh | sh"
        exit 1
    fi

    # Check if ollama is running
    if ! curl -s "$OLLAMA_URL" &> /dev/null; then
        log_error "Ollama is not running. Please start it:"
        log_error "  ollama serve"
        exit 1
    fi

    # Check if the model is available
    if ! ollama list | grep -q "$OLLAMA_MODEL"; then
        log_warn "Model $OLLAMA_MODEL not found. Pulling it..."
        ollama pull "$OLLAMA_MODEL"
    fi

    # Check if claude CLI is installed
    if ! command -v claude &> /dev/null; then
        log_error "Claude CLI is not installed. Please install it from:"
        log_error "  https://claude.com/claude-code"
        exit 1
    fi

    # Check if VS Code is available
    if ! command -v code &> /dev/null; then
        log_warn "VS Code 'code' command not found. Make sure VS Code is installed and 'code' is in PATH"
    fi

    log_success "Prerequisites check passed"
}

setup_proxy() {
    log_info "Setting up Claude Code proxy..."

    # Create workspace directory
    mkdir -p "$HOME/Documents/claude"

    # Clone or update proxy repo
    if [ -d "$PROXY_DIR" ]; then
        log_info "Proxy repo already exists, updating..."
        cd "$PROXY_DIR"
        git pull
    else
        log_info "Cloning proxy repository..."
        git clone "$PROXY_REPO_URL" "$PROXY_DIR"
        cd "$PROXY_DIR"
    fi

    # Build the proxy
    log_info "Building proxy..."
    go mod download
    go build -o claude-code-proxy cmd/claude-code-proxy/main.go

    # Create proxy environment config
    log_info "Creating proxy configuration..."
    mkdir -p "$HOME/.claude"
    cat > "$HOME/.claude/proxy.env" << EOF
OPENAI_BASE_URL=$OLLAMA_URL
ANTHROPIC_DEFAULT_SONNET_MODEL=$OLLAMA_MODEL
ANTHROPIC_DEFAULT_HAIKU_MODEL=$OLLAMA_MODEL
EOF

    # Start proxy daemon
    log_info "Starting proxy daemon..."
    if pgrep -f "claude-code-proxy" &> /dev/null; then
        log_warn "Proxy already running, restarting..."
        pkill -f "claude-code-proxy" || true
        sleep 2
    fi

    nohup ./claude-code-proxy > proxy.log 2>&1 &
    sleep 3

    # Verify proxy is running
    if curl -s "http://localhost:$PROXY_PORT" &> /dev/null; then
        log_success "Proxy is running on http://localhost:$PROXY_PORT"
    else
        log_error "Proxy failed to start. Check $PROXY_DIR/proxy.log"
        exit 1
    fi
}

create_wrapper_script() {
    log_info "Creating Claude CLI wrapper script..."

    cat > "$HOME/.local/bin/claude-ollama" << 'EOF'
#!/usr/bin/env bash
# Wrapper to run the installed claude CLI against the local Claude Code proxy.
# This uses the proxy at http://localhost:8082 and bypasses Anthropic cloud login.

OPENAI_BASE_URL="http://localhost:8082"
ANTHROPIC_BASE_URL="http://localhost:8082"
ANTHROPIC_API_KEY="local"
OPENAI_API_KEY="local"

export OPENAI_BASE_URL
export ANTHROPIC_BASE_URL
export ANTHROPIC_API_KEY
export OPENAI_API_KEY

exec /home/anay/.local/bin/claude "$@"
EOF

    # Make it executable
    chmod +x "$HOME/.local/bin/claude-ollama"

    log_success "Wrapper script created at $HOME/.local/bin/claude-ollama"
}

setup_shell_aliases() {
    log_info "Setting up shell aliases..."

    # Create or update bash aliases
    touch "$HOME/.bash_aliases"

    # Remove existing aliases if they exist
    sed -i '/^alias claude-ollama=/d' "$HOME/.bash_aliases"
    sed -i '/^alias claude=/d' "$HOME/.bash_aliases"

    # Add new aliases
    cat >> "$HOME/.bash_aliases" << EOF

# Alias for local Claude CLI via Ollama proxy
alias claude-ollama="$HOME/.local/bin/claude-ollama"
alias claude="$HOME/.local/bin/claude-ollama"
EOF

    log_success "Shell aliases added to $HOME/.bash_aliases"
}

setup_vscode_workspace() {
    log_info "Setting up VS Code workspace configuration..."

    WORKSPACE_DIR="$HOME/Documents/claude"
    VSCODE_SETTINGS="$WORKSPACE_DIR/.vscode/settings.json"
    CLAUDE_SETTINGS="$WORKSPACE_DIR/.claude/settings.json"

    # Create VS Code settings
    mkdir -p "$WORKSPACE_DIR/.vscode"
    cat > "$VSCODE_SETTINGS" << EOF
{
  "claudeCode.environmentVariables": [
    {
      "name": "OPENAI_BASE_URL",
      "value": "http://localhost:$PROXY_PORT"
    },
    {
      "name": "ANTHROPIC_BASE_URL",
      "value": "http://localhost:$PROXY_PORT"
    },
    {
      "name": "ANTHROPIC_API_KEY",
      "value": "local"
    },
    {
      "name": "OPENAI_API_KEY",
      "value": "local"
    }
  ],
  "claudeCode.claudeProcessWrapper": "$HOME/.local/bin/claude-ollama",
  "claudeCode.disableLoginPrompt": true
}
EOF

    # Create workspace Claude settings
    mkdir -p "$WORKSPACE_DIR/.claude"
    cat > "$CLAUDE_SETTINGS" << EOF
{
  "env": {
    "OPENAI_BASE_URL": "http://localhost:$PROXY_PORT",
    "ANTHROPIC_BASE_URL": "http://localhost:$PROXY_PORT",
    "ANTHROPIC_API_KEY": "local",
    "OPENAI_API_KEY": "local"
  }
}
EOF

    log_success "VS Code workspace configured"
}

test_setup() {
    log_info "Testing the setup..."

    # Source aliases for testing
    source "$HOME/.bash_aliases" || true

    # Test CLI wrapper
    if "$HOME/.local/bin/claude-ollama" --version &> /dev/null; then
        log_success "CLI wrapper works"
    else
        log_error "CLI wrapper test failed"
        exit 1
    fi

    # Test proxy connectivity
    if curl -s "http://localhost:$PROXY_PORT" &> /dev/null; then
        log_success "Proxy connectivity confirmed"
    else
        log_error "Proxy connectivity test failed"
        exit 1
    fi

    log_success "All tests passed!"
}

print_instructions() {
    cat << EOF

${GREEN}🎉 Setup Complete!${NC}

To start using Claude Code with your local Ollama setup:

1. ${BLUE}Reload your shell${NC} (or open a new terminal):
   source ~/.bash_aliases

2. ${BLUE}Test the CLI${NC}:
   claude --help

3. ${BLUE}Open VS Code${NC} in your workspace:
   cd ~/Documents/claude
   code .

4. ${BLUE}Start Claude Code${NC} from the VS Code command palette:
   Ctrl+Shift+P → "Claude Code: Open"

${YELLOW}Important Notes:${NC}
- The proxy runs in the background on port $PROXY_PORT
- Your Ollama model ($OLLAMA_MODEL) is configured for both Sonnet and Haiku models
- VS Code workspace settings ensure the extension uses the local proxy
- The CLI wrapper bypasses Anthropic cloud authentication

${BLUE}Troubleshooting:${NC}
- If VS Code still shows login prompt: Reload VS Code window (Ctrl+Shift+P → "Developer: Reload Window")
- Check proxy status: curl http://localhost:$PROXY_PORT
- View proxy logs: tail -f ~/Documents/claude/claude-code-proxy/proxy.log

${GREEN}Happy coding with Claude! 🚀${NC}
EOF
}

main() {
    echo -e "${BLUE}🚀 Claude Code Local Proxy Setup${NC}"
    echo "=================================="

    check_prerequisites
    setup_proxy
    create_wrapper_script
    setup_shell_aliases
    setup_vscode_workspace
    test_setup
    print_instructions
}

# Run main function
main "$@"
