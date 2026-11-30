# Multi-stage build for services/nb-ui.
#
# This Dockerfile is invoked with the REPO ROOT as the build context so it
# can see the workspace-level package.json + package-lock.json. The root
# .dockerignore controls what actually gets sent to the daemon.
#
# Stage 1 (builder): installs deps with npm ci against the root lockfile
# and runs `npm run build` to produce dist/. Stage 2 (runtime): copies
# dist/ into an unprivileged nginx image. Runtime config
# (window.__APP_CONFIG__) is NOT baked in — the chart overlays config.js
# from a ConfigMap at install time, so the same image is re-pointable per
# deployment without rebuilding.
#
# Stage bases come from common/node-version.env + common/images.yaml and
# are pre-pulled by `./infra/infra.sh registry-sync`. The runtime stage also
# upgrades packages (see below), so it needs network access unless Docker
# already caches that layer.

ARG NB_UI_BUILDER_IMAGE
ARG NB_UI_NGINX_IMAGE=nginxinc/nginx-unprivileged:1.30.6-alpine@sha256:f5116ed4606f3eb015dd4a8e28cb9b351476dc0ad4bc6e9f93b19cec130cdf03

FROM ${NB_UI_BUILDER_IMAGE} AS builder
WORKDIR /app

# Workspace metadata first so the dep-resolution layer is cacheable across
# source-only changes. npm needs the root lockfile + every workspace
# package.json to walk the symlink set.
COPY package.json package-lock.json ./
COPY services/nb-bond-api/package.json services/nb-bond-api/package.json
COPY services/nb-ui/package.json services/nb-ui/package.json
COPY scripts/bid-encryption/package.json scripts/bid-encryption/package.json
COPY scripts/bid-submitter/package.json scripts/bid-submitter/package.json
RUN npm ci

# Then everything the nb-ui build needs.
COPY services/nb-ui/index.html services/nb-ui/vite.config.js services/nb-ui/
COPY services/nb-ui/public services/nb-ui/public
COPY services/nb-ui/src services/nb-ui/src
RUN npm run build -w nb-ui

# Serve the bundle.
FROM ${NB_UI_NGINX_IMAGE}

# nginx 1.30.8 on top of the pinned 1.30.6 base, because upstream has published
# no newer image in the 1.30 line. nginx and the modules the base ships come
# from nginx.org's Alpine repository at exact versions; apk checks them against
# nginx.org's signing key, which the base image carries in /etc/apk/keys (the
# checksum below is that of https://nginx.org/keys/nginx_signing.rsa.pub). The
# remaining constraints are minimum versions of Alpine packages with security
# fixes (ca-certificates 20261020 also drops the "emSign ECC Root CA - G3"
# root). Minimums, not exact pins: a stable Alpine branch keeps only the newest
# build of a package. The build fails if a version is not available, and it
# needs network access unless Docker already caches this layer.
# Drop this whole step when the pinned base ships nginx 1.30.8 or later and
# these package versions.
USER root
RUN set -eu; \
    echo "ff7cf138acc09f2a5029300ab713fe6a1440605fca72e2bab76a4da9206fec87  /etc/apk/keys/nginx_signing.rsa.pub" | sha256sum -c -; \
    apk add --no-cache \
        --repository "https://nginx.org/packages/alpine/v$(cut -d. -f1,2 /etc/alpine-release)/main" \
        "nginx=1.30.8-r1" \
        "nginx-module-geoip=1.30.8-r1" \
        "nginx-module-image-filter=1.30.8-r1" \
        "nginx-module-njs=1.30.8.1.0.2-r1" \
        "nginx-module-xslt=1.30.8-r1" \
        "brotli-libs>=1.2.1-r0" \
        "ca-certificates>=20261020-r0" \
        "ca-certificates-bundle>=20261020-r0" \
        "curl>=8.23.0-r0" \
        "libcrypto3>=3.5.9-r1" \
        "libcurl>=8.23.0-r0" \
        "libexpat>=2.11.0-r0" \
        "libssl3>=3.5.9-r1" \
        "libxml2>=2.13.9-r5" \
        "libxslt>=1.1.43-r4" \
        "musl>=1.2.6-r3" \
        "musl-utils>=1.2.6-r3" \
        "zlib>=1.3.2-r1"; \
    # The upgrade keeps the base image's unprivileged configuration and writes
    # the package defaults beside it; remove those copies. It also resets the
    # owner of the packaged files, so restore the base's setting (uid 101,
    # group 0, group-writable).
    rm -f /etc/nginx/nginx.conf.apk-new /etc/nginx/conf.d/default.conf.apk-new; \
    chown -R 101:0 /etc/nginx; \
    chmod -R g+w /etc/nginx
ENV NGINX_VERSION=1.30.8
USER 101

COPY --from=builder /app/services/nb-ui/dist /usr/share/nginx/html
# config.js is overlaid from a ConfigMap mount at runtime — the chart
# points the configmap at /usr/share/nginx/html/config.js via subPath.
# Shipping a default config.js here would mask that overlay, so we don't.

# nginx-unprivileged listens on 8080 by default. Container readiness is
# probed by the chart.
EXPOSE 8080
