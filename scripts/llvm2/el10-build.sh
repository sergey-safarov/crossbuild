#!/bin/bash
# Unpack EL10 distro LLVM RPMs into the llvm2 collection.
set -euo pipefail

# Run from the repository root so package and output paths stay relative.
cd "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

# shellcheck source=scripts/llvm2/common.sh
. scripts/llvm2/common.sh

# Enable CRB when the image provides it, then install unpack packages.
install_deps() {
  dnf -y install dnf-plugins-core
  if dnf -q repolist --all | awk '{print $1}' | grep -qx crb; then
    dnf config-manager --set-enabled crb
  fi
  dnf -y install dnf rpm cpio file rpm-build make gcc gcc-c++ wget tar gzip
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

main() {
  install_deps
  install_patchelf
  build_llvm2
}

main "$@"
