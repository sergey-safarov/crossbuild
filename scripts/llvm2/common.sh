# Shared helpers for the llvm2 distro LLVM unpack pipeline.
# Family scripts source this file after setting any distro-specific hooks.

# LLVM_RELEASE comes from the distro llvm RPM. Fedora 45 and CentOS Stream 10
# ship 23. AlmaLinux 10, Rocky Linux 10, and RHEL 10 ship 22.
LLVM_RELEASE=
CROSSBUILD_ROOT=
CROSSBUILD_PREFIX=
CROSSBUILD_LIBDIR=
LLVM2_TOOLSET=

# Set the collection prefix and package names from the distro LLVM major.
set_llvm2_release() {
  LLVM_RELEASE=$1
  CROSSBUILD_ROOT=/opt/crossbuild/llvm-${LLVM_RELEASE}
  CROSSBUILD_PREFIX=${CROSSBUILD_ROOT}/root/usr
  CROSSBUILD_LIBDIR=${CROSSBUILD_ROOT}/buildroot/lib64
  LLVM2_TOOLSET=wisteriabg-llvm-${LLVM_RELEASE}
}

# Known LLVM static backend prefixes.
LLVM2_ALL_BACKENDS="AArch64 AMDGPU ARM AVR BPF Hexagon Lanai LoongArch Mips MSP430 NVPTX PowerPC RISCV Sparc SPIRV SystemZ VE WebAssembly X86 XCore"

# Distro packages unpacked for the build architecture.
LLVM2_BUILD_PACKAGES=(
  llvm llvm-libs llvm-devel llvm-static
  clang clang-libs clang-devel clang-analyzer clang-tools-extra
  clang-resource-filesystem llvm-filesystem
  lld lld-libs lld-devel compiler-rt
)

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

# Host dynamic linker copied into the collection buildroot.
get_build_loader() {
  case "$BUILD_ARCH" in
    x86_64) echo /lib64/ld-linux-x86-64.so.2 ;;
    aarch64) echo /lib/ld-linux-aarch64.so.1 ;;
    *) echo "unsupported BUILD_ARCH=$BUILD_ARCH" >&2; exit 1 ;;
  esac
}

# Keep BPF and every pipeline Linux target backend.
keep_backends() {
  local arch backend
  LLVM2_KEEP_BACKENDS="BPF"
  for arch in $TARGET_ARCHS; do
    backend="$(get_llvm_target "$arch")"
    LLVM2_KEEP_BACKENDS="${LLVM2_KEEP_BACKENDS} ${backend}"
  done
}

backend_kept() {
  local backend=$1
  local kept
  for kept in $LLVM2_KEEP_BACKENDS; do
    [ "$kept" = "$backend" ] && return 0
  done
  return 1
}

# Unpack one RPM into DESTDIR.
unpack_rpm() {
  local rpm=$1
  local dest=$2
  rpm2cpio "$rpm" | (cd "$dest" && cpio -idmu --quiet)
}

