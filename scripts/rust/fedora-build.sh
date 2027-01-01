#!/bin/bash
# Build Fedora 45 cross Rust RPMs for BUILD_ARCH -> TARGET_ARCH.
set -euo pipefail

cd "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=scripts/rust/common.sh
. scripts/rust/common.sh

# Install build packages and the collection compilers from anycast-lb.
install_deps() {
  dnf -y install rpm-build gcc gcc-c++ make patch file patchelf \
    cmake ninja-build clang compiler-rt llvm llvm-devel python3 curl tar gzip xz \
    gnupg2 gpgverify openssl-devel libcurl-devel libzstd-devel pkgconf-pkg-config \
    libgit2_1.9-devel sqlite-devel libssh2-devel zlib-devel libffi-devel libxml2-devel \
    glibc-devel glibc-static kernel-headers \
    "sysroot-${TARGET_ARCH}-fc45-glibc"
  mkdir -p "$OUT_DIR"
}

main() {
  check_pair
  enable_anycast
  install_deps
  install_collections
  download_rust_srpm
  unpack_and_patch_rust
  build_rust
  build_bpf_linker
}

main "$@"
