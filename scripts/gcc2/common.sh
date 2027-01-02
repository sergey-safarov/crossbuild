# Shared helpers for the gcc2 build-arch GCC rebuild pipeline.
# Family scripts source this file after defining install_deps and prepare_sysroot.

GCC2_MAJOR=
GCC2_VERSION=
GCC2_TOOLSET=
CROSSBUILD_ROOT=
CROSSBUILD_PREFIX=
CROSSBUILD_LIBDIR=
GCC2_GCC_PATCH=
GCC2_BINUTILS_PATCH=
GCC2_GCC_SRPM=gcc
GCC2_BINUTILS_SRPM=binutils
GCC2_GCC_SPEC=gcc.spec
GCC2_BINUTILS_SPEC=binutils.spec

# Set the collection prefix and package names from the distro GCC major.
set_gcc2_release() {
  GCC2_MAJOR=$1
  CROSSBUILD_ROOT=/opt/crossbuild/gcc-${GCC2_MAJOR}
  CROSSBUILD_PREFIX=${CROSSBUILD_ROOT}/root/usr
  CROSSBUILD_LIBDIR=${CROSSBUILD_ROOT}/buildroot/lib64
  GCC2_TOOLSET=wisteriabg-gcc-${GCC2_MAJOR}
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

# Return the single matching source RPM path, or fail.
find_srpm() {
  local pattern=$1
  local matches=()
  shopt -s nullglob
  matches=($pattern)
  shopt -u nullglob
  if [ "${#matches[@]}" -ne 1 ]; then
    echo "expected one source RPM matching $pattern" >&2
    exit 1
  fi
  printf '%s\n' "${matches[0]}"
}

# Fetch gcc and binutils source RPMs unless they are already present.
download_srpms() {
  mkdir -p srpm
  shopt -s nullglob
  local gcc_srpms=(srpm/"${GCC2_GCC_SRPM}"-*.src.rpm)
  local binutils_srpms=(srpm/"${GCC2_BINUTILS_SRPM}"-*.src.rpm)
  shopt -u nullglob
  [ "${#gcc_srpms[@]}" -gt 0 ] || dnf -y download --source --destdir=srpm "$GCC2_GCC_SRPM"
  [ "${#binutils_srpms[@]}" -gt 0 ] || dnf -y download --source --destdir=srpm "$GCC2_BINUTILS_SRPM"
}

# Install the source RPMs and apply the gcc2 spec patches.
unpack_and_patch() {
  local gcc_srpm binutils_srpm
  rm -rf "$HOME/rpmbuild"
  gcc_srpm="$(find_srpm "srpm/${GCC2_GCC_SRPM}-*.src.rpm")"
  binutils_srpm="$(find_srpm "srpm/${GCC2_BINUTILS_SRPM}-*.src.rpm")"
  rpm -i "$binutils_srpm"
  rpm -i "$gcc_srpm"
  patch -p0 "$HOME/rpmbuild/SPECS/$GCC2_BINUTILS_SPEC" < "$GCC2_BINUTILS_PATCH"
  patch -p0 "$HOME/rpmbuild/SPECS/$GCC2_GCC_SPEC" < "$GCC2_GCC_PATCH"
  GCC2_VERSION="$(rpm -qp --qf '%{VERSION}' "$gcc_srpm")"
  test -n "$GCC2_VERSION"
}

# Create unprefixed as/ld links for --with-build-time-tools.
# GCC looks for ar, as, ld, nm, ranlib, and strip in that directory.
write_build_tools() {
  local tool src
  GCC2_BUILD_TOOLS="${GCC2_WORKDIR}/tools-${TARGET_ARCH}"
  rm -rf "$GCC2_BUILD_TOOLS"
  mkdir -p "$GCC2_BUILD_TOOLS"
  for tool in ar as ld nm objcopy objdump ranlib strip readelf; do
    src="$GCC2_STAGE${CROSSBUILD_PREFIX}/bin/${TARGET_ARCH}-redhat-linux-${tool}"
    test -e "$src"
    ln -sfn "$src" "$GCC2_BUILD_TOOLS/${tool}"
  done
  export GCC2_BUILD_TOOLS
}

# Build one target's binutils and gcc into the staging prefix.
build_one_target() {
  TARGET_ARCH=$1
  export TARGET_ARCH
  prepare_sysroot
  rpmbuild -bi --nodeps --define "target_arch ${TARGET_ARCH}" \
    "$HOME/rpmbuild/SPECS/${GCC2_BINUTILS_SPEC}"
  test -x "$GCC2_STAGE${CROSSBUILD_PREFIX}/bin/${TARGET_ARCH}-redhat-linux-as"
  write_build_tools
  rpmbuild -bi --nodeps --define "target_arch ${TARGET_ARCH}" \
    "$HOME/rpmbuild/SPECS/${GCC2_GCC_SPEC}"
  test -x "$GCC2_STAGE${CROSSBUILD_PREFIX}/bin/${TARGET_ARCH}-redhat-linux-gcc"
}

# Write the collection enable script into the staging tree.
write_enable() {
  mkdir -p "$GCC2_STAGE${CROSSBUILD_ROOT}"
  cat > "$GCC2_STAGE${CROSSBUILD_ROOT}/enable" << EOF
export PATH=${CROSSBUILD_PREFIX}/bin\${PATH:+:\$PATH}
export MANPATH=${CROSSBUILD_PREFIX}/share/man\${MANPATH:+:\$MANPATH}
EOF
}

# Copy host libraries needed to run the staged build-arch tools.
copy_root_libs() {
  local loader elf lib build_file
  loader="$(get_build_loader)"
  build_file="$(get_build_file)"
  mkdir -p "$GCC2_STAGE${CROSSBUILD_LIBDIR}"
  cp -a "$loader" "$GCC2_STAGE${CROSSBUILD_LIBDIR}/"
  find "$GCC2_STAGE${CROSSBUILD_PREFIX}" -type f -exec file {} + |
    awk -F: '/ELF [0-9]+-bit.*(executable|shared object)/ {print $1}' |
    while read -r elf; do
      # file without -b includes the path; /tmp/gcc2-aarch64 would match aarch64.
      file -b "$elf" | grep -q "$build_file" || continue
      printf '%s\n' "$elf"
    done > "$GCC2_STAGE/elf.list"
  while read -r elf; do
    if ldd "$elf" | grep -q 'not found'; then
      echo "unresolved libraries for $elf" >&2
      ldd "$elf" >&2
      exit 1
    fi
    ldd "$elf" | awk '/=> \// {print $3} /^\// {print $1}'
  done < "$GCC2_STAGE/elf.list" | sort -u | while read -r lib; do
    [ -e "$lib" ] || continue
    case "$lib" in
      "$GCC2_STAGE${CROSSBUILD_PREFIX}"/*) continue ;;
    esac
    [ -e "$GCC2_STAGE${CROSSBUILD_LIBDIR}/$(basename "$lib")" ] && continue
    cp -aL "$lib" "$GCC2_STAGE${CROSSBUILD_LIBDIR}/"
  done
  if [ -f "$GCC2_STAGE${CROSSBUILD_LIBDIR}/libstdc++.so.6" ]; then
    loader_base="$(basename "$(get_build_loader)")"
    shopt -s nullglob
    for lib in "$GCC2_STAGE${CROSSBUILD_LIBDIR}"/*; do
      [ -f "$lib" ] || continue
      [ "$(basename "$lib")" = "$loader_base" ] && continue
      if file "$lib" | grep -q 'shared object'; then
        patchelf --set-rpath '$ORIGIN' "$lib"
      fi
    done
    shopt -u nullglob
  fi
}

# Point staged build-arch ELFs at the copied loader and libraries.
patchelf_collection() {
  local elf interp rpath
  interp="${CROSSBUILD_LIBDIR}/$(basename "$(get_build_loader)")"
  rpath="${CROSSBUILD_LIBDIR}"
  while read -r elf; do
    if patchelf --print-interpreter "$elf" >/dev/null 2>&1; then
      patchelf --set-interpreter "$interp" --set-rpath "$rpath" "$elf"
    elif file "$elf" | grep -q 'shared object'; then
      patchelf --set-rpath "$rpath" "$elf"
    fi
  done < "$GCC2_STAGE/elf.list"
}

# Build the runtime and buildroot RPMs from the staged tree.
build_collection_rpms() {
  export GCC2_STAGE
  rpmbuild -bb --nodeps \
    --define "gcc_major ${GCC2_MAJOR}" \
    --define "gcc2_version ${GCC2_VERSION}" \
    --define "_topdir ${GCC2_TOPDIR}" \
    packages/gcc2/wisteriabg-gcc.spec
  mkdir -p "$OUT_DIR"
  cp -a "$GCC2_TOPDIR"/RPMS/"${BUILD_ARCH}"/"${GCC2_TOOLSET}"-*.rpm "$OUT_DIR"/
}

# Rebuild every non-native pipeline target into one gcc2 RPM set.
build_gcc2() {
  local target
  BUILD_ARCH="${BUILD_ARCH:-x86_64}"
  : "${TARGET_ARCHS:?Set TARGET_ARCHS to the pipeline target architectures}"
  : "${OUT_DIR:?Set OUT_DIR to the RPM output directory}"
  : "${GCC2_MAJOR:?Set GCC2_MAJOR to the distro GCC major}"
  : "${GCC2_GCC_PATCH:?Set GCC2_GCC_PATCH}"
  : "${GCC2_BINUTILS_PATCH:?Set GCC2_BINUTILS_PATCH}"
  set_gcc2_release "$GCC2_MAJOR"
  GCC2_WORKDIR="${GCC2_WORKDIR:-/tmp/gcc2-${BUILD_ARCH}}"
  GCC2_STAGE="${GCC2_WORKDIR}/stage"
  GCC2_TOPDIR="${GCC2_WORKDIR}/rpmbuild"
  rm -rf "$GCC2_WORKDIR"
  mkdir -p "$GCC2_STAGE${CROSSBUILD_PREFIX}/bin" \
    "$GCC2_TOPDIR"/{BUILD,RPMS,SOURCES,SPECS,SRPMS} "$OUT_DIR"
  export GCC2_STAGE

  download_srpms
  unpack_and_patch
  for target in $TARGET_ARCHS; do
    [ "$target" = "$BUILD_ARCH" ] && continue
    build_one_target "$target"
  done
  write_enable
  find "$GCC2_STAGE${CROSSBUILD_ROOT}" -type d -name .build-id -prune -exec rm -rf {} +
  copy_root_libs
  patchelf_collection
  build_collection_rpms
}

# Install the stock compiler and the target headers and libraries.
verify_install_deps() {
  dnf -y install gcc glibc-devel file rpm
}

# Confirm stock gcc is a TARGET_ARCH binary before installing the toolset.
check_stock_gcc() {
  file /usr/bin/gcc | grep -q "$target_file"
}

# Read the collection major from the built runtime RPM.
detect_built_gcc2_release() {
  local rpm name
  local rpms=()
  shopt -s nullglob
  rpms=("$OUT_DIR"/wisteriabg-gcc-*-runtime-*.rpm)
  shopt -u nullglob
  if [ "${#rpms[@]}" -eq 0 ]; then
    echo "gcc2 runtime RPM is missing from $OUT_DIR" >&2
    exit 1
  fi
  rpm="${rpms[0]}"
  name="${rpm##*/}"
  name="${name#wisteriabg-gcc-}"
  set_gcc2_release "${name%%-runtime-*}"
}

