# Shared helpers for the Rust 1.103 nightly collection.
# Family scripts source this file after setting any distro-specific hooks.

RUST_SRPM_URL="https://kojipkgs.fedoraproject.org/packages/rust/1.100.1/1.fc45/src/rust-1.100.1-1.fc45.src.rpm"
RUST_NIGHTLY_DATE="2026-12-28"
RUST_NIGHTLY_SHA256="ef3dd9cc35ae0a8ef5e7c19b1f8043f9239ce1cee9ea393345502922f475ed51"
RUST_BOOTSTRAP_DATE="2026-12-22"
BPF_LINKER_VERSION="0.13.0"
BPF_LINKER_CRATE_URL="https://static.crates.io/crates/bpf-linker/bpf-linker-${BPF_LINKER_VERSION}.crate"

# Reject a native pair; those jobs use the stock compiler.
check_pair() {
  BUILD_ARCH="${BUILD_ARCH:-x86_64}"
  if [ "$BUILD_ARCH" = "$TARGET_ARCH" ]; then
    echo "native pair ${BUILD_ARCH}-${TARGET_ARCH} uses the stock compiler" >&2
    exit 1
  fi
}

# GCC collection major for the current distro.
get_gcc_major() {
  local id version
  # shellcheck disable=SC1091
  . /etc/os-release
  id="${ID:-}"
  version="${VERSION_ID%%.*}"
  if [ "$id" = fedora ]; then
    echo 16
  elif [ "$version" = 10 ]; then
    echo 14
  else
    echo 11
  fi
}

# Rust target triple for a Linux architecture.
get_rust_target() {
  case "$1" in
    x86_64) echo x86_64-unknown-linux-gnu ;;
    aarch64) echo aarch64-unknown-linux-gnu ;;
    ppc64le) echo powerpc64le-unknown-linux-gnu ;;
    s390x) echo s390x-unknown-linux-gnu ;;
    *) echo "unsupported arch=$1" >&2; exit 1 ;;
  esac
}

# BPF target used by the pair. s390x is big-endian.
get_bpf_target() {
  if [ "$TARGET_ARCH" = s390x ]; then
    echo bpfeb-unknown-none
  else
    echo bpfel-unknown-none
  fi
}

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

# LLVM collection major for the current distro.
# Fedora 45 and CentOS Stream 10 ship 23. Other EL10 distros ship 22.
get_llvm_major() {
  local id version
  # shellcheck disable=SC1091
  . /etc/os-release
  id="${ID:-}"
  version="${VERSION_ID%%.*}"
  if [ "$id" = fedora ] || { [ "$id" = centos ] && [ "$version" = 10 ]; }; then
    echo 23
  elif [ "$version" = 10 ]; then
    echo 22
  else
    echo 23
  fi
}

# List shared libraries of a BUILD_ARCH ELF inside a TARGET_ARCH container.
# The container ldd cannot inspect a foreign-arch binary.
list_shared() {
  local llvm_major interp
  llvm_major="$(get_llvm_major)"
  case "$BUILD_ARCH" in
    x86_64) interp="/opt/crossbuild/llvm-${llvm_major}/buildroot/lib64/ld-linux-x86-64.so.2" ;;
    aarch64) interp="/opt/crossbuild/llvm-${llvm_major}/buildroot/lib64/ld-linux-aarch64.so.1" ;;
    *) echo "unsupported BUILD_ARCH=$BUILD_ARCH" >&2; exit 1 ;;
  esac
  "$interp" --list "$1"
}

# Point dnf at the published collection repository.
enable_anycast() {
  cat >/etc/yum.repos.d/anycast-lb.repo <<'EOF'
[anycast-lb]
name=anycast-lb
baseurl=https://repo.anycast-lb.net/rpm
enabled=1
gpgcheck=0
EOF
}

