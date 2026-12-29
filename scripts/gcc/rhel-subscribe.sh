#!/bin/bash
# Register this RHEL image and enable the repos needed to build GCC.
set -euo pipefail

# Drop the subscription when CI finishes.
unregister() {
  subscription-manager unregister || true
}

# Require subscription credentials from the environment.
require_credentials() {
  : "${RHSM_USERNAME:?Set RHSM_USERNAME to the Red Hat subscription login}"
  : "${RHSM_PASSWORD:?Set RHSM_PASSWORD to the Red Hat subscription password}"
}

# Resolve RHEL_RELEASE from the environment or the running image.
detect_release() {
  if [ -z "${RHEL_RELEASE:-}" ]; then
    RHEL_RELEASE="$(rpm -E '%rhel')"
  fi
  : "${RHEL_RELEASE:?Set RHEL_RELEASE to 9 or 10}"
  case "$RHEL_RELEASE" in
    9|10) ;;
    *) echo "unsupported RHEL_RELEASE=$RHEL_RELEASE" >&2; exit 1 ;;
  esac
}

# Register this host with Red Hat Subscription Management.
register_system() {
  subscription-manager register --username="${RHSM_USERNAME}" --password="${RHSM_PASSWORD}"
}

# Enable one repository, failing only when RHSM_REQUIRED_REPOS=true.
enable_repo() {
  local repo="$1"
  if subscription-manager repos --enable "$repo"; then
    return 0
  fi
  if [ "${RHSM_REQUIRED_REPOS:-}" = "true" ]; then
    echo "failed to enable required repository $repo" >&2
    return 1
  fi
  echo "subscription does not include $repo"
}

# Enable BaseOS, AppStream, CRB, and the matching source repositories.
enable_build_repos() {
  local arch
  arch="$(uname -m)"
  enable_repo "rhel-${RHEL_RELEASE}-for-${arch}-baseos-rpms"
  enable_repo "rhel-${RHEL_RELEASE}-for-${arch}-appstream-rpms"
  enable_repo "codeready-builder-for-rhel-${RHEL_RELEASE}-${arch}-rpms"
  enable_repo "rhel-${RHEL_RELEASE}-for-${arch}-baseos-source-rpms"
  enable_repo "rhel-${RHEL_RELEASE}-for-${arch}-appstream-source-rpms"
}

main() {
  if [ "${1:-}" = "unregister" ]; then
    unregister
    exit 0
  fi
  require_credentials
  detect_release
  register_system
  enable_build_repos
}

main "$@"
