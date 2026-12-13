#!/usr/bin/env bash
# protect-repo.sh — block direct pushes to this repo's default branch, so changes only land via PR
# Usage: ./protect-repo.sh [--dry-run]
# Needs: gh (logged in as a repo admin), jq
#
# Adds a GitHub ruleset named "protect-default-branch" to aleem-ahmed/linux-config:
#   - changes must come through a pull request (0 approvals needed, so you can still merge your own PRs)
#   - no force pushes
#   - the default branch can't be deleted
#   - repo admins (you) can bypass all of this; collaborators and apps like Claude can't
# Re-running updates the existing ruleset instead of adding a second one.

set -uo pipefail

REPO="aleem-ahmed/linux-config"
RULESET_NAME="protect-default-branch"

info() { printf '\e[1;34m::\e[0m %s\n' "$*"; }
error() { printf '\e[1;31mError:\e[0m %s\n' "$*" >&2; exit 1; }

DRY_RUN=false

for arg in "$@"; do
	case "$arg" in
		--dry-run) DRY_RUN=true ;;
		-h|--help) sed -n '2,11p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
		*) error "Unknown option: $arg" ;;
	esac
done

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
	"bypass_actors": [
		{
			"actor_id": 5,
			"actor_type": "RepositoryRole",
			"bypass_mode": "always"
		}
	]
}
EOF
)

existing_id=$(gh api "repos/$REPO/rulesets" --jq ".[] | select(.name == \"$RULESET_NAME\") | .id" 2>/dev/null | head -n1)

if [[ "$existing_id" =~ ^[0-9]+$ ]]; then
	method="PUT"
	endpoint="repos/$REPO/rulesets/$existing_id"
	action="Updated"
else
	method="POST"
	endpoint="repos/$REPO/rulesets"
	action="Protected"
fi

if $DRY_RUN; then
	info "Dry run: would send $method $endpoint"
	exit 0
fi

if ! response=$(gh api --method "$method" "$endpoint" --input - <<< "$RULESET" 2>&1); then
	reason=$(jq -r '.message // empty' <<< "$response" 2>/dev/null)
	error "${reason:-$response}"
fi

info "$action $REPO"
