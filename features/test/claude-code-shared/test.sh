#!/bin/bash
set -e

# Runs inside the container built by `devcontainer features test`.
source dev-container-features-test-lib

check "claude CLI is on PATH" bash -lc 'command -v claude'
check "claude CLI runs" bash -lc 'claude --version'
check "CLAUDE_CONFIG_DIR defaults to \$HOME/.claude in login shells" \
    bash -lc '[ "$CLAUDE_CONFIG_DIR" = "$HOME/.claude" ]'
check "profile snippet exists" test -f /etc/profile.d/claude-config-dir.sh

reportResults
