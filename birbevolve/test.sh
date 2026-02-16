#!/usr/bin/env bash
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
go test -count=1 -timeout 120s ./server/storage/mvcc/
