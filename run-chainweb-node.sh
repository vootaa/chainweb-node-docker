#!/usr/bin/env bash
set -euo pipefail

# ############################################################################ #
# VOOTAA TARGET RESOLUTION
#
# Supported targets: mono | triad | icosa | mono-dev | triad-dev | icosa-dev
# *-dev targets map to the same base network config but add --disable-pow.

VOOTAA_DEVNET_TARGET="${VOOTAA_DEVNET_TARGET:-mono-dev}"

case "${VOOTAA_DEVNET_TARGET}" in
  mono|mono-dev)     VOOTAA_NETWORK="mono"  ;;
  triad|triad-dev)   VOOTAA_NETWORK="triad" ;;
  icosa|icosa-dev)   VOOTAA_NETWORK="icosa" ;;
  *)
    echo "[vootaa][error] Unsupported target: ${VOOTAA_DEVNET_TARGET}." >&2
    echo "[vootaa][hint] Use mono|triad|icosa or *-dev variants." >&2
    exit 2
    ;;
esac

# Detect dev tier (add --disable-pow for *-dev targets)
case "${VOOTAA_DEVNET_TARGET}" in
  *-dev) VOOTAA_DEV_MODE="1" ;;
  *)     VOOTAA_DEV_MODE="0" ;;
esac

# ############################################################################ #
# PARAMETERS

export CHAINWEB_P2P_PORT="${CHAINWEB_P2P_PORT:-1789}"
export CHAINWEB_SERVICE_PORT="${CHAINWEB_SERVICE_PORT:-1848}"
export LOGLEVEL="${LOGLEVEL:-warn}"
export MINER_KEY="${MINER_KEY:-}"
export MINER_ACCOUNT="${MINER_ACCOUNT:-${MINER_KEY}}"
export SKIP_REACHABILITY_CHECK="${SKIP_REACHABILITY_CHECK:-0}"

if [[ -z "${CHAINWEB_P2P_HOST:-}" ]]; then
    CHAINWEB_P2P_HOST="0.0.0.0"
fi
export CHAINWEB_P2P_HOST

# ############################################################################ #
# Dry-run mode (resolve and print config, then exit 0)
if [[ "${1:-}" == "--dry-run" ]]; then
    echo "[vootaa] target=${VOOTAA_DEVNET_TARGET} network=${VOOTAA_NETWORK} dev-mode=${VOOTAA_DEV_MODE}"
    echo "[vootaa] config=chainweb.${VOOTAA_NETWORK}.yaml"
    echo "[vootaa] p2p-port=${CHAINWEB_P2P_PORT} service-port=${CHAINWEB_SERVICE_PORT}"
    exit 0
fi

# ############################################################################ #
# Check ulimit

UL=$(ulimit -n -S)
if [[ "${UL}" -lt 65536 ]]; then
    echo "[vootaa][error] Open file descriptor limit is ${UL}, minimum 65536 required." >&2
    echo "Try starting the container with '--ulimit \"nofile=65536:65536\"'" >&2
    exit 1
fi

# ############################################################################ #
# Create chainweb database directory
#
# The database location is configured in chainweb.<network>.yaml

DBDIR="/data/chainweb-db"
mkdir -p "${DBDIR}/0"

# ############################################################################ #
# Configure Miner

if [[ -z "${MINER_KEY}" ]]; then
MINER_CONFIG="
chainweb:
  mining:
    coordination:
      enabled: ${MINING_ENABLED:-false}
"
else
MINER_CONFIG="
chainweb:
  mining:
    coordination:
      enabled: true
      miners:
        - account: ${MINER_ACCOUNT}
          public-keys: [ ${MINER_KEY} ]
          predicate: keys-all
"
fi

# ############################################################################ #
# Build extra flags for dev mode

EXTRA_FLAGS=()
if [[ "${VOOTAA_DEV_MODE}" == "1" ]]; then
    EXTRA_FLAGS+=(--disable-pow)
fi

# ############################################################################ #
# Run node

exec ./chainweb-node \
    --config-file="chainweb.${VOOTAA_NETWORK}.yaml" \
    --config-file <(echo "${MINER_CONFIG}") \
    --p2p-hostname="${CHAINWEB_P2P_HOST}" \
    --p2p-port="${CHAINWEB_P2P_PORT}" \
    --service-port="${CHAINWEB_SERVICE_PORT}" \
    --log-level="${LOGLEVEL}" \
    "${EXTRA_FLAGS[@]+"${EXTRA_FLAGS[@]}"}" \
    +RTS -N -t -A64M -H500M -RTS \
    "$@"

