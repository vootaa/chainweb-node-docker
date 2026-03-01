# syntax=docker/dockerfile:1

# Vootaa chainweb-node packaging image.
#
# Prerequisites (run once from Code/chainweb-node):
#   docker buildx build --target=chainweb-node -t vootaa/chainweb-node:local .
#
# Then build this image from Code/chainweb-node-docker:
#   docker buildx build -t vootaa/chainweb-node-docker:local .
#
# Or, with an explicit base image:
#   docker buildx build \
#     --build-arg CHAINWEB_NODE_IMAGE=vootaa/chainweb-node:local \
#     -t vootaa/chainweb-node-docker:local .

# --- Base: the compiled chainweb-node image (built from Code/chainweb-node) ---
ARG CHAINWEB_NODE_IMAGE=vootaa/chainweb-node:local
FROM ${CHAINWEB_NODE_IMAGE}

WORKDIR /chainweb

# Install scripts and Vootaa three-network configs
COPY run-chainweb-node.sh .
COPY initialize-db.sh .
COPY chainweb.mono.yaml .
COPY chainweb.triad.yaml .
COPY chainweb.icosa.yaml .
COPY check-health.sh .
RUN chmod 755 run-chainweb-node.sh initialize-db.sh check-health.sh

# Create Database directories
RUN mkdir -p /data/chainweb-db \
    && mkdir -p /root/.local/share/chainweb-node/mono/ \
    && mkdir -p /root/.local/share/chainweb-node/triad/ \
    && mkdir -p /root/.local/share/chainweb-node/icosa/

# Command
STOPSIGNAL SIGTERM
HEALTHCHECK --start-period=5m --interval=1m --retries=5 --timeout=10s CMD ./check-health.sh

CMD ./run-chainweb-node.sh

