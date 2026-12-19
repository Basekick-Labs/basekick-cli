# basekick

`basekick` is [Basekick](https://basekick.ai)'s CLI and MCP server: a cloud your coding agent operates. Your agent deploys and runs apps and databases on Basekick, within a spend cap you set.

This repository holds the releases: binaries for macOS, Linux and Windows, and the MCP server's bundles and image. Each release's checksums are signed, and so is the image. The docs are at https://basekick.ai/docs.

Basekick opens to everyone in January 2027. Until then, signing up needs an invitation: [ask for one](https://basekick.ai/#early-access).

## Install

**The install script** (macOS and Linux):

```sh
curl -fsSL https://basekick.ai/install | sh
```

It installs to `~/.local/bin` without `sudo`, and checks the download against the release's `SHA256SUMS` (and that file's signature, if `cosign` is installed). `BASEKICK_VERSION=X.Y.Z` pins a version, and `BASEKICK_INSTALL_DIR` picks the directory. In GitHub Actions it appends that directory to `$GITHUB_PATH`, so later steps find `basekick`. `BASEKICK_RELEASES_URL` downloads from a mirror instead of this repository's releases: the checksums then come from that mirror too, so only `cosign` can show the download is Basekick's, and the script warns when it isn't installed.

**Homebrew** (macOS and Linux):

```sh
brew install basekick-labs/tap/basekick
```

**By hand:** download your platform's archive from the [latest release](https://github.com/Basekick-Labs/basekick-cli/releases/latest), check it (below), and put `basekick` on your `PATH`. On macOS, use the script or Homebrew: a browser download of the archive is quarantined by Gatekeeper until the binaries are signed by Apple.

Then:

```sh
basekick login      # with a token from https://cloud.basekick.ai
basekick whoami
```

## Verify a release

Every release has a `SHA256SUMS`, signed by this repository's publish workflow with Sigstore (no key to trust: the signature names the workflow).

```sh
v=0.1.0
gh release download "v$v" -R Basekick-Labs/basekick-cli -p SHA256SUMS -p SHA256SUMS.sigstore.json -p "basekick_${v}_linux_amd64.tar.gz"
cosign verify-blob --bundle SHA256SUMS.sigstore.json \
  --certificate-identity 'https://github.com/Basekick-Labs/basekick-cli/.github/workflows/publish.yml@refs/heads/main' \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com \
  --certificate-github-workflow-trigger workflow_dispatch SHA256SUMS
grep -v '^#' SHA256SUMS | sha256sum --check --ignore-missing    # macOS: shasum -a 256 -c --ignore-missing
```

The image is signed the same way: `cosign verify ghcr.io/basekick-labs/basekick:$v` with the same identity and issuer.

## The MCP server

`basekick mcp` serves Basekick's API to your agent over stdio. With the CLI installed and logged in, add it to your client:

```sh
claude mcp add basekick -- basekick mcp
```

https://basekick.ai/docs/agents covers each client, the read-only mode, and the token to give an agent (a project-scoped deploy token).

- **Claude Desktop:** download the `.mcpb` bundle for your platform from the latest release and open it.
- **Docker:** `docker run -i --rm -e BASEKICK_TOKEN ghcr.io/basekick-labs/basekick`. The image needs `BASEKICK_TOKEN`.

## Help

Questions and bug reports: https://basekick.ai/support. Security reports: security@basekick.ai. This repository takes no issues or pull requests: it's where the releases are published.

`LICENSE.txt` is the license of these binaries; `THIRD_PARTY_NOTICES.txt`, in each archive, lists the open-source licenses of what they're built from.
