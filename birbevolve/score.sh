#!/usr/bin/env bash
set -euo pipefail

if [ $# -ne 2 ]; then
  echo "Usage: $0 <baseline_dir> <candidate_dir>" >&2
  exit 1
fi

BASELINE_DIR="$1"
CANDIDATE_DIR="$2"

# Parse bench.txt to extract totals for ns/op, B/op, allocs/op
# Sums across all benchmark lines
parse_bench() {
  local benchfile="$1"
  awk '/^Benchmark.*\s+[0-9]+ ns\/op/ {
    for (i=1; i<=NF; i++) {
      if ($(i+1) == "ns/op") ns += $i
      if ($(i+1) == "B/op") bop += $i
      if ($(i+1) == "allocs/op") allocs += $i
    }
  }
  END { printf "%f %f %f\n", ns, bop, allocs }' "$benchfile"
}

# Extract total flat sample count from a pprof profile
parse_pprof_flat() {
  local proffile="$1"
  local binpath
  binpath=$(ls -t /tmp/go-build*/b*/mvcc.test 2>/dev/null | head -1 || true)
  if [ -z "$binpath" ] || [ ! -f "$proffile" ]; then
    echo "0"
    return
  fi
  go tool pprof -top "$binpath" "$proffile" 2>/dev/null | \
    awk '/^Duration:/{next} /flat/ && /cum/ {next} /^[[:space:]]*[0-9]/ { gsub(/ms|MB|s|%/, "", $1); total += $1 } END { printf "%f\n", total }'
}

# Parse baseline
read -r base_ns base_bop base_allocs <<< "$(parse_bench "$BASELINE_DIR/bench.txt")"
# Parse candidate
read -r cand_ns cand_bop cand_allocs <<< "$(parse_bench "$CANDIDATE_DIR/bench.txt")"

# CPU ratio (higher is better for candidate)
if [ "$(echo "$cand_ns > 0" | bc -l)" -eq 1 ]; then
  cpu_ratio=$(echo "$base_ns / $cand_ns" | bc -l)
else
  cpu_ratio="1.0"
fi

# Memory ratio: average of B/op and allocs/op ratios
if [ "$(echo "$cand_bop > 0" | bc -l)" -eq 1 ]; then
  bop_ratio=$(echo "$base_bop / $cand_bop" | bc -l)
else
  bop_ratio="1.0"
fi
if [ "$(echo "$cand_allocs > 0" | bc -l)" -eq 1 ]; then
  allocs_ratio=$(echo "$base_allocs / $cand_allocs" | bc -l)
else
  allocs_ratio="1.0"
fi
mem_ratio=$(echo "($bop_ratio + $allocs_ratio) / 2" | bc -l)

# Complexity ratio from pprof flat counts
base_flat=$(parse_pprof_flat "$BASELINE_DIR/cpu.prof")
cand_flat=$(parse_pprof_flat "$CANDIDATE_DIR/cpu.prof")
if [ "$(echo "$cand_flat > 0" | bc -l)" -eq 1 ]; then
  complexity_ratio=$(echo "$base_flat / $cand_flat" | bc -l)
else
  complexity_ratio="1.0"
fi

# Weighted score: 70% CPU, 20% memory, 10% complexity
score=$(echo "0.7 * $cpu_ratio + 0.2 * $mem_ratio + 0.1 * $complexity_ratio" | bc -l)

printf "%.6f\n" "$score"
