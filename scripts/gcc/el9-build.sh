#!/bin/bash
# Build EL9 cross GCC/binutils RPMs for BUILD_ARCH -> TARGET_ARCH.
set -euo pipefail

# Run from the repository root so patch and output paths stay relative.
cd "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

# Reject a native pair; those jobs use the stock compiler.
check_pair() {
  BUILD_ARCH="${BUILD_ARCH:-x86_64}"
  if [ "$BUILD_ARCH" = "$TARGET_ARCH" ]; then
    echo "native pair ${BUILD_ARCH}-${TARGET_ARCH} uses the stock compiler" >&2
    exit 1
  fi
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

# Host dynamic linker used by the cross toolchain on BUILD_ARCH.
get_build_linker() {
  case "$BUILD_ARCH" in
    x86_64) echo /lib64/ld-linux-x86-64.so.2 ;;
    aarch64) echo /lib/ld-linux-aarch64.so.1 ;;
    *) echo "unsupported BUILD_ARCH=$BUILD_ARCH" >&2; exit 1 ;;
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
setup_sysroot() {
  mkdir -p srpm "$OUT_DIR" /tmp/sysroot-rpms "$sysroot"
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

# Fetch gcc and binutils source RPMs unless they are already present.
download_srpms() {
  test -f srpm/gcc-*.src.rpm || dnf -y download --source --destdir=srpm gcc
  test -f srpm/binutils-*.src.rpm || dnf -y download --source --destdir=srpm binutils
}

# Install the source RPMs and apply the EL9 cross-build spec patches.
unpack_and_patch() {
  rpm -i srpm/binutils-*.src.rpm
  rpm -i srpm/gcc-*.src.rpm
  patch -p0 "$HOME/rpmbuild/SPECS/binutils.spec" < "patches/binutils/el9.patch"
  patch -p0 "$HOME/rpmbuild/SPECS/gcc.spec" < "patches/gcc/el9.patch"
}

# Build and install the cross binutils RPM into the collection.
build_binutils() {
  rpmbuild -bb --nodeps --define "target_arch ${TARGET_ARCH}" \
    "$HOME/rpmbuild/SPECS/binutils.spec"
  rpm -Uvh --nosignature --nodigest \
    "$HOME"/rpmbuild/RPMS/"${BUILD_ARCH}"/"${target_pkg}"-binutils-*.rpm
}

# Copy the host linker and shared libraries the installed tools need.
populate_buildroot() {
  mkdir -p "/opt/crossbuild/${pair}/buildroot/lib64"
  cp -a "$build_linker" "/opt/crossbuild/${pair}/buildroot/lib64/"
  find "/opt/crossbuild/${pair}/root/usr" -type f -exec file {} + \
    | awk -F: '/ELF/ {print $1}' \
    | while read -r elf; do
        ldd "$elf" | awk '/=> \// {print $3} /^\// {print $1}'
      done \
    | sort -u \
    | while read -r lib; do
        [ -e "$lib" ] && cp -aL "$lib" "/opt/crossbuild/${pair}/buildroot/lib64/"
      done
}

# Build the cross GCC RPMs and copy them to OUT_DIR.
build_gcc() {
  rpmbuild -bb --nodeps --define "target_arch ${TARGET_ARCH}" \
    "$HOME/rpmbuild/SPECS/gcc.spec"
  cp -a "$HOME"/rpmbuild/RPMS/"${BUILD_ARCH}"/"${toolset}"-*.rpm "$OUT_DIR"/
}

main() {
  check_pair
  pair="${BUILD_ARCH}-${TARGET_ARCH}"
  toolset="wisteriabg-gcc-11-${BUILD_ARCH}"
  target_pkg="${toolset}"
  target_linker="$(get_target_linker)"
  build_linker="$(get_build_linker)"
  sysroot="/usr/${TARGET_ARCH}-redhat-linux/sys-root/el9"

  install_deps
  install_patchelf
  setup_sysroot
  normalize_sysroot_libs
  verify_sysroot
  download_srpms
  unpack_and_patch
  build_binutils
  populate_buildroot
  build_gcc
}

main "$@"
