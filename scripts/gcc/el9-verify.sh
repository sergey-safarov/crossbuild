#!/bin/bash
set -euo pipefail
cd "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BUILD_ARCH="${BUILD_ARCH:-x86_64}"
toolset="wisteriabg-gcc-11-${BUILD_ARCH}"
case "$TARGET_ARCH" in
  x86_64) target_file=x86-64; target_linker=lib64/ld-linux-x86-64.so.2 ;;
  aarch64) target_file=aarch64; target_linker=lib/ld-linux-aarch64.so.1 ;;
  ppc64le) target_file=PowerPC; target_linker=lib64/ld64.so.2 ;;
  s390x) target_file='S/390'; target_linker=lib/ld64.so.1 ;;
  *) echo "unsupported TARGET_ARCH=$TARGET_ARCH" >&2; exit 1 ;;
esac
case "$BUILD_ARCH" in
  x86_64) build_file=x86-64 ;;
  aarch64) build_file=aarch64 ;;
  *) echo "unsupported BUILD_ARCH=$BUILD_ARCH" >&2; exit 1 ;;
esac
dnf -y install dnf-plugins-core
if dnf -q repolist --all | awk '{print $1}' | grep -qx crb; then
  dnf config-manager --set-enabled crb
fi
dnf -y install gcc file rpm cpio
sysroot="/usr/${TARGET_ARCH}-redhat-linux/sys-root/el9"
mkdir -p /tmp/sysroot-rpms "$sysroot"
dnf clean all
dnf -y download --forcearch="$TARGET_ARCH" --destdir=/tmp/sysroot-rpms glibc glibc-devel kernel-headers libgcc
if [ -n "$(dnf -q --forcearch="$TARGET_ARCH" repoquery --available --qf '%{name}' "glibc-headers.${TARGET_ARCH}" || true)" ]; then
  dnf -y download --forcearch="$TARGET_ARCH" --destdir=/tmp/sysroot-rpms glibc-headers
fi
find /tmp/sysroot-rpms -maxdepth 1 -type f -name '*.rpm' ! -name "*.${TARGET_ARCH}.rpm" ! -name '*.noarch.rpm' -delete
for rpm in /tmp/sysroot-rpms/*.rpm; do
  rpm2cpio "$rpm" | (cd "$sysroot" && cpio -idmu --quiet)
done
if [ -d "$sysroot/lib64" ] && [ ! -L "$sysroot/lib64" ]; then
  mkdir -p "$sysroot/usr/lib64"
  cp -a "$sysroot/lib64/." "$sysroot/usr/lib64/"
  rm -rf "$sysroot/lib64"
fi
if [ -d "$sysroot/lib" ] && [ ! -L "$sysroot/lib" ]; then
  mkdir -p "$sysroot/usr/lib"
  cp -a "$sysroot/lib/." "$sysroot/usr/lib/"
  rm -rf "$sysroot/lib"
fi
ln -sfn usr/lib64 "$sysroot/lib64"
ln -sfn usr/lib "$sysroot/lib"
test -f "$sysroot/usr/lib64/crt1.o"
test -f "$sysroot/usr/include/stdio.h"
test -e "$sysroot/lib64/libc.so.6"
test -e "$sysroot/$target_linker"
file /usr/bin/gcc | grep -q "$build_file"
rpm -Uvh --ignorearch --nosignature --nodigest "$OUT_DIR"/"${toolset}"-*.rpm
file /usr/bin/gcc | grep -q "$build_file"
. "/opt/crossbuild/${BUILD_ARCH}-${TARGET_ARCH}/enable"
file /usr/bin/gcc | grep -q "$build_file"
file -L "$(command -v gcc)" | grep -q "$build_file"
file -L "$(command -v as)" | grep -q "$build_file"
file -L "$(command -v ld)" | grep -q "$build_file"
file -L "$(gcc -print-prog-name=cc1)" | grep -q "$build_file"
test "$(gcc -dumpmachine)" = "${TARGET_ARCH}-redhat-linux"
printf 'int main(void){return 0;}\n' > hello.c
gcc --sysroot="$sysroot" hello.c -o hello
file hello | grep -q "$target_file"
