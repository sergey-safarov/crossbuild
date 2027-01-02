#!/bin/bash
# Verify Fedora 45 gcc2 RPMs inside a TARGET_ARCH container.
set -euo pipefail

# Run from the repository root so output paths stay relative.
cd "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

# shellcheck source=scripts/gcc2/common.sh
. scripts/gcc2/common.sh

verify_gcc2
