# Quick Start

Move the contents of this git repo into the home directory. Then follow what the prompt says.

# Protect Your Repos

`./protect-repos.sh` adds a ruleset to every repo you own so the default branch only changes through a pull request
(no direct pushes, no force pushes, can't be deleted). You can still merge your own PRs.

```zsh
./protect-repos.sh --dry-run                # see what it would do
./protect-repos.sh                          # yield-sync, w3st-io and aleem-ahmed
./protect-repos.sh yield-sync               # just one owner
```

Needs `gh` (logged in) and `jq`. Private repos on a free personal plan can't use rulesets; the script lists those at
the end.

# Tests

```zsh
./tests/run.sh
```
