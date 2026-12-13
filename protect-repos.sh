#!/usr/bin/env bash
# protect-repos.sh — block direct pushes to the default branch of every repo you own, so changes only land via PR
# Usage: ./protect-repos.sh [--dry-run] [owner ...]
#        Owners default to: yield-sync w3st-io aleem-ahmed
# Needs: gh (logged in as a repo admin), jq
#
# Adds a GitHub ruleset named "protect-default-branch" to each repo (forks and archived repos are skipped):
#   - changes must come through a pull request (0 approvals needed, so you can still merge your own PRs)
#   - no force pushes
#   - the default branch can't be deleted
# Re-running updates the existing ruleset instead of adding a second one.

set -uo pipefail

RULESET_NAME="protect-default-branch"
DEFAULT_OWNERS=(yield-sync w3st-io aleem-ahmed)

info() { printf '\e[1;34m::\e[0m %s\n' "$*"; }
ok() { printf '   \e[1;32m✓\e[0m %s\n' "$*"; }
warn() { printf '   \e[1;33m!\e[0m %s\n' "$*" >&2; }
error() { printf '\e[1;31mError:\e[0m %s\n' "$*" >&2; exit 1; }

DRY_RUN=false
OWNERS=()

for arg in "$@"; do
	case "$arg" in
		--dry-run) DRY_RUN=true ;;
		-h|--help) sed -n '2,11p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
		-*) error "Unknown option: $arg" ;;
		*) OWNERS+=("$arg") ;;
	esac
done

(( ${#OWNERS[@]} == 0 )) && OWNERS=("${DEFAULT_OWNERS[@]}")

command -v gh >/dev/null 2>&1 || error "gh not found. Install it: sudo pacman -S github-cli (Arch) or sudo apt install gh (Mint)"
command -v jq >/dev/null 2>&1 || error "jq not found. Install it: sudo pacman -S jq (Arch) or sudo apt install jq (Mint)"
gh auth status >/dev/null 2>&1 || error "gh isn't logged in. Run: gh auth login"

RULESET=$(cat <<EOF
{
	"name": "$RULESET_NAME",
	"target": "branch",
	"enforcement": "active",
	"conditions": {
		"ref_name": {
			"include": ["~DEFAULT_BRANCH"],
			"exclude": []
		}
	},
	"rules": [
		{"type": "deletion"},
		{"type": "non_fast_forward"},
		{
			"type": "pull_request",
			"parameters": {
				"required_approving_review_count": 0,
				"dismiss_stale_reviews_on_push": false,
				"require_code_owner_review": false,
				"require_last_push_approval": false,
				"required_review_thread_resolution": false
			}
		}
	],
	"bypass_actors": []
}
EOF
)

protected=0
failed=()

for owner in "${OWNERS[@]}"; do
	info "Repos owned by $owner"

	if ! repos=$(gh repo list "$owner" --limit 1000 --source --no-archived --json nameWithOwner --jq '.[].nameWithOwner'); then
		warn "Couldn't list repos for $owner"
		failed+=("$owner (couldn't list repos)")
		continue
	fi

	if [[ -z "$repos" ]]; then
		warn "No repos found"
		continue
	fi

	while IFS= read -r repo; do
		existing_id=$(gh api "repos/$repo/rulesets" --jq ".[] | select(.name == \"$RULESET_NAME\") | .id" 2>/dev/null | head -n1)

		if [[ -n "$existing_id" ]]; then
			method="PUT"
			endpoint="repos/$repo/rulesets/$existing_id"
			action="updated"
		else
			method="POST"
			endpoint="repos/$repo/rulesets"
			action="protected"
		fi

		if $DRY_RUN; then
			ok "$repo (would be $action)"
			continue
		fi

		if response=$(gh api --method "$method" "$endpoint" --input - <<< "$RULESET" 2>&1); then
			ok "$repo ($action)"
			protected=$((protected + 1))
		else
			# Private repos on a free personal plan can't use rulesets, GitHub answers with a 403
			reason=$(jq -r '.message // empty' <<< "$response" 2>/dev/null)
			warn "$repo: ${reason:-$response}"
			failed+=("$repo")
		fi
	done <<< "$repos"
done

echo

if $DRY_RUN; then
	info "Dry run, nothing was changed."
else
	info "Protected $protected repo(s)."
fi

if (( ${#failed[@]} > 0 )); then
	info "Couldn't protect ${#failed[@]}:"
	printf '   - %s\n' "${failed[@]}"
	exit 1
fi
