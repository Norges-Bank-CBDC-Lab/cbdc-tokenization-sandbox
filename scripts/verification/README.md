# Verification Scripts

This folder contains repository-level verification helpers used during local
review and in CI.

These scripts are maintenance utilities for the repository itself. They are not
runtime sandbox tooling and are not intended to be consumed by external
integrators.

## Scripts In This Folder

- `check-third-party-licenses.py`: validates the curated direct-dependency
  license inventory in `THIRD_PARTY_LICENSES.md` against the current manifests
  and lockfile, requires exact-version npm pins, and rejects licenses outside
  the permissive allowlist unless they are listed as approved exceptions
- `check-public-repo-hygiene.py`: validates the guardrails around local-only
  example files and required `.gitignore` entries
- `check-markdown-links.py`: validates local links inside tracked Markdown
  files
- `check-node-version-consistency.py`: validates that the shared Node.js
  toolchain pin in `common/node-version.env` matches CI, Docker build inputs
  (the Node image must be `node:<version>@sha256:<digest>`), and direct
  `@types/node` manifests
- `check-besu-qbft-baseline.py`: validates Besu image pins, QBFT/Osaka genesis,
  split validator/archive topology, archive-only consumers, Foundry/OZ versions,
  and (when built) genesis `GlobalRegistry` bytecode
- `check-image-pins.py`: validates that every third-party image is pinned as
  `<repo>:<tag>@sha256:<multi-arch index digest>` (`common/images.yaml`, the
  kind node image, the Blockscout build bases, every Dockerfile base), that
  each file repeating a reference from `common/images.yaml` carries the same
  value, and names the file when it does not. Offline; the two Blockscout
  source-built refs are release tags and stay tag-only. It also requires the
  NGINX Gateway Fabric image tags, the version label on the gateway NodePort
  Service and the shell fallback to equal the chart version in
  `common/versions.yaml`
- `report-image-pin-updates.py`: non-blocking staleness report for those pins.
  It lists pins whose tag now resolves to a different digest (`MOVED`) and newer
  tags in the same line (`NEWER`), and always exits 0. Needs the network; a
  weekly workflow (`image-pin-report.yml`) runs it and writes the job summary,
  because Dependabot cannot read these files
- `check-image-hash-inputs.sh`: guards the content-hash cache keys for the
  repo-owned images (`nb-ui`, `nb-bond-api`, `bens-microservice`) — asserts each
  `*BundleHash` is sensitive to files inside its hashed input set and insensitive
  to files outside it, so a source file silently dropping out of a hash list
  cannot ship a stale image. It also asserts each hash reacts to its stage base
  image refs (Node for `nb-ui` and `nb-bond-api`, nginx for `nb-ui`, python for
  `bens-microservice`), so a base-image pin bump rebuilds the image. Pure and
  offline (no Docker, cluster, or network; edits only a throwaway copy of
  `common/images.yaml`; tracked files are never modified)

## Typical Usage

Run these from the repository root:

```console
python3 scripts/verification/check-third-party-licenses.py
python3 scripts/verification/check-public-repo-hygiene.py
python3 scripts/verification/check-markdown-links.py
python3 scripts/verification/check-node-version-consistency.py
python3 scripts/verification/check-besu-qbft-baseline.py
python3 scripts/verification/check-image-pins.py
bash scripts/verification/check-image-hash-inputs.sh
python3 scripts/verification/report-image-pin-updates.py   # report only, needs network
```