# Install the pair GCC collection and the llvm2 split packages from anycast-lb.
install_collections() {
  local gcc_major llvm_major pkgs rpm
  gcc_major="$(get_gcc_major)"
  llvm_major="$(get_llvm_major)"
  pkgs=(
    wisteriabg-gcc
    "wisteriabg-gcc-${gcc_major}-${BUILD_ARCH}-runtime"
    "wisteriabg-gcc-${gcc_major}-${BUILD_ARCH}-gcc"
    "wisteriabg-gcc-${gcc_major}-${BUILD_ARCH}-cpp"
    "wisteriabg-gcc-${gcc_major}-${BUILD_ARCH}-binutils"
    "wisteriabg-gcc-${gcc_major}-${BUILD_ARCH}-libgcc"
    "wisteriabg-gcc-${gcc_major}-${BUILD_ARCH}-buildroot"
    "wisteriabg-llvm-${llvm_major}-filesystem"
    "wisteriabg-llvm-${llvm_major}-libs"
    "wisteriabg-llvm-${llvm_major}-llvm"
    "wisteriabg-llvm-${llvm_major}-devel"
    "wisteriabg-llvm-${llvm_major}-static"
    "wisteriabg-llvm-${llvm_major}-runtime"
    "wisteriabg-llvm-${llvm_major}-buildroot"
  )
  mkdir -p /tmp/anycast-rpms
  rm -f /tmp/anycast-rpms/*.rpm
  # Collection buildroots ship host .build-id files that collide with the
  # distro packages on the build-arch container, so install with rpm.
  if [ "$(uname -m)" = "$BUILD_ARCH" ]; then
    dnf -y download --destdir=/tmp/anycast-rpms \
      --disablerepo='*' --enablerepo=anycast-lb "${pkgs[@]}"
    rpm -Uvh --replacefiles --nosignature --nodigest /tmp/anycast-rpms/*.rpm
  else
    dnf -y download --forcearch="$BUILD_ARCH" --destdir=/tmp/anycast-rpms \
      --disablerepo='*' --enablerepo=anycast-lb "${pkgs[@]}"
    rpm -Uvh --ignorearch --replacefiles --nosignature --nodigest /tmp/anycast-rpms/*.rpm
  fi
  test -x "/opt/crossbuild/llvm-${llvm_major}/root/usr/bin/llvm-config"
}

# Download the pinned Fedora rust source RPM unless it is already present.
download_rust_srpm() {
  mkdir -p srpm
  if [ ! -f srpm/rust-1.100.1-1.fc45.src.rpm ]; then
    curl -fsSL -o srpm/rust-1.100.1-1.fc45.src.rpm "$RUST_SRPM_URL"
  fi
}

# Download nightly, bootstrap, signatures, and the bpf-linker crate.
download_rust_sources() {
  local sources=$HOME/rpmbuild/SOURCES
  local triple dist base
  mkdir -p "$sources"
  dist="https://static.rust-lang.org/dist/${RUST_NIGHTLY_DATE}"
  base="https://static.rust-lang.org/dist/${RUST_BOOTSTRAP_DATE}"
  triple="$(get_rust_target "$BUILD_ARCH")"

  curl -fsSL -o "$sources/rustc-nightly-src.tar.xz" \
    "$dist/rustc-nightly-src.tar.xz"
  echo "${RUST_NIGHTLY_SHA256}  $sources/rustc-nightly-src.tar.xz" | sha256sum -c
  curl -fsSL -o "$sources/rustc-nightly-src.tar.xz.asc" \
    "$dist/rustc-nightly-src.tar.xz.asc"
  curl -fsSL -o "$sources/rust-key.gpg.ascii" \
    https://static.rust-lang.org/rust-key.gpg.ascii

  for component in cargo rustc rust-std; do
    curl -fsSL -o "$sources/${component}-beta-${triple}.tar.xz" \
      "$base/${component}-beta-${triple}.tar.xz"
    curl -fsSL -o "$sources/${component}-beta-${triple}.tar.xz.asc" \
      "$base/${component}-beta-${triple}.tar.xz.asc"
  done

  curl -fsSL -o "$sources/bpf-linker-${BPF_LINKER_VERSION}.crate" \
    "$BPF_LINKER_CRATE_URL"
}

# Unpack the Fedora spec, apply the collection patch, and stage sources.
unpack_and_patch_rust() {
  rm -rf "$HOME/rpmbuild"
  rpm -i srpm/rust-1.100.1-1.fc45.src.rpm
  patch -p0 "$HOME/rpmbuild/SPECS/rust.spec" < patches/rust/fc45.patch
  download_rust_sources
}

# Build the Rust collection RPMs and copy them to OUT_DIR.
build_rust() {
  local toolset="wisteriabg-rust-1.103-${BUILD_ARCH}"
  rpmbuild -bb --nodeps --nocheck --define "target_arch ${TARGET_ARCH}" \
    "$HOME/rpmbuild/SPECS/rust.spec"
  cp -a "$HOME"/rpmbuild/RPMS/"${BUILD_ARCH}"/"${toolset}"-*.rpm "$OUT_DIR"/
}

# Build bpf-linker with the just-built collection rustc and LLVM.
build_bpf_linker() {
  local toolset="wisteriabg-rust-1.103-${BUILD_ARCH}"
  rpm -Uvh --nosignature --nodigest "$OUT_DIR"/"${toolset}"-*.rpm
  rpmbuild -bb --nodeps --nocheck --define "target_arch ${TARGET_ARCH}" \
    --define "_sourcedir $HOME/rpmbuild/SOURCES" \
    packages/bpf-linker/bpf-linker.spec
  cp -a "$HOME"/rpmbuild/RPMS/"${BUILD_ARCH}"/"${toolset}"-bpf-linker-*.rpm "$OUT_DIR"/
}

# Install the built Rust RPMs without replacing /usr/bin/rustc.
install_rust_toolset() {
  local toolset="wisteriabg-rust-1.103-${BUILD_ARCH}"
  local rpms=()
  local rpm
  for rpm in "$OUT_DIR"/"${toolset}"-*.rpm; do
    case "$rpm" in
      *debuginfo*|*debugsource*) continue ;;
    esac
    rpms+=("$rpm")
  done
  rpm -Uvh --ignorearch --nosignature --nodigest "${rpms[@]}"
}
