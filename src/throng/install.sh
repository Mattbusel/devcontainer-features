#!/bin/sh
# throng Dev Container Feature.
# Installs the static (musl) release binary from https://github.com/Mattbusel/throng/releases,
# checks its SHA-256, and falls back to `cargo install throng` when no prebuilt binary
# fits this container's CPU.
set -e

REPO="Mattbusel/throng"
CRATE="throng"
VERSION="${VERSION:-latest}"
INSTALL_DIR="/usr/local/bin"
THRONG_HOME_DIR="/usr/local/share/throng-home"

log() { echo "[throng] $*"; }
die() { echo "[throng] ERROR: $*" >&2; exit 1; }

if [ "$(id -u)" -ne 0 ]; then
    die "this script must run as root (Dev Container Features run as root by default)."
fi

APT_UPDATED=0
pkg_install() {
    if command -v apt-get >/dev/null 2>&1; then
        if [ "$APT_UPDATED" = "0" ]; then
            DEBIAN_FRONTEND=noninteractive apt-get update -y >/dev/null
            APT_UPDATED=1
        fi
        DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends "$@" >/dev/null
    elif command -v apk >/dev/null 2>&1; then
        apk add --no-cache "$@" >/dev/null
    elif command -v dnf >/dev/null 2>&1; then
        dnf install -y "$@" >/dev/null
    elif command -v microdnf >/dev/null 2>&1; then
        microdnf install -y "$@" >/dev/null
    elif command -v yum >/dev/null 2>&1; then
        yum install -y "$@" >/dev/null
    else
        return 1
    fi
}

ensure_tools() {
    missing=""
    command -v curl >/dev/null 2>&1 || missing="$missing curl"
    command -v tar >/dev/null 2>&1 || missing="$missing tar"
    command -v gzip >/dev/null 2>&1 || missing="$missing gzip"
    command -v git >/dev/null 2>&1 || missing="$missing git"
    if [ ! -e /etc/ssl/certs/ca-certificates.crt ] && [ ! -e /etc/pki/tls/certs/ca-bundle.crt ]; then
        missing="$missing ca-certificates"
    fi
    if [ -n "$missing" ]; then
        log "installing:$missing"
        # shellcheck disable=SC2086
        pkg_install $missing || die "could not install:$missing"
    fi
}

resolve_tag() {
    if [ "$VERSION" = "latest" ] || [ -z "$VERSION" ]; then
        url="$(curl -fsSLI -o /dev/null -w '%{url_effective}' "https://github.com/${REPO}/releases/latest")" \
            || die "could not reach github.com to find the latest release."
        tag="${url##*/}"
        case "$tag" in
            v[0-9]*) ;;
            *) die "could not read the latest release tag from $url" ;;
        esac
    else
        tag="v${VERSION#v}"
    fi
    echo "$tag"
}

finish() {
    mkdir -p "$THRONG_HOME_DIR"
    chmod 1777 "$THRONG_HOME_DIR"
    if command -v apt-get >/dev/null 2>&1 && [ "$APT_UPDATED" = "1" ]; then
        rm -rf /var/lib/apt/lists/*
    fi
    "${INSTALL_DIR}/throng" --version || die "'throng --version' failed after install"
    log "done"
    exit 0
}

cargo_fallback() {
    reason="$1"
    CARGO_BIN=""
    for c in cargo /usr/local/cargo/bin/cargo "${CARGO_HOME:-/nonexistent}/bin/cargo"; do
        if command -v "$c" >/dev/null 2>&1; then CARGO_BIN="$c"; break; fi
    done
    if [ -z "$CARGO_BIN" ]; then
        die "$reason No Rust toolchain found to build from source. Add \"ghcr.io/devcontainers/features/rust:1\" to your features (it installs before this one) and rebuild."
    fi
    log "$reason Building from crates.io with cargo instead."
    if [ "$VERSION" = "latest" ] || [ -z "$VERSION" ]; then
        "$CARGO_BIN" install --locked --root /usr/local "$CRATE"
    else
        "$CARGO_BIN" install --locked --root /usr/local --version "${VERSION#v}" "$CRATE"
    fi
    finish
}

ensure_tools

case "$(uname -m)" in
    x86_64 | amd64) TRIPLE="x86_64-unknown-linux-musl" ;;
    aarch64 | arm64) TRIPLE="aarch64-unknown-linux-musl" ;;
    *) cargo_fallback "No prebuilt binary for CPU $(uname -m)." ;;
esac

TAG="$(resolve_tag)"
ASSET="throng-${TRIPLE}.tar.gz"
BASE_URL="https://github.com/${REPO}/releases/download/${TAG}"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

log "downloading ${ASSET} (${TAG})"
if ! curl -fsSL -o "${WORK}/${ASSET}" "${BASE_URL}/${ASSET}"; then
    cargo_fallback "Release ${TAG} has no ${TRIPLE} binary."
fi
curl -fsSL -o "${WORK}/sum.txt" "${BASE_URL}/${ASSET}.sha256" || die "could not download ${ASSET}.sha256"
expected="$(awk '{print $1}' "${WORK}/sum.txt" | head -n 1)"
[ -n "$expected" ] || die "no checksum listed for ${ASSET}"
actual="$(sha256sum "${WORK}/${ASSET}" | awk '{print $1}')"
[ "$expected" = "$actual" ] || die "checksum mismatch for ${ASSET}: expected ${expected}, got ${actual}"
log "checksum ok"

tar -xzf "${WORK}/${ASSET}" -C "$WORK"
src="$(find "$WORK" -type f -name throng | head -n 1)"
[ -n "$src" ] || die "archive has no 'throng' binary"
install -m 0755 "$src" "${INSTALL_DIR}/throng"
log "installed ${INSTALL_DIR}/throng"
finish
