#!/usr/bin/env bash
# Show the details of a single workflow run.
# API: GET /repos/{owner}/{repo}/actions/runs/{run_id}
#      GET /repos/{owner}/{repo}/actions/runs/{run_id}/attempts/{attempt} (with --attempt)
#
# Usage: run.sh --run-id <id> [--attempt <n>] [--raw]

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/common.sh disable=SC1091
source "${SCRIPT_DIR}/../lib/common.sh"

run_id=""
attempt=""
raw=false

while [[ $# -gt 0 ]]; do
  case "$1" in
  --run-id)
    run_id="$2"
    shift 2
    ;;
  --attempt)
    attempt="$2"
    shift 2
    ;;
  --raw)
    raw=true
    shift
    ;;
  -h | --help)
    echo "Usage: $(basename "$0") --run-id <id> [--attempt <n>] [--raw]"
    exit 0
    ;;
  *) gha::usage_and_exit "Unknown argument: $1" ;;
  esac
done

[[ -n "${run_id}" ]] || gha::usage_and_exit "Missing required argument: --run-id"
gha::require_number "--run-id" "${run_id}"

endpoint="repos/{owner}/{repo}/actions/runs/${run_id}"
if [[ -n "${attempt}" ]]; then
  gha::require_number "--attempt" "${attempt}"
  endpoint="${endpoint}/attempts/${attempt}"
fi

if [[ "${raw}" == true ]]; then
  gha::api "${endpoint}"
else
  gha::api "${endpoint}" --jq '{
    run_id: .id,
    workflow: .name,
    workflow_file: .path,
    title: .display_title,
    branch: .head_branch,
    sha: .head_sha,
    commit_message: .head_commit.message,
    actor: .actor.login,
    event,
    status,
    conclusion,
    attempt: .run_attempt,
    created_at,
    started_at: .run_started_at,
    updated_at,
    pull_requests: [.pull_requests[]?.number],
    url: .html_url
  }'
fi
