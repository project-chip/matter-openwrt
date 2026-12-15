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

# Installs PACKAGES into a new rootfs in ROOTFS, using the SDK's rootfs.mk the way a
# buildroot image build does. Run in the SDK top directory, after make package/index:
#
#   make -f netman-ci-rootfs.mk TOPDIR="$PWD" ROOTFS=DIR PACKAGES="..." rootfs

include $(TOPDIR)/rules.mk
include $(INCLUDE_DIR)/version.mk
include $(INCLUDE_DIR)/feeds.mk
include $(INCLUDE_DIR)/rootfs.mk

# The SDK's packages are in the local repositories, tagged @local. apk only installs a
# package from there if PACKAGES pins it (e.g. libmbedtls@local), and otherwise takes the
# newest version from any untagged repository, i.e. the release.
LOCAL_REPOSITORIES := $(foreach dir,$(sort $(PACKAGE_SUBDIRS)),$(wildcard $(dir)/packages.adb))
RELEASE_REPOSITORIES := \
	$(VERSION_REPO)/targets/$(BOARD)/$(SUBTARGET)/packages/packages.adb \
	$(VERSION_REPO)/packages/$(ARCH_PACKAGES)/base/packages.adb

rootfs:
	rm -rf $(ROOTFS)
	{ printf '@local %s\n' $(LOCAL_REPOSITORIES); printf '%s\n' $(RELEASE_REPOSITORIES); } \
		>$(TMP_DIR)/netman-ci-rootfs.repositories
	$(call apk,$(ROOTFS)) add --initdb --no-cache --no-scripts --allow-untrusted \
		--arch $(ARCH_PACKAGES) --repositories-file $(TMP_DIR)/netman-ci-rootfs.repositories \
		$(PACKAGES)
	$(call prepare_rootfs,$(ROOTFS))

.PHONY: rootfs
