# Claude Instructions

This repository holds Claude skills. It is used as a git submodule in other repositories, which copy the skill folders to `~/.claude/skills/`.

## Linters

Run all linters after every change and before every commit. They run in Docker, so nothing else needs to be installed. Run them from the root of this repository:

```bash
docker compose run --rm lint-yaml      # yamllint, rules in .yamllint.yml
docker compose run --rm lint-filenames # ls-lint, rules in .ls-lint.yml
docker compose run --rm lint-markdown  # markdownlint, rules in .markdownlint.yml
docker compose run --rm lint-shell     # ShellCheck for all *.sh files
docker compose down                    # clean up afterwards
```

- Each command must end with exit code `0`. No GitHub Actions workflow runs these checks, so a problem you miss is not caught later.
- Fix the cause of a finding. Do not relax a rule or add an ignore comment only to make a linter pass; ask the user first.

## Skills

- Every skill has its own folder in the root of this repository, named like the skill (kebab-case).
- A skill folder contains a `SKILL.md` (instructions for Claude) and a `README.md` (for humans). Keep both up to date when a skill changes.
- Shell scripts are committed as executable files (`chmod +x`).
- This repository is public. Never add tokens, passwords or other private data.

## Commit Messages

Use [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/#summary): `<type>(optional scope): <description>`, for example `feat: add skill to read SonarCloud results`.
