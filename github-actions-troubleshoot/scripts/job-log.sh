#!/usr/bin/env bash
# Download the log of a single job and print the part that matters.
# Logs are only available once the job has finished.
# API: GET /repos/{owner}/{repo}/actions/jobs/{job_id}/logs
#
# Modes (combinable with --max-lines):
#   default        last 150 lines of the log (same as --tail 150)
#   --tail <n>     last n lines
#   --errors       lines that look like errors, with --context lines around each match;
#                  falls back to the tail of the log when nothing matches
#   --grep <regex> lines matching an extended regex (case-insensitive), with --context
#   --full         the whole log (capped by --max-lines)
#
# Usage: job-log.sh --job-id <id> [--tail <n> | --errors | --grep <regex> | --full]
#                   [--context 5] [--max-lines 400] [--timestamps]

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/common.sh disable=SC1091
source "${SCRIPT_DIR}/../lib/common.sh"

usage="Usage: $(basename "$0") --job-id <id> [--tail <n> | --errors | --grep <regex> | --full] [--context 5] [--max-lines 400] [--timestamps]"

# Patterns that typically mark the cause of a failed step.
readonly ERROR_PATTERN='##\[error\]|(^|[^a-z])(error|errors|failed|failure|fatal|exception|traceback|panic|denied|not found|no such file|exit code [1-9])([^a-z]|$)'

job_id=""
mode="tail"
tail_lines="150"
pattern=""
context="5"
max_lines="400"
timestamps=false

while [[ $# -gt 0 ]]; do
  case "$1" in
  --job-id)
    job_id="$2"
    shift 2
    ;;
  --tail)
    mode="tail"
    tail_lines="$2"
    shift 2
    ;;
  --errors)
    mode="errors"
    shift
    ;;
  --grep)
    mode="grep"
    pattern="$2"
    shift 2
    ;;
  --full)
    mode="full"
    shift
    ;;
  --context)
    context="$2"
    shift 2
    ;;
  --max-lines)
    max_lines="$2"
    shift 2
    ;;
  --timestamps)
    timestamps=true
    shift
    ;;
  -h | --help)
    echo "${usage}"
    exit 0
    ;;
  *) gha::usage_and_exit "Unknown argument: $1" ;;
  esac
done

[[ -n "${job_id}" ]] || gha::usage_and_exit "Missing required argument: --job-id"
gha::require_number "--job-id" "${job_id}"
gha::require_number "--tail" "${tail_lines}"
gha::require_number "--context" "${context}"
gha::require_number "--max-lines" "${max_lines}"

log_file="$(mktemp)"
trap 'rm -f "${log_file}"' EXIT

# Job logs contain color codes. gh refuses to output these unless told otherwise; clean_log
# removes them before anything is printed.
if ! gha::api --allow-escape-sequences "repos/{owner}/{repo}/actions/jobs/${job_id}/logs" >"${log_file}"; then
  gha::die "Could not download the log of job ${job_id}. The job may still be running, its logs may have expired, or the id is not a job id (use jobs.sh to look up job ids)."
fi

# Remove terminal escape sequences (colors, cursor movement, window titles) and all other
# control characters except tab and newline, so a log cannot manipulate the terminal.
strip_control_chars() {
  LC_ALL=C sed -E \
    -e 's/\x1B\][^\x07\x1B]*(\x07|\x1B\\)//g' \
    -e 's/\x1B\[[0-?]*[ -\/]*[@-~]//g' \
    -e 's/\xC2[\x80-\x9F]//g' |
    LC_ALL=C tr -d '\000-\010\013-\037\177'
}

# Strip the UTF-8 BOM, control characters and, unless requested, the per-line timestamps
# ("2026-01-01T10:00:00.1234567Z ") to save space.
clean_log() {
  if [[ "${timestamps}" == true ]]; then
    sed '1s/^\xEF\xBB\xBF//' "${log_file}"
  else
    sed -E '1s/^\xEF\xBB\xBF//; s/^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:.]+Z ?//' "${log_file}"
  fi | strip_control_chars
}

total_lines="$(wc -l <"${log_file}")"

print_capped() {
  local output="$1"
  local count
  count="$(printf '%s\n' "${output}" | wc -l)"
  printf '%s\n' "${output}" | head -n "${max_lines}"
  if ((count > max_lines)); then
    echo "[TRUNCATED] Showing ${max_lines} of ${count} lines. Narrow down with --grep, --context or raise --max-lines."
  fi
}

echo "--- Log of job ${job_id} (${total_lines} lines, mode: ${mode})"

case "${mode}" in
tail)
  print_capped "$(clean_log | tail -n "${tail_lines}")"
  ;;
full)
  print_capped "$(clean_log)"
  ;;
grep | errors)
  [[ "${mode}" == "errors" ]] && pattern="${ERROR_PATTERN}"
  matches="$(clean_log | grep -n -i -E -C "${context}" -e "${pattern}" || true)"
  if [[ -n "${matches}" ]]; then
    print_capped "${matches}"
  elif [[ "${mode}" == "errors" ]]; then
    echo "(no error-like lines found, showing the last ${tail_lines} lines instead)"
    print_capped "$(clean_log | tail -n "${tail_lines}")"
  else
    echo "(no lines match '${pattern}')"
  fi
  ;;
esac
