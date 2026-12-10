#!/usr/bin/env bash
#
# Rewrites the links of the open release pull requests of release-please (label "autorelease: pending"), with
# pull-request-links.sh.
#
# Usage: update-release-pull-requests.sh link|restore
#   link     links the pull requests to /pull/N in the description and in the changed CHANGELOG.md files
#   restore  sets the description back to the links of release-please (/issues/N)
# Needs GH_TOKEN (contents and pull-requests write), REPOSITORY (owner/name) and REPOSITORY_URL.

set -euo pipefail

MODE="${1:-}"
if [[ "$MODE" != link && "$MODE" != restore ]]; then
  echo "Usage: $0 link|restore" >&2
  exit 1
fi
: "${REPOSITORY:?}" "${REPOSITORY_URL:?}"

LINKS="$(dirname "$0")/pull-request-links.sh"
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
# numbers already checked: pull request (yes) or issue (no)
: > "$WORK/pull-requests"
: > "$WORK/issues"

# Writes to $WORK/numbers the numbers of the given file that are pull requests
pull_request_numbers() {
  local file="$1"
  : > "$WORK/numbers"
  local number
  while IFS= read -r number; do
    if grep -qx "$number" "$WORK/pull-requests"; then
      echo "$number" >> "$WORK/numbers"
    elif ! grep -qx "$number" "$WORK/issues"; then
      if gh api "repos/$REPOSITORY/pulls/$number" --silent 2> /dev/null; then
        echo "$number" | tee -a "$WORK/pull-requests" >> "$WORK/numbers"
      else
        echo "$number" >> "$WORK/issues"
      fi
    fi
  done < <(bash "$LINKS" numbers "$REPOSITORY_URL" < "$file")
}

# Rewrites the file $1 to $2
rewrite() {
  local input="$1"
  local output="$2"
  if [[ "$MODE" == link ]]; then
    pull_request_numbers "$input"
    bash "$LINKS" link "$REPOSITORY_URL" "$WORK/numbers" < "$input" > "$output"
  else
    bash "$LINKS" restore "$REPOSITORY_URL" < "$input" > "$output"
  fi
}

gh pr list --repo "$REPOSITORY" --state open --label 'autorelease: pending' --json number --jq '.[].number' |
  while IFS= read -r PR; do
    gh api "repos/$REPOSITORY/pulls/$PR" > "$WORK/pull-request.json"
    jq -j '.body // ""' "$WORK/pull-request.json" > "$WORK/body"
    BRANCH=$(jq -r '.head.ref' "$WORK/pull-request.json")

    rewrite "$WORK/body" "$WORK/new-body"
    if ! cmp -s "$WORK/body" "$WORK/new-body"; then
      jq -Rs '{body: .}' < "$WORK/new-body" |
        gh api "repos/$REPOSITORY/pulls/$PR" --method PATCH --input - --silent
      echo "#$PR: description updated ($MODE)"
    fi

    # The changelogs are only linked: release-please writes them again when it pushes the release branch
    if [[ "$MODE" != link ]]; then
      continue
    fi
    gh api "repos/$REPOSITORY/pulls/$PR/files" --paginate \
      --jq '.[] | select(.status != "removed") | .filename | select(test("(^|/)CHANGELOG\\.md$"))' |
      while IFS= read -r FILE; do
        ENCODED=$(jq -rn --arg path "$FILE" '$path | split("/") | map(@uri) | join("/")')
        gh api "repos/$REPOSITORY/contents/$ENCODED?ref=$BRANCH" > "$WORK/file.json"
        jq -r '.content' "$WORK/file.json" | base64 -d > "$WORK/file"
        rewrite "$WORK/file" "$WORK/new-file"
        if cmp -s "$WORK/file" "$WORK/new-file"; then
          continue
        fi
        # The sha of the read file: the update fails when release-please pushed the branch again in between
        base64 < "$WORK/new-file" | tr -d '\n' |
          jq -Rs --arg message "chore: link the pull requests in $FILE" --arg branch "$BRANCH" \
            --arg sha "$(jq -r '.sha' "$WORK/file.json")" \
            '{message: $message, content: ., branch: $branch, sha: $sha}' |
          gh api "repos/$REPOSITORY/contents/$ENCODED" --method PUT --input - --silent
        echo "#$PR: $FILE updated"
      done
  done
