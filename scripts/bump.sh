#!/usr/bin/env bash
# Point Formula/<NAME>.rb at the latest release of its repo (the formula's homepage), or TAG.
#
#   scripts/bump.sh NAME [TAG]
#
# Rewrites the version and sha256 of each prebuilt binary in place, with the hashes from the
# release's SHA256SUMS. Exits 0 without touching anything when the formula is already current,
# or when the repo has no release yet, or its binaries aren't all uploaded yet.
#
# Writes version=/changed= to $GITHUB_OUTPUT when run in Actions.
set -euo pipefail

name="${1:?usage: scripts/bump.sh NAME [TAG]}"
FORMULA="$(cd "$(dirname "$0")/.." && pwd)/Formula/${name}.rb"
REPO="$(sed -nE 's|^  homepage "https://github.com/([^"]+)"|\1|p' "${FORMULA}")"

output()
{
  [[ -n "${GITHUB_OUTPUT:-}" ]] && echo "$1" >>"${GITHUB_OUTPUT}"
  return 0
}

tag="${2:-}"
if [[ -z "${tag}" ]] && ! tag="$(gh api "repos/${REPO}/releases/latest" --jq .tag_name 2>/dev/null)"
then
  echo "${name}: ${REPO} has no release yet"
  output "changed=false"
  exit 0
fi
version="${tag#v}"
current="$(sed -nE 's|.*/releases/download/v([^/]+)/.*|\1|p' "${FORMULA}" | sort -u)"
output "version=${version}"

# A formula starts out with a placeholder checksum, so that counts as stale.
if [[ "${version}" == "${current}" ]] && ! grep -q 'sha256 "0\{64\}"' "${FORMULA}"
then
  echo "${name} already at ${current}"
  output "changed=false"
  exit 0
fi

base="https://github.com/${REPO}/releases/download/v${version}"
sums="$(curl -fsSL --retry 3 "${base}/SHA256SUMS" || true)"
edits=()
for arch in aarch64 x86_64
do
  asset="${name}-linux-${arch}.tar.gz"
  sha="$(awk -v f="${asset}" '$2 == f { print $1 }' <<<"${sums}")"
  if [[ ! "${sha}" =~ ^[0-9a-f]{64}$ ]]
  then
    # The release exists before its binaries do; the next run picks it up.
    echo "::warning::${name} ${version}: no checksum for ${asset} in SHA256SUMS, not bumping"
    output "changed=false"
    exit 0
  fi
  # Each url is followed by its sha256.
  edits+=(-e "\|/${asset}\"\$|,/^ *sha256 /{
    s|^( *url ).*|\1\"${base}/${asset}\"|
    s|^( *sha256 ).*|\1\"${sha}\"|
  }")
done
sed -i -E "${edits[@]}" "${FORMULA}"
echo "${name} ${current} -> ${version}"
output "changed=true"
