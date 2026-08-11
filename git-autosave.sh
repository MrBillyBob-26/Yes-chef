#!/bin/bash
# ---------------------------------------------------------------------------
# git-autosave.sh — commit and push a folder automatically, on macOS.
#
#   ./git-autosave.sh                 watch forever (default: check every 90s)
#   ./git-autosave.sh --once          make one commit now and exit
#   INTERVAL=30 ./git-autosave.sh     check every 30 seconds instead
#
# It only commits when something actually changed, waits for the folder to
# settle before committing (so it doesn't catch a half-written file), and
# never force-pushes.
# ---------------------------------------------------------------------------
set -uo pipefail

REPO="${REPO:-$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)}"
INTERVAL="${INTERVAL:-90}"
SETTLE="${SETTLE:-6}"          # seconds of no further changes before committing
BRANCH="${BRANCH:-}"           # blank = whatever branch is checked out
# kept OUTSIDE the repo on purpose: a log inside it would commit itself,
# every run, forever.
LOG="${LOG:-/tmp/yeschef-autosave.log}"

cd "$REPO" || { echo "no such folder: $REPO"; exit 1; }

if ! git rev-parse --git-dir >/dev/null 2>&1; then
  echo "! $REPO is not a git repository."
  echo "  Run:  git init && git add -A && git commit -m 'first' "
  exit 1
fi

log(){ printf '%s  %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" | tee -a "$LOG"; }

dirty(){ [ -n "$(git status --porcelain)" ]; }

# A fingerprint of the working tree. Note it hashes file SIZES and MTIMES, not
# just `git status` — a file being written stays " M" the whole time, so status
# alone would look settled while the bytes were still landing.
snapshot(){
  git status --porcelain
  git status --porcelain | awk '{print $NF}' | while read -r f; do
    [ -f "$f" ] || continue
    stat -f '%z %m' "$f" 2>/dev/null || stat -c '%s %Y' "$f" 2>/dev/null
  done
}

save_once(){
  dirty || return 1

  # wait until the folder stops changing, so we don't commit a partial save
  local before after
  before="$(snapshot | shasum)"
  sleep "$SETTLE"
  after="$(snapshot | shasum)"
  if [ "$before" != "$after" ]; then
    log "still changing, will try again next round"
    return 1
  fi

  local files n msg
  n="$(git status --porcelain | wc -l | tr -d ' ')"
  files="$(git status --porcelain | awk '{print $NF}' | xargs -n1 basename 2>/dev/null \
           | sort -u | head -3 | tr '\n' '|' | sed 's/|$//; s/|/, /g')"
  msg="autosave: $files"
  [ "$n" -gt 3 ] && msg="$msg (+$((n-3)) more)"

  git add -A
  git commit -q -m "$msg" || { log "nothing to commit"; return 1; }
  log "committed — $msg"

  if git remote get-url origin >/dev/null 2>&1; then
    local br="${BRANCH:-$(git rev-parse --abbrev-ref HEAD)}"
    if git push -q origin "$br" 2>>"$LOG"; then
      log "pushed to origin/$br"
    else
      log "! push failed (see $LOG). The commit is safe locally."
    fi
  else
    log "no 'origin' remote yet — commits are local only"
  fi
}

if [ "${1:-}" = "--once" ]; then
  save_once; exit $?      # 0 = saved something, 1 = nothing to do
fi

log "watching $REPO every ${INTERVAL}s — ctrl-C to stop"
trap 'log "stopped"; exit 0' INT TERM
while true; do
  save_once
  sleep "$INTERVAL"
done
