#!/usr/bin/env bash
# Point Formula/<NAME>.rb at the latest release of its repo (the formula's homepage), or TAG.
#
#   scripts/bump.sh NAME [TAG] [--accept-layout]
#
# Rewrites the version and sha256 of each prebuilt binary in place, with the hashes from the
# release's SHA256SUMS. Exits 0 without touching anything when the formula is already current,
# or when the repo has no release yet, or its binaries aren't all uploaded yet.
#
# A formula with a scripts/layouts/<NAME>.txt lists the files its release archive had when the
# formula was last checked. A new file there usually needs a formula change (a systemd unit or udev
# rule to install, say), so a different list stops the bump with exit 3. Once the formula handles
# it, --accept-layout updates the list.
#
# Writes version=/changed= to $GITHUB_OUTPUT when run in Actions.
set -euo pipefail

accept_layout=0
args=()
for arg in "$@"
do
  if [[ "${arg}" == "--accept-layout" ]]
  then
    accept_layout=1
  else
    args+=("${arg}")
  fi
done
set -- "${args[@]}"

name="${1:?usage: scripts/bump.sh NAME [TAG] [--accept-layout]}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
FORMULA="${ROOT}/Formula/${name}.rb"
LAYOUT="${ROOT}/scripts/layouts/${name}.txt"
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
assets=()
old_assets="$(sed -nE 's|^ *url ".*/releases/download/v[^/]+/([^"]+)"$|\1|p' "${FORMULA}")"
while read -r old_asset
do
  # Some asset names have the version in them.
  asset="${old_asset//v${current}/v${version}}"
  sha="$(awk -v f="${asset}" '$2 == f { print $1 }' <<<"${sums}")"
  if [[ ! "${sha}" =~ ^[0-9a-f]{64}$ ]]
  then
    # The release exists before its binaries do; the next run picks it up.
    echo "::warning::${name} ${version}: no checksum for ${asset} in SHA256SUMS, not bumping"
    output "changed=false"
    exit 0
  fi
  assets+=("${asset}")
  # Each url is followed by its sha256.
  edits+=(-e "\|/${old_asset}\"\$|,/^ *sha256 /{
    s|^( *url ).*|\1\"${base}/${asset}\"|
    s|^( *sha256 ).*|\1\"${sha}\"|
  }")
done <<<"${old_assets}"

if [[ -f "${LAYOUT}" ]]
then
  tmp="$(mktemp -d)"
  trap 'rm -rf "${tmp}"' EXIT
  curl -fsSL --retry 3 -o "${tmp}/${assets[0]}" "${base}/${assets[0]}"
  tar -tf "${tmp}/${assets[0]}" | sed -E '/\/$/d; s|^[^/]*/||' | LC_ALL=C sort >"${tmp}/files.txt"
  if [[ "${accept_layout}" -eq 1 ]]
  then
    cp "${tmp}/files.txt" "${LAYOUT}"
  elif ! diff -u "${LAYOUT}" "${tmp}/files.txt" >&2
  then
    echo "::error::${name} ${version} changed its file list. Update the formula, then run: scripts/bump.sh ${name} ${tag} --accept-layout"
    output "changed=false"
    exit 3
  fi
fi

sed -i -E "${edits[@]}" "${FORMULA}"
echo "${name} ${current} -> ${version}"
output "changed=true"
