#!/bin/bash
# Build, smoke-test, and optionally push a wisteriabg/llvm distro image from llvm2 artifacts.
set -euo pipefail

cd "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

RUN_ID="${RUN_ID:-53265564279}"
GITHUB_REPO="${GITHUB_REPO:-sergey-safarov/crossbuild}"
DISTRO="${DISTRO:-fc45}"
SKIP_DOWNLOAD=0
PUSH=0
IMAGE="${IMAGE:-}"
WORKDIR="${WORKDIR:-}"
BASE_IMAGE=
LLVM_RELEASE=

usage() {
  cat <<'EOF'
Usage: scripts/llvm2/fc45-image.sh [--distro ID] [--run-id ID] [--skip-download] [--push]

Download llvm2 artifacts for one distro, build the multi-arch image, and smoke-test
linux/amd64 and linux/arm64. Distro IDs: fc45, el9, alma9, rocky9, rhel9, el10,
alma10, rocky10, rhel10. Pass --push to publish wisteriabg/llvm:<distro>.
EOF
}

set_distro() {
  case "$DISTRO" in
    fc45) BASE_IMAGE=fedora:45 ;;
    el9) BASE_IMAGE=quay.io/centos/centos:stream9 ;;
    alma9) BASE_IMAGE=almalinux:9 ;;
    rocky9) BASE_IMAGE=rockylinux:9 ;;
    rhel9) BASE_IMAGE=registry.access.redhat.com/ubi9/ubi:9.9 ;;
    el10) BASE_IMAGE=quay.io/centos/centos:stream10 ;;
    alma10) BASE_IMAGE=almalinux:10 ;;
    rocky10) BASE_IMAGE=rockylinux:10 ;;
    rhel10) BASE_IMAGE=registry.access.redhat.com/ubi10/ubi:10.3 ;;
    *)
      echo "unsupported distro: $DISTRO" >&2
      usage >&2
      exit 1
      ;;
  esac
  if [ -z "$IMAGE" ]; then
    IMAGE="wisteriabg/llvm:${DISTRO}"
  fi
  if [ -z "$WORKDIR" ]; then
    WORKDIR="out/llvm-image/${DISTRO}"
  fi
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --distro)
      DISTRO="${2:?--distro requires a value}"
      shift 2
      ;;
    --run-id)
      RUN_ID="${2:?--run-id requires a value}"
      shift 2
      ;;
    --skip-download)
      SKIP_DOWNLOAD=1
      shift
      ;;
    --push)
      PUSH=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "unknown argument: $1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

need_cmd() {
  command -v "$1" >/dev/null 2>&1 || {
    echo "$1 is required" >&2
    exit 1
  }
}

need_cmd docker
set_distro

X86_DIR="${WORKDIR}/x86_64"
AARCH64_DIR="${WORKDIR}/aarch64"
CONTEXT_DIR="${WORKDIR}/context"

download_artifact() {
  local name="$1"
  local dest="$2"
  need_cmd gh
  rm -rf "$dest"
  mkdir -p "$dest"
  gh run download "$RUN_ID" --repo "$GITHUB_REPO" -n "$name" -D "$dest"
}

detect_llvm_release() {
  local dir="$1"
  local rpm name
  local rpms=()
  shopt -s nullglob
  rpms=("$dir"/wisteriabg-llvm-*-runtime-*.rpm)
  shopt -u nullglob
  if [ "${#rpms[@]}" -eq 0 ]; then
    echo "llvm2 runtime RPM is missing from $dir" >&2
    exit 1
  fi
  rpm="${rpms[0]}"
  name="${rpm##*/}"
  name="${name#wisteriabg-llvm-}"
  LLVM_RELEASE="${name%%-runtime-*}"
  case "$LLVM_RELEASE" in
    [0-9]*) ;;
    *)
      echo "cannot read LLVM release from $rpm" >&2
      exit 1
      ;;
  esac
}

