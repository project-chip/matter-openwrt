#!/bin/bash

# Copyright (c) 2026 Project CHIP Authors
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
# http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

# Builds matter-netman from a local connectedhomeip checkout and installs it into
# a minimal OpenWrt rootfs for the SDK's target, producing a rootfs tarball that
# can be run in a chroot. This is meant for CI and local testing only: the
# package's patches/ are not applied when building from a local source dir.
#
# Runs inside an OpenWrt SDK container (cwd = SDK top directory), as the SDK user.
#
# Usage: netman-ci-rootfs.sh [--feed DIR] [--out FILE] [--no-jobserver] CHIP_DIR
#
# --no-jobserver builds dependencies serially and only parallelizes ninja. This is
# needed under Rosetta for Linux, which breaks GNU make 4.3's jobserver.
set -euo pipefail

# matter-netman, and what the integration tests and their fixtures use.
# The rootfs contains these and their dependencies. Packages from the SDK need an @local
# pin (see netman-ci-rootfs.mk). matter-netman-mbedtls needs the SDK's libmbedtls, built
# with MBEDTLS_CCM_C; without the pin apk installs any newer release package instead.
packages="matter-netman-mbedtls@local libmbedtls@local base-files ubusd ucode ucode-mod-fs ucode-mod-ubus ucode-mod-uloop"

feed="$(cd "$(dirname "$0")/../../.." && pwd)"
out="$PWD/netman-ci-rootfs.tar.gz"
no_jobserver=
while [[ $# -gt 0 ]]; do
    case "$1" in
        --feed) feed="$(cd "$2" && pwd)"; shift 2 ;;
        --out) out="$2"; shift 2 ;;
        --no-jobserver) no_jobserver=1; shift ;;
        -*) echo "unknown option $1" >&2; exit 2 ;;
        *) break ;;
    esac
done
[[ $# -eq 1 ]] || { echo "usage: $0 [--feed DIR] [--out FILE] [--no-jobserver] CHIP_DIR" >&2; exit 2; }
chip="$(cd "$1" && pwd)"
sdk="$PWD"

group() { echo "::group::$*"; }
endgroup() { echo "::endgroup::"; }

group "Configure Feeds"
# A prewarmed SDK image already has the base and packages feeds.
update=matter
if [[ ! -f feeds.conf ]]; then
    grep -w 'base\|packages' feeds.conf.default | sed -e 's|git.openwrt.org/[^/]*|github.com/openwrt|' >feeds.conf
    update=-a
fi
sed -i '/^src-link matter /d' feeds.conf
echo "src-link matter $feed" >>feeds.conf
./scripts/feeds update $update
./scripts/feeds install -p matter matter-netman
endgroup

group "Configure Build"
cat >.config <<EOF
CONFIG_ALL=n
CONFIG_AUTOREMOVE=n
CONFIG_AUTOREBUILD=n
CONFIG_BUILD_LOG=y
CONFIG_PACKAGE_matter-netman-mbedtls=m
EOF
make defconfig
endgroup

group "Checkout Submodules"
git config --global --add safe.directory '*'
submodules=$(make -s -C package/feeds/matter/matter-netman TOPDIR="$sdk" val.PKG_SOURCE_SUBMODULES)
echo "$submodules"
# shellcheck disable=SC2086
git -C "$chip" submodule update --init --depth 1 -- $submodules
endgroup

group "Build"
if [[ -n "$no_jobserver" ]]; then
    make -j1 package/matter-netman/compile MATTER_NETMAN_SOURCE_DIR="$chip" \
        NINJA="$sdk/staging_dir/host/bin/ninja -j $(nproc)"
else
    make -j "$(nproc)" package/matter-netman/compile MATTER_NETMAN_SOURCE_DIR="$chip"
fi
make package/index
endgroup

group "Create Root FS"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
make -f "$(dirname "$0")/netman-ci-rootfs.mk" TOPDIR="$sdk" ROOTFS="$work/rootfs" PACKAGES="$packages" rootfs
tar -C "$work/rootfs" --numeric-owner --owner=0 --group=0 -czf "$out" .
endgroup
echo "Wrote $out"
