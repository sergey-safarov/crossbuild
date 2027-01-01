#!/bin/bash
# Unpack Fedora 45 distro LLVM RPMs into the llvm2 collection.
set -euo pipefail

# Run from the repository root so package and output paths stay relative.
cd "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

# shellcheck source=scripts/llvm2/common.sh
. scripts/llvm2/common.sh

install_deps() {
  dnf -y install dnf rpm cpio file patchelf rpm-build
}

main() {
  install_deps
  build_llvm2
}

main "$@"
