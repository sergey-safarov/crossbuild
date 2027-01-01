#!/bin/bash
# Verify Fedora 45 cross LLVM RPMs for BUILD_ARCH -> TARGET_ARCH.
# Runs inside a TARGET_ARCH container on a BUILD_ARCH host.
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

# LLVM backend name for a Linux architecture.
get_llvm_target() {
  case "$1" in
    x86_64) echo X86 ;;
    aarch64) echo AArch64 ;;
    ppc64le) echo PowerPC ;;
    s390x) echo SystemZ ;;
    *) echo "unsupported arch=$1" >&2; exit 1 ;;
  esac
}

# Install the stock compilers and the target headers and libraries.
install_deps() {
  dnf -y install clang gcc glibc-devel libgcc file rpm
}

# Confirm stock clang is a TARGET_ARCH binary before installing the toolset.
check_stock_clang() {
  file -L /usr/bin/clang | grep -q "$target_file"
}

# Install the built collection RPMs without replacing /usr/bin/clang.
install_toolset() {
  local rpms=()
  local rpm
  for rpm in "$OUT_DIR"/"${toolset}"-*.rpm; do
    case "$rpm" in
      *debuginfo*|*debugsource*) continue ;;
    esac
    rpms+=("$rpm")
  done
  rpm -Uvh --ignorearch --nosignature --nodigest "${rpms[@]}"
  file -L /usr/bin/clang | grep -q "$target_file"
}

# Enable the collection and check the host tools, triplet, and a hello binary.
verify_toolchain() {
  . "/opt/crossbuild/llvm/${TARGET_ARCH}-${BUILD_ARCH}/enable"
  file -L /usr/bin/clang | grep -q "$target_file"
  file -L "$(command -v clang)" | grep -q "$build_file"
  file -L "$(command -v ld)" | grep -q "$build_file"
  test "$(clang -dumpmachine)" = "${TARGET_ARCH}-redhat-linux"
  llvm-config --version >/dev/null
  targets="$(llvm-config --targets-built)"
  echo "$targets" | grep -qw "$(get_llvm_target "$BUILD_ARCH")"
  echo "$targets" | grep -qw "$(get_llvm_target "$TARGET_ARCH")"
  echo "$targets" | grep -qw BPF
  printf 'int main(void){return 0;}\n' > hello.c
  clang hello.c -o hello
  file hello | grep -q "$target_file"
}

main() {
  BUILD_ARCH="${BUILD_ARCH:-x86_64}"
  toolset="wisteriabg-llvm-23-${BUILD_ARCH}"
  target_file="$(get_target_file)"
  build_file="$(get_build_file)"

  install_deps
  check_stock_clang
  install_toolset
  verify_toolchain
}

main "$@"
