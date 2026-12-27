#!/usr/bin/env bash
# Waits until the GitHub API lists the artifact of the site in the current workflow run. An expired artifact does not count.
# Reads GITHUB_REPOSITORY and GITHUB_RUN_ID, and GH_TOKEN with the actions: read permission.
# ARTIFACT_NAME: name of the artifact (github-pages by default).
# RETRY_DELAY: seconds between two attempts (5 by default).
set -euo pipefail

ATTEMPTS=12
ARTIFACT_NAME="${ARTIFACT_NAME:-github-pages}"
RETRY_DELAY="${RETRY_DELAY:-5}"

for ((attempt = 1; attempt <= ATTEMPTS; attempt++)); do
  # A failed call is retried too: gh prints its error in the log
  count=$(gh api "repos/$GITHUB_REPOSITORY/actions/runs/$GITHUB_RUN_ID/artifacts?name=$ARTIFACT_NAME" \
    --jq '[.artifacts[] | select(.expired | not)] | length') || count=0
  if [[ "$count" =~ ^[1-9][0-9]*$ ]]; then
    echo "Pages artifact listed after $attempt attempt(s)"
    exit 0
  fi
  echo "Pages artifact not listed yet (attempt $attempt/$ATTEMPTS)"
  if ((attempt < ATTEMPTS)); then
    sleep "$RETRY_DELAY"
  fi
done

echo "::error::The $ARTIFACT_NAME artifact is still not listed, or has expired: was the site uploaded, is artifact-name the output of upload-pages, and does the job have the actions: read permission?"
exit 1
