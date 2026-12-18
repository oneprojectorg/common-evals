# AGENTS.md

## Git workflow

Open a pull request for every change: branch off `main`, push the branch, and
open the PR. Never commit or push directly to `main` — including eval runs
under `runs/`, which the `publish` recipes would otherwise commit in place.
