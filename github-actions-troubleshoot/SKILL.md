---
name: github-actions-troubleshoot
description: Read GitHub Actions workflow runs of the current repository (run status, jobs, steps, annotations and job logs) via ready-made `gh` CLI scripts, find out why a pipeline failed and fix the cause. Use when the user asks about failing/red CI, a broken pipeline, a workflow run, or GitHub Actions errors.
argument-hint: [failures|runs|run <run-id>|jobs <run-id>|log <job-id>|annotations <run-id>|workflows]
---

# GitHub Actions Troubleshoot

Inspect the GitHub Actions workflow runs of the git repository in the current working directory and fix whatever broke them. All GitHub access goes through the scripts in `scripts/` (relative to this skill's base directory), which call the GitHub REST API through the `gh` CLI.

## Guardrails

- **Only use the scripts.** Do not call `gh api`, `gh run`, `curl` or any other GitHub API client yourself, and do not use any MCP server for GitHub. If a script does not cover what you need, tell the user instead of improvising an API call.
- **Read-only.** The scripts never re-run, cancel or change workflow runs. Do not do that on your own either; if a re-run would help, suggest it to the user.
- **Abort when not authenticated.** If any script exits with code `4` or prints `[ABORT] Not authenticated with GitHub`, stop immediately. Do not retry, do not try another auth method and do not ask for a token in chat. Tell the user to run `gh auth login` (they can type `! gh auth login` in the prompt) and to invoke the skill again afterwards.
- Run every script from the repository the user is working in, so `gh` resolves the right repository from its git remote. To target another repository, prefix the call with `GH_REPO=owner/repo`.

## 1. Interpret `$ARGUMENTS`

Match `$ARGUMENTS` (case-insensitively, loosely) against this table and run the matching script(s) with `bash <skill-dir>/scripts/<script>`:

| Argument                                         | Purpose                                                      | Script(s) to run                                                                                 |
|--------------------------------------------------|--------------------------------------------------------------|--------------------------------------------------------------------------------------------------|
| `failures` / `fix` / `why is CI red` / *(empty)* | Diagnose the latest failed run on the current branch         | `scripts/failures.sh`                                                                            |
| `runs` / `status` / `latest`                     | List recent runs on the current branch                       | `scripts/runs.sh`                                                                                |
| `run <run-id>`                                   | Details of one run (commit, trigger, conclusion, linked PRs) | `scripts/run.sh --run-id <run-id>`                                                               |
| `jobs <run-id>`                                  | Jobs and step results of a run                               | `scripts/jobs.sh --run-id <run-id>`                                                              |
| `log <job-id>`                                   | Log of one job                                               | `scripts/job-log.sh --job-id <job-id> --errors`                                                  |
| `annotations <run-id>`                           | Error/warning annotations of the failed jobs                 | `scripts/annotations.sh --run-id <run-id>`                                                       |
| `workflows`                                      | Workflows defined in the repository                          | `scripts/workflows.sh`                                                                           |
| a run URL (`.../actions/runs/<id>`)              | Diagnose that run                                            | `scripts/failures.sh --run-id <id>`                                                              |
| a job URL (`.../actions/runs/<id>/job/<job-id>`) | Diagnose that job                                            | `scripts/annotations.sh --job-id <job-id>`, then `scripts/job-log.sh --job-id <job-id> --errors` |

Every script accepts `--help`. Run it when unsure about the flags instead of guessing. Useful flags:

- `runs.sh`: `--branch <name>`, `--all-branches`, `--status failure|success|in_progress|...`, `--workflow <file.yml>`, `--event pull_request`, `--commit <sha>`, `--limit <n>`
- `failures.sh`: `--run-id <id>`, `--branch <name>`, `--all-branches`, `--workflow <file.yml>`, `--max-lines <n>`
- `jobs.sh`: `--failed-only`, `--attempt <n>`
- `job-log.sh`: `--errors`, `--grep <regex>`, `--tail <n>`, `--full`, `--context <n>`, `--max-lines <n>`, `--timestamps`
- Most scripts accept `--raw` for the unfiltered API response. Use it only when the summarized output lacks a field you need.

Job ids and run ids are different numbers. Get job ids from `jobs.sh` or `failures.sh`, never pass a run id to `job-log.sh`.

## 2. Find the root cause

Work from cheap to expensive, so the logs do not flood the context:

1. Start with `scripts/failures.sh`. It prints the run, the failed jobs with their failed steps, the annotations, and an error excerpt of each failed job's log.
2. If the cause is still unclear, dig into one job: `job-log.sh --job-id <id> --grep '<step name or keyword>' --context 20`, or `--tail 300`. Use `--full` only as a last resort.
3. Compare with the last successful run when the failure might be a regression: `runs.sh --status success --limit 1`, then `jobs.sh` / `job-log.sh` on that run.
4. Look at the workflow file named in the run (`workflow_file`, e.g. `.github/workflows/pipeline.yml`) and the scripts it calls in the local checkout.

Hints for common outcomes:

- `startup_failure` with no jobs: the workflow file itself is invalid (YAML syntax, bad expression, unknown action input, missing reusable workflow).
- `cancelled` jobs are usually collateral from another failed job in a matrix with `fail-fast`, or from concurrency settings. Find the job that failed first.
- `timed_out`: a hanging step or a too-low `timeout-minutes`.
- A run that is still `in_progress` has no downloadable logs for its unfinished jobs yet. Say so and offer to check again later.
- Failures in steps you cannot reproduce from the code (expired secrets, rate limits, outages of a third-party service) cannot be fixed in the repository. Explain that instead of changing code.

## 3. Fix and report

1. Explain the root cause in a few sentences: which workflow, job and step failed, the relevant error lines (quote them), and why it happened.
2. Fix the cause in the local working tree when it is in the repository (code, config, workflow file). Follow the repository's own conventions and run its local checks (linters, tests) when they cover the change.
3. Do not commit, push or re-run workflows unless the user asks for it.
4. End with a one-line verdict, e.g. "Pipeline `pipeline.yml` failed in job `lint (yaml)`: trailing spaces in `docker/tasks/main.yml`. Fixed locally, not committed."
