#!/bin/bash
# Runs inside a container built with the 'throng' Feature and default options.
set -e
source dev-container-features-test-lib
check "throng is on PATH" bash -c "command -v throng"
check "throng --version runs" bash -c "throng --version"
check "throng --help lists check" bash -c "throng --help | grep -q 'check'"
reportResults
