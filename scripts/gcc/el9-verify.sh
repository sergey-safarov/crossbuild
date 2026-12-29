#!/bin/bash
# Verify EL9 cross GCC/binutils RPMs for BUILD_ARCH -> TARGET_ARCH.
set -euo pipefail

# Run from the repository root so output paths stay relative.
cd "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

# file(1) architecture string expected in TARGET_ARCH binaries.
get_target_file() {
  case "$TARGET_ARCH" in
    x86_64) echo x86-64 ;;
    aarch64) echo aarch64 ;;
    ppc64le) echo PowerPC ;;
    s390x) echo 'S/390' ;;
    *) echo "unsupported TARGET_ARCH=$TARGET_ARCH" >&2; exit 1 ;;
  esac
}

# Dynamic linker path relative to the target EL9 sysroot.
get_target_linker() {
  case "$TARGET_ARCH" in
    x86_64) echo lib64/ld-linux-x86-64.so.2 ;;
    aarch64) echo lib/ld-linux-aarch64.so.1 ;;
    ppc64le) echo lib64/ld64.so.2 ;;
    s390x) echo lib/ld64.so.1 ;;
    *) echo "unsupported TARGET_ARCH=$TARGET_ARCH" >&2; exit 1 ;;
  esac
}

# file(1) architecture string expected in BUILD_ARCH binaries.
get_build_file() {
  case "$BUILD_ARCH" in
    x86_64) echo x86-64 ;;
    aarch64) echo aarch64 ;;
    *) echo "unsupported BUILD_ARCH=$BUILD_ARCH" >&2; exit 1 ;;
  esac
}

# Enable CRB when the image provides it, then install verify packages.
install_deps() {
  dnf -y install dnf-plugins-core
  if dnf -q repolist --all | awk '{print $1}' | grep -qx crb; then
    dnf config-manager --set-enabled crb
  fi
  dnf -y install gcc file rpm cpio
}

# Download target glibc/kernel-headers RPMs and unpack them into sysroot.
setup_sysroot() {
  mkdir -p /tmp/sysroot-rpms "$sysroot"
  dnf clean all
  dnf -y download --forcearch="$TARGET_ARCH" --destdir=/tmp/sysroot-rpms \
    glibc glibc-devel kernel-headers libgcc
  # EL9 still ships a separate glibc-headers package on some arches.
  if [ -n "$(dnf -q --forcearch="$TARGET_ARCH" repoquery --available --qf '%{name}' "glibc-headers.${TARGET_ARCH}" || true)" ]; then
    dnf -y download --forcearch="$TARGET_ARCH" --destdir=/tmp/sysroot-rpms glibc-headers
  fi
  # Keep only the target architecture and noarch RPMs.
  find /tmp/sysroot-rpms -maxdepth 1 -type f -name '*.rpm' \
    ! -name "*.${TARGET_ARCH}.rpm" ! -name '*.noarch.rpm' -delete
  for rpm in /tmp/sysroot-rpms/*.rpm; do
    rpm2cpio "$rpm" | (cd "$sysroot" && cpio -idmu --quiet)
  done
}

# Move real lib/lib64 trees under usr/ and restore the merged-usr symlinks.
normalize_sysroot_libs() {
  if [ -d "$sysroot/lib64" ] && [ ! -L "$sysroot/lib64" ]; then
    mkdir -p "$sysroot/usr/lib64"
    cp -a "$sysroot/lib64/." "$sysroot/usr/lib64/"
    rm -rf "$sysroot/lib64"
  fi
  if [ -d "$sysroot/lib" ] && [ ! -L "$sysroot/lib" ]; then
    mkdir -p "$sysroot/usr/lib"
    cp -a "$sysroot/lib/." "$sysroot/usr/lib/"
    rm -rf "$sysroot/lib"
  fi
  ln -sfn usr/lib64 "$sysroot/lib64"
  ln -sfn usr/lib "$sysroot/lib"
}

# Fail early if the unpacked sysroot is missing compiler essentials.
verify_sysroot() {
  test -f "$sysroot/usr/lib64/crt1.o"
  test -f "$sysroot/usr/include/stdio.h"
  test -e "$sysroot/lib64/libc.so.6"
  test -e "$sysroot/$target_linker"
}

# Confirm stock gcc is a BUILD_ARCH binary before installing the toolset.
check_stock_gcc() {
  file /usr/bin/gcc | grep -q "$build_file"
}

# Install the built collection RPMs without replacing /usr/bin/gcc.
install_toolset() {
  rpm -Uvh --ignorearch --nosignature --nodigest "$OUT_DIR"/"${toolset}"-*.rpm
  file /usr/bin/gcc | grep -q "$build_file"
}

# Enable the collection and check the host tools, triplet, and a hello binary.
verify_toolchain() {
  . "/opt/crossbuild/${TARGET_ARCH}-${BUILD_ARCH}/enable"
  file /usr/bin/gcc | grep -q "$build_file"
  file -L "$(command -v gcc)" | grep -q "$build_file"
  file -L "$(command -v as)" | grep -q "$build_file"
  file -L "$(command -v ld)" | grep -q "$build_file"
  file -L "$(gcc -print-prog-name=cc1)" | grep -q "$build_file"
  test "$(gcc -dumpmachine)" = "${TARGET_ARCH}-redhat-linux"
  printf 'int main(void){return 0;}\n' > hello.c
  gcc --sysroot="$sysroot" hello.c -o hello
  file hello | grep -q "$target_file"
}

main() {
  BUILD_ARCH="${BUILD_ARCH:-x86_64}"
  toolset="wisteriabg-gcc-11-${BUILD_ARCH}"
  target_file="$(get_target_file)"
  target_linker="$(get_target_linker)"
  build_file="$(get_build_file)"
  sysroot="/usr/${TARGET_ARCH}-redhat-linux/sys-root/el9"

  install_deps
  setup_sysroot
  normalize_sysroot_libs
  verify_sysroot
  check_stock_gcc
  install_toolset
  verify_toolchain
}

main "$@"
