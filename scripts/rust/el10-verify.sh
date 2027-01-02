#!/bin/bash
# Verify EL10 cross Rust RPMs for BUILD_ARCH -> TARGET_ARCH.
set -euo pipefail

cd "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# Reuse the Fedora verify checks; only the stock package install differs.
# shellcheck source=scripts/rust/fedora-verify.sh
# The Fedora script runs on source, so call the same steps here.
. scripts/rust/common.sh

install_deps() {
  dnf -y install gcc glibc-devel file rpm tar gzip curl
  dnf -y install rust || dnf -y install rust-toolset || true
  if [ ! -x /usr/bin/rustc ]; then
    echo "stock rustc is required for the pre-enable check" >&2
    exit 1
  fi
}

# Inline the Fedora verify flow with the EL package set.
BUILD_ARCH="${BUILD_ARCH:-x86_64}"
target_file="$(get_target_file)"
build_file="$(get_build_file)"

enable_anycast
install_deps
file -L /usr/bin/rustc | grep -q "$target_file"
install_collections
install_rust_toolset

# Source the Fedora checks by redefining install paths already satisfied.
# shellcheck disable=SC1091
pair="${TARGET_ARCH}-${BUILD_ARCH}"
linux_target="$(get_rust_target "$TARGET_ARCH")"
bpf_target="$(get_bpf_target)"
gcc_major="$(get_gcc_major)"

. "/opt/crossbuild/rust/${pair}/enable"
file -L /usr/bin/rustc | grep -q "$target_file"
file -L "$(command -v rustc)" | grep -q "$build_file"
file -L "$(command -v cargo)" | grep -q "$build_file"
file -L "$(command -v bpf-linker)" | grep -q "$build_file"
rustc --version | grep -q '1.103.0-nightly'
llvm_major="$(get_llvm_major)"
list_shared "$(command -v rustc)" | grep -q "/opt/crossbuild/llvm-${llvm_major}/root/usr/lib/libLLVM.so.${llvm_major}.1"
list_shared "$(command -v bpf-linker)" | grep -q "/opt/crossbuild/llvm-${llvm_major}/root/usr/lib/libLLVM.so.${llvm_major}.1"

rpm -qR "wisteriabg-rust-1.103-${BUILD_ARCH}-rustc" | grep -q "wisteriabg-llvm-${llvm_major}-filesystem"
rpm -qR "wisteriabg-rust-1.103-${BUILD_ARCH}-rustc" | grep -q "wisteriabg-llvm-${llvm_major}-libs"
rpm -qR "wisteriabg-rust-1.103-${BUILD_ARCH}-rustc" | grep -q "wisteriabg-llvm-${llvm_major}-buildroot"
rpm -qR "wisteriabg-rust-1.103-${BUILD_ARCH}-bpf-linker" | grep -q "wisteriabg-llvm-${llvm_major}-libs"
rpm -qR "wisteriabg-rust-1.103-${BUILD_ARCH}-${linux_target}-std" | grep -q "wisteriabg-gcc-${gcc_major}-${BUILD_ARCH}-gcc"
rpm -qR "wisteriabg-rust-1.103-${BUILD_ARCH}-runtime" | grep -q "wisteriabg-gcc"

work=/tmp/rust-host-check
rm -rf "$work"
mkdir -p "$work/src"
cat > "$work/Cargo.toml" <<'EOF'
[package]
name = "hostcheck"
version = "0.1.0"
edition = "2021"
build = "build.rs"
EOF
printf 'fn main() {}\n' > "$work/build.rs"
printf 'fn main() {}\n' > "$work/src/main.rs"
(cd "$work" && cargo build --offline)
file "$work/target/debug/build/hostcheck-"*/build-script-build | grep -q "$build_file"
(cd "$work" && cargo build --offline --target "$linux_target")
file "$work/target/${linux_target}/debug/hostcheck" | grep -q "$target_file"
file -L "$(command -v cc)" | grep -q "$build_file"

bpf=/tmp/rust-bpf-check
rm -rf "$bpf"
mkdir -p "$bpf/src"
cat > "$bpf/Cargo.toml" <<'EOF'
[package]
name = "bpfcheck"
version = "0.1.0"
edition = "2021"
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
(cd "$bpf" && cargo build --offline --target "$bpf_target" -Z build-std=core --release)
bpf-linker "$bpf/target/${bpf_target}/release/deps/bpfcheck" -o "$bpf/bpfcheck.o" || \
  bpf-linker "$bpf/target/${bpf_target}/release/bpfcheck" -o "$bpf/bpfcheck.o"
file "$bpf/bpfcheck.o" | grep -qi 'bpf'
