#!/bin/sh
# ci-passed.sh <sha>: exits 0 only if GitHub's own record of the platform
# repo's workflow runs shows a run of .github/workflows/ci.yml (make ci),
# dispatched by hand on main for exactly <sha>, that succeeded, its ci job
# included, run on a GitHub-hosted runner or one of Olivia's CI runners
# (#613, #622, INV-106). The publish workflow refuses to build otherwise.
# A commit status is never asked: anyone with statuses: write can post one,
# and a run record can't be posted.
#
# A release: dispatch ci.yml on main (gh workflow run ci.yml --ref main),
# wait for it to pass, tag cli/vX.Y.Z on the commit it ran (the run's
# head_sha), then publish.
#
#   GH_TOKEN         a token that reads the platform repo's Actions (the
#                    release's PLATFORM_READ_TOKEN: Contents and Actions,
#                    Read)
#   PLATFORM         the repo, default Basekick-Labs/basekick-platform
#   CI_PASSED_TEST_API  tests only: a fake API's base. The real one is
#                    fixed, so no stray variable (Actions' GITHUB_API_URL)
#                    can send the token, or the answer, elsewhere.
#
# The runner fields: a GitHub-hosted job's (runner_group_id 0,
# runner_group_name "GitHub Actions"), or, since this private repo's hosted
# runners are billing-blocked (2026-12-18, INV-106), one of Olivia's CI
# runners' (group 1, "Default",
# runner olivia-<n>, label basekick-ci), as their job records show. If a
# release's dispatch passes but this refuses it, read the run's job record
# (gh api repos/Basekick-Labs/basekick-platform/actions/runs/<id>/jobs -q
# '.jobs[] | {name, runner_group_id, runner_group_name, runner_name, labels}')
# and change this and cipassed_test.go's fixture only to what those
# runners report.
set -eu

[ "$#" -eq 1 ] || { echo "usage: $0 <commit sha>" >&2; exit 2; }
sha=$1
case "$sha" in *[!0-9a-f]* | "") echo "ci-passed: not a full commit SHA: $sha" >&2; exit 2 ;; esac
[ "${#sha}" -eq 40 ] || { echo "ci-passed: not a full commit SHA: $sha" >&2; exit 2; }
: "${GH_TOKEN:?ci-passed: set GH_TOKEN}"
repo=${PLATFORM:-Basekick-Labs/basekick-platform}
api=${CI_PASSED_TEST_API:-https://api.github.com}

get() { # get <path>: the API's JSON, HTTPS only
	curl --proto '=https' --tlsv1.2 -fsS --max-time 30 -H "Authorization: Bearer $GH_TOKEN" \
		-H 'Accept: application/vnd.github+json' -H 'X-GitHub-Api-Version: 2022-11-28' "$api$1"
}

# An API error is said as one, never read as "no run": a token without
# Actions: Read gets a 403 here (the first dry run of 0.1.0, 2026-12-18).
refused() {
	echo "ci-passed: GitHub's API refused $1 (the HTTP error above): does the token have Contents and Actions, Read, on $repo?" >&2
	exit 1
}

# The filters in the query narrow it; the record's own fields decide.
answer=$(get "/repos/$repo/actions/workflows/ci.yml/runs?event=workflow_dispatch&branch=main&head_sha=$sha&status=success&per_page=100") ||
	refused "ci.yml's run records"
runs=$(printf '%s' "$answer" |
	jq -r --arg sha "$sha" --arg repo "$repo" '.workflow_runs[]
		| select(.path == ".github/workflows/ci.yml" and .event == "workflow_dispatch" and .head_branch == "main"
			and .head_sha == $sha and .status == "completed" and .conclusion == "success"
			and .repository.full_name == $repo and .head_repository.full_name == $repo)
		| .id')

for id in $runs; do
	case "$id" in *[!0-9]* | "") echo "ci-passed: a run ID that isn't a number" >&2; exit 1 ;; esac
	# The run's ci job ran and passed (never a run whose job was skipped),
	# on GitHub's own runners (group 0, "GitHub Actions", a named runner),
	# or on one of Olivia's CI runners (group 1, "Default", olivia-<n>,
	# labelled basekick-ci). Olivia's word on make ci is inside INV-106's
	# trust base (the build itself runs on GitHub's runners): whoever
	# controls it can report any result. Any other runner fails closed.
	jobs=$(get "/repos/$repo/actions/runs/$id/jobs?per_page=100") || refused "run $id's jobs"
	if printf '%s' "$jobs" |
		jq -e --arg sha "$sha" '[.jobs[] | select(.name == "ci" and .head_sha == $sha and .status == "completed" and .conclusion == "success"
			and (.runner_group_id | type) == "number"
			and ((.runner_group_id == 0 and .runner_group_name == "GitHub Actions" and (.runner_name | type) == "string" and .runner_name != "")
				or (.runner_group_id == 1 and .runner_group_name == "Default" and (.runner_name | type) == "string"
					and (.runner_name | test("^olivia-[0-9]+$")) and (.labels | index("basekick-ci")) != null)))] | length > 0' >/dev/null; then
		echo "ci-passed: ci.yml passed $sha on main (run $id)"
		exit 0
	fi
done
echo "ci-passed: GitHub shows no successful ci.yml run dispatched on main for $sha: dispatch ci.yml on main, and tag the commit a passing run tested" >&2
exit 1
