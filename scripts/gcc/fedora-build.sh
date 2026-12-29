#!/bin/bash
# Build Fedora 45 cross GCC/binutils RPMs for BUILD_ARCH -> TARGET_ARCH.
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

# Host dynamic linker used by the cross toolchain on BUILD_ARCH.
get_build_linker() {
  case "$BUILD_ARCH" in
    x86_64) echo /lib64/ld-linux-x86-64.so.2 ;;
    aarch64) echo /lib/ld-linux-aarch64.so.1 ;;
    *) echo "unsupported BUILD_ARCH=$BUILD_ARCH" >&2; exit 1 ;;
  esac
}

# Install build packages and the packaged Fedora target sysroot.
install_deps() {
  dnf -y install rpm-build gcc gcc-c++ make patch file patchelf \
    gmp-devel mpfr-devel libmpc-devel zlib-devel libzstd-devel \
    glibc-devel glibc-static binutils bison flex texinfo gettext \
    python3 python3-devel systemtap-sdt-devel elfutils-devel \
    elfutils-libelf-devel "sysroot-${TARGET_ARCH}-fc45-glibc"
  mkdir -p srpm "$OUT_DIR"
}

# Fetch gcc and binutils source RPMs unless they are already present.
download_srpms() {
  test -f srpm/gcc-*.src.rpm || dnf -y download --source --destdir=srpm gcc
  test -f srpm/binutils-*.src.rpm || dnf -y download --source --destdir=srpm binutils
}

# Install the source RPMs and apply the Fedora 45 cross-build spec patches.
unpack_and_patch() {
  rpm -i srpm/binutils-*.src.rpm
  rpm -i srpm/gcc-*.src.rpm
  patch -p0 "$HOME/rpmbuild/SPECS/binutils.spec" < "patches/binutils/fc45.patch"
  patch -p0 "$HOME/rpmbuild/SPECS/gcc.spec" < "patches/gcc/fc45.patch"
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
  toolset="wisteriabg-gcc-16-${BUILD_ARCH}"
  target_pkg="${toolset}"
  build_linker="$(get_build_linker)"

  install_deps
  download_srpms
  unpack_and_patch
  build_binutils
  populate_buildroot
  build_gcc
}

main "$@"
