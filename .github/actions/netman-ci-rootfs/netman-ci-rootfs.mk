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

# The local repositories come first, so that apk prefers packages the SDK rebuilt with a
# different configuration (e.g. libmbedtls with MBEDTLS_CCM_C) over the release's package
# of the same version. Everything else comes from the release.
REPOSITORIES := \
	$(foreach dir,$(sort $(PACKAGE_SUBDIRS)),$(wildcard $(dir)/packages.adb)) \
	$(VERSION_REPO)/targets/$(BOARD)/$(SUBTARGET)/packages/packages.adb \
	$(VERSION_REPO)/packages/$(ARCH_PACKAGES)/base/packages.adb

rootfs:
	rm -rf $(ROOTFS)
	printf '%s\n' $(REPOSITORIES) >$(TMP_DIR)/netman-ci-rootfs.repositories
	$(call apk,$(ROOTFS)) add --initdb --no-cache --no-scripts --allow-untrusted \
		--arch $(ARCH_PACKAGES) --repositories-file $(TMP_DIR)/netman-ci-rootfs.repositories \
		$(PACKAGES)
	$(call prepare_rootfs,$(ROOTFS))

.PHONY: rootfs
