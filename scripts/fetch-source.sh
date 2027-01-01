#!/usr/bin/env bash
# Extracts the SPX-GC source code to ./src (build context of the Dockerfile), copies
# overlay/ on top, applies patches/*.patch and writes the origin to ./source.env.
#
# Usage:
#   scripts/fetch-source.sh tag <upstream-tag> [remote]
#   scripts/fetch-source.sh branch <upstream-branch> [remote]
#
#   tag      version tag as on GitHub, e.g. v.1.4.1
#   branch   upstream branch, e.g. master (for the dev image)
#   [remote] where the source code comes from (default: origin)
#            origin -> mirrored state in this repository:
#                      tag    refs/tags/upstream/<tag>
#                      branch refs/heads/upstream/<branch>
#            URL    -> directly from this source, e.g. https://github.com/TuomoKu/SPX-GC.git
#
# Environment:
#   EXPECTED_COMMIT  optional: stop if the fetched state is a different commit
#                    (the workflow passes the commit it has checked)
set -euo pipefail

usage() { echo "Usage: $0 tag <upstream-tag> [remote] | branch <upstream-branch> [remote]" >&2; exit 2; }

kind="${1:-}"
name="${2:-}"
remote="${3:-origin}"
[[ -n "${name}" ]] || usage

case "${kind}" in
  tag)
    upstream_ref="refs/tags/${name}"
    mirror_ref="refs/tags/upstream/${name}"
    ;;
  branch)
    upstream_ref="refs/heads/${name}"
    mirror_ref="refs/heads/upstream/${name}"
    ;;
  *) usage ;;
esac

repo_root="$(git rev-parse --show-toplevel)"
cd "${repo_root}"

if [[ "${remote}" == origin ]]; then
  remote_ref="${mirror_ref}"
else
  remote_ref="${upstream_ref}"
fi
# Stored locally under a name of its own, so nothing collides with branches of this repository.
local_ref="refs/spx-source/${kind}/${name}"

echo "Fetching ${remote_ref} from ${remote} ..."
git fetch --quiet --no-tags --force "${remote}" "${remote_ref}:${local_ref}"
commit="$(git rev-parse "${local_ref}^{commit}")"

if [[ -n "${EXPECTED_COMMIT:-}" && "${commit}" != "${EXPECTED_COMMIT}" ]]; then
  echo "ERROR: ${remote_ref} points to ${commit}, expected ${EXPECTED_COMMIT}." >&2
  exit 1
fi

rm -rf src
mkdir src
git archive --format=tar "${commit}" | tar -x -C src

[[ -f src/package.json && -f src/package-lock.json && -f src/server.js ]] \
  || { echo "ERROR: ${name} does not look like SPX-GC (package.json or server.js missing)." >&2; exit 1; }

# Own files (e.g. routes/spx-gc-extras.js)
if [[ -d overlay ]]; then
  cp -R overlay/. src/
fi

# Patches in a fixed order. If one no longer fits (upstream changed the place), the
# build stops: an unpatched image is never published.
shopt -s nullglob
for patch in patches/*.patch; do
  if ! git apply --directory=src --whitespace=nowarn "${patch}"; then
    echo "ERROR: ${patch} does not fit SPX-GC ${name} (${commit})." >&2
    echo "       The patch has to be adapted to the new upstream version, see docs/en/developer.md." >&2
    exit 1
  fi
  echo "Patch applied: ${patch}"
done

# Make sure that no known destination of the vendor telemetry is left in the code
# (patch 0005). If an upstream update brings a new one, the build stops.
readonly TELEMETRY_RE='smartpx\.fi|messageservice|spx-formbot|/api/heartbeat'
mapfile -t leftovers < <(grep -rIlE --exclude='*.md' "${TELEMETRY_RE}" src || true)
if ((${#leftovers[@]} > 0)); then
  echo "ERROR: telemetry code left after patching in:" >&2
  printf '       %s\n' "${leftovers[@]}" >&2
  echo "       patches/0005-remove-telemetry.patch has to be extended." >&2
  exit 1
fi
echo "No telemetry destinations found in the code."

cat >source.env <<EOF
SPX_UPSTREAM_KIND=${kind}
SPX_UPSTREAM_REF=${name}
SPX_UPSTREAM_COMMIT=${commit}
EOF

echo "SPX-GC ${kind} ${name} (${commit}) extracted to src/ and patched."
