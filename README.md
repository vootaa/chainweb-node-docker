# chainweb-node-docker

This repository packages a compiled `chainweb-node` binary together with
Vootaa network configuration files and operational scripts into a single
runnable Docker image.

The image is a thin wrapper on top of the `chainweb-node` base image.
It adds network-specific YAML configuration, start/health-check scripts, and
a parameterised entry point driven by `VOOTAA_DEVNET_TARGET`.

---

## Repository Structure

```text
chainweb-node-docker/
├── Dockerfile                # Multi-stage image build (extends chainweb-node)
├── chainweb.mono.yaml        # Network config: mono  (1-chain)
├── chainweb.triad.yaml       # Network config: triad (3-chain)
├── chainweb.icosa.yaml       # Network config: icosa (20-chain)
├── run-chainweb-node.sh      # Container entry point
├── check-health.sh           # Health probe script
└── initialize-db.sh          # (Optional) Initialize database directory
```

---

## Build Prerequisites

All binaries are compiled locally from source. No pre-built external images
are used. The build pipeline is:

```text
Code/chainweb-node/    →  vootaa/chainweb-node:local        (step 1)
Code/chainweb-node-docker/ →  vootaa/chainweb-node-docker:local  (step 2)
```

### Step 1 — Build the chainweb-node base image

```sh
cd Code/chainweb-node
docker buildx build \
    --target=chainweb-node \
    -t vootaa/chainweb-node:local \
    .
```

This executes a full GHC/cabal build inside Docker (multi-stage). The
`chainweb-node` binary ends up in `/chainweb/chainweb-node` in the resulting
image. Build time is approximately 20–40 minutes on first run; subsequent
builds benefit from the cabal cache layer.

To skip the test suite and build faster:

```sh
docker buildx build \
    --target=chainweb-node \
    --build-arg SKIP_TESTS=1 \
    -t vootaa/chainweb-node:local \
    .
```

### Step 2 — Build the chainweb-node-docker image

```sh
cd Code/chainweb-node-docker
docker buildx build \
    --build-arg CHAINWEB_NODE_IMAGE=vootaa/chainweb-node:local \
    -t vootaa/chainweb-node-docker:local \
    .
```

The Dockerfile's `ARG CHAINWEB_NODE_IMAGE` defaults to
`vootaa/chainweb-node:local`, so the `--build-arg` is optional if the
default tag was used in step 1.

---

## Network Targets

`VOOTAA_DEVNET_TARGET` controls which network the node joins and whether PoW
validation is active.

| Target | Config File | Chains | PoW Validation |
| ------ | ----------- | ------ | -------------- |
| `mono` | `chainweb.mono.yaml` | 1 | enabled |
| `triad` | `chainweb.triad.yaml` | 3 | enabled |
| `icosa` | `chainweb.icosa.yaml` | 20 | enabled |
| `mono-dev` | `chainweb.mono.yaml` | 1 | **disabled** |
| `triad-dev` | `chainweb.triad.yaml` | 3 | **disabled** |
| `icosa-dev` | `chainweb.icosa.yaml` | 20 | **disabled** |

The `*-dev` variants use the same underlying configuration file as their
non-dev counterpart, but pass `--disable-pow` to the node process. They are
intended for local development and Pact contract testing where real PoW mining
is not required.

Any value outside the six targets above causes `run-chainweb-node.sh` to print
an error message and exit with code `2`.

---

## Running the Container

### Basic run — production network

```sh
docker run \
    --detach \
    --ulimit nofile=65536:65536 \
    --publish 1789:1789 \
    --publish 1848:1848 \
    --env VOOTAA_DEVNET_TARGET=mono \
    --mount type=volume,source=chainweb-db,target=/data/chainweb-db \
    vootaa/chainweb-node-docker:local
```

### Basic run — local development (PoW disabled)

```sh
docker run \
    --detach \
    --ulimit nofile=65536:65536 \
    --publish 1789:1789 \
    --publish 1848:1848 \
    --env VOOTAA_DEVNET_TARGET=mono-dev \
    --mount type=volume,source=chainweb-db-dev,target=/data/chainweb-db \
    vootaa/chainweb-node-docker:local
```

### With mining coordination enabled

```sh
docker run \
    --detach \
    --ulimit nofile=65536:65536 \
    --publish 1789:1789 \
    --publish 1848:1848 \
    --env VOOTAA_DEVNET_TARGET=mono-dev \
    --env MINER_KEY=<miner-public-key> \
    --env MINER_ACCOUNT=<miner-account-name> \
    --mount type=volume,source=chainweb-db-dev,target=/data/chainweb-db \
    vootaa/chainweb-node-docker:local
```

### Dry-run (resolve config without starting the node)

```sh
docker run --rm \
    --env VOOTAA_DEVNET_TARGET=triad-dev \
    vootaa/chainweb-node-docker:local \
    /chainweb/run-chainweb-node.sh --dry-run
```

Expected output:

```text
[vootaa] target=triad-dev network=triad dev-mode=1
[vootaa] config=chainweb.triad.yaml
[vootaa] p2p-port=1789 service-port=1848
```

