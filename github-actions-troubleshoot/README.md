# Skill: github-actions-troubleshoot

Reads the GitHub Actions workflow runs of the current repository (runs, jobs, steps, annotations and logs), finds out why a pipeline failed and fixes the cause in the local working tree.

This file is for humans. The instructions for Claude are in [SKILL.md](./SKILL.md).

## Requirements

- The [GitHub CLI](https://cli.github.com) `gh`, logged in with `gh auth login`
- `bash` and `git`
- A repository with a GitHub remote as the current directory, or `GH_REPO=owner/repo` to target another one

## Usage

Claude uses the skill on its own when you ask about a failing pipeline. You can also call it directly:

| Command                                             | What it does                                         |
|-----------------------------------------------------|------------------------------------------------------|
| `/github-actions-troubleshoot`                      | Diagnose the latest failed run on the current branch |
| `/github-actions-troubleshoot runs`                 | List recent runs on the current branch               |
| `/github-actions-troubleshoot run <run-id>`         | Show the details of one run                          |
| `/github-actions-troubleshoot jobs <run-id>`        | Show the jobs and steps of a run                     |
| `/github-actions-troubleshoot log <job-id>`         | Show the errors in the log of one job                |
| `/github-actions-troubleshoot annotations <run-id>` | Show the annotations of the failed jobs              |
| `/github-actions-troubleshoot workflows`            | List the workflows of the repository                 |

The URL of a run or job works as an argument, too.

## Guardrails

- All GitHub access goes through the scripts in `scripts/`, which call the GitHub REST API with `gh api`. Claude is told not to call the API in any other way and not to use an MCP server for it.
- The scripts are read-only. They never re-run, cancel or change workflow runs.
- When `gh` is not logged in, the scripts stop with exit code `4` and Claude asks you to run `gh auth login`.
- Claude does not commit or push a fix unless you ask for it.

## Scripts

Every script can be run by hand and explains its options with `--help`.

| Script           | Purpose                                                                                       |
|------------------|-----------------------------------------------------------------------------------------------|
| `failures.sh`    | Diagnose a failed run in one go: summary, failed jobs and steps, annotations and log excerpts |
| `runs.sh`        | List workflow runs, filtered by branch, status, workflow, event or commit                     |
| `run.sh`         | Show one run                                                                                  |
| `jobs.sh`        | List the jobs and steps of a run                                                              |
| `annotations.sh` | Show the annotations of a job, or of the failed jobs of a run                                 |
| `job-log.sh`     | Show the log of one job: the end, only errors, lines matching a pattern, or everything        |
| `workflows.sh`   | List the workflows of the repository                                                          |

`lib/common.sh` holds the shared functions. The scripts load it themselves.
