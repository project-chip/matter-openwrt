# netman-ci-rootfs

Builds `matter-netman` from a connectedhomeip checkout and installs it into a
minimal OpenWrt rootfs for the target, with what the tests use. The result is a
rootfs tarball that connectedhomeip CI unpacks to run the OpenWrt build of
`matter-network-manager-app` in a chroot, for the tests in
`examples/network-manager-app/linux/tests`.

```yaml
- uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1
  with:
    path: connectedhomeip
- uses: project-chip/matter-openwrt/.github/actions/netman-ci-rootfs@main
  id: rootfs
  with:
    chip-path: connectedhomeip
- run: tar -tzf ${{ steps.rootfs.outputs.rootfs }} ./usr/sbin/matter-network-manager-app
```

The build uses the `matter-openwrt-build` image for `openwrt-target`, so an
image for that target has to be published first. Building from a checkout
doesn't apply the package's `patches/`. Packages the SDK hasn't built come from
the release's repositories on downloads.openwrt.org.

`netman-ci-rootfs.sh` can also be run directly in a `matter-openwrt-build`
container, see its header comment.
