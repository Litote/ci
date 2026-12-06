#!/usr/bin/env bash
# Bumps the versions of the tools pinned in the input defaults of the composite actions, which Dependabot does not
# follow: Terraform (setup-terraform) and mcp-publisher (install-mcp-publisher). Run by pinned-versions.yml, through
# update-versions.yml, which gives latest_release and newer. Prints one line per change.
set -euo pipefail
# shellcheck source=/dev/null
source "$UPDATE_VERSIONS_LIB"

# name, action file, input whose default is the version, GitHub repository of the releases
bump_default() {
  local name="$1" file="$2" input="$3" repository="$4" current tag latest line
  current="$(INPUT="$input" yq -e '.inputs[strenv(INPUT)].default' "$file")"
  if ! [[ "$current" =~ ^v?[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "error: $name: unexpected version '$current' in $file" >&2
    exit 1
  fi
  tag="$(latest_release "$repository")"
  # written with or without the v of the tags, as the current default
  if [[ "$current" == v* ]]; then latest="v${tag#v}"; else latest="${tag#v}"; fi
  if ! newer "$latest" "$current"; then
    echo "$name: $current, up to date" >&2
    return
  fi

  # the default of the input, and not another line with the same version
  line="$(awk -v input="  $input:" '
    $0 == input { found = 1; next }
    /^  [^ ]/ { found = 0 }
    found && /^    default:/ { print NR; exit }' "$file")"
  if [[ -z "$line" ]]; then
    echo "error: $name: no default for the input $input in $file" >&2
    exit 1
  fi
  sed -i "${line}s/${current//./\\.}/${latest}/" "$file"
  INPUT="$input" LATEST="$latest" yq -e '.inputs[strenv(INPUT)].default == strenv(LATEST)' "$file" > /dev/null

  echo "$name $current → [$latest](https://github.com/$repository/releases/tag/$tag)"
}

bump_default Terraform .github/actions/setup-terraform/action.yml terraform-version hashicorp/terraform
bump_default mcp-publisher .github/actions/install-mcp-publisher/action.yml version modelcontextprotocol/registry
