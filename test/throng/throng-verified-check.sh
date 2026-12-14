#!/bin/bash
# Pinned 0.5.0 on the Rust image: throng runs a real verified build-and-test of a fresh crate.
set -e
source dev-container-features-test-lib
check "throng 0.5.0 installed" bash -c "throng --version | grep -q '0.5.0'"
check "throng check passes on a new crate" bash -c 'set -e; d=$(mktemp -d); cd "$d"; git init -q; cargo init -q --lib --name demo; throng check | tee /tmp/throng-check.log; grep -q "^PASS" /tmp/throng-check.log'
reportResults
