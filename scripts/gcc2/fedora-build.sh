#!/bin/bash
# Rebuild Fedora 45 gcc and binutils source RPMs into the gcc2 collection.
set -euo pipefail

# Run from the repository root so patch and output paths stay relative.
cd "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

# shellcheck source=scripts/gcc2/common.sh
. scripts/gcc2/common.sh

install_deps() {
  dnf -y install rpm-build gcc gcc-c++ make patch file patchelf \
    gmp-devel mpfr-devel libmpc-devel zlib-devel libzstd-devel \
    glibc-devel glibc-static binutils bison flex texinfo gettext \
    python3 python3-devel systemtap-sdt-devel elfutils-devel \
    elfutils-libelf-devel
}

# Install the packaged Fedora sysroot for the current TARGET_ARCH.
prepare_sysroot() {
  dnf -y install "sysroot-${TARGET_ARCH}-fc45-glibc"
  test -f "/usr/${TARGET_ARCH}-redhat-linux/sys-root/fc45/usr/include/stdio.h"
}

main() {
  GCC2_MAJOR=16
  GCC2_GCC_PATCH=patches/gcc2/fc45-gcc.patch
  GCC2_BINUTILS_PATCH=patches/gcc2/fc45-binutils.patch
  install_deps
  build_gcc2
}

main "$@"
