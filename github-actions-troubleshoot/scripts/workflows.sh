#!/usr/bin/env bash
# List the GitHub Actions workflows defined in the current repository.
# API: GET /repos/{owner}/{repo}/actions/workflows
#
# Usage: workflows.sh [--raw]

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/common.sh disable=SC1091
source "${SCRIPT_DIR}/../lib/common.sh"

raw=false

while [[ $# -gt 0 ]]; do
  case "$1" in
  --raw)
    raw=true
    shift
    ;;
  -h | --help)
    echo "Usage: $(basename "$0") [--raw]"
    exit 0
    ;;
  *) gha::usage_and_exit "Unknown argument: $1" ;;
  esac
done

if [[ "${raw}" == true ]]; then
  gha::api --paginate "repos/{owner}/{repo}/actions/workflows?per_page=100"
else
  gha::api --paginate "repos/{owner}/{repo}/actions/workflows?per_page=100" \
    --jq '.workflows[] | {id, name, path, state, url: .html_url}'
fi
