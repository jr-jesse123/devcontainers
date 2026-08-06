# Claude Code (shared state with host)

Installs the Claude Code CLI and exports `CLAUDE_CONFIG_DIR` so the container
can reuse the host's Claude Code state (auth, settings, session history).

**Target flow: WSL / Linux hosts.** Native Windows hosts are out of scope —
project history is keyed by absolute paths, which can never match between
`C:\...` and a Linux container.

## Usage

```jsonc
"features": {
    "ghcr.io/devcontainers/features/node:1": {},
    "ghcr.io/jr-jesse123/devcontainers/claude-code-shared:1": {}
}
```

## Options

| Option | Type | Default | Description |
|---|---|---|---|
| `installCli` | boolean | `true` | Install `@anthropic-ai/claude-code` via npm (requires Node in the image). |
| `configDir`  | string  | `""`   | Fixed value for `CLAUDE_CONFIG_DIR`. Empty = `$HOME/.claude` at shell startup. |

## The part the feature cannot do for you

Features cannot reliably contribute host-variable bind mounts or change the
workspace mount. Add this to the **consuming** `devcontainer.json` (or use the
`claude-shared` template from this repo, which ships it pre-wired):

```jsonc
{
    // Mirror the host workspace path inside the container so
    // ~/.claude/projects keys match and `claude --resume` works on both sides.
    "workspaceMount": "source=${localWorkspaceFolder},target=${localWorkspaceFolder},type=bind",
    "workspaceFolder": "${localWorkspaceFolder}",

    // Share the host's Claude Code state at the same absolute path.
    "mounts": [
        "source=${localEnv:HOME}/.claude,target=${localEnv:HOME}/.claude,type=bind"
    ],

    // Make it visible to non-shell processes too.
    "remoteEnv": {
        "CLAUDE_CONFIG_DIR": "${localEnv:HOME}/.claude"
    }
}
```

### Caveats you should know about

- **Path keying is the whole game.** Claude Code stores per-project sessions
  under `$CLAUDE_CONFIG_DIR/projects/<flattened-absolute-path>`. If the
  workspace path differs between host and container, you still share auth and
  global settings, but not per-project resume.
- **Scripts assuming `/workspaces/`** in the repo will break once you mirror
  the host path. Prefer `${containerWorkspaceFolder}` or relative paths.
- **Concurrent host + container sessions** mostly work, but `.claude.json` is
  rewritten wholesale — avoid changing settings from both sides at once.
- **Transcripts are plaintext** and include tool output for *all* your
  projects. Only mount your state into containers you trust.
- **Retention:** transcripts are cleaned up after ~30 days by default; raise
  `cleanupPeriodDays` in your Claude Code settings if you rely on old history.
