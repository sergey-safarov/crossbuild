#!/bin/bash
# Rebuild EL9 gcc-toolset-15 gcc and binutils source RPMs into the gcc2 collection.
set -euo pipefail

# Run from the repository root so patch and output paths stay relative.
cd "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

# shellcheck source=scripts/gcc2/common.sh
. scripts/gcc2/common.sh

# Dynamic linker path relative to the current TARGET_ARCH EL9 sysroot.
get_target_linker() {
  case "$TARGET_ARCH" in
    x86_64) echo lib64/ld-linux-x86-64.so.2 ;;
    aarch64) echo lib/ld-linux-aarch64.so.1 ;;
    ppc64le) echo lib64/ld64.so.2 ;;
    s390x) echo lib/ld64.so.1 ;;
    *) echo "unsupported TARGET_ARCH=$TARGET_ARCH" >&2; exit 1 ;;
  esac
}

# Enable CRB when the image provides it, then install build packages.
install_deps() {
  dnf -y install dnf-plugins-core
  if dnf -q repolist --all | awk '{print $1}' | grep -qx crb; then
    dnf config-manager --set-enabled crb
  fi
  dnf -y install rpm-build gcc gcc-c++ make patch file cpio wget tar gzip xz \
    gmp-devel mpfr-devel libmpc-devel zlib-devel libzstd-devel \
    glibc-devel glibc-static binutils bison flex texinfo gettext \
    python3 python3-devel systemtap-sdt-devel elfutils-devel \
    elfutils-libelf-devel
}

# Build and install patchelf 0.19.3 from source.
install_patchelf() {
  local builddir=$PWD
  wget -q https://github.com/NixOS/patchelf/releases/download/0.19.3/patchelf-0.19.3.tar.gz \
    -O /tmp/patchelf-0.19.3.tar.gz
  mkdir -p /tmp/patchelf
  tar -xzf /tmp/patchelf-0.19.3.tar.gz -C /tmp/patchelf --strip-components=1
  cd /tmp/patchelf
  ./configure --prefix=/usr
  make -j"$(nproc)"
  make install
  cd "$builddir"
  test "$(patchelf --version)" = "patchelf 0.19.3"
}

# Download target glibc/kernel-headers RPMs and unpack them into sysroot.
prepare_sysroot() {
  local sysroot target_linker rpm
  sysroot="/usr/${TARGET_ARCH}-redhat-linux/sys-root/el9"
  target_linker="$(get_target_linker)"
  mkdir -p /tmp/sysroot-rpms-"$TARGET_ARCH" "$sysroot"
  dnf clean all
  dnf -y download --forcearch="$TARGET_ARCH" --destdir=/tmp/sysroot-rpms-"$TARGET_ARCH" \
    glibc glibc-devel kernel-headers libgcc
  # EL9 still ships a separate glibc-headers package on some arches.
  if [ -n "$(dnf -q --forcearch="$TARGET_ARCH" repoquery --available --qf '%{name}' "glibc-headers.${TARGET_ARCH}" || true)" ]; then
    dnf -y download --forcearch="$TARGET_ARCH" --destdir=/tmp/sysroot-rpms-"$TARGET_ARCH" glibc-headers
  fi
  find /tmp/sysroot-rpms-"$TARGET_ARCH" -maxdepth 1 -type f -name '*.rpm' \
    ! -name "*.${TARGET_ARCH}.rpm" ! -name '*.noarch.rpm' -delete
  for rpm in /tmp/sysroot-rpms-"$TARGET_ARCH"/*.rpm; do
    rpm2cpio "$rpm" | (cd "$sysroot" && cpio -idmu --quiet)
  done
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
  test -f "$sysroot/usr/include/stdio.h"
  test -e "$sysroot/$target_linker"
}

main() {
  GCC2_MAJOR=15
  GCC2_GCC_SRPM=gcc-toolset-15-gcc
  GCC2_BINUTILS_SRPM=gcc-toolset-15-binutils
  GCC2_GCC_SPEC=gcc-toolset-15-gcc.spec
  GCC2_BINUTILS_SPEC=binutils.spec
  GCC2_GCC_PATCH=patches/gcc2/el9-gcc.patch
  GCC2_BINUTILS_PATCH=patches/gcc2/el9-binutils.patch
  install_deps
  install_patchelf
  build_gcc2
}

main "$@"
