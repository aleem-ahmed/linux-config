# Quick Start

Move the contents of this git repo into the home directory. Then follow what the prompt says.


# Protect This Repo

`./protect-repo.sh` adds a ruleset to this repo (aleem-ahmed/linux-config) so its default branch only changes through
a pull request: no direct pushes, no force pushes, and it can't be deleted. No bypass, not even for admins:
Claude pushes as you, so a bypass for you would let Claude push directly too.

```zsh
./protect-repo.sh --dry-run    # see what it would do
./protect-repo.sh
```

Needs `gh` (logged in) and `jq`.

# Tests

```zsh
./tests/run.sh
```
