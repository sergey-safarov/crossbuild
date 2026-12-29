#!/bin/bash
set -euo pipefail
if [ "${1:-}" = "unregister" ]; then
  subscription-manager unregister || true
  exit 0
fi
: "${RHSM_USERNAME:?Set RHSM_USERNAME to the Red Hat subscription login}"
: "${RHSM_PASSWORD:?Set RHSM_PASSWORD to the Red Hat subscription password}"
if [ -z "${RHEL_RELEASE:-}" ]; then
  RHEL_RELEASE="$(rpm -E '%rhel')"
fi
: "${RHEL_RELEASE:?Set RHEL_RELEASE to 9 or 10}"
case "$RHEL_RELEASE" in
  9|10) ;;
  *) echo "unsupported RHEL_RELEASE=$RHEL_RELEASE" >&2; exit 1 ;;
esac
subscription-manager register --username="${RHSM_USERNAME}" --password="${RHSM_PASSWORD}"
arch="$(uname -m)"
enable_repo() {
  repo="$1"
  if subscription-manager repos --enable "$repo"; then
    return 0
  fi
  if [ "${RHSM_REQUIRED_REPOS:-}" = "true" ]; then
    echo "failed to enable required repository $repo" >&2
    return 1
  fi
  echo "subscription does not include $repo"
}
enable_repo "rhel-${RHEL_RELEASE}-for-${arch}-baseos-rpms"
enable_repo "rhel-${RHEL_RELEASE}-for-${arch}-appstream-rpms"
enable_repo "codeready-builder-for-rhel-${RHEL_RELEASE}-${arch}-rpms"
enable_repo "rhel-${RHEL_RELEASE}-for-${arch}-baseos-source-rpms"
enable_repo "rhel-${RHEL_RELEASE}-for-${arch}-appstream-source-rpms"
