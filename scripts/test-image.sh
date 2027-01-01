#!/usr/bin/env bash
# Tests a built image before it is published. Starts a container with
# SPX_BASE_PATH=/spx and checks the changes of this repository over HTTP.
#
# Usage: scripts/test-image.sh [image]   (default: candidate:latest)
# Needs docker and curl. Exit code 0 only if every check passes.
set -euo pipefail

IMAGE="${1:-candidate:latest}"
PORT="${TEST_PORT:-15656}"
BASE=/spx
NAME="spx-gc-test-$$"
URL="http://127.0.0.1:${PORT}"
WORK="$(mktemp -d)"
failures=0

cleanup() {
  if ((failures > 0)); then
    echo "----- container log -----"
    docker logs "${NAME}" 2>&1 | tail -n 80 || true
  fi
  docker rm -f "${NAME}" >/dev/null 2>&1 || true
  rm -rf "${WORK}"
}
trap cleanup EXIT

check() { # description, then a command that must succeed
  local description="$1"
  shift
  if "$@"; then
    echo "  OK      ${description}"
  else
    echo "  FAILED  ${description}"
    failures=$((failures + 1))
  fi
}

# get PATH -> writes the body to $WORK/body, sets STATUS and FINAL (URL after redirects)
get() {
  local out
  out="$(curl -s -L --max-redirs 3 -o "${WORK}/body" -w '%{http_code} %{url_effective}' "${URL}$1" || true)"
  STATUS="${out%% *}"
  FINAL="${out#* }"
  FINAL="${FINAL#"${URL}"}"
}
status_is() { [[ "${STATUS}" == "$1" ]]; }
body_has() { grep -qF -- "$1" "${WORK}/body"; }
body_lacks() { ! grep -qiF -- "$1" "${WORK}/body"; }
in_container() { docker exec "${NAME}" "$@"; }

echo "Starting ${IMAGE} with SPX_BASE_PATH=${BASE}"
docker run -d --name "${NAME}" -p "127.0.0.1:${PORT}:5656" -e "SPX_BASE_PATH=${BASE}" "${IMAGE}" >/dev/null

for _ in $(seq 1 60); do
  if curl -fs -o /dev/null "${URL}${BASE}/"; then
    break
  fi
  sleep 1
done

echo "Container"
check "runs as a user other than root" test "$(in_container id -u)" != 0
check "health check reports healthy" in_container /usr/local/bin/spx-healthcheck
check "entrypoint created config.json with German and without SPX login" \
  bash -c "docker exec ${NAME} jq -e '.general.langfile == \"german.json\" and .general.username == \"\"' /data/config.json >/dev/null"
check "sample project copied to /data/DATAROOT" in_container test -d /data/DATAROOT/MyFirstProject

echo "Subpath"
get "${BASE}/"
check "GET ${BASE}/ -> 200" status_is 200
check "links on the home page carry the prefix (${BASE}/css/)" body_has "${BASE}/css/"
get "/"
check "GET / without prefix -> 200" status_is 200
get "${BASE}/renderer"
check "GET ${BASE}/renderer -> 200 (after redirect to ${FINAL})" status_is 200
check "redirect keeps the prefix" test "${FINAL#"${BASE}"/}" != "${FINAL}"
check "renderer connects socket.io through ${BASE}/socket.io" body_has "window.SPX_BASE_PATH=\"${BASE}\""
get "${BASE}/socket.io/?EIO=4&transport=polling"
check "GET ${BASE}/socket.io/?EIO=4&transport=polling -> 200 with sid" \
  bash -c "[[ ${STATUS} == 200 ]] && grep -q '\"sid\"' '${WORK}/body'"

echo "Control API"
get "${BASE}/api/v1/version"
check "GET ${BASE}/api/v1/version -> 200" status_is 200
get "${BASE}/api/v1/getprojects"
check "restored endpoint getprojects lists the sample project" \
  bash -c "[[ ${STATUS} == 200 ]] && grep -q MyFirstProject '${WORK}/body'"
get "${BASE}/api/v1/rundown/json?project=..%2F..%2F..%2Fetc&rundown=passwd"
check "path outside DATAROOT is rejected (400)" status_is 400
get "${BASE}/api/v1/executeScript?file=x"
check "executeScript stays disabled (403)" status_is 403
get "${BASE}/api/v1/"
check "API overview -> 200" status_is 200
check "API overview without notes on commercial versions" body_lacks "SPX Broadcast license"
check "API overview marks executeScript as disabled" body_has "Disabled in this image for security reasons"

echo "No promotion, registration or telemetry"
get "${BASE}/"
check "home page without promotional image" body_lacks "welcome-splash-tiers"
check "home page without 'Questions or comments?'" body_lacks "Questions or comments"
check "home page without registration link" body_lacks "Register for free"
get "${BASE}/register"
check "/register leads to the home page" test "${FINAL}" = "${BASE}/"
check "no telemetry destinations in the program files" \
  bash -c "! docker exec ${NAME} grep -rIlE 'smartpx\\.fi|messageservice|spx-formbot|/api/heartbeat' /opt/spx --exclude-dir=node_modules"

echo "License information"
for f in LICENSE NOTICE sources.tsv; do
  check "/usr/share/doc/spx-gc/${f} present" in_container test -s "/usr/share/doc/spx-gc/${f}"
done
check "license texts of SPX-GC and Node.js present" in_container test -s /usr/share/doc/spx-gc/licenses/SPX-GC.txt -a -s /usr/share/doc/spx-gc/licenses/Node.js.txt
check "sources.tsv lists SPX-GC, Node.js, npm and Alpine packages" \
  bash -c "docker exec ${NAME} awk -F'\t' '\$1==\"SPX-GC\"{a=1} \$1==\"node\"{b=1} \$1~/^npm:/{c=1} \$1~/^apk:/{d=1} END{exit !(a&&b&&c&&d)}' /usr/share/doc/spx-gc/sources.tsv"

if ((failures > 0)); then
  echo "${failures} check(s) failed."
  exit 1
fi
echo "All checks passed."