# Fail unless DIR contains at least one RPM.
require_rpms() {
  local dir=$1
  local rpms=()
  shopt -s nullglob
  rpms=("$dir"/*.rpm)
  shopt -u nullglob
  if [ "${#rpms[@]}" -eq 0 ]; then
    echo "no RPMs in $dir" >&2
    exit 1
  fi
}

# Read the newest downloaded distro llvm RPM and set the collection major.
detect_downloaded_llvm() {
  local rpm version major best_major=0
  local rpms=()
  shopt -s nullglob
  rpms=("$LLVM2_RPMDIR"/llvm-[0-9]*.rpm)
  shopt -u nullglob
  if [ "${#rpms[@]}" -eq 0 ]; then
    echo "llvm RPM is missing from $LLVM2_RPMDIR" >&2
    exit 1
  fi
  for rpm in "${rpms[@]}"; do
    version="$(rpm -qp --qf '%{VERSION}' "$rpm")"
    major="${version%%.*}"
    if [ "$major" -gt "$best_major" ]; then
      best_major=$major
      LLVM2_VERSION=$version
    fi
  done
  set_llvm2_release "$best_major"
}

# Download and unpack the build-arch distro LLVM packages.
download_and_unpack_build_packages() {
  local rpm
  mkdir -p "$LLVM2_RPMDIR" "$LLVM2_UNPACK"
  dnf -y download --forcearch="$BUILD_ARCH" --destdir="$LLVM2_RPMDIR" \
    "${LLVM2_BUILD_PACKAGES[@]}"
  # Keep the build-arch packages if dnf also fetched another arch.
  find "$LLVM2_RPMDIR" -maxdepth 1 -type f -name '*.rpm' \
    ! -name "*.${BUILD_ARCH}.rpm" ! -name '*.noarch.rpm' -delete
  detect_downloaded_llvm
  # Drop older majors that dnf also fetched, including Stream 10 noarch leftovers.
  find "$LLVM2_RPMDIR" -maxdepth 1 -type f -name '*.rpm' \
    ! -name "*-${LLVM_RELEASE}.*" -delete
  require_rpms "$LLVM2_RPMDIR"
  for rpm in "$LLVM2_RPMDIR"/*.rpm; do
    unpack_rpm "$rpm" "$LLVM2_UNPACK"
  done
}

# Download one compiler-rt RPM for ARCH into DESTDIR.
# Alma mirrorlists ignore --forcearch, so fall back to an arch-qualified name.
download_compiler_rt() {
  local arch=$1
  local destdir=$2
  if dnf -y download --forcearch="$arch" --destdir="$destdir" compiler-rt; then
    return 0
  fi
  dnf -y download --forcearch="$arch" --destdir="$destdir" "compiler-rt.${arch}"
}

# Download target compiler-rt RPMs and unpack them beside the host runtime.
download_and_unpack_target_compiler_rt() {
  local arch rpm destdir
  for arch in $TARGET_ARCHS; do
    [ "$arch" = "$BUILD_ARCH" ] && continue
    destdir="${LLVM2_RPMDIR}/rt-${arch}"
    mkdir -p "$destdir"
    # Host-arch metadata stays cached after the build-arch download.
    dnf clean all
    download_compiler_rt "$arch" "$destdir"
    find "$destdir" -maxdepth 1 -type f -name '*.rpm' \
      ! -name "*.${arch}.rpm" -delete
    find "$destdir" -maxdepth 1 -type f -name '*.rpm' \
      ! -name "*-${LLVM_RELEASE}.*" -delete
    require_rpms "$destdir"
    for rpm in "$destdir"/*.rpm; do
      unpack_rpm "$rpm" "$LLVM2_UNPACK"
    done
  done
}

# Copy a file or a resolved symlink into DEST.
copy_resolved() {
  local src=$1
  local dest=$2
  local real
  [ -e "$src" ] || return 0
  mkdir -p "$(dirname "$dest")"
  if [ -L "$src" ]; then
    real="$(readlink -f "$src")"
    [ -e "$real" ] || return 0
    cp -a "$real" "$dest"
  else
    cp -a "$src" "$dest"
  fi
}

# Resolve a symlink inside the unpack tree without following host paths.
resolve_unpack_path() {
  local cur=$1
  local target dir hops=0
  while [ -L "$cur" ]; do
    hops=$((hops + 1))
    [ "$hops" -le 32 ] || return 1
    target="$(readlink "$cur")"
    case "$target" in
      /usr/*|/lib/*|/lib64/*)
        cur="${LLVM2_UNPACK}${target}"
        ;;
      /*)
        printf '%s\n' "$cur"
        return 0
        ;;
      *)
        dir="$(dirname "$cur")"
        cur="${dir}/${target}"
        ;;
    esac
  done
  if [ -e "$cur" ]; then
    readlink -f "$cur"
  else
    printf '%s\n' "$cur"
  fi
}

# Map an unpacked distro path onto the collection prefix.
map_unpack_to_prefix() {
  local path=$1
  local unpack_usr="${LLVM2_UNPACK}/usr"
  local llvm_root
  case "$path" in
    "${unpack_usr}/bin/"*)
      printf '%s\n' "${LLVM2_STAGE}${CROSSBUILD_PREFIX}/bin/${path#"${unpack_usr}/bin/"}"
      ;;
    "${unpack_usr}/include/"*)
      printf '%s\n' "${LLVM2_STAGE}${CROSSBUILD_PREFIX}/include/${path#"${unpack_usr}/include/"}"
      ;;
    "${unpack_usr}/lib/clang/${LLVM_RELEASE}/"*|\
    "${unpack_usr}/lib64/clang/${LLVM_RELEASE}/"*)
      printf '%s\n' "${LLVM2_STAGE}${CROSSBUILD_PREFIX}/lib/clang/${LLVM_RELEASE}/${path#*/clang/${LLVM_RELEASE}/}"
      ;;
    *)
      for llvm_root in \
        "${unpack_usr}/lib64/llvm${LLVM_RELEASE}" \
        "${unpack_usr}/lib/llvm${LLVM_RELEASE}"; do
        case "$path" in
          "${llvm_root}/bin/"*)
            printf '%s\n' "${LLVM2_STAGE}${CROSSBUILD_PREFIX}/bin/${path#"${llvm_root}/bin/"}"
            return 0
            ;;
          "${llvm_root}/include/"*)
            printf '%s\n' "${LLVM2_STAGE}${CROSSBUILD_PREFIX}/include/${path#"${llvm_root}/include/"}"
            return 0
            ;;
          "${llvm_root}/libexec/"*)
            printf '%s\n' "${LLVM2_STAGE}${CROSSBUILD_PREFIX}/libexec/${path#"${llvm_root}/libexec/"}"
            return 0
            ;;
          "${llvm_root}/share/"*)
            printf '%s\n' "${LLVM2_STAGE}${CROSSBUILD_PREFIX}/share/${path#"${llvm_root}/share/"}"
            return 0
            ;;
          "${llvm_root}/lib64/"*)
            printf '%s\n' "${LLVM2_STAGE}${CROSSBUILD_PREFIX}/lib/${path#"${llvm_root}/lib64/"}"
            return 0
            ;;
          "${llvm_root}/lib/"*)
            printf '%s\n' "${LLVM2_STAGE}${CROSSBUILD_PREFIX}/lib/${path#"${llvm_root}/lib/"}"
            return 0
            ;;
        esac
      done
      return 1
      ;;
  esac
}

