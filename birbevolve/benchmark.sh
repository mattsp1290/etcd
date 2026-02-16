#!/usr/bin/env bash
set -euo pipefail
OUTDIR="${1:-birbevolve/pprof_output}"
mkdir -p "$OUTDIR"
cd "$(git rev-parse --show-toplevel)"

# Run all IndexCompact benchmarks with profiling
go test -bench='BenchmarkIndexCompact' \
  -benchmem -benchtime=3s -count=1 \
  -cpuprofile="$OUTDIR/cpu.prof" \
  -memprofile="$OUTDIR/mem.prof" \
  -timeout 600s \
  ./server/storage/mvcc/ \
  | tee "$OUTDIR/bench.txt"
