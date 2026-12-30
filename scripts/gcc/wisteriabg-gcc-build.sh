#!/bin/bash
# Build the shared noarch wisteriabg-gcc RPM for one distribution.
# DIST_OUT_DIR is out/<dist_name>/<dist_release> and TARGET_ARCHS lists the
# target architectures. One copy goes to $DIST_OUT_DIR/<target-arch>/,
# shared by every build/target pair below that directory.
# Optional TARGET_OUT_SUBDIR adds a level after <target-arch>, for example gcc.
set -euo pipefail

# Run from the repository root so package and output paths stay relative.
cd "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

# rpm-build ships in the UBI repositories, so RHEL needs no subscription.
install_deps() {
  command -v rpmbuild >/dev/null || dnf -y install rpm-build
}

build_rpm() {
  local src="$PWD/packages/wisteriabg-gcc"
  rpmbuild -bb --define "_topdir ${topdir}" --define "_sourcedir ${src}" \
    "$src/wisteriabg-gcc.spec"
}

# Place one RPM in each target directory, replacing any older build.
install_rpms() {
  local target dir
  for target in $TARGET_ARCHS; do
    dir="${DIST_OUT_DIR}/${target}${TARGET_OUT_SUBDIR:+/${TARGET_OUT_SUBDIR}}"
    mkdir -p "$dir"
    rm -f "$dir"/wisteriabg-gcc-*.noarch.rpm
    cp -a "$topdir"/RPMS/noarch/wisteriabg-gcc-*.noarch.rpm "$dir"/
    ls "$dir"/wisteriabg-gcc-*.noarch.rpm
  done
}

main() {
  : "${DIST_OUT_DIR:?Set DIST_OUT_DIR, for example out/fc/45}"
  : "${TARGET_ARCHS:?Set TARGET_ARCHS, for example \"x86_64 aarch64\"}"
  topdir="$(mktemp -d)"
  trap 'rm -rf "$topdir"' EXIT

  install_deps
  build_rpm
  install_rpms
}

main "$@"
