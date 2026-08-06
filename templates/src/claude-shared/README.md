# Claude Code (shared state with host) — template

Scaffolds a `.devcontainer/devcontainer.json` that:

- mirrors the **host workspace path** inside the container
  (`workspaceMount`/`workspaceFolder` = `${localWorkspaceFolder}`), and
- bind-mounts the host's `~/.claude` at the same absolute path,

so Claude Code auth, settings and session history are shared between host and
container — `claude --resume` and history search work on both sides.

**Target flow: WSL / Linux hosts.** Native Windows hosts are out of scope.

## Apply

```bash
devcontainer templates apply \
    --template-id ghcr.io/jr-jesse123/devcontainers/claude-shared:1 \
    --workspace-folder .
```

## Options

| Option | Type | Default | Description |
|---|---|---|---|
| `imageVariant` | string | `mcr.microsoft.com/devcontainers/base:ubuntu` | Base image for the dev container. |

See the [`claude-code-shared` feature README](../../../features/src/claude-code-shared/README.md)
for the caveats (path keying, concurrent sessions, plaintext transcripts).