# Copy a tree into DEST, rewriting distro symlinks as local relative links.
copy_relocated_tree() {
  local srcdir=$1
  local destdir=$2
  local src dest real mapped
  [ -d "$srcdir" ] || return 0
  mkdir -p "$destdir"
  while IFS= read -r -d '' src; do
    dest="${destdir}/${src#"${srcdir}/"}"
    if [ -d "$src" ] && [ ! -L "$src" ]; then
      mkdir -p "$dest"
    elif [ ! -L "$src" ]; then
      [ -e "$dest" ] || [ -L "$dest" ] && continue
      mkdir -p "$(dirname "$dest")"
      cp -a "$src" "$dest"
    fi
  done < <(find "$srcdir" -mindepth 1 -print0)
  while IFS= read -r -d '' src; do
    dest="${destdir}/${src#"${srcdir}/"}"
    [ -e "$dest" ] || [ -L "$dest" ] && continue
    mkdir -p "$(dirname "$dest")"
    real="$(resolve_unpack_path "$src" || true)"
    mapped=""
    if [ -n "$real" ]; then
      mapped="$(map_unpack_to_prefix "$real" || true)"
    fi
    if [ -n "$mapped" ] && { [ -e "$mapped" ] || [ -L "$mapped" ]; }; then
      ln -sfn "$(realpath --relative-to="$(dirname "$dest")" "$mapped")" "$dest"
    elif [ -n "$real" ] && [ -e "$real" ]; then
      cp -a "$real" "$dest"
    fi
  done < <(find "$srcdir" -mindepth 1 -type l -print0)
}

