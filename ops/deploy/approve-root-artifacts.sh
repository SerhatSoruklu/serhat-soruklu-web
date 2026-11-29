#!/usr/bin/env bash
# Operator tool (run as root): approve the reviewed root-installed artefacts of one release.
# Usage: sudo bash approve-root-artifacts.sh /srv/serhatsoruklu/releases/<release>   [--write]
# Without --write it only prints the hashes for review. With --write it appends any new lines to the
# root-owned allowlist read by serhatsoruklu-deploy-helper (snapshot_approved). Review diffs before approving.
set -euo pipefail
readonly ALLOWLIST=/etc/serhatsoruklu/approved-root-artifacts.sha256
release=$(realpath -e -- "${1:?release path}")
[[ $release =~ ^/srv/serhatsoruklu/releases/[0-9]{8}T[0-9]{6}Z-[0-9a-f]{12}$ ]] || { echo 'not a release path' >&2; exit 2; }
[ "$(id -u)" = 0 ] || { echo 'run as root' >&2; exit 1; }
declare -A files=(
  [serhatsoruklu-frontend.service]=ops/systemd/serhatsoruklu-frontend.service
  [serhatsoruklu-backend.service]=ops/systemd/serhatsoruklu-backend.service
  [serhatsoruklu-mongodb-backup.service]=ops/backup/serhatsoruklu-mongodb-backup.service
  [serhatsoruklu-mongodb-backup.timer]=ops/backup/serhatsoruklu-mongodb-backup.timer
  [mongodb-backup.sh]=ops/backup/mongodb-backup.sh
  [serhatsoruklu.conf.template]=ops/nginx/serhatsoruklu.conf.template
  [serhatsoruklu-acme.conf.template]=ops/nginx/serhatsoruklu-acme.conf.template
  [serhatsoruklu-cloudflare-origin-only.conf]=ops/nginx/serhatsoruklu-cloudflare-origin-only.conf
)
lines=()
for label in "${!files[@]}"; do
  f="$release/${files[$label]}"
  [[ -f $f && ! -L $f ]] || { echo "missing: ${files[$label]}" >&2; exit 1; }
  lines+=("$(sha256sum -- "$f" | awk '{print $1}')  $label")
done
printf '%s\n' "${lines[@]}" | sort -k2
if [ "${2:-}" = --write ]; then
  install -d -o root -g root -m 0755 /etc/serhatsoruklu
  touch "$ALLOWLIST"; chown root:root "$ALLOWLIST"; chmod 0644 "$ALLOWLIST"
  for l in "${lines[@]}"; do grep -qxF -- "$l" "$ALLOWLIST" || printf '%s\n' "$l" >> "$ALLOWLIST"; done
  echo "approved into $ALLOWLIST ($(wc -l < "$ALLOWLIST") entries)"
fi
