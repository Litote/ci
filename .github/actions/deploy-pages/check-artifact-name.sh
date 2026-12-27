#!/usr/bin/env bash
# Refuses an artifact name that is empty, or that the URL of wait-for-artifact.sh would need to encode.
# Usage: check-artifact-name.sh <name>
set -euo pipefail

name="${1-}"
if [[ -z "$name" ]]; then
  echo "::error::artifact-name is empty: does the job that uploads the site declare it in its outputs?"
  exit 1
fi
if [[ ! "$name" =~ ^[A-Za-z0-9._-]+$ ]]; then
  echo "::error::artifact-name only takes letters, digits, dots, hyphens and underscores"
  exit 1
fi
