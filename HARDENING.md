<!-- markdownlint-disable -->

# Hardening Report: mikefarah--yq/v4.54.1

> This file was generated automatically by the hardening agent.

**Policy SHA:** `374911c4be584df24e6da57af2d990570ef0f859`

**Test Policy SHA:** `843adf9e4b8f85d0c08b27b9d0b09dd094b54702`

**Harden Agent Version:** `2`

Action **mikefarah--yq/v4.54.1** was hardened automatically. 3 finding(s) were identified and resolved across 1 iteration(s).

## Findings Fixed

### script-injection (severity: high)

The Docker action passes `${{ inputs.cmd }}` as runs.args[0]. Its entrypoint script then runs that value through the shell with `RESULT=$(eval "$1")`, so anything in the input executes as shell code inside the container, including `;`, `|`, `$(...)` and backticks. Running a user-supplied command is what this action is for. Even so, any workflow that builds `cmd` from attacker-controlled context (for example PR titles or branch names) gets arbitrary command execution. Callers should treat `cmd` as code and never put untrusted data into it. The safer option is to call yq directly with an argv array instead of using eval.

Locations:

- `github-action/entrypoint.sh:4`

### prior-fix (severity: high)

Carried forward from this version's previous harden, which fixed it; fix it again unless the code no longer has the problem. The previous harden changed action.yml without recording a finding for it, and this analysis reported nothing there. Re-apply its security changes unless the code no longer needs them. The previous patch:
```diff
diff --git a/action.yml b/action.yml
index 2bd0de7..c670fe0 100644
--- a/action.yml
+++ b/action.yml
@@ -5,13 +5,13 @@ branding:
   color: gray-dark
 inputs:
   cmd:
-    description: 'The Command which should be run'
+    description: 'The Command which should be run, e.g. yq -i ''.foo.bar = "cool"'' config.yml. It is split into arguments honoring shell-style quotes but is NOT evaluated by a shell (no pipes, redirects, command substitution or $VAR expansion); use the yq env() operator to read environment variables.'
     required: true
 outputs:
   result:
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
index a328fbd..de75585 100755
--- a/github-action/entrypoint.sh
+++ b/github-action/entrypoint.sh
@@ -1,7 +1,13 @@
 #!/bin/sh -l
 set -e
 echo "::debug::\$cmd: $1"
-RESULT=$(eval "$1")
+# Split the command into arguments honoring shell-style quotes (so
+# `yq -i '.foo.bar = "cool"' 'config.yml'` keeps working) WITHOUT evaluating it:
+# ';', '|', '&&', '$(...)', backticks and variable references in the value are
+# passed through as literal argument text instead of being run by a shell.
+# Fail on an unmatched quote rather than silently dropping arguments.
+printf '%s' "$1" | xargs -r true
+RESULT=$(printf '%s' "$1" | xargs -r sh -c 'exec "$@"' sh)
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

Re-applied the previous harden. In github-action/entrypoint.sh, I replaced `eval "$1"`. The command is now split into arguments with xargs (quotes are honored), and `sh -c 'exec "$@"'` runs it directly with no shell evaluation. An unmatched quote now fails the step instead of silently dropping arguments. In action.yml, the cmd input description now explains that pipes, redirects, command substitution and $VAR expansion no longer work. The image reference is still pinned by digest (only its quoting changed), and runs.args is unchanged. Caveats: (1) The runtime image is the prebuilt mikefarah/yq:4-githubaction, pinned by digest. It ships upstream's own entrypoint, so this edit only takes effect if that image is rebuilt from the repo's github-action/Dockerfile. (2) Workflows whose cmd relies on shell features (pipes, redirects, $VAR) will behave differently with the hardened script.

