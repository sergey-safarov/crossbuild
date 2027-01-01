#!/bin/bash
# Build EL9 cross Rust RPMs from the Fedora 45 rust source RPM.
set -euo pipefail

cd "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=scripts/rust/common.sh
. scripts/rust/common.sh

install_deps() {
  dnf -y install dnf-plugins-core
  if dnf -q repolist --all | awk '{print $1}' | grep -qx crb; then
    dnf config-manager --set-enabled crb
  elif dnf -q repolist --all | awk '{print $1}' | grep -qx powertools; then
    dnf config-manager --set-enabled powertools
  fi
  dnf -y install rpm-build gcc gcc-c++ make patch file wget \
    cmake ninja-build clang llvm llvm-devel python3 curl tar gzip xz wget \
    gnupg2 openssl-devel libcurl-devel pkgconf-pkg-config \
    sqlite-devel libssh2-devel zlib-devel libffi-devel libxml2-devel \
    glibc-devel glibc-static kernel-headers
  mkdir -p "$OUT_DIR"
}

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

main() {
  check_pair
  enable_anycast
  install_deps
  install_patchelf
  install_collections
  download_rust_srpm
  unpack_and_patch_rust
  build_rust
  build_bpf_linker
}

main "$@"