---

## Environment Variables

| Variable | Default | Description |
| -------- | ------- | ----------- |
| `VOOTAA_DEVNET_TARGET` | `mono-dev` | Network target and tier (see table above) |
| `CHAINWEB_P2P_PORT` | `1789` | Port for P2P inter-node communication (HTTPS) |
| `CHAINWEB_SERVICE_PORT` | `1848` | Port for the service REST API (HTTP) |
| `CHAINWEB_P2P_HOST` | `0.0.0.0` | Bind address for the P2P interface |
| `LOGLEVEL` | `warn` | Log verbosity: `quiet` `error` `warn` `info` `debug` |
| `MINER_KEY` | *(empty)* | Miner public key; enables mining coordination when set |
| `MINER_ACCOUNT` | `$MINER_KEY` | Miner account name (falls back to public key) |
| `MINING_ENABLED` | `false` | Explicit mining enable flag (used when `MINER_KEY` is empty) |

---

## Network Configuration Files

Each YAML file under `/chainweb/` inside the container holds the static
network definition. Key fields per file:

| File | `chainwebVersion` | `maxPeerCount` | Log `clusterId` |
| ---- | ----------------- | -------------- | --------------- |
| `chainweb.mono.yaml` | `mono` | 100 | `vootaa-mono-node` |
| `chainweb.triad.yaml` | `triad` | 100 | `vootaa-triad-node` |
| `chainweb.icosa.yaml` | `icosa` | 1000 | `vootaa-icosa-node` |

The `chainwebVersion` string must match the version identifier registered in
the `chainweb-node` source. Do not introduce custom aliases.

---

## Scripts Reference

### `run-chainweb-node.sh`

Container entry point. Resolves `VOOTAA_DEVNET_TARGET`, selects the correct
config file, builds a miner config fragment in-memory, and executes
`chainweb-node`. Passes `--disable-pow` for `*-dev` targets.

```sh
# Overview of the exec invocation:
./chainweb-node \
    --config-file="chainweb.<network>.yaml" \    # static network config
    --config-file <(echo "$MINER_CONFIG") \      # runtime miner fragment
    --p2p-hostname="$CHAINWEB_P2P_HOST" \
    --p2p-port="$CHAINWEB_P2P_PORT" \
    --service-port="$CHAINWEB_SERVICE_PORT" \
    --log-level="$LOGLEVEL" \
    [--disable-pow]                              # *-dev targets only
    +RTS -N -t -A64M -H500M -RTS
```

### `check-health.sh`

Reads `VOOTAA_DEVNET_TARGET` and `CHAINWEB_SERVICE_PORT`, then performs two
HTTP probes on the service port:

1. `GET /health-check` — general node liveness
2. `GET /chainweb/0.0/<network>/cut` — confirms the network identity

Exits `0` on success, `1` on HTTP failure, `2` on unsupported target.

```sh
VOOTAA_DEVNET_TARGET=mono-dev \
CHAINWEB_SERVICE_PORT=1848 \
./check-health.sh
```

### `initialize-db.sh`

Downloads a database snapshot and extracts it into `/data/chainweb-db/0/`.
Requires the `DBURL` environment variable to be set to a URL that `curl`
can fetch (e.g. a pre-seeded tar.gz archive).

```sh
docker run --rm \
    --env VOOTAA_DEVNET_TARGET=mono \
    --env DBURL=http://storage.internal/snapshots/mono-latest.tar.gz \
    --mount type=volume,source=chainweb-db,target=/data/chainweb-db \
    vootaa/chainweb-node-docker:local \
    /chainweb/initialize-db.sh
```

---

## Service API Endpoints

The service API is served over plain HTTP on `CHAINWEB_SERVICE_PORT` (default
`1848`). Selected endpoints:

```text
GET /health-check
GET /info
GET /chainweb/0.0/<network>/cut
GET /chainweb/0.0/<network>/chain/<id>/header
GET /chainweb/0.0/<network>/chain/<id>/pact/api/v1/...
GET /chainweb/0.0/<network>/mining/work        (when mining enabled)
POST /chainweb/0.0/<network>/mining/solved     (when mining enabled)
```

`<network>` is one of `mono`, `triad`, `icosa` (matching the active target).

The P2P API is served over HTTPS on `CHAINWEB_P2P_PORT` (default `1789`) and
exposes only inter-node communication endpoints. It must be reachable from
peers for production operation; for local dev it is only accessed by the
mining client.

---

## Minimum System Requirements

| Resource | Minimum | Recommended |
| -------- | ------- | ----------- |
| CPU | 2 cores | 4+ cores |
| RAM | 4 GB | 8 GB |
| Storage | 50 GB SSD | 200 GB NVMe |
| Open file descriptors | 65 536 | 65 536 |

The container enforces a `ulimit -n` check at startup. If the host limit is
below `65536`, the node refuses to start.

---

## Validation Gate

```sh
# From the project root:
bash Scripts/devnet_acceptance_gate.sh
VOOTAA_GATE_RUN_SMOKE=1 bash Scripts/devnet_acceptance_gate.sh
```
