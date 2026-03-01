#!/usr/bin/env bash
set -euo pipefail

if [[ -z "${DBURL:-}" ]]; then
    echo "Please provide a database snapshot URL via '-e DBURL=<URL>'"
    exit 1
fi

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

DBDIR="/data/chainweb-db"

echo "[vootaa] Initializing database for network=${VOOTAA_NETWORK} from ${DBURL}"
mkdir -p "${DBDIR}/0"
curl "${DBURL}" | tar -xzC "${DBDIR}/0"

