#!/usr/bin/env bash
# Shared helpers for the github-actions-troubleshoot scripts.
# Sourced by every script in ../scripts - not meant to be executed directly.
#
# Every GitHub API call goes through `gh api` so authentication, host and repository
# resolution are handled by the GitHub CLI. The repository is resolved from the git
# remote of the current working directory ({owner}/{repo} placeholders), or from the
# GH_REPO environment variable (e.g. GH_REPO=owner/repo) when set.

set -o errexit
set -o pipefail
set -o nounset

# Exit code used when the user is not authenticated - the skill must abort on it.
readonly GHA_EXIT_NOT_AUTHENTICATED=4

gha::die() {
  echo "[ERROR] $*" >&2
  exit 1
}

gha::usage_and_exit() {
  echo "$1" >&2
  exit 1
}

# Abort right away when the gh CLI is missing or not authenticated. Never try to
# authenticate on the user's behalf.
gha::require_auth() {
  command -v gh >/dev/null 2>&1 || gha::die "The GitHub CLI 'gh' is not installed."

  if ! gh auth status >/dev/null 2>&1; then
    echo "[ABORT] Not authenticated with GitHub. Run 'gh auth login' in your terminal, then try again." >&2
    exit "${GHA_EXIT_NOT_AUTHENTICATED}"
  fi
}

# Fail early with a helpful message when the repository cannot be resolved.
gha::require_repo() {
  if [[ -n "${GH_REPO:-}" ]]; then
    return
  fi
  git rev-parse --is-inside-work-tree >/dev/null 2>&1 \
    || gha::die "Not inside a git repository. Run the script from the repository or set GH_REPO=owner/repo."
}

# Name of the currently checked out branch (empty when detached or outside git).
gha::current_branch() {
  git symbolic-ref --quiet --short HEAD 2>/dev/null || true
}

# gha::api <endpoint> [extra gh api args...]
# Calls the GitHub REST API through `gh api`. Endpoints may use the {owner}/{repo}
# placeholders, which gh resolves for the current repository.
gha::api() {
  gha::require_auth
  gha::require_repo
  gh api \
    -H "Accept: application/vnd.github+json" \
    -H "X-GitHub-Api-Version: 2022-11-28" \
    "$@"
}

gha::require_number() {
  local name="$1" value="$2"
  [[ "${value}" =~ ^[0-9]+$ ]] || gha::die "${name} must be a number, got '${value}'."
}
