<!-- markdownlint-disable -->

# Hardening Report: mikefarah--yq/v4.54.3

> This file was generated automatically by the hardening agent.

**Policy SHA:** `374911c4be584df24e6da57af2d990570ef0f859`

**Test Policy SHA:** `843adf9e4b8f85d0c08b27b9d0b09dd094b54702`

**Harden Agent Version:** `2`

Action **mikefarah--yq/v4.54.3** was hardened automatically. 4 finding(s) were identified and resolved across 1 iteration(s).

## Findings Fixed

### script-injection (severity: high)

Rule (a)/(b) via the Docker entrypoint: action.yml passes `${{ inputs.cmd }}` to the container as runs.args. The container entrypoint (github-action/entrypoint.sh) then runs that argument through a shell with `RESULT=$(eval "$1")`. So whatever the calling workflow puts in the input runs as shell code inside the container. If a workflow builds `cmd` from attacker-controlled data such as PR titles or branch names, that leads to command injection. Running the input as a shell command is how this action is meant to work, but callers must never put untrusted data into `cmd`.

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

Carried forward from this version's previous harden, which fixed it; fix it again unless the code no longer has the problem. The previous harden changed github-action/Dockerfile without recording a finding for it, and this analysis reported nothing there. Re-apply its security changes unless the code no longer needs them. The previous patch:
```diff
diff --git a/github-action/Dockerfile b/github-action/Dockerfile
index e1fb021..7da12d2 100644
--- a/github-action/Dockerfile
+++ b/github-action/Dockerfile
@@ -1,4 +1,4 @@
-FROM mikefarah/yq:4@sha256:11a1f0b604b13dbbdc662260d8db6f644b22d8553122a25c1b5b2e8713ca6977
+FROM mikefarah/yq:4.54.3@sha256:7834187596ad56fd5a81436114e0b0b9dd54c91bb43946d1f7145b2be5f9c3d2
 
 COPY entrypoint.sh /entrypoint.sh
 

```

Locations:

- `github-action/Dockerfile`

### prior-fix (severity: high)

Carried forward from this version's previous harden, which fixed it; fix it again unless the code no longer has the problem. The previous harden changed github-action/entrypoint.sh without recording a finding for it, and this analysis reported nothing there. Re-apply its security changes unless the code no longer needs them. The previous patch:
```diff
diff --git a/github-action/entrypoint.sh b/github-action/entrypoint.sh
index a328fbd..f491f16 100755
--- a/github-action/entrypoint.sh
+++ b/github-action/entrypoint.sh
@@ -1,7 +1,12 @@
 #!/bin/sh -l
 set -e
 echo "::debug::\$cmd: $1"
-RESULT=$(eval "$1")
+# Split the command string into arguments honoring quotes (like the shell
+# would), but WITHOUT evaluating it: no command substitution, variable
+# expansion, pipes, redirects or command chaining are performed.
+# Fail early on an unmatched quote.
+printf '%s' "$1" | xargs -r true >/dev/null
+RESULT=$(printf '%s' "$1" | xargs -r sh -c '"$@"' sh)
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

Re-applied the previous harden's three changes.

1. github-action/entrypoint.sh: replaced `RESULT=$(eval "$1")` with a split that respects quotes but evaluates nothing. It runs `xargs -r true` first so an unmatched quote fails the step, then runs `xargs -r sh -c '"$@"' sh`. The script stays POSIX sh, which the Alpine/busybox image needs. Known catch: a `cmd` that relies on shell features (pipes, redirects such as `> out.yml`, `&&`, or `$VAR`) gets those characters passed to yq as literal text instead of having them run. Only plain `yq ...` commands still work. Untested.

2. github-action/Dockerfile: the base image is now mikefarah/yq:4.54.3@sha256:7834187596ad56fd5a81436114e0b0b9dd54c91bb43946d1f7145b2be5f9c3d2. I checked the digest with lookup_container_digest.

3. action.yml: the image line is unchanged apart from switching from single to double quotes. It is still docker://mikefarah/yq:4-githubaction@sha256:e1b8c865..., and I confirmed that digest is current. runs.args is unchanged, per the docker-args rule.

Important: action.yml runs a pre-built upstream image, not the repo's github-action/Dockerfile. So the entrypoint.sh fix only takes effect if that image is rebuilt from this source. As published, the action still runs upstream's `eval` entrypoint, so callers must not pass untrusted data into `cmd`.

