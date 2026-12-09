# Versions

> Generated for platform release **v2026.12.11** (2026-12-09T07:20:36Z) -- do not edit
> by hand. Machine-readable copy: [`versions.yaml`](versions.yaml)
> (schema: [`schemas/versions.schema.json`](schemas/versions.schema.json)).

Everything below was verified together as one combination. Upgrade the
platform as a unit: pick a platform release, never mix component versions
across releases. What changed between releases: [`CHANGELOG.md`](CHANGELOG.md).

## Component matrix

| Component | Image | Architectures | Notes |
|---|---|---|---|
| `teable` | `ghcr.io/teableio/teable:release.2026-12-08T14-03-22Z.4257` | amd64, arm64 | Stable channel (:latest) resolved to its release tag at generation time |
| `teable-sandbox-agent` | `ghcr.io/teableio/teable-sandbox-agent` | - | Prefix only, no tag: at runtime the app pulls `<prefix>:<its own release tag>`, so sandbox hosts need registry access |
| `teable-app-runtime` | `ghcr.io/teableio/teable-app-runtime:20261102T033513Z` | amd64, arm64 |  |
| `teable-infra-service` | `ghcr.io/teableio/teable-infra-service:20261208T083403Z` | amd64, arm64 |  |
| `opensandbox-server` | `ghcr.io/teableio/opensandbox-server:v1.3.0-teable.2` | amd64, arm64 | Sandbox engine 1.3.0, Teable build of upstream 1.3.0 with patches upstream does not include yet. Needs Teable at or above the minimum supported release (see Teable app compatibility) |
| `opensandbox-ingress` | `ghcr.io/teableio/opensandbox-ingress:v1.3.0-teable.2` | amd64, arm64 | Upstream 1.3.0 code, built from the same commit and tag as the server. |
| `opensandbox-controller` | `ghcr.io/teableio/opensandbox-controller:v1.3.0` | amd64, arm64 | Upstream 1.3.0 image, mirrored unchanged. Uses the sandbox CRDs and cluster RBAC shipped since v2026.11.32. |
| `opensandbox-image-committer` | `ghcr.io/teableio/opensandbox-image-committer:v0.1.0` | amd64, arm64 | Also used as the hold container of the app-triggered agent-image preheat DaemonSet (created by infra-service at runtime). |
| `opensandbox-execd` | `ghcr.io/teableio/opensandbox-execd:v1.3.0-teable.2` | amd64, arm64 | Upstream 1.3.0 code built from the server's commit and tag, injected by the server into every sandbox. Includes the credential handling an unprivileged sandbox needs |
| `opensandbox-egress` | `ghcr.io/teableio/opensandbox-egress:v1.3.0` | amd64, arm64 | Upstream 1.3.0 image, mirrored unchanged. Per-sandbox egress sidecar, started by the server on demand. |
| `postgres` | `postgres:15.4` | amd64, arm64 |  |
| `redis` | `redis:7.2.4` | amd64, arm64 |  |
| `minio` | `ghcr.io/teableio/minio:RELEASE.2025-04-22T22-12-26Z` | amd64, arm64 | Hosted under ghcr.io/teableio (upstream withdrew its Docker Hub images), same digest as the upstream build |
| `minio-mc` | `ghcr.io/teableio/minio-mc:RELEASE.2025-04-16T18-13-26Z` | amd64, arm64 | Bucket-provisioning sidecar for MinIO |
| `caddy` | `caddy:2.9.1` | amd64, arm64 | Docker entry proxy (official image): used as-is by local mode and by server mode with your own certificate (TLS_MODE=static, CADDY_STATIC_IMAGE in .env) |

Digests for every reference are in [`versions.yaml`](versions.yaml).

## Channels and pinning

- **Teable app**: `:latest` is the stable channel and resolved to the release
  tag above at release time; `:beta` is the rolling channel. Docker
  deployments default to `:latest` and just work; for production, pin with
  `docker/all-in-one/pin-image.sh` (Kubernetes: paste the resolved tag into
  your values).
- **Sandbox engine components** (server, ingress, controller,
  image-committer, execd, egress) ship pinned everywhere at exactly the
  versions above.
- **Infra Service and the app runtime base** are pinned by the Helm chart;
  the Docker path follows `:latest` (their stable channel), which resolved
  to the versions above at release time.
- **PostgreSQL / Redis / MinIO** ship pinned in the Docker defaults, the
  Helm chart and the Kubernetes values example. MinIO is hosted under
  `ghcr.io/teableio/` (upstream withdrew its Docker Hub images) and mirrored
  like every first-party image.

## China mirror

Replace `ghcr.io/teableio/` with `registry.cn-shenzhen.aliyuncs.com/teable/` -- every
first-party image is mirrored there with identical tags. Details and offline
/ private-registry workflows: [`images/README.md`](images/README.md).

## Teable app compatibility

| | Release tag |
|---|---|
| Minimum supported | `release.2026-12-03T16-02-08Z.4158` |
| Verified against | `release.2026-12-08T14-03-22Z.4257` |

The sandbox engine pinned here (1.3.0) needs this app release or later: older apps configured without a sandbox disk limit send a `0Gi` disk request that it rejects, and older apps read a sandbox diagnostics route it no longer serves, so they notice a dead sandbox only after a delay. Upgrade the app first (its data is untouched by app image upgrades).

## Upgrading to this release

This release is **hot-swappable from the platform release immediately
before it**: coming from that release, updated images are the whole
upgrade -- no data migration required. Coming from an older release, first
check [Upgrading across releases](#upgrading-across-releases) below.
Upgrade from this repository **checked out at the release tag** (sidecar
pins are embedded in the compose/chart sources, not only in image
references):

- **Docker**: re-run `./apply.sh <mode> [--with-app]` (it re-renders the
  engine config, whose sandbox sidecar pins change between releases), then
  `docker compose pull && docker compose up -d`.
- **Kubernetes**: `helm upgrade` with the chart from this checkout, applying
  `helm/examples/images.values.yaml` (see its header).

### Upgrading across releases

Every migration this release line has ever required, oldest first:

| Introduced in | Migration | Irreversible | Guide | Summary |
|---|---|---|---|---|
| `v2026.12.6` | `infra-0001` | no | [migration/2026-12-ingress-to-gateway-api.md](migration/2026-12-ingress-to-gateway-api.md) | Helm installs choose their entry before upgrading - keep Ingress (global.entry.mode=ingress) or move to the Gateway API entry. |

Find your current platform release in the first column: every migration in
a row **newer than it** is still pending for your install. Run the pending
ones oldest-first, then upgrade the images. Machine-readable copy:
`migrationCatalog` in [`versions.yaml`](versions.yaml) -- pending = entries
with `introducedIn` newer than your current release (`doctor.sh --from
<your-release>` computes exactly this).

## What "verified" means

- **Docker all-in-one** (2026-07-15): clean-machine install, full
  journey -- app, sandbox build, app deployment, preview, and the three
  storage planes.
- **Kubernetes (Helm)** (2026-07-15): bare `helm install` with
  only `global.baseDomain` set, full stack up, sandbox create/preview/delete
  loop, plus a backup/restore drill (2026-07-14).
