# Claude Code (shared state with host)

Installs the Claude Code CLI and exports `CLAUDE_CONFIG_DIR` so the container
can reuse the host's Claude Code state (auth, settings, session history).

> ⚠️ **Use only with trusted containers.** Mounting `~/.claude` hands your
> OAuth token (`.credentials.json`), global settings and the plaintext
> transcripts of **all** your projects to every process inside the container.
> A malicious or compromised image gets full access to your Claude account.
> Never use this feature with third-party or untrusted images.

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

## Sharing everything: login, skills, agents, plugins

Almost all Claude Code state already lives **inside** the config dir, so the
bind mount above shares it for free: `.credentials.json` (login, on
Linux/WSL), `settings.json`, global `CLAUDE.md`, `skills/`, `agents/`,
`commands/`, `plugins/` and `projects/`.

The one piece that does not follow automatically is **`.claude.json`** (user
profile/oauth account, onboarding state, per-project trust, user-scope MCP
servers). Without `CLAUDE_CONFIG_DIR`, the host keeps it at `~/.claude.json` —
*outside* the mounted directory — while the container reads
`~/.claude/.claude.json`. To share it too, set the variable **on the host as
well** (e.g. in your WSL `~/.bashrc`):

```bash
export CLAUDE_CONFIG_DIR="$HOME/.claude"
```

Use `$HOME`, not a literal `~` — tilde-prefixed values hit a known bug
([anthropics/claude-code#37570](https://github.com/anthropics/claude-code/issues/37570))
that creates a literal `~/` directory in the working directory.

Full-state sharing caveats:

- **Plugins may carry platform-specific bits** (native `node_modules`,
  language-server binaries). Same-arch Linux host and container (the WSL x64
  flow) is fine; an arm64 container reusing x64 binaries is not.
- **Host-configured MCP servers and hooks** may reference commands that don't
  exist in the image (`docker`, `uvx`, ...) — expect noisy but harmless
  startup errors in the container.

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
