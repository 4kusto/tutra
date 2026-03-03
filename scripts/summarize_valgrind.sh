#!/usr/bin/env bash
set -euo pipefail

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  cat <<'EOF'
Usage:
  scripts/summarize_valgrind.sh [INPUT_LOG] [OUTPUT_FILE]

Defaults:
  INPUT_LOG   = valgrind.log
  OUTPUT_FILE = valgrind.summary.txt

Environment:
  VG_TOP=5    Number of top records per leak kind (definitely/possibly) to include.
EOF
  exit 0
fi

input="${1:-valgrind.log}"
output="${2:-valgrind.summary.txt}"
top="${VG_TOP:-5}"

if [[ ! -f "$input" ]]; then
  echo "error: input log not found: $input" >&2
  exit 1
fi

if ! [[ "$top" =~ ^[0-9]+$ ]] || [[ "$top" -eq 0 ]]; then
  echo "error: VG_TOP must be a positive integer (current: $top)" >&2
  exit 1
fi

tmp="$(mktemp)"
trap 'rm -f "$tmp"' EXIT

# Remove Valgrind PID prefix like "==1234== " for easier parsing.
sed -E 's/^==[0-9]+==[[:space:]]*//' "$input" > "$tmp"

extract_top_lost() {
  local kind="$1"
  local records
  records="$(mktemp)"
  awk -v kind="$kind" '
    BEGIN {
      active = 0
      sep = sprintf("%c", 30)
    }
    function flush_record() {
      if (!active) return
      printf("%s\t%s\t%s\n", bytes, header, frames) >> recordsFile
      active = 0
      bytes = ""
      header = ""
      frames = ""
      frameCount = 0
    }
    {
      if ($0 ~ ("^[0-9,]+( \\([^)]+\\))? bytes in [0-9,]+ blocks are " kind " lost ")) {
        flush_record()
        active = 1
        header = $0
        split($0, a, " ")
        bytes = a[1]
        gsub(",", "", bytes)
        frames = ""
        frameCount = 0
        next
      }
      if (active && $0 ~ /^([[:space:]]*)(at|by) /) {
        if (frameCount < 8) {
          frames = frames $0 sep
        }
        frameCount++
        next
      }
      if (active && $0 == "") {
        flush_record()
      }
    }
    END {
      flush_record()
    }
  ' recordsFile="$records" "$tmp"

  if [[ ! -s "$records" ]]; then
    rm -f "$records"
    return
  fi

  sort -nr -k1,1 "$records" | head -n "$top" | while IFS=$'\t' read -r _bytes header frames; do
    {
      printf -- "- %s\n" "$header"
      if [[ -n "$frames" ]]; then
        printf '%s' "$frames" | tr '\036' '\n' | sed '/^$/d; s/^/    /'
      fi
    }
  done
  rm -f "$records"
}

{
  echo "Valgrind concise summary"
  echo "Input: $input"
  echo

  cmd_line="$(grep -m1 '^Command:' "$tmp" || true)"
  parent_line="$(grep -m1 '^Parent PID:' "$tmp" || true)"
  [[ -n "$cmd_line" ]] && echo "$cmd_line"
  [[ -n "$parent_line" ]] && echo "$parent_line"
  echo

  echo "[headline]"
  grep -E '^(HEAP SUMMARY:|in use at exit:|total heap usage:|FILE DESCRIPTORS:|LEAK SUMMARY:| *definitely lost:| *indirectly lost:| *possibly lost:| *still reachable:| *suppressed:|ERROR SUMMARY:)' "$tmp" || true
  echo

  echo "[fd/errors quick counts]"
  printf 'Invalid file descriptor lines: %s\n' "$(grep -c 'Invalid file descriptor' "$tmp" || true)"
  printf 'File descriptor .* never created lines: %s\n' "$(grep -c 'File descriptor .* was never created' "$tmp" || true)"
  echo

  echo "[open fds at exit]"
  awk '
    function flush_fd() {
      if (!active) return
      inh = inherited ? "inherited" : "non-inherited"
      p = path
      if (p == "") p = "(no path shown)"
      printf("- fd=%s [%s] %s\n", fd, inh, p)
      active = 0
      fd = ""
      path = ""
      inherited = 0
    }
    {
      if (match($0, /^Open file descriptor ([0-9]+):[ ]*(.*)$/, m)) {
        flush_fd()
        active = 1
        fd = m[1]
        path = m[2]
        inherited = 0
        next
      }
      if (active && $0 ~ /<inherited from parent>/) {
        inherited = 1
        next
      }
      if (active && $0 == "") {
        flush_fd()
      }
    }
    END { flush_fd() }
  ' "$tmp" || true
  echo

  echo "[top definitely lost records]"
  extract_top_lost "definitely"
  echo

  echo "[top possibly lost records]"
  extract_top_lost "possibly"
} > "$output"

echo "wrote: $output"
