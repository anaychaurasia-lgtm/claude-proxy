# Claude Code Local Proxy Setup

This repository contains everything needed to set up Claude Code (CLI and VS Code extension) to work with a local Ollama backend, avoiding authentication issues.

## Quick Start

1. **Prerequisites**:
   - Install [Ollama](https://ollama.ai/) and start it: `ollama serve`
   - Pull the model: `ollama pull qwen2.5:14b`
   - Install [Claude CLI](https://claude.com/claude-code)
   - Install VS Code with Claude Code extension

2. **Run the setup script**:
   ```bash
   cd ~/Documents
   git clone <this-repo> claude  # or copy files manually
   cd claude
   chmod +x setup-claude-local-proxy.sh
   ./setup-claude-local-proxy.sh
   ```

3. **Start using Claude Code**:
   - CLI: `claude --help`
   - VS Code: Open this folder in VS Code, use "Claude Code: Open" from command palette

## What the Setup Does

- Builds and starts a local proxy that converts Claude API calls to Ollama
- Creates wrapper scripts to force local usage
- Sets up shell aliases for convenience
- Configures VS Code workspace settings
- Tests everything works

## Files Overview

- `setup-claude-local-proxy.sh` - Automated setup script (run this first)
- `CLAUDE-LOCAL-PROXY-SETUP.md` - Detailed manual setup guide
- `claude-proxy-helper.sh` - Status check and revert script
- `claude-code-proxy/` - The proxy source code (cloned during setup)

## Troubleshooting

If the automated setup fails, follow the manual steps in `CLAUDE-LOCAL-PROXY-SETUP.md`.

Common issues:
- VS Code still shows login: Reload window (`Ctrl+Shift+P` → "Developer: Reload Window")
- Proxy not running: Check `~/Documents/claude/claude-code-proxy/proxy.log`

## Key Insights

- Claude Code extension needs both env vars AND a process wrapper
- VS Code workspace settings must include `claudeCode.claudeProcessWrapper`
- CLI wrapper alone isn't enough for VS Code extension
- Proxy must run before starting VS Code

This setup should work reliably and avoid the authentication struggles we had.