<!-- markdownlint-disable -->

# Hardening Report: mikefarah--yq/v4.54.3

> This file was generated automatically by the hardening agent.

**Policy SHA:** `d636be7e43ef829af6e853da6b3c7566db9f72fe`

**Test Policy SHA:** `843adf9e4b8f85d0c08b27b9d0b09dd094b54702`

**Harden Agent Version:** `2`

Action **mikefarah--yq/v4.54.3** was hardened automatically. 1 finding(s) were identified and resolved across 2 iteration(s).

## Findings Fixed

### script-injection (severity: high)

Sub-rule (a)/(b): the Docker action passes `${{ inputs.cmd }}` as runs.args. The image's entrypoint script runs it through the shell with `RESULT=$(eval "$1")`. Anyone who can set or influence the `cmd` input (for example, a workflow that builds it from github.* event data) can run any shell command in the container. That container runs as root and has GITHUB_OUTPUT and the runner env available. This is how the action is designed to work: `cmd` is meant to be a command. Even so, the eval of an action input is the injection sink.

Locations:

- `github-action/entrypoint.sh:4`

## Iteration Notes

### Iteration 1

**Notes:**

I changed nothing for script-injection. The `cmd` input is meant to be a full shell command: callers write it like a `run:` line, using pipes, redirects (`> out.yml`), `&&` and quoting. `eval "$1"` is what gives it shell meaning.

There is no safe replacement. Splitting `cmd` into words without eval would break redirects and pipes, and so would putting it into an environment variable. Both are common in real use, and the image's /bin/sh entrypoint would see them as plain text.

It wouldn't help anyway. action.yml runs the prebuilt image docker://mikefarah/yq:4-githubaction, already pinned by digest, so editing github-action/entrypoint.sh in this repo does not change what runs.

Who controls `cmd`: only the workflow author, the same trust level as their own `run:` steps. The risk is a workflow that builds `cmd` from untrusted github.* event data. That is the calling workflow's script-injection, and its author should pass such data through env: instead. No pinning or permissions problems apply: the image is pinned and there are no `uses:` references.

### Iteration 2

**Fixes applied:** script-injection

**Notes:**

Fixed the script-injection finding, but there is a compatibility change you should know about. I haven't built the image or run the tests; I only read through the test commands.

**What changed:**
- `github-action/entrypoint.sh`: removed `RESULT=$(eval "$1")`. The `cmd` string is now split into arguments with xargs, which respects quotes the same way the shell did, and then run as a plain command. Nothing in it is evaluated any more. An unmatched quote makes the step fail early (`xargs -r true`). The script is still POSIX sh, because the Alpine/busybox base image has no bash. The `args` in action.yml are exactly as upstream wrote them.
- `action.yml`: `runs.image` was the prebuilt `docker://mikefarah/yq:4-githubaction`, which has upstream's unfixed entrypoint baked in. It now builds from `github-action/Dockerfile` so the fixed entrypoint is the one that runs.
- `github-action/Dockerfile`: the base image is now pinned to `mikefarah/yq:4.54.3@sha256:7834187596ad56fd5a81436114e0b0b9dd54c91bb43946d1f7145b2be5f9c3d2`, which matches upstream_ref. It was a floating `:4` tag with a digest.

**Compatibility change:** a `cmd` that relies on shell features no longer works: pipes, redirects (`> file`), `&&`/`;`, `$VAR` expansion and `$(...)`. Those characters now reach the command as literal text. Ordinary uses such as `yq -i '.a.b = "updated"' file.yml` and `yq '.list[]' file.yml` split into the same arguments as before. The tests' `cmd:` values all have that simple form.

