# syntax=docker/dockerfile:1
# =============================================================================
#  SPX Graphics Controller (open source edition of TuomoKu/SPX-GC) as a
#  container image, with restored control API, operation below a subpath and
#  without telemetry.
#
#  The SPX-GC source code is NOT downloaded by this Dockerfile. It is extracted
#  to ./src and patched beforehand by scripts/fetch-source.sh, which also writes
#  ./source.env.
#
#  Stages:
#    build    - installs the npm packages, prepares the program folder
#    runtime  - the finished image
#
#  The workflow passes NODE_IMAGE with a fixed digest (...@sha256:...), so exactly
#  the base image that was checked is built.
# =============================================================================

# lts-alpine = the current Node.js LTS version. When Node.js changes its LTS
# version, the digest changes and the workflow builds a new image.
ARG NODE_IMAGE=docker.io/library/node:lts-alpine

# -----------------------------------------------------------------------------
FROM ${NODE_IMAGE} AS build

WORKDIR /opt/spx

# Dependencies first (own layer as long as package*.json stay the same).
# --omit=optional: serialport (only for OSC over a serial port) would need
#                  native bindings and is not needed in a container.
# --ignore-scripts: no install scripts of third-party packages are run.
COPY src/package.json src/package-lock.json ./
RUN npm ci --omit=dev --omit=optional --ignore-scripts --no-audit --no-fund \
 && npm cache clean --force

COPY src/ ./

# ASSETS and DATAROOT from the repository become templates for filling /data on
# the first start. Only links stay in the program folder: SPX always looks for
# ASSETS and config.json in its working directory, DATAROOT and LOG are moved to
# /data through config.json.
RUN set -eux; \
    mkdir -p /opt/spx-defaults; \
    mv ASSETS /opt/spx-defaults/ASSETS; \
    mv DATAROOT /opt/spx-defaults/DATAROOT; \
    rm -rf LOG screenshots ecosystem.config.js; \
    ln -s /data/ASSETS ASSETS; \
    ln -s /data/config.json config.json

# -----------------------------------------------------------------------------
FROM ${NODE_IMAGE} AS runtime

# bash: entrypoint, jq: edits config.json, tini: proper PID 1,
# tzdata: TZ (e.g. Europe/Berlin) applies to the time stamps in the logs.
RUN apk add --no-cache bash jq tini tzdata

COPY --from=build /opt/spx /opt/spx
COPY --from=build /opt/spx-defaults /opt/spx-defaults
COPY rootfs/ /

# /data belongs to UID 1000 (node) and group 0 with group write permission, so the
# image also runs with any other UID (--user, Quadlet User=) as long as /data is
# writable.
RUN set -eux; \
    chmod 0755 /usr/local/bin/spx-entrypoint /usr/local/bin/spx-healthcheck; \
    mkdir -p /data; \
    chown 1000:0 /data; \
    chmod 0775 /data

# License information, the changes to SPX-GC and the source code address of every
# component
COPY LICENSE NOTICE /usr/share/doc/spx-gc/
COPY licenses/ /usr/share/doc/spx-gc/licenses/
COPY patches/ /usr/share/doc/spx-gc/changes/patches/
COPY overlay/ /usr/share/doc/spx-gc/changes/overlay/
# The Node.js license comes with the release archive of the base image (/usr/local/LICENSE).
RUN set -eux; \
    target=/usr/share/doc/spx-gc/licenses/Node.js.txt; \
    cp /usr/local/LICENSE "${target}" 2>/dev/null \
      || wget -q -O "${target}" "https://raw.githubusercontent.com/nodejs/node/v$(node -p process.versions.node)/LICENSE"; \
    test -s "${target}"
RUN --mount=type=bind,source=scripts/write-sources.sh,target=/tmp/write-sources.sh \
    --mount=type=bind,source=source.env,target=/tmp/source.env \
    set -a && . /tmp/source.env && set +a && bash /tmp/write-sources.sh

# The licenses label is left out on purpose: the image contains many programs
# with different licenses, see NOTICE.
LABEL org.opencontainers.image.title="spx-gc" \
      org.opencontainers.image.description="SPX Graphics Controller (open source edition) with the complete control API, operation below a subpath and without telemetry" \
      org.opencontainers.image.ref.name="spx-gc" \
      org.opencontainers.image.source="https://github.com/open-streamserver/spx-gc" \
      org.opencontainers.image.url="https://github.com/open-streamserver/spx-gc" \
      org.opencontainers.image.documentation="https://github.com/open-streamserver/spx-gc/blob/main/docs/en/README.md"

ENV NODE_ENV=production \
    SPX_PORT=5656

WORKDIR /opt/spx
USER 1000:0
EXPOSE 5656

HEALTHCHECK --interval=60s --timeout=5s --start-period=30s --retries=3 \
  CMD ["/usr/local/bin/spx-healthcheck"]

ENTRYPOINT ["/sbin/tini", "--", "/usr/local/bin/spx-entrypoint"]
CMD ["node", "server.js"]
