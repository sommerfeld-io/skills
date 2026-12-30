#!/usr/bin/env bash
# One-shot diagnosis of a failed workflow run: run summary, failed jobs and steps,
# annotations and the error excerpts of every failed job's log.
# Without --run-id, picks the most recent failed run on the current branch.
#
# Usage: failures.sh [--run-id <id>] [--branch <name> | --all-branches] [--workflow <file.yml|id>]
#                    [--max-lines 120]

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/common.sh disable=SC1091
source "${SCRIPT_DIR}/../lib/common.sh"

usage="Usage: $(basename "$0") [--run-id <id>] [--branch <name> | --all-branches] [--workflow <file.yml|id>] [--max-lines 120]"

run_id=""
branch="$(gha::current_branch)"
workflow=""
max_lines="120"

while [[ $# -gt 0 ]]; do
  case "$1" in
  --run-id)
    run_id="$2"
    shift 2
    ;;
  --branch)
    branch="$2"
    shift 2
    ;;
  --all-branches)
    branch=""
    shift
    ;;
  --workflow)
    workflow="$2"
    shift 2
    ;;
  --max-lines)
    max_lines="$2"
    shift 2
    ;;
  -h | --help)
    echo "${usage}"
    exit 0
    ;;
  *) gha::usage_and_exit "Unknown argument: $1" ;;
  esac
done

gha::require_auth
gha::require_number "--max-lines" "${max_lines}"

if [[ -z "${run_id}" ]]; then
  endpoint="repos/{owner}/{repo}/actions/runs"
  [[ -n "${workflow}" ]] && endpoint="repos/{owner}/{repo}/actions/workflows/${workflow}/runs"
  args=(-X GET "${endpoint}" -f "per_page=1" -f "status=failure")
  [[ -n "${branch}" ]] && args+=(-f "branch=${branch}")

  run_id="$(gha::api "${args[@]}" --jq '.workflow_runs[0].id // empty')"
  if [[ -z "${run_id}" ]]; then
    echo "No failed workflow runs found (branch: ${branch:-all}, workflow: ${workflow:-all})."
    exit 0
  fi
fi

gha::require_number "--run-id" "${run_id}"

echo "===== Run"
bash "${SCRIPT_DIR}/run.sh" --run-id "${run_id}"

echo
echo "===== Failed jobs and steps"
failed_jobs="$(bash "${SCRIPT_DIR}/jobs.sh" --run-id "${run_id}" --failed-only)"
if [[ -z "${failed_jobs}" ]]; then
  echo "(no failed jobs - if the run concluded with startup_failure, the workflow file itself is invalid; check its YAML syntax and expressions)"
  exit 0
fi
echo "${failed_jobs}"

echo
echo "===== Annotations"
bash "${SCRIPT_DIR}/annotations.sh" --run-id "${run_id}"

job_ids="$(gha::api --paginate "repos/{owner}/{repo}/actions/runs/${run_id}/jobs?per_page=100" \
  --jq '.jobs[] | select(.conclusion == "failure" or .conclusion == "timed_out") | .id')"

for id in ${job_ids}; do
  echo
  echo "===== Log excerpt of job ${id}"
  bash "${SCRIPT_DIR}/job-log.sh" --job-id "${id}" --errors --context 3 --max-lines "${max_lines}" \
    || echo "(log of job ${id} is not available)"
done
