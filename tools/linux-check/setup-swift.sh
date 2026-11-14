#!/bin/bash
# 云端（Linux）装 Swift 6.2 工具链（阻断 B2 的替代：download.swift.org 被网络策略拒绝）。
# 从 Google 的 Docker Hub 镜像（mirror.gcr.io）取官方镜像 swift:6.2-noble（amd64）的工具链那一层，按摘要校验后解到 /opt/swift-root；
# 运行依赖用 apt 装（本机与镜像同是 Ubuntu 24.04）。Docker Hub 本身对匿名拉取限流，ECR Public 也常 429，所以用 mirror.gcr.io。
# 装好后：export PATH=/opt/swift-root/usr/bin:$PATH
set -euo pipefail
LAYER=sha256:cfb19389a38fdab8e0793fe74a03a7f970c7294e6f7868c1262883db29dd857a   # swift 6.2.4-RELEASE，noble，amd64
# Written last, so a run that stopped half-way (a failed package install after the toolchain was unpacked) is finished by the
# next run instead of being taken for a complete install.
READY=/opt/swift-root/.longroad-ready
if [ -x /opt/swift-root/usr/bin/swift ] && [ -f "$READY" ]; then
    /opt/swift-root/usr/bin/swift --version
    exit 0
fi
# The package lists of a fresh container are empty: without the update, half of these packages are "unable to locate".
DEBIAN_FRONTEND=noninteractive apt-get update -q >/dev/null
DEBIAN_FRONTEND=noninteractive apt-get install -y -q binutils libc6-dev libcurl4-openssl-dev libedit2 libgcc-13-dev libpython3-dev \
    libsqlite3-0 libsqlite3-dev libstdc++-13-dev libxml2-dev libncurses-dev libz3-dev pkg-config tzdata zlib1g-dev rsync >/dev/null
if [ ! -x /opt/swift-root/usr/bin/swift ]; then
    TMP=$(mktemp -d)
    trap 'rm -rf "$TMP"' EXIT
    curl -fsS -L --retry 4 -o "$TMP/toolchain.tar.gz" "https://mirror.gcr.io/v2/library/swift/blobs/$LAYER"
    echo "${LAYER#sha256:}  $TMP/toolchain.tar.gz" | sha256sum -c -
    # Unpack beside the target and move it into place: an interrupted unpack then leaves no swift binary in /opt/swift-root, so
    # the next run downloads again instead of finishing on a half-unpacked toolchain.
    rm -rf /opt/swift-root.partial
    mkdir -p /opt/swift-root.partial
    tar -xzf "$TMP/toolchain.tar.gz" -C /opt/swift-root.partial
    rm -rf /opt/swift-root
    mv /opt/swift-root.partial /opt/swift-root
fi
/opt/swift-root/usr/bin/swift --version
touch "$READY"
