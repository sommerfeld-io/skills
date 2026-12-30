#!/usr/bin/env bash
# List workflow runs of the current repository, newest first.
# Defaults to the currently checked out branch.
# API: GET /repos/{owner}/{repo}/actions/runs
#      GET /repos/{owner}/{repo}/actions/workflows/{workflow}/runs (with --workflow)
#
# Usage: runs.sh [--branch <name> | --all-branches] [--status <status>] [--workflow <file.yml|id>]
#                [--event <event>] [--commit <sha>] [--limit 10] [--raw]

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/common.sh disable=SC1091
source "${SCRIPT_DIR}/../lib/common.sh"

usage="Usage: $(basename "$0") [--branch <name> | --all-branches] [--status completed|in_progress|queued|success|failure|cancelled|...] [--workflow <file.yml|id>] [--event push|pull_request|...] [--commit <sha>] [--limit 10] [--raw]"

branch="$(gha::current_branch)"
status=""
workflow=""
event=""
commit=""
limit="10"
raw=false

while [[ $# -gt 0 ]]; do
  case "$1" in
  --branch)
    branch="$2"
    shift 2
    ;;
  --all-branches)
    branch=""
    shift
    ;;
  --status)
    status="$2"
    shift 2
    ;;
  --workflow)
    workflow="$2"
    shift 2
    ;;
  --event)
    event="$2"
    shift 2
    ;;
  --commit)
    commit="$2"
    shift 2
    ;;
  --limit)
    limit="$2"
    shift 2
    ;;
  --raw)
    raw=true
    shift
    ;;
  -h | --help)
    echo "${usage}"
    exit 0
    ;;
  *) gha::usage_and_exit "Unknown argument: $1" ;;
  esac
done

gha::require_number "--limit" "${limit}"
((limit >= 1 && limit <= 100)) || gha::die "--limit must be between 1 and 100."

endpoint="repos/{owner}/{repo}/actions/runs"
[[ -n "${workflow}" ]] && endpoint="repos/{owner}/{repo}/actions/workflows/${workflow}/runs"

args=(-X GET "${endpoint}" -f "per_page=${limit}")
[[ -n "${branch}" ]] && args+=(-f "branch=${branch}")
[[ -n "${status}" ]] && args+=(-f "status=${status}")
[[ -n "${event}" ]] && args+=(-f "event=${event}")
[[ -n "${commit}" ]] && args+=(-f "head_sha=${commit}")

if [[ "${raw}" == true ]]; then
  gha::api "${args[@]}"
else
  gha::api "${args[@]}" --jq '
    "total_count: \(.total_count)",
    (.workflow_runs[] | {
      run_id: .id,
      workflow: .name,
      title: .display_title,
      branch: .head_branch,
      sha: .head_sha[0:7],
      event,
      status,
      conclusion,
      attempt: .run_attempt,
      created_at,
      url: .html_url
    })'
fi
