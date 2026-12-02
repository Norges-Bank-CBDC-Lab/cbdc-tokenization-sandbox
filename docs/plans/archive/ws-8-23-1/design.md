# ws 8.23.1 — Design

**Status:** Approved (2026-12-02)
**Created:** 2026-12-02
**Intent:** [`intent.md`](intent.md)

## Decision Summary

Raise the existing root override from 8.21.0 to 8.23.1, the newest 8.x. `ethers` 6.17.0 is the
newest release and declares `ws` as the exact version 8.21.0, so only an override can move it; the
override already exists for that reason. `ethers` 6.14.2 to 6.16.0 pinned 8.17.1, so a newer `ethers`
does not move the pin to a patched version.

## Evidence

| Finding | Evidence | Consequence |
|---|---|---|
| **Verified.** `ws` 8.23.1 declares no dependencies, the same optional peers as 8.21.0, and the same engines | `npm view` | No package is added |
| **Verified.** 8.22.0 to 8.23.1 add the `protocols` and `maxPendingAutoPongs` options and bug fixes (the Ping-flood fix, IPC path, URL userinfo, header validation); nothing is removed | upstream release notes | No API break for `ethers`, which uses only the `WebSocket` export |
| **Verified.** First-party code never imports `ws` or opens a WebSocket | repository search | The package is loaded only through `ethers`, which requires it when imported |
| **Verified.** The lockfile entry changes in `version`, `resolved` and `integrity` only | scratch resolve as donor | One entry |

## Lockfile Method

npm does not re-apply a changed override to an existing lockfile, so a scratch copy was resolved from
scratch and only the `ws` entry was copied, after comparing its integrity value with the registry.

## Running Check

The package is a runtime dependency, so the NB Bond API was rebuilt and rolled in the local sandbox.
Besides the read endpoints and ingestion, a short script inside the pod uses `ethers`' WebSocket
provider against Besu's in-cluster WebSocket port, which exercises the `ws` client for real.

## Rejected Alternatives

- **Wait for a new `ethers`.** The newest release still pins 8.21.0.
- **Bump with the dev-tooling advisories.** A runtime package needs the running check.
