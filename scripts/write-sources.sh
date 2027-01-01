#!/usr/bin/env bash
# Writes /usr/share/doc/spx-gc/sources.tsv: every component of the image with its
# exact version and the address of the corresponding source code. Runs at the end
# of the image build, in the finished image (Alpine, bash and jq available).
#
#   SPX-GC              upstream commit on GitHub
#   Node.js, npm        from the Node.js base image (also corepack and Yarn, if present)
#   npm packages        packages installed for SPX-GC (package-lock.json)
#   Alpine packages     from the apk database
#
# Environment:
#   SPX_UPSTREAM_REF, SPX_UPSTREAM_COMMIT  from source.env (build arguments)
#   APP_DIR, DOC_DIR, APK_DB               can be overridden for tests
set -euo pipefail
export LC_ALL=C

: "${SPX_UPSTREAM_REF:?SPX_UPSTREAM_REF missing}"
: "${SPX_UPSTREAM_COMMIT:?SPX_UPSTREAM_COMMIT missing}"
APP_DIR="${APP_DIR:-/opt/spx}"
DOC_DIR="${DOC_DIR:-/usr/share/doc/spx-gc}"
APK_DB="${APK_DB:-/lib/apk/db/installed}"
mkdir -p "${DOC_DIR}"

registry_url() { # name version -> tarball address in the npm registry
  printf 'https://registry.npmjs.org/%s/-/%s-%s.tgz' "$1" "${1##*/}" "$2"
}

alpine_branch=edge
if [[ -r /etc/alpine-release ]]; then
  alpine_branch="v$(cut -d. -f1,2 /etc/alpine-release)"
fi

{
  printf 'component\tversion\tsource\n'

  printf 'SPX-GC\t%s (%s)\thttps://github.com/TuomoKu/SPX-GC/tree/%s\n' \
    "${SPX_UPSTREAM_REF}" "${SPX_UPSTREAM_COMMIT:0:7}" "${SPX_UPSTREAM_COMMIT}"

  node_version="$(node -p 'process.versions.node')"
  printf 'node\t%s\thttps://github.com/nodejs/node/tree/v%s\n' "${node_version}" "${node_version}"

  # Tools that come with the Node.js base image (npm; corepack and Yarn in older versions)
  for pkg in /usr/local/lib/node_modules/*/package.json /opt/yarn-*/package.json; do
    [[ -f "${pkg}" ]] || continue
    jq -r '[.name, .version] | @tsv' "${pkg}" | while IFS=$'\t' read -r name version; do
      printf '%s\t%s\t%s\n' "${name}" "${version}" "$(registry_url "${name}" "${version}")"
    done
  done

  # npm packages of SPX-GC, only those that are actually installed
  jq -r '.packages | to_entries[]
         | select(.key | startswith("node_modules/"))
         | [.key, (.value.name // (.key | sub(".*node_modules/"; ""))), .value.version, (.value.resolved // "")]
         | @tsv' "${APP_DIR}/package-lock.json" |
    while IFS=$'\t' read -r path name version resolved; do
      [[ -f "${APP_DIR}/${path}/package.json" ]] || continue
      [[ -n "${resolved}" ]] || resolved="$(registry_url "${name}" "${version}")"
      printf 'npm:%s\t%s\t%s\n' "${name}" "${version}" "${resolved}"
    done | sort -u

  # Alpine packages: P = name, V = version, o = origin (source package)
  awk -v branch="${alpine_branch}" -v OFS='\t' '
    /^P:/ { name = substr($0, 3) }
    /^V:/ { version = substr($0, 3) }
    /^o:/ { origin = substr($0, 3) }
    /^$/  { if (name != "") print "apk:" name, version, "https://pkgs.alpinelinux.org/packages?name=" origin "&branch=" branch; name = version = origin = "" }
    END   { if (name != "") print "apk:" name, version, "https://pkgs.alpinelinux.org/packages?name=" origin "&branch=" branch }
  ' "${APK_DB}" | sort
} >"${DOC_DIR}/sources.tsv"

echo "sources.tsv: $(($(wc -l <"${DOC_DIR}/sources.tsv") - 1)) components"
if awk -F'\t' 'NR > 1 && $3 !~ /^https?:\/\// { print "  " $1 " " $2; bad = 1 } END { exit !bad }' "${DOC_DIR}/sources.tsv"; then
  echo "ERROR: no source address for the components above" >&2
  exit 1
fi
