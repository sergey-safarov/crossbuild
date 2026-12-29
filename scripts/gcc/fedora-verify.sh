#!/bin/bash
set -euo pipefail
cd "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BUILD_ARCH="${BUILD_ARCH:-x86_64}"
toolset="wisteriabg-gcc-16-${BUILD_ARCH}"
case "$TARGET_ARCH" in
  x86_64) target_file=x86-64 ;;
  aarch64) target_file=aarch64 ;;
  ppc64le) target_file=PowerPC ;;
  s390x) target_file='S/390' ;;
  *) echo "unsupported TARGET_ARCH=$TARGET_ARCH" >&2; exit 1 ;;
esac
case "$BUILD_ARCH" in
  x86_64) build_file=x86-64 ;;
  aarch64) build_file=aarch64 ;;
  *) echo "unsupported BUILD_ARCH=$BUILD_ARCH" >&2; exit 1 ;;
esac
sysroot="/usr/${TARGET_ARCH}-redhat-linux/sys-root/fc45"
dnf -y install gcc file rpm "sysroot-${TARGET_ARCH}-fc45-glibc"
test -f "$sysroot/usr/include/stdio.h"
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
