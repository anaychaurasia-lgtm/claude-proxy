# Claude Code Local Proxy Setup Guide

This guide helps you set up Claude Code (both CLI and VS Code extension) to work with a local Ollama backend via a proxy, avoiding the authentication struggles we encountered.

## Quick Setup (Recommended for New Systems)

If you're setting this up on a new system, use the automated setup script:

```bash
# Clone this repository or copy the setup script
cd ~/Documents/claude
chmod +x setup-claude-local-proxy.sh
./setup-claude-local-proxy.sh
```

The script will:
- Check prerequisites (Ollama, Claude CLI, VS Code)
- Build and start the proxy
- Create wrapper scripts and aliases
- Configure VS Code workspace settings
- Test everything works

## Manual Setup (If Script Fails)

If you need to do this manually or understand what the script does, follow these steps:

### Prerequisites

1. **Install Ollama** and start it:
   ```bash
   curl -fsSL https://ollama.ai/install.sh | sh
   ollama serve
   ```

2. **Pull the model**:
   ```bash
   ollama pull qwen2.5:14b
   ```

3. **Install Claude CLI** from [claude.com/claude-code](https://claude.com/claude-code)

4. **Install VS Code** and the Claude Code extension

### Step 1: Build the Proxy

```bash
# Create workspace
mkdir -p ~/Documents/claude
cd ~/Documents/claude

# Clone and build proxy
git clone https://github.com/nielspeter/claude-code-proxy.git
cd claude-code-proxy
go mod download
go build -o claude-code-proxy cmd/claude-code-proxy/main.go

# Create proxy config
mkdir -p ~/.claude
cat > ~/.claude/proxy.env << EOF
OPENAI_BASE_URL=http://localhost:11434/v1
ANTHROPIC_DEFAULT_SONNET_MODEL=qwen2.5:14b
ANTHROPIC_DEFAULT_HAIKU_MODEL=qwen2.5:14b
EOF

# Start proxy
nohup ./claude-code-proxy > proxy.log 2>&1 &
```

### Step 2: Create CLI Wrapper

```bash
# Create wrapper script
cat > ~/.local/bin/claude-ollama << 'EOF'
#!/usr/bin/env bash
# Wrapper to run the installed claude CLI against the local Claude Code proxy.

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

chmod +x ~/.local/bin/claude-ollama
```

### Step 3: Setup Shell Aliases

```bash
# Add to ~/.bash_aliases
cat >> ~/.bash_aliases << EOF

# Alias for local Claude CLI via Ollama proxy
alias claude-ollama="$HOME/.local/bin/claude-ollama"
alias claude="$HOME/.local/bin/claude-ollama"
EOF

# Reload aliases
source ~/.bash_aliases
```

### Step 4: Configure VS Code Workspace

Create `~/Documents/claude/.vscode/settings.json`:

```json
{
  "claudeCode.environmentVariables": [
    {
      "name": "OPENAI_BASE_URL",
      "value": "http://localhost:8082"
    },
    {
      "name": "ANTHROPIC_BASE_URL",
      "value": "http://localhost:8082"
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
```

Create `~/Documents/claude/.claude/settings.json`:

```json
{
  "env": {
    "OPENAI_BASE_URL": "http://localhost:8082",
    "ANTHROPIC_BASE_URL": "http://localhost:8082",
    "ANTHROPIC_API_KEY": "local",
    "OPENAI_API_KEY": "local"
  }
}
```

## How It Works

- **Proxy**: Converts Claude Code API requests to Ollama-compatible requests
- **Wrapper Script**: Forces the CLI to use local proxy instead of Anthropic cloud
- **VS Code Settings**: Ensures the extension uses the wrapper and local proxy
- **Aliases**: Makes it easy to use the CLI from command line

## Testing the Setup

1. **Test CLI**:
   ```bash
   claude --help
   ```

2. **Test Proxy**:
   ```bash
   curl http://localhost:8082
   ```

3. **Test in VS Code**:
   - Open `~/Documents/claude` in VS Code
   - Use Command Palette: "Claude Code: Open"
   - Should work without login prompts

## Troubleshooting

### VS Code Still Shows Login Prompt
- Reload VS Code window: `Ctrl+Shift+P` → "Developer: Reload Window"
- Check if wrapper script exists and is executable
- Verify VS Code settings are applied to the workspace

### CLI Doesn't Work
- Check if proxy is running: `curl http://localhost:8082`
- Verify Ollama is running: `curl http://localhost:11434/v1`
- Source aliases: `source ~/.bash_aliases`

### Proxy Issues
- Check proxy logs: `tail -f ~/Documents/claude/claude-code-proxy/proxy.log`
- Restart proxy: `pkill -f claude-code-proxy && cd ~/Documents/claude/claude-code-proxy && nohup ./claude-code-proxy > proxy.log 2>&1 &`

## Helper Script

Use the helper script for status checks and reverting changes:

```bash
# Check status
bash ~/Documents/claude/claude-proxy-helper.sh status

# Revert changes
bash ~/Documents/claude/claude-proxy-helper.sh revert
```

## Files Created

- `~/Documents/claude/setup-claude-local-proxy.sh` - Automated setup script
- `~/.local/bin/claude-ollama` - CLI wrapper script
- `~/.bash_aliases` - Shell aliases (appended)
- `~/.claude/proxy.env` - Proxy configuration
- `~/Documents/claude/.vscode/settings.json` - VS Code workspace settings
- `~/Documents/claude/.claude/settings.json` - Claude workspace settings
- `~/Documents/claude/claude-proxy-helper.sh` - Status/revert helper

## Key Insights

- The Claude Code extension requires both environment variables AND a process wrapper
- VS Code workspace settings must include `claudeCode.claudeProcessWrapper`
- The extension reads `.claude/settings.json` for workspace-specific config
- CLI wrapper alone isn't enough for the VS Code extension
- Proxy must be running before starting VS Code

This setup should work reliably across different systems and avoid the authentication issues we encountered.

## Notes

- The local proxy is expected to be running at `http://localhost:8082`.
- `~/.claude/proxy.env` should remain configured for Ollama.
- If the shell alias does not work immediately, open a new terminal or run `source ~/.bash_aliases`.
