#!/usr/bin/env bash
# Determines which SPX-GC state a channel builds and which tags the image gets.
#
#   release  newest version tag of SPX-GC          -> tags <version>, <minor>, latest
#   dev      current commit of the default branch  -> tags dev, dev-<commit>
#
# Environment:
#   CHANNEL        release or dev
#   UPSTREAM_REPO  e.g. https://github.com/TuomoKu/SPX-GC.git
#   REQUESTED_TAG  release only, optional: build this upstream tag (e.g. v.1.4.1)
#                  instead of the newest one. It gets only its version tags.
#
# Output: key=value lines on stdout and in $GITHUB_OUTPUT (if set)
#   kind         tag or branch (first argument of fetch-source.sh)
#   ref          upstream tag or branch
#   commit       upstream commit
#   version      value of the label org.opencontainers.image.version
#   tags         image tags, separated by spaces
#   compare_tag  published tag whose labels decide whether to build
set -euo pipefail

: "${CHANNEL:?CHANNEL missing}"
: "${UPSTREAM_REPO:?UPSTREAM_REPO missing}"
REQUESTED_TAG="${REQUESTED_TAG:-}"

readonly VERSION_TAG_RE='^v\.?[0-9]+\.[0-9]+\.[0-9]+$'

die() { echo "ERROR: $*" >&2; exit 1; }

case "${CHANNEL}" in
  release)
    # "<commit> refs/tags/<tag>", annotated tags resolved to their commit (^{})
    declare -A commits=()
    while read -r sha ref; do
      name="${ref#refs/tags/}"
      if [[ "${name}" == *'^{}' ]]; then
        commits["${name%'^{}'}"]="${sha}"
      elif [[ -z "${commits[${name}]+x}" ]]; then
        commits["${name}"]="${sha}"
      fi
    done < <(git ls-remote --tags "${UPSTREAM_REPO}")

    mapfile -t tags < <(printf '%s\n' "${!commits[@]}" | grep -E "${VERSION_TAG_RE}" || true)
    ((${#tags[@]} > 0)) || die "no version tags found in ${UPSTREAM_REPO}."

    tag_version() { sed -E 's/^v\.?//' <<<"$1"; }
    # "version tag", sorted by version
    sorted="$(for t in "${tags[@]}"; do printf '%s %s\n' "$(tag_version "${t}")" "${t}"; done | sort -V -k1,1)"
    newest_tag="$(tail -n1 <<<"${sorted}" | cut -d' ' -f2)"

    if [[ -n "${REQUESTED_TAG}" ]]; then
      [[ -n "${commits[${REQUESTED_TAG}]+x}" && "${REQUESTED_TAG}" =~ ${VERSION_TAG_RE} ]] \
        || die "upstream tag ${REQUESTED_TAG} does not exist. Available: ${tags[*]}"
      tag="${REQUESTED_TAG}"
    else
      tag="${newest_tag}"
    fi

    version="$(tag_version "${tag}")"
    minor="${version%.*}"
    newest_in_minor="$(awk -v m="${minor}" 'index($1, m".") == 1' <<<"${sorted}" | tail -n1 | cut -d' ' -f2)"

    image_tags=("${version}")
    [[ "${tag}" == "${newest_in_minor}" ]] && image_tags+=("${minor}")
    [[ "${tag}" == "${newest_tag}" ]] && image_tags+=(latest)

    kind=tag
    ref="${tag}"
    commit="${commits[${tag}]}"
    compare_tag="${version}"
    ;;
  dev)
    head_info="$(git ls-remote --symref "${UPSTREAM_REPO}" HEAD)"
    ref="$(awk '$1 == "ref:" && $3 == "HEAD" { sub("refs/heads/", "", $2); print $2 }' <<<"${head_info}")"
    commit="$(awk '$1 != "ref:" && $2 == "HEAD" { print $1 }' <<<"${head_info}")"
    [[ -n "${ref}" && -n "${commit}" ]] || die "cannot determine the default branch of ${UPSTREAM_REPO}."

    kind=branch
    version="dev-${commit:0:7}"
    image_tags=(dev "dev-${commit:0:7}")
    compare_tag=dev
    ;;
  *) die "CHANNEL=${CHANNEL} is invalid (allowed: release, dev)." ;;
esac

[[ "${commit}" =~ ^[0-9a-f]{40}$ ]] || die "invalid commit '${commit}' for ${ref}."

{
  echo "kind=${kind}"
  echo "ref=${ref}"
  echo "commit=${commit}"
  echo "version=${version}"
  echo "tags=${image_tags[*]}"
  echo "compare_tag=${compare_tag}"
} | tee -a "${GITHUB_OUTPUT:-/dev/null}"
