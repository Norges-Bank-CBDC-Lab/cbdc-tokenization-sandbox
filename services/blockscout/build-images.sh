#!/bin/bash

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}" )" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

source "$REPO_ROOT/common/helpers.sh"

function requireBin() {
    bin=$1
    if ! command -v "$bin" >/dev/null 2>&1; then
        echo "❌ Missing required tool: $bin"
        exit 1
    fi
}

requireBin docker
requireBin git
requireBin yq

backend_image="$(getBlockscoutBackendImage)"
frontend_image="$(getBlockscoutFrontendImage)"

backend_repo=$(imageRepo "$backend_image")
backend_tag=$(imageTag "$backend_image")
frontend_repo=$(imageRepo "$frontend_image")
frontend_tag=$(imageTag "$frontend_image")

if [[ -z "$backend_repo" || -z "$backend_tag" || "$backend_tag" == "latest" ]]; then
    echo "❌ blockscout.backend must be set to an explicit tag in common/images.yaml"
    exit 1
fi
if [[ -z "$frontend_repo" || -z "$frontend_tag" || "$frontend_tag" == "latest" ]]; then
    echo "❌ blockscout.frontend must be set to an explicit tag in common/images.yaml"
    exit 1
fi

platform=$(getKindTargetPlatform)

# The registry tags are <tag>-<hash>, with the hash over this script and the pinned
# refs (see blockscoutSourceBuildHash in common/helpers.sh). Any change to the
# recipe or a pin builds new images and moves the tags the deployment uses, so the
# node pulls them and the pods roll. When the registry already holds both tags for
# the current recipe, nothing is built, pushed or restarted. Base images named by
# tag inside the recipe are not part of the hash; pin a moved base by editing the
# recipe (for example to a digest).
backend_pull_ref="$(blockscoutSourceImageRef "$backend_image")"
frontend_pull_ref="$(blockscoutSourceImageRef "$frontend_image")"
if [[ "$(kindRegistryHasImage "${backend_pull_ref#localhost:${KIND_REGISTRY_PORT}/}")" == "true" ]] \
    && [[ "$(kindRegistryHasImage "${frontend_pull_ref#localhost:${KIND_REGISTRY_PORT}/}")" == "true" ]]; then
    echo "✅ ${backend_pull_ref} and ${frontend_pull_ref} are already in the local registry; nothing to build."
    exit 0
fi

backend_tmp=$(mktemp -d /tmp/blockscout-build.XXXXXX)
frontend_tmp=$(mktemp -d /tmp/blockscout-frontend-build.XXXXXX)

cleanup() {
    rm -rf "$backend_tmp" "$frontend_tmp"
}
trap cleanup EXIT

echo "🔧 Building Blockscout backend ($backend_tag)"

git clone --depth 1 --branch "$backend_tag" https://github.com/blockscout/blockscout.git "$backend_tmp"
backend_release_version="${backend_tag#v}"

# Upstream's runtime stage installs its packages without upgrading the ones the
# hexpm base image already carries, which can leave an Alpine ca-certificates
# bundle older than the one Alpine publishes for its branch (the Alpine 3.22
# base did; the 3.24.3 base carries the current one). Upgrade the two CA
# packages in the same install step. See docs/KNOWN_ISSUES.md.
backend_apk_text="add jq curl ffmpeg"
backend_dockerfile="$backend_tmp/docker/Dockerfile"

if [[ "$(grep -cF -- "$backend_apk_text" "$backend_dockerfile")" != "1" ]]; then
    echo "❌ Expected exactly one '$backend_apk_text' in the upstream backend Dockerfile ($backend_tag); review the CA package upgrade in $(basename "$0")"
    exit 1
fi

sed "s|$backend_apk_text|add --upgrade jq curl ffmpeg ca-certificates ca-certificates-bundle|" "$backend_dockerfile" > "$backend_dockerfile.patched"
mv "$backend_dockerfile.patched" "$backend_dockerfile"
echo "🔧 Upgrading the Alpine CA packages in the backend runtime stage"

# Upstream names its Elixir/Alpine base by tag only (both stages, builder-deps
# and runtime), and a tag can be re-pushed. Move both stages to the base named
# here, pinned by tag and index digest, so the build base cannot move without a
# visible edit. The digest is the multi-arch index digest, as for
# SANDBOX_NODE_IMAGE in common/node-version.env. The base is newer than the one
# upstream names: Erlang/OTP 29.2 carries the security fixes of 2026-12-09 that
# 29.1.2 does not. The step stops if upstream's FROM lines are not exactly the
# two expected. To bump: set backend_base_tag, read `docker buildx imagetools
# inspect <tag>` for the index digest, edit both lines below, set
# backend_base_from to what a new upstream tag names, and run
# scripts/verification/check-image-pins.py. See docs/KNOWN_ISSUES.md.
backend_base_from="hexpm/elixir:1.20.5-erlang-29.1.2-alpine-3.24.3"
backend_base_tag="hexpm/elixir:1.20.5-erlang-29.2-alpine-3.24.4"
backend_base_pinned="${backend_base_tag}@sha256:39be45edbca6b0428c1a5c17eac16141907cd9530ee9b891ab1bdf93709a3fd4"

if [[ "$(awk -v ref="$backend_base_from" '$1 == "FROM" && $2 == ref { n++ } END { print n + 0 }' "$backend_dockerfile")" != "2" ]]; then
    echo "❌ Expected exactly two 'FROM $backend_base_from' stages in the upstream backend Dockerfile ($backend_tag); review the base pin in $(basename "$0")"
    exit 1
fi

awk -v ref="$backend_base_from" -v pinned="$backend_base_pinned" '$1 == "FROM" && $2 == ref { $2 = pinned } { print }' "$backend_dockerfile" > "$backend_dockerfile.patched"
mv "$backend_dockerfile.patched" "$backend_dockerfile"
echo "🔧 Moved the backend stages to ${backend_base_pinned}"

# Upstream's lockfile locks cowboy 2.20.0, cowlib 2.21.0 and jose 1.11.12, which
# have published advisories fixed in cowboy 2.21.0, cowlib 2.22.0 and jose
# 1.11.13. The deps stage therefore swaps the mix.lock entries below,
# checksums included, into upstream's lock by package name and then runs
# `mix deps.get`, which fetches exactly those releases. Nothing floats to the
# newest release at build time, so the same recipe always builds the same
# dependency set; a plain `mix deps.update` moved hackney, certifi, h2, quic,
# idna and webtransport between 2026-11-10 and 2026-11-15 and broke fresh builds.
# Upstream v12.1.0 locks certifi 2.18.0 (whose root list drops the distrusted
# eMudhra root), hackney 4.10.2, h2, quic, ssl_verify_fun and webtransport
# itself, so earlier versions of this recipe pinned those six too; the step
# fails if a pinned entry is already in upstream's lock, so a pin goes when
# upstream catches up.
# The step fails closed if upstream's lock no longer has exactly one entry for a
# pinned package, if the lock after `mix deps.get` differs from the pins, if
# anything other than the pinned packages changed, or if Hex has retired a
# pinned release with the reason security or invalid (or a reason this script
# does not recognise). A release retired as deprecated, renamed or other, and an
# audit service that gives no report, print a loud warning and the build
# continues; the summary after the build repeats the check.
#
# To re-pin (an advisory on a pinned package, a certifi root-list change, a new
# upstream Blockscout tag): in a throwaway container from the deps stage, add
# `{:name, "== x.y.z", override: true}` entries for the packages to mix.exs, run
# `mix deps.get` against upstream's lock, copy the changed lock lines here, and
# soak the resulting image before releasing it. certifi and the others do not
# update by themselves. See docs/KNOWN_ISSUES.md.
backend_lock_pins=(
    '  "cowboy": {:hex, :cowboy, "2.21.0", "16befcb9b60e81119c2aa5864d33b1494855138c71a2d0c95e4d878d850fde71", [:make, :rebar3], [{:cowlib, ">= 2.22.0 and < 3.0.0", [hex: :cowlib, repo: "hexpm", optional: false]}, {:ranch, ">= 1.8.0 and < 3.0.0", [hex: :ranch, repo: "hexpm", optional: false]}], "hexpm", "90b4d6fe91806054538349dbeabcac86315a3fdaec4eb491f5445259668398f6"},'
    '  "cowlib": {:hex, :cowlib, "2.22.0", "ed32663b11e0b96c4fc2e7d42cf627cd095f006e78a24d0c6b98a91f2e532cd3", [:make, :rebar3], [], "hexpm", "b1ea5995d8f1ab5086ae7afe710c2075c7872c7e1acaf45dd0db7595e900c0fc"},'
    '  "jose": {:hex, :jose, "1.11.13", "94abcd8bf98eb9f007272918bd3f5ffb613e8d250567de233e6c2b2456319005", [:mix, :rebar3], [], "hexpm", "15d8bd0f01ab29d1771e8da1f60f9c98725b23a17f7312cdd40e8e2757bd98c7"},'
)
backend_pinned_names="$(printf '%s\n' "${backend_lock_pins[@]}" | cut -d'"' -f2 | tr '\n' ' ' | sed 's/ $//')"

backend_hex_line="RUN mix local.hex --force"

if [[ "$(grep -cxF "$backend_hex_line" "$backend_dockerfile")" != "1" ]]; then
    echo "❌ Expected exactly one '$backend_hex_line' line in the upstream backend Dockerfile ($backend_tag); review the dependency pins in $(basename "$0")"
    exit 1
fi

printf '%s\n' "${backend_lock_pins[@]}" > "$backend_tmp/blockscout-lock-pins.txt"
cat > "$backend_tmp/blockscout-pin-lock.sh" <<'PINSCRIPT'
#!/bin/sh
# Runs in the backend deps stage, in the umbrella root.
#   no argument  swap the pins in, verify the result, check for retired releases;
#                fails closed
#   report       only repeat the retirement check and never fail; used by the
#                summary that build-images.sh prints after the build
set -eu
fail() { echo "❌ $1" >&2; exit 1; }

# Retirement check for the pinned packages. Hex lets a release stay fetchable
# after its maintainers retire it, with a reason. security and invalid fail the
# build, and so does a reason this script does not recognise; deprecated,
# renamed and other print a loud warning and the build continues. If
# `mix hex.audit` gives no report, that is a loud warning too: the pins are
# checksum-verified by `mix deps.get` either way.
check_retired() {
    mode=$1
    names=$(cut -d'"' -f2 /tmp/blockscout-lock-pins.txt | sort -u | tr '\n' ' ' | sed 's/ $//')
    audit=$(mix hex.audit 2>&1 || true)
    if ! printf '%s\n' "$audit" | grep -qE '^(No retired or security advisory packages found|Found retired packages|Found packages with security advisories)'; then
        echo "⚠️  WARNING ⚠️  mix hex.audit gave no report, so retired releases of the pinned packages could not be checked."
        echo "    The build continues; mix deps.get still verifies every pinned checksum."
        return 0
    fi
    retired=$(printf '%s\n' "$audit" | awk '/^Retired:/ { f = 1; next } f && /^$/ { exit } f')
    found=0
    blocked=0
    for name in $names; do
        line=$(printf '%s\n' "$retired" | grep -E "^  $name " || true)
        [ -n "$line" ] || continue
        found=1
        version=$(printf '%s\n' "$line" | awk '{ print $2 }')
        reason=$(printf '%s\n' "$line" | sed -n 's/^[^(]*- (\([^)]*\)).*/\1/p')
        message=$(printf '%s\n' "$line" | sed 's/^[^)]*) *//')
        case "$reason" in
            deprecated|renamed|other)
                echo "⚠️  WARNING ⚠️  Hex has retired the pinned $name $version (reason: $reason): $message"
                echo "    The build continues. Decide whether to re-pin; see docs/KNOWN_ISSUES.md." ;;
            security|invalid)
                echo "❌ Hex has retired the pinned $name $version (reason: $reason): $message"
                blocked=1 ;;
            *)
                echo "❌ Hex has retired the pinned $name $version with a reason this script does not recognise ('$reason'): $message"
                blocked=1 ;;
        esac
    done
    if [ "$blocked" = "1" ]; then
        echo "   A pinned release retired as security or invalid, or for an unrecognised reason, fails the build." >&2
        [ "$mode" = "report" ] || exit 1
    fi
    if [ "$mode" = "report" ] && [ "$found" = "0" ]; then
        echo "   none of the pinned packages is retired"
    fi
}

if [ "${1:-}" = "report" ]; then
    check_retired report
    exit 0
fi

cp mix.lock /tmp/mix.lock.upstream

while IFS= read -r pin; do
    name=$(printf '%s\n' "$pin" | cut -d'"' -f2)
    count=$(grep -c "^  \"$name\": {:hex, :$name, " mix.lock || true)
    [ "$count" = "1" ] || fail "upstream's mix.lock has $count entries for $name (expected 1): its lock format or package set changed; review the pins in build-images.sh"
done < /tmp/blockscout-lock-pins.txt

awk 'NR == FNR { pin[$1] = $0; next } ($1 in pin) && /^  "[^"]+": \{:hex, / { print pin[$1]; next } { print }' \
    /tmp/blockscout-lock-pins.txt mix.lock > mix.lock.pinned
mv mix.lock.pinned mix.lock

mix deps.get

while IFS= read -r pin; do
    name=$(printf '%s\n' "$pin" | cut -d'"' -f2)
    [ "$(grep -cxF -- "$pin" mix.lock)" = "1" ] || fail "after mix deps.get the lock no longer holds the pinned entry for $name; review the pins in build-images.sh"
done < /tmp/blockscout-lock-pins.txt

expected=$(cut -d'"' -f2 /tmp/blockscout-lock-pins.txt | sort -u | tr '\n' ' ' | sed 's/ $//')
changed=$(diff -u /tmp/mix.lock.upstream mix.lock | grep '^[-+] ' | cut -d'"' -f2 | sort -u | tr '\n' ' ' | sed 's/ $//')
[ "$changed" = "$expected" ] || fail "the lock changed for [$changed], expected exactly [$expected]; review the pins in build-images.sh"

check_retired build
echo "✅ The pinned mix.lock entries are in place and verified"
PINSCRIPT

BACKEND_PIN_COPY='COPY blockscout-lock-pins.txt blockscout-pin-lock.sh /tmp/' BACKEND_PIN_RUN='RUN sh /tmp/blockscout-pin-lock.sh' BACKEND_HEX_LINE="$backend_hex_line" awk '
    { print }
    $0 == ENVIRON["BACKEND_HEX_LINE"] { print ENVIRON["BACKEND_PIN_COPY"]; print ENVIRON["BACKEND_PIN_RUN"] }
' "$backend_dockerfile" > "$backend_dockerfile.patched"
mv "$backend_dockerfile.patched" "$backend_dockerfile"
echo "🔧 Pinning the backend lock entries (${backend_pinned_names}) in the deps stage"

docker build \
    --platform "$platform" \
    -f "$backend_tmp/docker/Dockerfile" \
    -t "$backend_image" \
    --build-arg BLOCKSCOUT_VERSION="$backend_tag" \
    --build-arg RELEASE_VERSION="$backend_release_version" \
    "$backend_tmp"

# List the advisories that remain in the resolved backend lock, and the newer
# releases of the pinned packages. This is informational only: it reuses the
# cached deps stage, needs network access to fetch Hex's data, and never fails
# the build.
echo "🔎 Remaining Hex advisories in the backend lock (informational)"
if backend_deps_image=$(docker build -q --platform "$platform" --target builder-deps -f "$backend_tmp/docker/Dockerfile" "$backend_tmp"); then
    docker run --rm "$backend_deps_image" mix hex.audit || echo "ℹ️  Advisories were reported above, or the audit could not run; the build continues"
    echo "🔎 Newer Hex releases than the pinned backend set (informational; pins only move when edited here)"
    echo "   Dependency  Environments  Pinned  Latest  Status"
    docker run --rm "$backend_deps_image" sh -c "mix hex.outdated --all 2>&1 | grep -E '^($(printf '%s' "$backend_pinned_names" | tr ' ' '|')) ' | sed 's/^/   /'" || true
    echo "🔎 Retired releases among the pinned backend packages (informational; repeats the build-time check)"
    docker run --rm "$backend_deps_image" sh /tmp/blockscout-pin-lock.sh report || true
    docker rmi "$backend_deps_image" >/dev/null 2>&1 || true
else
    echo "ℹ️  Could not build the deps stage for the advisory listing; skipping"
fi

echo "🔧 Building Blockscout frontend ($frontend_tag)"

git clone --depth 1 --branch "$frontend_tag" https://github.com/blockscout/frontend.git "$frontend_tmp"
frontend_sha=$(git -C "$frontend_tmp" rev-parse HEAD)

# The frontend tag's pnpm-lock.yaml decides the Next.js version, and the Docker
# build installs from it with `pnpm install --frozen-lockfile`, so nothing in
# the frontend build resolves a dependency version at build time. v2.12.1 locked
# a Next.js with published advisories and this script used to add a newer one on
# top; v2.13.0 and later lock 16.4.3 themselves. A tag whose lock holds a Next.js
# older than the minimum below fails the build here instead of shipping it.
# Raise the minimum when a Next.js advisory is fixed in a newer release. See
# docs/KNOWN_ISSUES.md.
frontend_next_minimum="16.4.3"
frontend_install_line="RUN pnpm install --frozen-lockfile"
frontend_dockerfile="$frontend_tmp/Dockerfile"
# Upstream's Node base (24.21.0) still ships the distrusted eMudhra root in its
# built-in list; 24.22.1 and later removed it. Move every stage to a newer
# Node 24 Alpine image, pinned by tag and multi-arch index digest like the
# other bases (see the backend base above for how to bump).
# See docs/KNOWN_ISSUES.md.
frontend_node_from="node:24.21.0-alpine"
frontend_node_to="node:24.24.0-alpine@sha256:0b019592717d952c939500c73f855a8441f7b6d0b9ad4b4cdcaf086c7de477c4"

if [[ "$(grep -cxF "$frontend_install_line" "$frontend_dockerfile")" != "1" ]]; then
    echo "❌ Expected exactly one '$frontend_install_line' line in the upstream frontend Dockerfile ($frontend_tag); review the frozen install check in $(basename "$0")"
    exit 1
fi

if [[ "$(grep -cF -- "$frontend_node_from" "$frontend_dockerfile")" != "2" ]]; then
    echo "❌ Expected exactly two '$frontend_node_from' stages in the upstream frontend Dockerfile ($frontend_tag); review the Node base in $(basename "$0")"
    exit 1
fi

frontend_next_locked="$(sed -nE 's/^  next@([0-9]+\.[0-9]+\.[0-9]+):$/\1/p' "$frontend_tmp/pnpm-lock.yaml")"
if [[ -z "$frontend_next_locked" ]]; then
    echo "❌ Found no 'next@<version>' entry in the upstream frontend lockfile ($frontend_tag); review the Next.js check in $(basename "$0")"
    exit 1
fi
for locked_version in $frontend_next_locked; do
    if [[ "$(printf '%s\n%s\n' "$frontend_next_minimum" "$locked_version" | sort -V | head -n1)" != "$frontend_next_minimum" ]]; then
        echo "❌ The upstream frontend lockfile ($frontend_tag) locks Next.js $locked_version, below the required $frontend_next_minimum (published advisories); pin a newer frontend tag or add a step that installs a fixed Next.js, then review $(basename "$0")"
        exit 1
    fi
done
echo "🔧 The frontend lockfile locks Next.js ${frontend_next_locked//$'\n'/, } (minimum $frontend_next_minimum); the install is frozen"

sed "s|$frontend_node_from|$frontend_node_to|g" "$frontend_dockerfile" > "$frontend_dockerfile.patched"
mv "$frontend_dockerfile.patched" "$frontend_dockerfile"
echo "🔧 Moved the frontend stages to $frontend_node_to"

docker build \
    --platform "$platform" \
    -f "$frontend_tmp/Dockerfile" \
    -t "$frontend_image" \
    --build-arg GIT_TAG="$frontend_tag" \
    --build-arg GIT_COMMIT_SHA="$frontend_sha" \
    "$frontend_tmp"

ensureKindRegistry

pushBlockscoutSourceImage "$frontend_image"
pushBlockscoutSourceImage "$backend_image"

echo "✅ Blockscout images built and pushed to local registry."
