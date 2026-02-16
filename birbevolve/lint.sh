#!/usr/bin/env bash
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
cd server
golangci-lint run --config ../tools/.golangci.yaml ./storage/mvcc/