# Install the built collection RPMs without replacing /usr/bin/gcc.
install_gcc2_toolset() {
  local rpms=()
  local rpm
  for rpm in "$OUT_DIR"/"${GCC2_TOOLSET}"-*.rpm; do
    case "$rpm" in
      *debuginfo*|*debugsource*) continue ;;
    esac
    rpms+=("$rpm")
  done
  rpm -Uvh --ignorearch --nosignature --nodigest "${rpms[@]}"
  file /usr/bin/gcc | grep -q "$target_file"
}

# Enable the collection and check the host tools, triplet, and a hello binary.
verify_gcc2_toolchain() {
  local arch
  test -L "${CROSSBUILD_PREFIX}/bin/gcc"
  test "$(readlink "${CROSSBUILD_PREFIX}/bin/gcc")" = "${TARGET_ARCH}-redhat-linux-gcc"
  . "${CROSSBUILD_ROOT}/enable"
  file /usr/bin/gcc | grep -q "$target_file"
  file -L "$(command -v gcc)" | grep -q "$build_file"
  file -L "$(command -v cc)" | grep -q "$build_file"
  file -L "$(command -v as)" | grep -q "$build_file"
  file -L "$(command -v ld)" | grep -q "$build_file"
  file -L "$(gcc -print-prog-name=cc1)" | grep -q "$build_file"
  test "$(gcc -dumpmachine)" = "${TARGET_ARCH}-redhat-linux"
  for arch in $TARGET_ARCHS; do
    [ "$arch" = "$BUILD_ARCH" ] && continue
    test -x "${CROSSBUILD_PREFIX}/bin/${arch}-redhat-linux-gcc"
    test -x "${CROSSBUILD_PREFIX}/bin/${arch}-redhat-linux-as"
  done
  printf 'int main(void){return 0;}\n' > hello.c
  gcc hello.c -o hello
  file hello | grep -q "$target_file"
}

verify_gcc2() {
  BUILD_ARCH="${BUILD_ARCH:-x86_64}"
  : "${TARGET_ARCH:?Set TARGET_ARCH to the container architecture}"
  : "${TARGET_ARCHS:?Set TARGET_ARCHS to the pipeline target architectures}"
  : "${OUT_DIR:?Set OUT_DIR to the RPM output directory}"
  target_file="$(get_target_file)"
  build_file="$(get_build_file)"
  verify_install_deps
  detect_built_gcc2_release
  check_stock_gcc
  install_gcc2_toolset
  verify_gcc2_toolchain
}
