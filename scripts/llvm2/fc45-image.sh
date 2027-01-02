#!/bin/bash
# Build, smoke-test, and optionally push wisteriabg/llvm:fc45 from llvm2 artifacts.
set -euo pipefail

cd "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

RUN_ID="${RUN_ID:-53265564279}"
GITHUB_REPO="${GITHUB_REPO:-sergey-safarov/crossbuild}"
IMAGE="${IMAGE:-wisteriabg/llvm:fc45}"
SKIP_DOWNLOAD=0
PUSH=0
WORKDIR="${WORKDIR:-out/llvm-image/fc45}"

usage() {
  cat <<'EOF'
Usage: scripts/llvm2/fc45-image.sh [--run-id ID] [--skip-download] [--push]

Download Fedora 45 llvm2 artifacts, build the multi-arch image, and smoke-test
linux/amd64 and linux/arm64. Pass --push to publish wisteriabg/llvm:fc45.
EOF
}

while [ "$#" -gt 0 ]; do
  case "$1" in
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
    if ! compgen -G "${dir}/wisteriabg-llvm-23-${pkg}-"[0-9]*.${arch}.rpm >/dev/null; then
      echo "missing wisteriabg-llvm-23-${pkg} ${arch} RPM in ${dir}" >&2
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
  cp -a "${X86_DIR}"/wisteriabg-llvm-23-*.rpm "${CONTEXT_DIR}/rpms/amd64/"
  cp -a "${AARCH64_DIR}"/wisteriabg-llvm-23-*.rpm "${CONTEXT_DIR}/rpms/arm64/"
}

smoke_test() {
  local platform="$1"
  local machine="$2"
  local clang_arch="$3"
  local hello_arch="$4"
  local tag="$5"

  docker run --rm --platform "$platform" "$tag" bash -lc '
    set -euo pipefail
    test "$(command -v clang)" = /opt/crossbuild/llvm-23/root/usr/bin/clang
    file -L /usr/bin/clang | grep -q "'"${clang_arch}"'"
    file -L "$(command -v clang)" | grep -q "'"${clang_arch}"'"
    grep -q -- "--target='"${machine}"'" /opt/crossbuild/llvm-23/root/usr/bin/clang.cfg
    test "$(clang -dumpmachine)" = "'"${machine}"'-gnu"
    printf "int main(void){return 0;}\n" > hello.c
    clang hello.c -o hello
    file hello | grep -q "'"${hello_arch}"'"
    printf "define i32 @main() {\n  ret i32 0\n}\n" > hello.ll
    llc -mtriple=bpf -filetype=obj hello.ll -o hello-bpf.o
  '
}

if [ "$SKIP_DOWNLOAD" -eq 0 ]; then
  download_artifact llvm2-fc45-x86_64 "$X86_DIR"
  download_artifact llvm2-fc45-aarch64 "$AARCH64_DIR"
fi

require_rpm_set "$X86_DIR" x86_64
require_rpm_set "$AARCH64_DIR" aarch64
stage_context

# Load each platform image locally so smoke tests can run before a registry push.
docker build --platform linux/amd64 -t "${IMAGE}-amd64" "$CONTEXT_DIR"
docker build --platform linux/arm64 -t "${IMAGE}-arm64" "$CONTEXT_DIR"

smoke_test linux/amd64 x86_64-redhat-linux x86-64 x86-64 "${IMAGE}-amd64"
smoke_test linux/arm64 aarch64-redhat-linux aarch64 aarch64 "${IMAGE}-arm64"

if [ "$PUSH" -eq 1 ]; then
  docker buildx build \
    --platform linux/amd64,linux/arm64 \
    -t "$IMAGE" \
    --push \
    "$CONTEXT_DIR"
fi
