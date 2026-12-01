#!/usr/bin/env bash
# The kit stays brand agnostic: fail if any tracked file or any fetched renderer file mentions
# the brand this toolkit was extracted from, or if the fetched renderer hardcodes that brand's
# design-token vocabulary. LICENSE/NOTICE and workflow files are exempt (attribution and the
# guard's own wiring); kit code may mention token names generically, the renderer may not.
set -u

PATTERN='m[e]t[a]m[a]sk'
TOKENS='(error|success|warning|info)-default|primary-(default|inverse)|accent0[0-9]-normal'
status=0

matches="$(git grep -I -i -l -E "$PATTERN" -- ':!LICENSE' ':!NOTICE' ':!.github/workflows/*')"
git_status=$?
if [ "$git_status" -ge 2 ]; then
	echo "::error::branding guard itself failed (git grep status $git_status)"
	exit 1
fi
if [ "$git_status" -eq 0 ]; then
	echo "::error::repo must stay unbranded; matches listed above"
	echo "$matches"
	status=1
fi

if [ -d render ]; then
	fetched="$(grep -r -I -i -l -E "$PATTERN" render/)"
	grep_status=$?
	if [ "$grep_status" -ge 2 ]; then
		echo "::error::branding guard itself failed (grep status $grep_status)"
		exit 1
	fi
	if [ "$grep_status" -eq 0 ]; then
		echo "::error::the fetched tiny-video-renderer must stay unbranded; matches listed above"
		echo "$fetched"
		status=1
	fi
	vocab="$(grep -r -I -l -E "$TOKENS" render/)"
	grep_status=$?
	if [ "$grep_status" -ge 2 ]; then
		echo "::error::branding guard itself failed (grep status $grep_status)"
		exit 1
	fi
	if [ "$grep_status" -eq 0 ]; then
		echo "::error::the fetched tiny-video-renderer hardcodes brand design-token vocabulary; it must come from theme data"
		echo "$vocab"
		status=1
	fi
fi

exit "$status"
