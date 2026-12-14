# throng (verified AI coding-agent swarm)

Installs `throng` from [Mattbusel/throng](https://github.com/Mattbusel/throng). throng runs a swarm of AI coding agents on your repo and hands back only the changes that passed your real build and tests.

```jsonc
"features": {
    "ghcr.io/mattbusel/devcontainer-features/throng:1": {}
}
```

## Try it

```sh
throng check                 # verified build + tests of this repo, cached by content, no model needed
throng doctor                # which model providers it found (Claude Code login, API keys, Ollama)
throng run --goal "fix the failing test" --agents 3
```

Model access comes from the environment: `ANTHROPIC_API_KEY`, `OPENAI_API_KEY`, a signed-in Claude Code, or an Ollama server. In Codespaces, add the key as a Codespaces secret.

## Options

| Option | Default | Meaning |
|---|---|---|
| `version` | `latest` | Release to install, for example `0.5.0`. `latest` follows the newest GitHub release. |

## How it installs

The Feature downloads the static (musl) Linux binary for x86_64 or aarch64 from the GitHub release, checks it against the release's `.sha256` file and puts it in `/usr/local/bin`. It works on any glibc or musl distro, Alpine included. It sets `THRONG_HOME=/usr/local/share/throng-home` for the check cache. On other CPUs it runs `cargo install throng` if Rust is present.
