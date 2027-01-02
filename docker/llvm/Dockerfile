FROM fedora:45

ARG TARGETARCH

COPY rpms/${TARGETARCH}/ /tmp/llvm2-rpms/

RUN bash -lc '\
  set -euo pipefail; \
  dnf -y install clang gcc glibc-devel libgcc make file; \
  rpms=(); \
  for rpm in /tmp/llvm2-rpms/wisteriabg-llvm-23-*.rpm; do \
    case "$rpm" in \
      *debuginfo*|*debugsource*) continue ;; \
    esac; \
    rpms+=("$rpm"); \
  done; \
  test "${#rpms[@]}" -gt 0; \
  rpm -Uvh --ignorearch --nosignature --nodigest "${rpms[@]}"; \
  case "$TARGETARCH" in \
    amd64) triple=x86_64-redhat-linux ;; \
    arm64) triple=aarch64-redhat-linux ;; \
    *) echo "unsupported TARGETARCH=$TARGETARCH" >&2; exit 1 ;; \
  esac; \
  grep -q -- "--target=${triple}" /opt/crossbuild/llvm-23/root/usr/bin/clang.cfg; \
  rm -rf /tmp/llvm2-rpms; \
  dnf clean all'

ENV PATH=/opt/crossbuild/llvm-23/root/usr/bin:$PATH

WORKDIR /work

CMD ["/bin/bash"]
