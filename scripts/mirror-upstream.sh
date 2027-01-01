#!/usr/bin/env bash
# Mirrors SPX-GC (GitHub) into this repository:
#   - every version tag as tag            upstream/<tag>     (e.g. upstream/v.1.4.1)
#   - the default branch as branch        upstream/<branch>  (e.g. upstream/master, for the dev image)
#
# Mirrored tags are never overwritten. If an upstream tag later points to a different
# commit (moved afterwards), there is only a warning: the mirrored version stays as it
# was built. The branch always follows the upstream state, even if its history was
# rewritten there.
#
# Environment:
#   UPSTREAM_REPO   source, e.g. https://github.com/TuomoKu/SPX-GC.git
#   TARGET_REPO     HTTPS address of this repository
#   PUSH_USER       user name for the push (GitHub Actions: x-access-token)
#   PUSH_TOKEN      token with write access to the repository (GitHub Actions: GITHUB_TOKEN)
set -euo pipefail

: "${UPSTREAM_REPO:?UPSTREAM_REPO missing}"
: "${TARGET_REPO:?TARGET_REPO missing}"
: "${PUSH_USER:?PUSH_USER missing}"
: "${PUSH_TOKEN:?PUSH_TOKEN missing}"

# Version tags of SPX-GC look like v.1.4.1 (older ones possibly v1.0.0)
readonly VERSION_TAG_RE='^v\.?[0-9]+\.[0-9]+\.[0-9]+$'

auth_header="Authorization: Basic $(printf '%s:%s' "${PUSH_USER}" "${PUSH_TOKEN}" | base64 | tr -d '\n')"

# An empty bare repository of its own as working directory: no credentials from the
# configuration of a checked-out repository get in the way.
work="$(mktemp -d)"
trap 'rm -rf "${work}"' EXIT
git init --quiet --bare "${work}"
cd "${work}"

target_git() { git -c "http.extraHeader=${auth_header}" "$@"; }

# ---------------------------------------------------------------- state on GitHub

declare -A upstream_tags=() mirrored_tags=()
upstream_branch=""
upstream_branch_sha=""

while read -r first second third; do
  if [[ "${first}" == "ref:" && "${third}" == HEAD ]]; then
    upstream_branch="${second#refs/heads/}"
  elif [[ "${second}" == HEAD ]]; then
    upstream_branch_sha="${first}"
  elif [[ "${second}" == refs/tags/* ]]; then
    name="${second#refs/tags/}"
    [[ "${name}" =~ ${VERSION_TAG_RE} ]] && upstream_tags["${name}"]="${first}"
  fi
done < <(git ls-remote --symref "${UPSTREAM_REPO}" HEAD 'refs/tags/*' | grep -v '\^{}$')

((${#upstream_tags[@]} > 0)) || { echo "ERROR: no version tags found in ${UPSTREAM_REPO}." >&2; exit 1; }
[[ -n "${upstream_branch}" && -n "${upstream_branch_sha}" ]] \
  || { echo "ERROR: cannot determine the default branch of ${UPSTREAM_REPO}." >&2; exit 1; }

# ---------------------------------------------------------------- state in this repository

mirrored_branch_sha=""
while read -r sha ref; do
  [[ -n "${ref:-}" ]] || continue
  case "${ref}" in
    refs/tags/upstream/*) mirrored_tags["${ref#refs/tags/upstream/}"]="${sha}" ;;
    "refs/heads/upstream/${upstream_branch}") mirrored_branch_sha="${sha}" ;;
  esac
done < <(target_git ls-remote --refs "${TARGET_REPO}" 'refs/tags/upstream/*' "refs/heads/upstream/${upstream_branch}")

# ---------------------------------------------------------------- differences

missing=()
for name in "${!upstream_tags[@]}"; do
  if [[ -z "${mirrored_tags[${name}]+x}" ]]; then
    missing+=("${name}")
  elif [[ "${mirrored_tags[${name}]}" != "${upstream_tags[${name}]}" ]]; then
    echo "WARNING: upstream tag ${name} now points to ${upstream_tags[${name}]}," \
      "the mirror has ${mirrored_tags[${name}]}. The mirror stays unchanged." >&2
  fi
done

branch_changed=false
[[ "${mirrored_branch_sha}" != "${upstream_branch_sha}" ]] && branch_changed=true

if ((${#missing[@]} == 0)) && [[ "${branch_changed}" == false ]]; then
  echo "All ${#upstream_tags[@]} upstream tags and upstream/${upstream_branch} (${upstream_branch_sha:0:7}) are up to date."
  exit 0
fi

# First fetch what the repository already has, so that the push transfers only new
# objects and not the complete history every time.
if ((${#mirrored_tags[@]} > 0)); then
  target_git fetch --quiet --no-tags "${TARGET_REPO}" 'refs/tags/upstream/*:refs/tags/upstream/*'
fi
if [[ -n "${mirrored_branch_sha}" ]]; then
  target_git fetch --quiet --no-tags "${TARGET_REPO}" \
    "refs/heads/upstream/${upstream_branch}:refs/heads/upstream/${upstream_branch}"
fi

fetch_refspecs=()
push_refspecs=()
if ((${#missing[@]} > 0)); then
  mapfile -t missing < <(printf '%s\n' "${missing[@]}" | sort -V)
  echo "New upstream tags: ${missing[*]}"
  for name in "${missing[@]}"; do
    fetch_refspecs+=("refs/tags/${name}:refs/tags/upstream/${name}")
    push_refspecs+=("refs/tags/upstream/${name}")
  done
fi
if [[ "${branch_changed}" == true ]]; then
  echo "upstream/${upstream_branch}: ${mirrored_branch_sha:0:7} -> ${upstream_branch_sha:0:7}"
  fetch_refspecs+=("+refs/heads/${upstream_branch}:refs/heads/upstream/${upstream_branch}")
  push_refspecs+=("+refs/heads/upstream/${upstream_branch}")
fi

git fetch --quiet --no-tags "${UPSTREAM_REPO}" "${fetch_refspecs[@]}"

if ! target_git push --quiet "${TARGET_REPO}" "${push_refspecs[@]}"; then
  echo "ERROR: push to ${TARGET_REPO} rejected. The job needs the permission" \
    "'contents: write' (see .github/workflows/build.yml)." >&2
  exit 1
fi

echo "Mirror updated."