# Relocate the unpacked distro tree into the collection prefix.
relocate_unpacked_tree() {
  local src dest base dir llvm_root
  mkdir -p "$LLVM2_STAGE${CROSSBUILD_PREFIX}"/{bin,include,lib,libexec,share}
  # Distro tools and headers live in /usr/bin and /usr/include.
  # llvm${LLVM_RELEASE}/bin and llvm${LLVM_RELEASE}/include are mostly relative
  # symlinks to those paths.
  copy_relocated_tree "$LLVM2_UNPACK/usr/bin" "$LLVM2_STAGE${CROSSBUILD_PREFIX}/bin"
  copy_relocated_tree "$LLVM2_UNPACK/usr/include" "$LLVM2_STAGE${CROSSBUILD_PREFIX}/include"
  for llvm_root in \
    "$LLVM2_UNPACK/usr/lib64/llvm${LLVM_RELEASE}" \
    "$LLVM2_UNPACK/usr/lib/llvm${LLVM_RELEASE}"; do
    copy_relocated_tree "${llvm_root}/bin" "$LLVM2_STAGE${CROSSBUILD_PREFIX}/bin"
    copy_relocated_tree "${llvm_root}/include" "$LLVM2_STAGE${CROSSBUILD_PREFIX}/include"
    copy_relocated_tree "${llvm_root}/libexec" "$LLVM2_STAGE${CROSSBUILD_PREFIX}/libexec"
    copy_relocated_tree "${llvm_root}/share" "$LLVM2_STAGE${CROSSBUILD_PREFIX}/share"
  done
  # The runtime RPM postinstall writes the collection clang.cfg files.
  rm -f "$LLVM2_STAGE${CROSSBUILD_PREFIX}/bin/clang.cfg" \
    "$LLVM2_STAGE${CROSSBUILD_PREFIX}/bin/clang++.cfg"
  file -L "$LLVM2_STAGE${CROSSBUILD_PREFIX}/bin/clang" | grep -q ELF
  file -L "$LLVM2_STAGE${CROSSBUILD_PREFIX}/bin/llc" | grep -q ELF


  # Shared libraries and static archives live in /usr/lib64 on these distros.
  shopt -s nullglob
  for src in "$LLVM2_UNPACK"/usr/lib64/libLLVM* \
    "$LLVM2_UNPACK"/usr/lib64/libclang* \
    "$LLVM2_UNPACK"/usr/lib64/liblld* \
    "$LLVM2_UNPACK"/usr/lib64/libLTO* \
    "$LLVM2_UNPACK"/usr/lib64/libRemarks* \
    "$LLVM2_UNPACK"/usr/lib64/LLVMgold.so; do
    base="$(basename "$src")"
    copy_resolved "$src" "$LLVM2_STAGE${CROSSBUILD_PREFIX}/lib/${base}"
  done
  if [ -d "$LLVM2_UNPACK/usr/lib64/llvm${LLVM_RELEASE}/lib64" ]; then
    for src in "$LLVM2_UNPACK/usr/lib64/llvm${LLVM_RELEASE}/lib64"/*; do
      base="$(basename "$src")"
      dest="$LLVM2_STAGE${CROSSBUILD_PREFIX}/lib/${base}"
      [ -e "$dest" ] && continue
      if [ -d "$src" ] && [ ! -L "$src" ]; then
        mkdir -p "$dest"
        cp -a "$src/." "$dest/"
      else
        copy_resolved "$src" "$dest"
      fi
    done
  fi
  shopt -u nullglob

  for dir in \
    "$LLVM2_UNPACK/usr/lib/clang/${LLVM_RELEASE}" \
    "$LLVM2_UNPACK/usr/lib64/clang/${LLVM_RELEASE}"; do
    if [ -d "$dir" ]; then
      mkdir -p "$LLVM2_STAGE${CROSSBUILD_PREFIX}/lib/clang/${LLVM_RELEASE}"
      cp -a "$dir/." "$LLVM2_STAGE${CROSSBUILD_PREFIX}/lib/clang/${LLVM_RELEASE}/"
    fi
  done

  ln -sfn lib "$LLVM2_STAGE${CROSSBUILD_PREFIX}/lib64"
  ln -sfn clang "$LLVM2_STAGE${CROSSBUILD_PREFIX}/bin/cc"
  ln -sfn ld.lld "$LLVM2_STAGE${CROSSBUILD_PREFIX}/bin/ld"
  # Distro clang may ship as clang-${LLVM_RELEASE} with a clang symlink.
  if [ ! -e "$LLVM2_STAGE${CROSSBUILD_PREFIX}/bin/clang" ] && \
     [ -e "$LLVM2_STAGE${CROSSBUILD_PREFIX}/bin/clang-${LLVM_RELEASE}" ]; then
    ln -sfn "clang-${LLVM_RELEASE}" "$LLVM2_STAGE${CROSSBUILD_PREFIX}/bin/clang"
  fi
  if [ ! -e "$LLVM2_STAGE${CROSSBUILD_PREFIX}/bin/clang++" ] && \
     [ -e "$LLVM2_STAGE${CROSSBUILD_PREFIX}/bin/clang" ]; then
    ln -sfn clang "$LLVM2_STAGE${CROSSBUILD_PREFIX}/bin/clang++"
  fi

  mkdir -p "$LLVM2_STAGE${CROSSBUILD_ROOT}"
  cat > "$LLVM2_STAGE${CROSSBUILD_ROOT}/enable" << EOF
export PATH=${CROSSBUILD_PREFIX}/bin\${PATH:+:\$PATH}
EOF
}

# Delete static archives for backends outside the keep set.
prune_static_backends() {
  local backend file
  for backend in $LLVM2_ALL_BACKENDS; do
    backend_kept "$backend" && continue
    find "$LLVM2_STAGE${CROSSBUILD_PREFIX}" -name "libLLVM${backend}*" -delete
  done
  # Drop collection .build-id files that collide with distro packages.
  find "$LLVM2_STAGE${CROSSBUILD_ROOT}" -type d -name .build-id -prune -exec rm -rf {} +
}

# Copy host libraries needed to run the relocated tools.
copy_root_libs() {
  local loader elf lib
  loader="$(get_build_loader)"
  mkdir -p "$LLVM2_STAGE${CROSSBUILD_LIBDIR}"
  cp -a "$loader" "$LLVM2_STAGE${CROSSBUILD_LIBDIR}/"
  # compiler-rt shared objects are target-arch runtimes, not host tools.
  find "$LLVM2_STAGE${CROSSBUILD_PREFIX}" -type f \
    ! -path "*/lib/clang/*" -exec file {} + |
    awk -F: '/ELF [0-9]+-bit.*(executable|shared object)/ {print $1}' > "$LLVM2_STAGE/elf.list"
  while read -r elf; do
    if ldd "$elf" | grep -q 'not found'; then
      echo "unresolved libraries for $elf" >&2
      ldd "$elf" >&2
      exit 1
    fi
    ldd "$elf" | awk '/=> \// {print $3} /^\// {print $1}'
  done < "$LLVM2_STAGE/elf.list" | sort -u | while read -r lib; do
    [ -e "$lib" ] || continue
    case "$lib" in
      "$LLVM2_STAGE${CROSSBUILD_PREFIX}"/*) continue ;;
    esac
    [ -e "$LLVM2_STAGE${CROSSBUILD_PREFIX}/lib/$(basename "$lib")" ] && continue
    [ -e "$LLVM2_STAGE${CROSSBUILD_LIBDIR}/$(basename "$lib")" ] && continue
    cp -aL "$lib" "$LLVM2_STAGE${CROSSBUILD_LIBDIR}/"
  done
  test -f "$LLVM2_STAGE${CROSSBUILD_LIBDIR}/libstdc++.so.6"
  # Copied host libraries keep distro RPATH values that point at the build-arch
  # /lib64. In a target-arch container those paths hold target libraries, so
  # every copied shared object must search its own directory.
  loader_base="$(basename "$(get_build_loader)")"
  shopt -s nullglob
  for lib in "$LLVM2_STAGE${CROSSBUILD_LIBDIR}"/*; do
    [ -f "$lib" ] || continue
    [ "$(basename "$lib")" = "$loader_base" ] && continue
    if file "$lib" | grep -q 'shared object'; then
      patchelf --set-rpath '$ORIGIN' "$lib"
    fi
  done
  shopt -u nullglob
}

# Point relocated ELFs at the copied loader and libraries.
patchelf_collection() {
  local elf interp rpath
  interp="${CROSSBUILD_LIBDIR}/$(basename "$(get_build_loader)")"
  rpath="${CROSSBUILD_PREFIX}/lib:${CROSSBUILD_LIBDIR}"
  while read -r elf; do
    if patchelf --print-interpreter "$elf" >/dev/null 2>&1; then
      patchelf --set-interpreter "$interp" --set-rpath "$rpath" "$elf"
    elif file "$elf" | grep -q 'shared object'; then
      patchelf --set-rpath "$rpath" "$elf"
    fi
  done < "$LLVM2_STAGE/elf.list"
}

# Build the collection RPMs from the staged tree.
build_collection_rpms() {
  export LLVM2_STAGE
  rpmbuild -bb --nodeps \
    --define "llvm_release ${LLVM_RELEASE}" \
    --define "llvm2_version ${LLVM2_VERSION}" \
    --define "_topdir ${LLVM2_TOPDIR}" \
    packages/llvm2/wisteriabg-llvm-23.spec
  mkdir -p "$OUT_DIR"
  cp -a "$LLVM2_TOPDIR"/RPMS/"${BUILD_ARCH}"/"${LLVM2_TOOLSET}"-*.rpm "$OUT_DIR"/
}

# Unpack, prune, relocate, patchelf, and package the distro LLVM RPMs.
build_llvm2() {
  BUILD_ARCH="${BUILD_ARCH:-x86_64}"
  : "${TARGET_ARCHS:?Set TARGET_ARCHS to the pipeline target architectures}"
  : "${OUT_DIR:?Set OUT_DIR to the RPM output directory}"
  LLVM2_WORKDIR="${LLVM2_WORKDIR:-/tmp/llvm2-${BUILD_ARCH}}"
  LLVM2_RPMDIR="${LLVM2_WORKDIR}/rpms"
  LLVM2_UNPACK="${LLVM2_WORKDIR}/unpack"
  LLVM2_STAGE="${LLVM2_WORKDIR}/stage"
  LLVM2_TOPDIR="${LLVM2_WORKDIR}/rpmbuild"
  rm -rf "$LLVM2_WORKDIR"
  mkdir -p "$LLVM2_UNPACK" "$LLVM2_STAGE" \
    "$LLVM2_TOPDIR"/{BUILD,RPMS,SOURCES,SPECS,SRPMS} "$OUT_DIR"

  keep_backends
  download_and_unpack_build_packages
  download_and_unpack_target_compiler_rt
  # Restore host-arch metadata after the target compiler-rt downloads.
  dnf clean all
  # Install the build-arch packages so ldd can resolve host libraries such as libedit.
  dnf -y install "$LLVM2_RPMDIR"/*.rpm
  relocate_unpacked_tree
  prune_static_backends
  copy_root_libs
  patchelf_collection
  build_collection_rpms
}

# Install the stock compilers and the target headers and libraries.
verify_install_deps() {
  dnf -y install clang gcc glibc-devel libgcc file rpm
}

# Confirm stock clang is a TARGET_ARCH binary before installing the toolset.
check_stock_clang() {
  file -L /usr/bin/clang | grep -q "$target_file"
}

# Read the collection major from the built runtime RPM.
detect_built_llvm2_release() {
  local rpm name
  local rpms=()
  shopt -s nullglob
  rpms=("$OUT_DIR"/wisteriabg-llvm-*-runtime-*.rpm)
  shopt -u nullglob
  if [ "${#rpms[@]}" -eq 0 ]; then
    echo "llvm2 runtime RPM is missing from $OUT_DIR" >&2
    exit 1
  fi
  rpm="${rpms[0]}"
  name="${rpm##*/}"
  name="${name#wisteriabg-llvm-}"
  set_llvm2_release "${name%%-runtime-*}"
}

