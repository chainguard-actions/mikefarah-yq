#!/bin/sh -l
set -e
echo "::debug::\$cmd: $1"
# Split the command string into arguments honoring quotes (like the shell
# would), but WITHOUT evaluating it: no command substitution, variable
# expansion, pipes, redirects or command chaining are performed.
# Fail early on an unmatched quote.
printf '%s' "$1" | xargs -r true >/dev/null
RESULT=$(printf '%s' "$1" | xargs -r sh -c '"$@"' sh)
echo "::debug::\$RESULT: $RESULT"
# updating from 
# https://github.com/orgs/community/discussions/26288#discussioncomment-3876281
# https://docs.github.com/en/actions/using-workflows/workflow-commands-for-github-actions#setting-an-output-parameter
delimiter=$(cat /proc/sys/kernel/random/uuid)
echo "result<<${delimiter}" >> "${GITHUB_OUTPUT}"
echo "${RESULT}" >> "${GITHUB_OUTPUT}"
echo "${delimiter}" >> "${GITHUB_OUTPUT}"
