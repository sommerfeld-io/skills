#!/usr/bin/env bash
# List the jobs of a workflow run, including the status of every step.
# API: GET /repos/{owner}/{repo}/actions/runs/{run_id}/jobs
#      GET /repos/{owner}/{repo}/actions/runs/{run_id}/attempts/{attempt}/jobs (with --attempt)
#
# Usage: jobs.sh --run-id <id> [--attempt <n>] [--failed-only] [--raw]

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/common.sh disable=SC1091
source "${SCRIPT_DIR}/../lib/common.sh"

run_id=""
attempt=""
failed_only=false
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
  --failed-only)
    failed_only=true
    shift
    ;;
  --raw)
    raw=true
    shift
    ;;
  -h | --help)
    echo "Usage: $(basename "$0") --run-id <id> [--attempt <n>] [--failed-only] [--raw]"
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
endpoint="${endpoint}/jobs?per_page=100"

if [[ "${raw}" == true ]]; then
  gha::api --paginate "${endpoint}"
  exit 0
fi

# Conclusions that count as "failed" for --failed-only.
filter="def only_failed: ${failed_only};"'
  def failed: . == "failure" or . == "timed_out" or . == "cancelled" or . == "startup_failure" or . == "action_required";
  .jobs[]
  | select((only_failed | not) or (.conclusion | failed))
  | {
      job_id: .id,
      name,
      status,
      conclusion,
      attempt: .run_attempt,
      runner: .runner_name,
      started_at,
      completed_at,
      url: .html_url,
      steps: [.steps[]?
        | select((only_failed | not) or (.conclusion | failed))
        | {number, name, status, conclusion}]
    }'

gha::api --paginate "${endpoint}" --jq "${filter}"