# Install the built collection RPMs without replacing /usr/bin/clang.
install_llvm2_toolset() {
  local rpms=()
  local rpm
  for rpm in "$OUT_DIR"/"${LLVM2_TOOLSET}"-*.rpm; do
    case "$rpm" in
      *debuginfo*|*debugsource*) continue ;;
    esac
    rpms+=("$rpm")
  done
  rpm -Uvh --ignorearch --nosignature --nodigest "${rpms[@]}"
  rpm -q "${LLVM2_TOOLSET}-filesystem" "${LLVM2_TOOLSET}-libs" \
    "${LLVM2_TOOLSET}-llvm" "${LLVM2_TOOLSET}-devel" "${LLVM2_TOOLSET}-static" \
    "${LLVM2_TOOLSET}-clang" "${LLVM2_TOOLSET}-clang-libs" \
    "${LLVM2_TOOLSET}-clang-resource-filesystem" "${LLVM2_TOOLSET}-lld" \
    "${LLVM2_TOOLSET}-compiler-rt" "${LLVM2_TOOLSET}-runtime" \
    "${LLVM2_TOOLSET}-buildroot" >/dev/null
  file -L /usr/bin/clang | grep -q "$target_file"
}

# Enable the collection and check the host tools, backends, and a hello binary.
verify_llvm2_toolchain() {
  local backend kept
  test -f "${CROSSBUILD_PREFIX}/bin/clang.cfg"
  grep -q -- "--target=${TARGET_ARCH}-redhat-linux" "${CROSSBUILD_PREFIX}/bin/clang.cfg"
  . "${CROSSBUILD_ROOT}/enable"
  file -L /usr/bin/clang | grep -q "$target_file"
  file -L "$(command -v clang)" | grep -q "$build_file"
  file -L "$(command -v ld)" | grep -q "$build_file"
  test "$(clang -dumpmachine)" = "${TARGET_ARCH}-redhat-linux"
  llvm-config --version >/dev/null
  keep_backends
  for kept in $LLVM2_KEEP_BACKENDS; do
    test -f "${CROSSBUILD_PREFIX}/lib/libLLVM${kept}CodeGen.a"
  done
  for backend in $LLVM2_ALL_BACKENDS; do
    backend_kept "$backend" && continue
    if [ -e "${CROSSBUILD_PREFIX}/lib/libLLVM${backend}CodeGen.a" ]; then
      echo "unexpected static backend ${backend}" >&2
      exit 1
    fi
  done
  printf 'define i32 @main() {\n  ret i32 0\n}\n' > hello.ll
  llc -mtriple="${TARGET_ARCH}-redhat-linux" -filetype=obj hello.ll -o hello-target.o
  llc -mtriple=bpf -filetype=obj hello.ll -o hello-bpf.o
  printf 'int main(void){return 0;}\n' > hello.c
  clang hello.c -o hello
  file hello | grep -q "$target_file"
}

verify_llvm2() {
  BUILD_ARCH="${BUILD_ARCH:-x86_64}"
  : "${TARGET_ARCH:?Set TARGET_ARCH to the container architecture}"
  : "${TARGET_ARCHS:?Set TARGET_ARCHS to the pipeline target architectures}"
  : "${OUT_DIR:?Set OUT_DIR to the RPM output directory}"
  target_file="$(get_target_file)"
  build_file="$(get_build_file)"
  verify_install_deps
  detect_built_llvm2_release
  check_stock_clang
  install_llvm2_toolset
  verify_llvm2_toolchain
}
