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
# Key rotation: the Unraid compose stack and the Talk template must pass the
# rotation variables through, or the documented leaked-secret procedure is
# silently dropped by compose (R11-20).
for v in JWT_SECRET_PREVIOUS DATA_KEY DATA_KEY_PREVIOUS CORS_ALLOWED_ORIGINS METRICS_TOKEN; do
  chk mnema-talk/compose.yaml "- $v=\${$v:-}"
  chk mnema-talk/.env.example "^$v="
  chk templates/mnema-talk.xml "Target=\"$v\""
done
python3 -c "import xml.dom.minidom as m;m.parse('templates/mnema-talk.xml')" || fail=1
# SeaweedFS: the compose file and the standalone template must pin the same tag.
cv=$(sed -n -E 's#.*image: chrislusf/seaweedfs:([0-9.]+).*#\1#p' mnema-talk/compose.yaml)
tv=$(sed -n -E 's#.*<Repository>chrislusf/seaweedfs:([0-9.]+)</Repository>.*#\1#p' templates/seaweedfs-mnema.xml)
[ -n "$cv" ] && [ "$cv" = "$tv" ] || { echo "FAIL: SeaweedFS pin differs (compose '$cv', template '$tv')" >&2; fail=1; }
python3 -c "import xml.dom.minidom as m;m.parse('templates/seaweedfs-mnema.xml')" || fail=1
[ $fail = 0 ] && echo "ok: docs checks pass"
exit $fail
