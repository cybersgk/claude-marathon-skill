#!/usr/bin/env bash
# wait_for_reset.sh — sleep until a usage window resets, then wake the session.
#
# Usage: wait_for_reset.sh <resetsAt ISO8601, e.g. 2026-11-29T02:10:00.248Z> [drift_seconds]
#
# While this sleeps it consumes ZERO model usage (no inference runs). When it
# exits, the background-task notification re-invokes the session with full
# context, and the model resumes the marathon task on a fresh usage window.
#
# macOS `date` only. Timestamp is treated as UTC (trailing Z); fractional
# seconds are stripped before parsing.

set -euo pipefail

reset_iso="${1:?need resetsAt ISO timestamp}"
drift="${2:-300}"

# Strip fractional seconds and trailing Z -> "2026-11-29T02:10:00"
clean="${reset_iso%.*}"
clean="${clean%Z}"

reset_epoch="$(date -j -u -f "%Y-%m-%dT%H:%M:%S" "$clean" "+%s" 2>/dev/null || echo "")"
if [ -z "$reset_epoch" ]; then
  echo "MARATHON_ERROR could not parse resetsAt '$reset_iso'" >&2
  exit 1
fi

now_epoch="$(date -u +%s)"
secs=$(( reset_epoch - now_epoch + drift ))
if [ "$secs" -lt 0 ]; then secs=0; fi

hrs=$(( secs / 3600 )); mins=$(( (secs % 3600) / 60 ))
echo "MARATHON_SLEEP target=${reset_iso} drift=${drift}s sleeping=${secs}s (~${hrs}h ${mins}m)"
sleep "$secs"
echo "MARATHON_WINDOW_RESET reached at $(date -u +%Y-%m-%dT%H:%M:%SZ) — resume the task"
