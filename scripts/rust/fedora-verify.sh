#!/bin/bash
# Verify Fedora 45 cross Rust RPMs for BUILD_ARCH -> TARGET_ARCH.
# Runs inside a TARGET_ARCH container on a BUILD_ARCH host.
set -euo pipefail

cd "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=scripts/rust/common.sh
. scripts/rust/common.sh

install_deps() {
  dnf -y install rust gcc glibc-devel file rpm tar gzip curl
}

check_stock_rustc() {
  file -L /usr/bin/rustc | grep -q "$target_file"
}

verify_toolchain() {
  local pair="${TARGET_ARCH}-${BUILD_ARCH}"
  local linux_target bpf_target gcc_major
  linux_target="$(get_rust_target "$TARGET_ARCH")"
  bpf_target="$(get_bpf_target)"
  gcc_major="$(get_gcc_major)"

  . "/opt/crossbuild/rust/${pair}/enable"
  file -L /usr/bin/rustc | grep -q "$target_file"
  file -L "$(command -v rustc)" | grep -q "$build_file"
  file -L "$(command -v cargo)" | grep -q "$build_file"
  file -L "$(command -v bpf-linker)" | grep -q "$build_file"
  rustc --version | grep -q '1.103.0-nightly'
  list_shared "$(command -v rustc)" | grep -q "/opt/crossbuild/llvm-23/root/usr/lib/libLLVM.so.23.1"
  list_shared "$(command -v bpf-linker)" | grep -q "/opt/crossbuild/llvm-23/root/usr/lib/libLLVM.so.23.1"

  # Published llvm2 splits libLLVM into libs. Runtime is now only the enable script.
  rpm -q wisteriabg-llvm-23-filesystem wisteriabg-llvm-23-libs \
    wisteriabg-llvm-23-devel wisteriabg-llvm-23-buildroot >/dev/null
  rpm -qR "wisteriabg-rust-1.103-${BUILD_ARCH}-rustc" | grep -q "wisteriabg-llvm-23-buildroot"
  # Existing rust RPMs still Require llvm2 runtime. A later rust rebuild Requires libs.
  rpm -qR "wisteriabg-rust-1.103-${BUILD_ARCH}-rustc" | grep -Eq "wisteriabg-llvm-23-(libs|runtime)"
  rpm -qR "wisteriabg-rust-1.103-${BUILD_ARCH}-bpf-linker" | grep -Eq "wisteriabg-llvm-23-(libs|runtime)"
  rpm -qR "wisteriabg-rust-1.103-${BUILD_ARCH}-${linux_target}-std" | grep -q "wisteriabg-gcc-${gcc_major}-${BUILD_ARCH}-gcc"
  rpm -qR "wisteriabg-rust-1.103-${BUILD_ARCH}-runtime" | grep -q "wisteriabg-gcc"

  # Cargo build scripts must link and run as build-arch binaries.
  local work=/tmp/rust-host-check
  rm -rf "$work"
  mkdir -p "$work"
  cat > "$work/Cargo.toml" <<'EOF'
[package]
name = "hostcheck"
version = "0.1.0"
edition = "2021"
build = "build.rs"
EOF
  mkdir -p "$work/src"
  printf 'fn main() {}\n' > "$work/build.rs"
  printf 'fn main() {}\n' > "$work/src/main.rs"
  (cd "$work" && cargo build --offline)
  # Cargo 1.103 writes host build scripts under build/<pkg>/<hash>/out/.
  local build_script
  build_script="$(find "$work/target/debug/build" -type f -name build_script_build -print -quit)"
  file "$build_script" | grep -q "$build_file"

  # Pair target binaries are linked by the collection GCC cc.
  (cd "$work" && cargo build --offline --target "$linux_target")
  file "$work/target/${linux_target}/debug/hostcheck" | grep -q "$target_file"
  file -L "$(command -v cc)" | grep -q "$build_file"

  # BPF objects need nightly rust-src and bpf-linker.
  local bpf=/tmp/rust-bpf-check
  rm -rf "$bpf"
  mkdir -p "$bpf/src"
  cat > "$bpf/Cargo.toml" <<EOF
[package]
name = "bpfcheck"
version = "0.1.0"
edition = "2021"

[dependencies]
EOF
  cat > "$bpf/src/main.rs" <<'EOF'
#![no_std]
#![no_main]

#[panic_handler]
fn panic(_: &core::panic::PanicInfo) -> ! {
    loop {}
}

#[no_mangle]
pub extern "C" fn main() -> u32 {
    0
}
EOF
  (
    cd "$bpf"
    # build-std resolves rust-src crates from crates.io; keep the host
    # and Linux target checks offline, and allow the BPF sysroot fetch.
    cargo build --target "$bpf_target" -Z build-std=core --release
  )
  bpf-linker "$bpf/target/${bpf_target}/release/bpfcheck" -o "$bpf/bpfcheck.o"
  file "$bpf/bpfcheck.o" | grep -qi 'bpf'
}

main() {
  BUILD_ARCH="${BUILD_ARCH:-x86_64}"
  target_file="$(get_target_file)"
  build_file="$(get_build_file)"

  enable_anycast
  install_deps
  check_stock_rustc
  install_collections
  install_rust_toolset
  verify_toolchain
}

main "$@"
