#!/bin/sh
# Regression check: the mnemo template and README must carry the one-time chown note,
# and the README must record the mutable-tag decision and the compose pin requirement.
set -eu
cd "$(dirname "$0")/.."
fail=0
chk() { grep -q -- "$2" "$1" || { echo "FAIL: $1 lacks: $2" >&2; fail=1; }; }
chk templates/mnemo.xml 'chown -R 99:100'
chk README.md 'chown -R 99:100'
chk README.md 'Image tags and pinning'
chk README.md 'exact post-merge commit SHA'
python3 -c "import xml.dom.minidom as m;m.parse('templates/mnemo.xml')" || fail=1
[ $fail = 0 ] && echo "ok: docs checks pass"
exit $fail
