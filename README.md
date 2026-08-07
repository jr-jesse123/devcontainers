# devcontainers

Personal collection of [Dev Container](https://containers.dev) **features** and
**templates**, published to GHCR as OCI artifacts.

| Artifact | Type | What it does |
|---|---|---|
| `claude-code-shared` | feature | Installs the Claude Code CLI and exports `CLAUDE_CONFIG_DIR` so container and host share auth, settings and session history. |
| `claude-shared` | template | Scaffolds a `devcontainer.json` that mirrors the host workspace path and bind-mounts `~/.claude` — enabling `claude --resume` and history search on both sides. |

**Target flow: WSL / Linux hosts.** See each artifact's README for caveats.

> ⚠️ Both artifacts mount your Claude Code state — OAuth credentials and
> plaintext session transcripts — into the container. **Use only with trusted
> containers/images.**

## Layout

```
features/
  src/<feature-id>/     devcontainer-feature.json + install.sh
  test/<feature-id>/    test.sh (devcontainer CLI test harness)
templates/
  src/<template-id>/    devcontainer-template.json + scaffold files
.github/workflows/
  release.yaml          publishes features + templates to GHCR on push to main
  test.yaml             runs feature tests on PRs
```

## One-time setup

1. Replace the owner placeholder with your GitHub username:

   ```bash
   grep -rl jr-jesse123 . --exclude-dir=.git | xargs sed -i 's/jr-jesse123/YOUR_USERNAME/g'
   ```

2. Create the repo and push:

   ```bash
   git init -b main && git add -A && git commit -m "feat: initial features + templates"
   gh repo create devcontainers --public --source . --push
   ```

3. The `release.yaml` workflow runs on push to `main` and publishes to
   `ghcr.io/YOUR_USERNAME/devcontainers/<id>`.

4. **Make the packages public** (they default to private): GitHub → your
   profile → Packages → each package → Package settings → Change visibility.
   Private packages will fail with auth errors when consumed from other
   machines/repos.

## Consuming

Feature, in any `devcontainer.json`:

```jsonc
"features": {
    "ghcr.io/devcontainers/features/node:1": {},
    "ghcr.io/jr-jesse123/devcontainers/claude-code-shared:1": {}
}
```

Template, in an empty/new project:

```bash
devcontainer templates apply \
    --template-id ghcr.io/jr-jesse123/devcontainers/claude-shared:1 \
    --workspace-folder .
```

## Testing locally

```bash
npm install -g @devcontainers/cli
cd features
devcontainer features test --features claude-code-shared \
    --base-image mcr.microsoft.com/devcontainers/base:ubuntu --skip-scenarios .
```

## Versioning

Bump `version` in the artifact's `devcontainer-feature.json` /
`devcontainer-template.json` before merging to `main` — the action publishes
semver tags (`1`, `1.0`, `1.0.0`, `latest`) from that field and skips
already-published versions.
