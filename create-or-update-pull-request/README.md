# Create Or Update Pull Request

This is a Claude Code skill (`/create-or-update-pull-request`) that compares the current branch with `main`, writes a title (Conventional Commits) and a description, and creates a GitHub pull request, or updates the open one of this branch. It needs `git` and the GitHub CLI `gh`, logged in with `gh auth login`.

The skill stops on the branches `main`, `master` and `beta`, and when `gh` is not logged in. It does not commit or push anything itself. New pull requests always target `main` and are assigned to you. Updating a pull request replaces its title and description.

The skill runs on a small Claude model (`model` in `SKILL.md`), because the task does not need a larger one.
