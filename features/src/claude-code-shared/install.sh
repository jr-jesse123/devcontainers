#!/bin/sh
set -e

INSTALL_CLI="${INSTALLCLI:-true}"
CONFIG_DIR="${CONFIGDIR:-}"

echo "Activating feature 'claude-code-shared'"

if [ "$INSTALL_CLI" = "true" ]; then
    if ! command -v npm >/dev/null 2>&1; then
        # Fallback for images without Node (e.g. base:ubuntu): distro packages
        # are enough to run the CLI. Prefer the node feature for a current LTS.
        echo "npm not found — installing Node.js/npm from distro packages..."
        if command -v apt-get >/dev/null 2>&1; then
            export DEBIAN_FRONTEND=noninteractive
            apt-get update -y
            apt-get install -y --no-install-recommends nodejs npm ca-certificates
            rm -rf /var/lib/apt/lists/*
        else
            echo "ERROR: npm is not available and this image has no apt-get." >&2
            echo "Add the ghcr.io/devcontainers/features/node feature or set installCli=false." >&2
            exit 1
        fi
    fi

    echo "Installing @anthropic-ai/claude-code..."
    npm install -g @anthropic-ai/claude-code
fi

# Export CLAUDE_CONFIG_DIR for interactive shells. A fixed configDir is baked
# in verbatim; otherwise resolve $HOME at shell startup so the same snippet
# works for whichever user logs in (root, vscode, node, ...).
SNIPPET_PATH="/etc/profile.d/claude-config-dir.sh"
mkdir -p /etc/profile.d

if [ -n "$CONFIG_DIR" ]; then
    cat > "$SNIPPET_PATH" <<EOF
export CLAUDE_CONFIG_DIR="$CONFIG_DIR"
EOF
else
    cat > "$SNIPPET_PATH" <<'EOF'
if [ -z "${CLAUDE_CONFIG_DIR:-}" ]; then
    export CLAUDE_CONFIG_DIR="$HOME/.claude"
fi
EOF
fi
chmod 0755 "$SNIPPET_PATH"

# profile.d is only sourced by login shells — also hook the non-login rc files
# so VS Code terminals and `docker exec` bash/zsh sessions get the variable.
for rc in /etc/bash.bashrc /etc/zsh/zshrc; do
    if [ -f "$rc" ] && ! grep -qF "$SNIPPET_PATH" "$rc"; then
        printf '\n[ -f "%s" ] && . "%s"\n' "$SNIPPET_PATH" "$SNIPPET_PATH" >> "$rc"
    fi
done

echo "Done. Remember to add the workspace/state mounts in the consuming devcontainer.json (see the feature README)."
