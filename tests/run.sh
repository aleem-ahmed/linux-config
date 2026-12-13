#!/usr/bin/env bash
# Runs the repo's checks: ./tests/run.sh

set -uo pipefail

REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"
WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT

passed=0
failed=0

check()
{
	local name=$1 expected=$2 actual=$3

	if [[ "$expected" == "$actual" ]]; then
		printf '\e[1;32m✓\e[0m %s\n' "$name"
		passed=$((passed + 1))
	else
		printf '\e[1;31m✗\e[0m %s\n    expected: %q\n    actual:   %q\n' "$name" "$expected" "$actual"
		failed=$((failed + 1))
	fi
}

# --- Syntax ---

for file in .bashrc install-zsh.sh install-yay.sh protect-repos.sh tests/run.sh; do
	bash -n "$REPO_DIR/$file" 2>/dev/null
	check "bash syntax: $file" 0 $?
done

if command -v zsh >/dev/null 2>&1; then
	for file in .zshrc aliases.sh common-logic.sh exports.sh detect-distro.sh software-check.sh install-oh-my-zsh.sh; do
		zsh -n "$REPO_DIR/$file" 2>/dev/null
		check "zsh syntax: $file" 0 $?
	done
fi

# --- common-logic.sh functions (these used to be aliases, which can't take $1) ---

source "$REPO_DIR/common-logic.sh"

mkdir -p "$WORK_DIR/grep2/sub dir"
cd "$WORK_DIR/grep2" || exit 1
echo "apple banana" > both.txt
echo "apple" > only-apple.txt
echo "banana" > only-banana.txt
echo "banana and apple" > "sub dir/both with space.txt"
check "grep2 lists only files with both patterns" "./both.txt ./sub dir/both with space.txt" "$(grep2 apple banana | sort | tr '\n' ' ' | sed 's/ $//')"

git init -q --bare "$WORK_DIR/remote.git"
git clone -q "$WORK_DIR/remote.git" "$WORK_DIR/clone" 2>/dev/null
cd "$WORK_DIR/clone" || exit 1
git -c user.name=t -c user.email=t@t commit -q --allow-empty -m init
git push -q origin HEAD:feature-login HEAD:feature-search HEAD:bugfix-crash 2>/dev/null
git fetch -q
check "grepb filters remote branches by its argument" "origin/feature-login origin/feature-search" "$(grepb feature | tr -d ' ' | tr '\n' ' ' | sed 's/ $//')"

npx() { echo "npx $*"; }
check "hardhatdeploy passes the network through" "npx hardhat run --network sepolia scripts/deploy.js" "$(hardhatdeploy sepolia)"
unset -f npx

# --- .bashrc doesn't prompt in non-interactive shells ---

mkdir -p "$WORK_DIR/home"
cp "$REPO_DIR/.bashrc" "$REPO_DIR/install-zsh.sh" "$WORK_DIR/home/"
output=$(HOME="$WORK_DIR/home" PATH="/usr/bin:/bin" bash -c "source $WORK_DIR/home/.bashrc; echo done" < /dev/null 2>&1)
check ".bashrc stays quiet in a non-interactive shell" "done" "$output"

# --- protect-repos.sh, with gh faked so nothing touches GitHub ---

mkdir -p "$WORK_DIR/bin"
cat > "$WORK_DIR/bin/gh" <<'GH'
#!/usr/bin/env bash
echo "$*" >> "$GH_LOG"

case "$1 $2" in
	"auth status") exit 0 ;;
	"repo list") echo "me/new-repo"; echo "me/old-repo"; echo "me/private-repo" ;;
	"api repos/me/old-repo/rulesets") echo "42" ;;
	"api repos/me/new-repo/rulesets"|"api repos/me/private-repo/rulesets") ;;
	*)
		if [[ "$*" == *"me/private-repo"* ]]; then
			echo '{"message":"Upgrade to GitHub Pro or make this repository public to enable this feature."}'
			exit 1
		fi

		cat > "$GH_BODY"
		;;
esac
GH
chmod +x "$WORK_DIR/bin/gh"

export GH_LOG="$WORK_DIR/gh.log" GH_BODY="$WORK_DIR/body.json"
output=$(PATH="$WORK_DIR/bin:$PATH" bash "$REPO_DIR/protect-repos.sh" me 2>&1)
status=$?

check "protect-repos: creates a ruleset on a new repo" 1 "$(grep -c -- '--method POST repos/me/new-repo/rulesets ' "$GH_LOG")"
check "protect-repos: updates the existing ruleset instead of adding another" 1 "$(grep -c -- '--method PUT repos/me/old-repo/rulesets/42 ' "$GH_LOG")"
check "protect-repos: reports repos it couldn't protect and exits non-zero" "1 yes" "$status $(grep -q 'Upgrade to GitHub Pro' <<< "$output" && echo yes)"
check "protect-repos: ruleset requires a PR on the default branch" "~DEFAULT_BRANCH pull_request 0" "$(jq -r '[.conditions.ref_name.include[0], .rules[2].type, (.rules[2].parameters.required_approving_review_count | tostring)] | join(" ")' "$GH_BODY")"
check "protect-repos: ruleset blocks force pushes and deletion" "deletion non_fast_forward" "$(jq -r '[.rules[0].type, .rules[1].type] | join(" ")' "$GH_BODY")"

: > "$GH_LOG"
PATH="$WORK_DIR/bin:$PATH" bash "$REPO_DIR/protect-repos.sh" --dry-run me >/dev/null 2>&1
check "protect-repos: --dry-run changes nothing" 0 "$(grep -c -- '--method' "$GH_LOG")"

echo
echo "$passed passed, $failed failed"
(( failed == 0 ))
