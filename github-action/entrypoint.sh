#!/bin/sh -l
set -e
echo "::debug::\$cmd: $1"
# The `cmd` input is split into words honouring shell-style quoting
# (e.g. `yq -i '.a = "x"' f.yml`) and executed directly, WITHOUT a shell
# evaluating it: ';', '|', '&&', '$(...)', backticks and redirections inside
# the value are passed to the command as literal argument text and are never
# executed. Pass untrusted data via env and read it with yq's strenv()/env().
if [ -z "$1" ]; then
  echo "::error::cmd input is empty"
  exit 1
fi
# Fail on an unmatched quote instead of silently dropping arguments.
printf '%s' "$1" | xargs -r true >/dev/null
# Tokenize with xargs (quote-aware), re-quote every token safely with single
# quotes, and load them as positional parameters. The command itself is then
# run directly (not via xargs), so it keeps the container's stdin.
quote_script=$(mktemp)
cat > "$quote_script" <<'EOF'
for a do
  printf '%s\n' "$a" | sed "s/'/'\\\\''/g; 1s/^/'/; \$s/\$/' /"
done
EOF
quoted=$(printf '%s' "$1" | xargs -r sh "$quote_script")
rm -f "$quote_script"
eval "set -- $quoted"
RESULT=$("$@")
echo "::debug::\$RESULT: $RESULT"
# updating from 
# https://github.com/orgs/community/discussions/26288#discussioncomment-3876281
# https://docs.github.com/en/actions/using-workflows/workflow-commands-for-github-actions#setting-an-output-parameter
delimiter=$(cat /proc/sys/kernel/random/uuid)
echo "result<<${delimiter}" >> "${GITHUB_OUTPUT}"
echo "${RESULT}" >> "${GITHUB_OUTPUT}"
echo "${delimiter}" >> "${GITHUB_OUTPUT}"
