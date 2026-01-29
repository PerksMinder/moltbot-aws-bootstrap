#!/usr/bin/env bash
set -euo pipefail

# Creates moltbot-aws-bootstrap.tar.gz from the bootstrap/ folder contents.
# Upload the resulting tarball as a GitHub release asset with the same name.

ROOT="$(cd "$(dirname "$0")" && pwd)"
OUT="${ROOT}/moltbot-aws-bootstrap.tar.gz"

rm -f "${OUT}"
tar -czf "${OUT}" -C "${ROOT}/bootstrap" .
echo "Created: ${OUT}"
echo "SHA256:"
sha256sum "${OUT}"
