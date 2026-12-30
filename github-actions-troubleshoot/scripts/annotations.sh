#!/usr/bin/env bash
# Show the annotations (error/warning messages surfaced in the GitHub UI) of a job,
# or of every failed job of a run. Annotations often hold the exact error message,
# file and line that broke the pipeline.
# API: GET /repos/{owner}/{repo}/check-runs/{job_id}/annotations
#      GET /repos/{owner}/{repo}/actions/runs/{run_id}/jobs (with --run-id)
#
# Usage: annotations.sh (--job-id <id> | --run-id <id> [--all-jobs]) [--raw]

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/common.sh disable=SC1091
source "${SCRIPT_DIR}/../lib/common.sh"

job_id=""
run_id=""
all_jobs=false
raw=false

while [[ $# -gt 0 ]]; do
  case "$1" in
  --job-id)
    job_id="$2"
    shift 2
    ;;
  --run-id)
    run_id="$2"
    shift 2
    ;;
  --all-jobs)
    all_jobs=true
    shift
    ;;
  --raw)
    raw=true
    shift
    ;;
  -h | --help)
    echo "Usage: $(basename "$0") (--job-id <id> | --run-id <id> [--all-jobs]) [--raw]"
    exit 0
    ;;
  *) gha::usage_and_exit "Unknown argument: $1" ;;
  esac
done

[[ -n "${job_id}" || -n "${run_id}" ]] || gha::usage_and_exit "Missing required argument: --job-id or --run-id"

job_annotations() {
  local id="$1"
  gha::require_number "--job-id" "${id}"
  if [[ "${raw}" == true ]]; then
    gha::api --paginate "repos/{owner}/{repo}/check-runs/${id}/annotations?per_page=100"
  else
    gha::api --paginate "repos/{owner}/{repo}/check-runs/${id}/annotations?per_page=100" \
      --jq '.[] | {level: .annotation_level, title, message, path, start_line, end_line}'
  fi
}

if [[ -n "${job_id}" ]]; then
  job_annotations "${job_id}"
  exit 0
fi

gha::require_number "--run-id" "${run_id}"

select_jobs='.jobs[] | select(.conclusion == "failure" or .conclusion == "timed_out" or .conclusion == "cancelled" or .conclusion == "startup_failure")'
[[ "${all_jobs}" == true ]] && select_jobs='.jobs[]'

jobs="$(gha::api --paginate "repos/{owner}/{repo}/actions/runs/${run_id}/jobs?per_page=100" \
  --jq "${select_jobs} | \"\(.id)\t\(.name)\"")"

if [[ -z "${jobs}" ]]; then
  echo "No matching jobs in run ${run_id}."
  exit 0
fi

while IFS=$'\t' read -r id name; do
  echo "=== Job ${id}: ${name}"
  annotations="$(job_annotations "${id}")"
  if [[ -n "${annotations}" ]]; then
    echo "${annotations}"
  else
    echo "(no annotations)"
  fi
done <<<"${jobs}"
