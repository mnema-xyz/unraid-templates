#!/bin/sh
# Regression check: the compose package draft must pin a ref that survives a squash merge,
# i.e. the branch name "main" or a commit reachable from origin/main.
set -eu
cd "$(dirname "$0")/.."
pin=$(sed -n -E 's#.*<ComposeSourceCommit>([^<]*)</ComposeSourceCommit>.*#\1#p' pending/mnema-talk.xml.pending)
[ -n "$pin" ] || { echo "no ComposeSourceCommit found" >&2; exit 1; }
[ "$pin" = main ] && { echo "ok: pinned to main"; exit 0; }
git fetch -q origin main
git merge-base --is-ancestor "$pin" origin/main || { echo "FAIL: $pin is not on origin/main" >&2; exit 1; }
echo "ok: $pin is on origin/main"
