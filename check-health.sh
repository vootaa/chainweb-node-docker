#!/usr/bin/env bash
set -euo pipefail

# ############################################################################ #
# VOOTAA TARGET RESOLUTION
#
# Supported targets: mono | triad | icosa | mono-dev | triad-dev | icosa-dev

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

export CHAINWEB_SERVICE_PORT="${CHAINWEB_SERVICE_PORT:-1848}"

# Service API health-check (HTTP, no TLS required)
HEALTH_URL="http://localhost:${CHAINWEB_SERVICE_PORT}/health-check"
CUT_URL="http://localhost:${CHAINWEB_SERVICE_PORT}/chainweb/0.0/${VOOTAA_NETWORK}/cut"

echo "[vootaa] health-check target=${VOOTAA_DEVNET_TARGET} network=${VOOTAA_NETWORK}"
echo "[vootaa] health-url=${HEALTH_URL}"

curl -fsL "${HEALTH_URL}" || exit 1
curl -fsL "${CUT_URL}" || exit 1

