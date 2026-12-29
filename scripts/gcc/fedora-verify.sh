#!/bin/bash
# Verify Fedora 45 cross GCC/binutils RPMs for BUILD_ARCH -> TARGET_ARCH.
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

# file(1) architecture string expected in BUILD_ARCH binaries.
get_build_file() {
  case "$BUILD_ARCH" in
    x86_64) echo x86-64 ;;
    aarch64) echo aarch64 ;;
    *) echo "unsupported BUILD_ARCH=$BUILD_ARCH" >&2; exit 1 ;;
  esac
}

# Install verify packages and the packaged Fedora target sysroot.
install_deps() {
  dnf -y install gcc file rpm "sysroot-${TARGET_ARCH}-fc45-glibc"
}

# Fail early if the packaged sysroot is missing compiler headers.
verify_sysroot() {
  test -f "$sysroot/usr/include/stdio.h"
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
  toolset="wisteriabg-gcc-16-${BUILD_ARCH}"
  target_file="$(get_target_file)"
  build_file="$(get_build_file)"
  sysroot="/usr/${TARGET_ARCH}-redhat-linux/sys-root/fc45"

  install_deps
  verify_sysroot
  check_stock_gcc
  install_toolset
  verify_toolchain
}

main "$@"
