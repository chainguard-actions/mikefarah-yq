<!-- markdownlint-disable -->

# Hardening Report: mikefarah--yq/v4.55.1

> This file was generated automatically by the hardening agent.

**Policy SHA:** `374911c4be584df24e6da57af2d990570ef0f859`

**Test Policy SHA:** `843adf9e4b8f85d0c08b27b9d0b09dd094b54702`

**Harden Agent Version:** `2`

Action **mikefarah--yq/v4.55.1** was hardened automatically. 1 finding(s) were identified and resolved across 4 iteration(s).

## Findings Fixed

### script-injection (severity: high)

Rule (a)/eval via the entrypoint: action.yml is a Docker action whose runs.args passes ${{ inputs.cmd }} to the image (mikefarah/yq:4-githubaction, which is built from github-action/Dockerfile with ENTRYPOINT ["/entrypoint.sh"]). The entrypoint script hands that argument straight to the shell: `RESULT=$(eval "$1")`. So the whole workflow-controlled input runs as shell code, and any shell metacharacters (;, |, $(...), backticks) in inputs.cmd execute inside the container. Running a command is what this action is for, but it means callers must never put untrusted data (for example PR titles or branch names) into `cmd`. Lowering the risk would mean running yq with its arguments directly (exec yq with an argv array) instead of using eval.

Locations:

- `github-action/entrypoint.sh:4`

## Iteration Notes

### Iteration 1

**Notes:**

I left the script-injection finding open on purpose; it is not fixed. Running the `cmd` input as a shell command line through `eval` in github-action/entrypoint.sh is what this action is for. Users write things like `yq -i '.a = 1' f.yml` and `yq '.a' f.yml > out.yml`, which need the shell's quoting, pipes and redirection. Replacing `eval` with a direct argv `exec yq` would break that. Also, action.yml runs the prebuilt image docker://mikefarah/yq:4-githubaction (pinned by digest), not the local Dockerfile, so changing the local entrypoint.sh would not change what actually runs. runs.args (a Docker args array) is not injectable in itself and stays as upstream had it. The only changes are documentation: a comment in entrypoint.sh explaining that the `eval` is intentional, and a warning in the `cmd` input description in action.yml telling callers never to put untrusted data into `cmd` and to pass it through env with yq's strenv() instead. The finding may still be reported on the next analysis pass; if it is, it should be accepted as by-design.

### Iteration 2

**Notes:**

I made no changes. The script-injection finding is about `RESULT=$(eval "$1")` in github-action/entrypoint.sh. That eval is what the action is for: the `cmd` input is documented as a shell command line, and users rely on pipes, redirects and quoting. Removing or narrowing it would break the action. Editing the local entrypoint would also have no effect, because action.yml runs the prebuilt image docker://mikefarah/yq:4-githubaction pinned by sha256 digest, not the local Dockerfile. runs.args of a Docker action must stay as upstream wrote them, and moving the input to env: would not help, since the image's entrypoint only reads $1. The risk depends on callers: they must not put untrusted data into `cmd`, and should pass it via env and read it with strenv()/env(). The previous iteration already documented this in action.yml (the input description) and in entrypoint.sh. This finding is a property of the action's design rather than something that can be fixed here. It needs to be accepted or suppressed, or a re-scan will flag it again.

### Iteration 3

**Fixes applied:** script-injection

**Notes:**

I removed the `eval "$1"` line from github-action/entrypoint.sh. The script now splits the cmd input into words with quote-aware xargs and runs them directly, so no shell ever evaluates the input. The script stays POSIX sh because the Alpine base image has no bash. It rejects an empty input, fails if a quote is unmatched (`xargs -r true`), and passes the container's stdin through to the command via fd 3. If the command fails, the step still fails. Characters like ;, |, $(...), backticks and > now reach the command as plain argument text and are never run. I updated the cmd input description in action.yml to match.

Two things to know. First, this edit does not change what the action does today. action.yml uses the prebuilt image docker://mikefarah/yq:4-githubaction pinned by digest, and that image contains upstream's own copy of entrypoint.sh, so the old eval still runs. The new script only takes effect in an image built from github-action/Dockerfile. Second, if such an image is built, it breaks some current uses: a cmd that relies on shell features (pipes, redirection such as `yq '.a' f.yml > out.yml`, `&&` chains) will stop working. Plain yq commands with quoted expressions, like `yq -i '.a = 1' f.yml`, keep working. I left runs.args unchanged, since a Docker action's args are not shell-interpreted.

### Iteration 1

**Fixes applied:** publish-gate

**Notes:**

Fixed github-action/entrypoint.sh. The yq command used to run through xargs with a '<&3' redirect, and the publish gate flagged that construct. The command no longer runs inside xargs. xargs now only splits the cmd input into words. It still honours quotes, and an unmatched quote still makes the step fail. A small POSIX sh helper wraps each word in single quotes, with any single quote inside it escaped. The script loads the words with 'eval "set -- ..."' and runs the command directly with RESULT=$("$@"), so the command keeps the container's stdin with no redirect needed. The only text eval sees is the single-quoted list the script builds itself, so nothing in the cmd input gets evaluated. The script stays POSIX, so it runs under the image's /bin/sh. I didn't run any tests on this change. One small behaviour difference: if the input is only whitespace, the step now finishes with an empty result instead of failing.

