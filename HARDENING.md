<!-- markdownlint-disable -->

# Hardening Report: mikefarah--yq/v4.54.2

> This file was generated automatically by the hardening agent.

**Policy SHA:** `374911c4be584df24e6da57af2d990570ef0f859`

**Test Policy SHA:** `843adf9e4b8f85d0c08b27b9d0b09dd094b54702`

**Harden Agent Version:** `2`

Action **mikefarah--yq/v4.54.2** was hardened automatically. 3 finding(s) were identified and resolved across 1 iteration(s).

## Findings Fixed

### script-injection (severity: high)

The Docker action passes `${{ inputs.cmd }}` as runs.args to the githubaction image. That image is built from github-action/Dockerfile, whose ENTRYPOINT is /entrypoint.sh. Line 4 of the script runs the argument through eval: `RESULT=$(eval "$1")`. The shell therefore executes whatever is in the workflow-controlled `cmd` input, including `;`, `|`, `$(...)` and backticks. If a caller builds `cmd` from untrusted data such as PR titles or branch names, an attacker can run arbitrary commands in the container. This is the eval-of-arguments exception to the runs.args rule, so the script line is reported rather than the args.

Locations:

- `github-action/entrypoint.sh:4`

### prior-fix (severity: high)

Carried forward from this version's previous harden, which fixed it; fix it again unless the code no longer has the problem. The previous harden changed action.yml without recording a finding for it, and this analysis reported nothing there. Re-apply its security changes unless the code no longer needs them. The previous patch:
```diff
diff --git a/action.yml b/action.yml
index 2bd0de7..bfcfbf9 100644
--- a/action.yml
+++ b/action.yml
@@ -12,6 +12,6 @@ outputs:
     description: "The complete result from the yq command being run"
 runs:
   using: 'docker'
-  image: 'docker://mikefarah/yq:4-githubaction@sha256:e1b8c865f299ea6b02910a7ddf147d5d431244d4cc116f89c2148c9f53822906'
+  image: "docker://mikefarah/yq:4-githubaction@sha256:e1b8c865f299ea6b02910a7ddf147d5d431244d4cc116f89c2148c9f53822906"
   args:
     - ${{ inputs.cmd }}

```

Locations:

- `action.yml`

### prior-fix (severity: high)

Carried forward from this version's previous harden, which fixed it; fix it again unless the code no longer has the problem. The previous harden changed github-action/entrypoint.sh without recording a finding for it, and this analysis reported nothing there. Re-apply its security changes unless the code no longer needs them. The previous patch:
```diff
diff --git a/github-action/entrypoint.sh b/github-action/entrypoint.sh
index a328fbd..8e4cdb5 100755
--- a/github-action/entrypoint.sh
+++ b/github-action/entrypoint.sh
@@ -1,7 +1,12 @@
 #!/bin/sh -l
 set -e
 echo "::debug::\$cmd: $1"
-RESULT=$(eval "$1")
+# Do not eval the command: split it into arguments honoring quotes (as the
+# shell would) and execute it directly, so shell metacharacters such as
+# ';', '|', '&&', '$(...)' and backticks are passed as literal text.
+# Fail on an unmatched quote instead of silently dropping arguments.
+printf '%s' "$1" | xargs -r true
+RESULT=$(printf '%s' "$1" | xargs -r sh -c 'exec "$@"' yq-action)
 echo "::debug::\$RESULT: $RESULT"
 # updating from 
 # https://github.com/orgs/community/discussions/26288#discussioncomment-3876281

```

Locations:

- `github-action/entrypoint.sh`

## Iteration Notes

### Iteration 1

**Fixes applied:** script-injection, prior-fix

**Notes:**

I replaced the `eval "$1"` on line 4 of github-action/entrypoint.sh. The script now splits the command into words that respect quotes (using `xargs -r`) and runs them directly with `sh -c 'exec "$@"'`, so characters like `;`, `|`, `$()` and backticks reach yq as plain text. It first runs `xargs -r true >/dev/null`, so a command with an unmatched quote fails instead of quietly losing arguments. The script still runs under plain `sh`, so it works in the Alpine-based image. I also re-applied the earlier action.yml change, which only switches the image line from single to double quotes; the digest pin is the same. The args are unchanged.

Two things to check:
1. action.yml still uses the prebuilt image `mikefarah/yq:4-githubaction`, which contains upstream's original entrypoint.sh. My script change only takes effect if the image is rebuilt from github-action/Dockerfile and the action points to it.
2. Once the image does use the new script, any `cmd` that relies on shell features (pipes, redirects such as `> file`, `&&`, environment variable expansion) will stop working. This is the same change in behaviour the earlier harden made.