require_rpm_set() {
  local dir="$1"
  local arch="$2"
  local missing=0
  local pkg
  for pkg in \
    filesystem libs llvm devel static \
    clang clang-libs clang-devel clang-resource-filesystem \
    clang-analyzer clang-tools-extra \
    lld lld-libs lld-devel compiler-rt runtime buildroot
  do
    if ! compgen -G "${dir}/wisteriabg-llvm-${LLVM_RELEASE}-${pkg}-"[0-9]*.${arch}.rpm >/dev/null; then
      echo "missing wisteriabg-llvm-${LLVM_RELEASE}-${pkg} ${arch} RPM in ${dir}" >&2
      missing=1
    fi
  done
  if [ "$missing" -ne 0 ]; then
    exit 1
  fi
}

stage_context() {
  rm -rf "$CONTEXT_DIR"
  mkdir -p "${CONTEXT_DIR}/rpms/amd64" "${CONTEXT_DIR}/rpms/arm64"
  cp -a docker/llvm/Dockerfile "${CONTEXT_DIR}/Dockerfile"
  cp -a "${X86_DIR}"/wisteriabg-llvm-"${LLVM_RELEASE}"-*.rpm "${CONTEXT_DIR}/rpms/amd64/"
  cp -a "${AARCH64_DIR}"/wisteriabg-llvm-"${LLVM_RELEASE}"-*.rpm "${CONTEXT_DIR}/rpms/arm64/"
}

docker_build() {
  docker build \
    --platform "$1" \
    --build-arg "BASE_IMAGE=${BASE_IMAGE}" \
    --build-arg "LLVM_RELEASE=${LLVM_RELEASE}" \
    -t "$2" \
    "$CONTEXT_DIR"
}

smoke_test() {
  local platform="$1"
  local machine="$2"
  local clang_arch="$3"
  local hello_arch="$4"
  local tag="$5"
  local prefix="/opt/crossbuild/llvm-${LLVM_RELEASE}"

  docker run --rm --platform "$platform" "$tag" bash -lc '
    set -euo pipefail
    test "$(command -v clang)" = '"${prefix}"'/root/usr/bin/clang
    file -L /usr/bin/clang | grep -q "'"${clang_arch}"'"
    file -L "$(command -v clang)" | grep -q "'"${clang_arch}"'"
    grep -q -- "--target='"${machine}"'" '"${prefix}"'/root/usr/bin/clang.cfg
    test "$(clang -dumpmachine)" = "'"${machine}"'-gnu"
    printf "int main(void){return 0;}\n" > hello.c
    clang hello.c -o hello
    file hello | grep -q "'"${hello_arch}"'"
    printf "define i32 @main() {\n  ret i32 0\n}\n" > hello.ll
    llc -mtriple=bpf -filetype=obj hello.ll -o hello-bpf.o
  '
}

if [ "$SKIP_DOWNLOAD" -eq 0 ]; then
  download_artifact "llvm2-${DISTRO}-x86_64" "$X86_DIR"
  download_artifact "llvm2-${DISTRO}-aarch64" "$AARCH64_DIR"
fi

detect_llvm_release "$X86_DIR"
require_rpm_set "$X86_DIR" x86_64
require_rpm_set "$AARCH64_DIR" aarch64
stage_context

# Load each platform image locally so smoke tests can run before a registry push.
docker_build linux/amd64 "${IMAGE}-amd64"
docker_build linux/arm64 "${IMAGE}-arm64"

smoke_test linux/amd64 x86_64-redhat-linux x86-64 x86-64 "${IMAGE}-amd64"
smoke_test linux/arm64 aarch64-redhat-linux aarch64 aarch64 "${IMAGE}-arm64"

if [ "$PUSH" -eq 1 ]; then
  docker buildx build \
    --platform linux/amd64,linux/arm64 \
    --build-arg "BASE_IMAGE=${BASE_IMAGE}" \
    --build-arg "LLVM_RELEASE=${LLVM_RELEASE}" \
    -t "$IMAGE" \
    --push \
    "$CONTEXT_DIR"
fi
