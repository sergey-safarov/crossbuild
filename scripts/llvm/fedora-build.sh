#!/bin/bash
# Build Fedora 45 cross LLVM RPMs for BUILD_ARCH -> TARGET_ARCH.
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

# Install build packages and the packaged Fedora target sysroot.
install_deps() {
  dnf -y install rpm-build clang lld compiler-rt llvm cmake ninja-build \
    gcc gcc-c++ python3 python3-devel python3-rpm-macros pyproject-rpm-macros \
    zlib-devel libzstd-devel libffi-devel ncurses-devel libxml2-devel \
    libedit-devel patch file patchelf gnupg2 openpgpverify \
    "sysroot-${TARGET_ARCH}-fc45-glibc"
  mkdir -p srpm "$OUT_DIR"
}

# Fetch the llvm source RPM unless it is already present.
download_srpm() {
  test -f srpm/llvm-*.src.rpm || dnf -y download --source --destdir=srpm llvm
}

# Install the source RPM and apply the Fedora 45 cross-build spec patch.
unpack_and_patch() {
  rpm -i srpm/llvm-*.src.rpm
  patch -p0 "$HOME/rpmbuild/SPECS/llvm.spec" < "patches/llvm/fc45.patch"
}

# Build the cross LLVM RPMs and copy them to OUT_DIR.
build_llvm() {
  rpmbuild -bb --nodeps --define "target_arch ${TARGET_ARCH}" \
    "$HOME/rpmbuild/SPECS/llvm.spec"
  cp -a "$HOME"/rpmbuild/RPMS/"${BUILD_ARCH}"/"${toolset}"-*.rpm "$OUT_DIR"/
}

main() {
  check_pair
  toolset="wisteriabg-llvm-23-${BUILD_ARCH}"

  install_deps
  download_srpm
  unpack_and_patch
  build_llvm
}

main "$@"
