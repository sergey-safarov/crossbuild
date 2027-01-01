#!/bin/bash
# Verify Fedora 45 llvm2 RPMs inside a TARGET_ARCH container.
set -euo pipefail

# Run from the repository root so output paths stay relative.
cd "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

# shellcheck source=scripts/llvm2/common.sh
. scripts/llvm2/common.sh

verify_llvm2
