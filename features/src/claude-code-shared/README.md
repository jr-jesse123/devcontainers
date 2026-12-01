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

> **Match the UID, not the username.** The container user must have the *same
> numeric UID* as your host user (usually 1000), or it cannot read the mounted
> `~/.claude` at all. See [Getting the container user right](#getting-the-container-user-right)
> — this is the single most common way to get a container that looks fine and
> shares nothing.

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

### With Docker Compose

The snippet above only works for `image`/`build` devcontainers. Under
`dockerComposeFile` two things change:

- `workspaceMount` is an image/Dockerfile-specific property and is **ignored**.
  The workspace bind comes from the compose file's `volumes:`.
- **`devcontainer.json` variables do not exist inside `docker-compose.yml`.**
  `docker compose` is invoked with the host process environment plus the `.env`
  of the compose file's directory, so `${localWorkspaceFolder}` there resolves
  to an empty string.

`${HOME}` works (it comes from the host environment). For the workspace path,
hand it over through a generated `.env`:

```jsonc
// devcontainer.json
"workspaceFolder": "${localWorkspaceFolder}",
"initializeCommand": "printf 'LOCAL_WORKSPACE_FOLDER=%s\\n' \"${localWorkspaceFolder}\" > \"${localWorkspaceFolder}/.devcontainer/.env\"",
```

```yaml
# .devcontainer/docker-compose.yml
services:
  app:
    volumes:
      # ":?" fails loudly instead of mounting somewhere unintended.
      - ${LOCAL_WORKSPACE_FOLDER:?start via devcontainer, which generates .devcontainer/.env}:${LOCAL_WORKSPACE_FOLDER}:cached
      - ${HOME}/.claude:${HOME}/.claude
    working_dir: ${LOCAL_WORKSPACE_FOLDER}
```

Add `.devcontainer/.env` to `.gitignore` — it holds a machine-specific
absolute path.

## Getting the container user right

What makes the mount readable is the **UID**, not the username: bind mounts
carry the host's numeric ownership into the container.

Most base images already occupy UID 1000, and `common-utils` does **not** fail
when you ask for a taken UID — it silently falls back to the next free one:

| Base image | User already at UID 1000 |
|---|---|
| `mcr.microsoft.com/devcontainers/*` | `vscode` |
| `mcr.microsoft.com/dotnet/sdk`, most Ubuntu 24.04 images | `ubuntu` |
| `node` | `node` |

Ask for a *new* user with `"uid": "1000"` on any of these and you get UID 1655
(or similar). The container starts, the build succeeds, nothing warns you — and
then `~/.claude/.credentials.json` (mode 0600, owned by UID 1000) is unreadable,
so there is no shared login; git reports `detected dubious ownership` in the
workspace; and writes to `~/.claude` fail.

**Reuse the user that already holds UID 1000.** Its `$HOME` won't match the
host's, so pass `configDir` explicitly:

```jsonc
"features": {
    "ghcr.io/devcontainers/features/common-utils:2": {
        "username": "ubuntu", "uid": "1000", "gid": "1000"
    },
    "ghcr.io/jr-jesse123/devcontainers/claude-code-shared:1": {
        "configDir": "${localEnv:HOME}/.claude"
    }
},
"remoteUser": "ubuntu"
```

(`${localEnv:...}` does get substituted inside feature option values.)

Leaving `configDir` empty is only correct when the container user's home *is*
the host's home — which requires that same home path to be free of a UID
clash. **When in doubt, set `configDir` explicitly.**

## Sharing everything: login, skills, agents, plugins

Almost all Claude Code state already lives **inside** the config dir, so the
bind mount above shares it for free: `.credentials.json` (login, on
Linux/WSL), `settings.json`, global `CLAUDE.md`, `skills/`, `agents/`,
`commands/`, `plugins/` and `projects/`.

What you give up by *not* sharing `.claude.json`: the container starts untrusted
for the workspace, so Claude Code there ignores `.claude/settings.local.json`
and prints

```
Ignoring N permissions.allow entries from .claude/settings.local.json:
this workspace has not been trusted.
```

Accept the trust dialog once inside the container (or set
`projects["<path>"].hasTrustDialogAccepted: true`) and it stops. Login, history
and settings are shared either way.

The one piece that does not follow automatically is **`.claude.json`** (user
profile/oauth account, onboarding state, per-project trust, user-scope MCP
servers). Without `CLAUDE_CONFIG_DIR`, the host keeps it at `~/.claude.json` —
*outside* the mounted directory — while the container reads
`~/.claude/.claude.json`. To share it too, set the variable **on the host as
well** (e.g. in your WSL `~/.bashrc`):

```bash
cp ~/.claude.json ~/.claude/.claude.json          # no automatic migration
echo 'export CLAUDE_CONFIG_DIR="$HOME/.claude"' >> ~/.bashrc
```

The `cp` is not optional: after the export the host reads
`~/.claude/.claude.json`, and if it isn't there you get a fresh onboarding and
lose per-project trust. Note this also affects Claude Code sessions already
running on the host.

Use `$HOME`, not a literal `~` — tilde-prefixed values hit a known bug
([anthropics/claude-code#37570](https://github.com/anthropics/claude-code/issues/37570))
that creates a literal `~/` directory in the working directory.

### Why you can't just bind-mount `~/.claude.json`

The obvious shortcut — mounting the single file into the container instead of
changing anything on the host — does not work, and it fails in a way a quick
test won't catch.

Claude Code replaces `.claude.json` rather than writing it in place — measured
with `CLAUDE_CONFIG_DIR` pointed at a throwaway directory, the first write
already swaps the inode. Renaming over a bind-mounted file is refused by the
kernel:

```console
$ docker run --rm -v ~/.claude.json:/mnt/f alpine:3.20 \
    sh -c 'echo "{}" > /tmp/g && mv /tmp/g /mnt/f'
mv: can't rename '/tmp/g': Resource busy
```

In-place writes to that same mount *do* succeed, so `echo > file` passes while
real usage breaks.

So `.claude.json` has to live **inside a mounted directory**, where the rename
stays within one filesystem. That is the whole reason for setting
`CLAUDE_CONFIG_DIR` on the host — it is not a preference.

> If you try the single-file mount anyway, Docker creates the target as an
> empty **root-owned** file inside `~/.claude`. It survives removing the mount
> and breaks Claude Code in the container until you delete it by hand.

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

## Troubleshooting

**`Error response from daemon: unable to find user <name>: no matching entries
in passwd file`** — a container from a previous configuration is still running
and `devcontainer up` reused it (`--no-recreate`), so the image was never
rebuilt with the new user. Whenever you change `remoteUser` or the
`common-utils` `username`:

```bash
devcontainer up --workspace-folder . --remove-existing-container
```

**The container starts but no login/history is shared** — check the UID first:

```console
$ devcontainer exec --workspace-folder . bash -lc 'id; ls -l $CLAUDE_CONFIG_DIR/.credentials.json'
```

If `uid=` is not your host UID, see
[Getting the container user right](#getting-the-container-user-right).
