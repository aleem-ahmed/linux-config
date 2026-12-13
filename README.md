# Quick Start

Move the contents of this git repo into the home directory. Then follow what the prompt says.


# Protect This Repo

`./protect-repo.sh` adds a ruleset to this repo (aleem-ahmed/linux-config) so its default branch only changes through
a pull request: no direct pushes, no force pushes, and it can't be deleted. You're the repo admin, so you can
still push directly; collaborators and apps like Claude can't.

```zsh
./protect-repo.sh --dry-run    # see what it would do
./protect-repo.sh
```

Needs `gh` (logged in) and `jq`.

# Tests

```zsh
./tests/run.sh
```
