#!/bin/bash
# Install outside the checkout as ACTIONS_RUNNER_HOOK_JOB_STARTED.
set -eu
deny() { echo 'This runner only accepts Sunfold release jobs.' >&2; exit 1; }
[[ ${GITHUB_REPOSITORY:-} == pistonsky/sunfold ]] || deny
[[ ${GITHUB_WORKFLOW_REF:-} == "pistonsky/sunfold/.github/workflows/testflight.yml@${GITHUB_REF:-}" ]] || deny
case "${GITHUB_EVENT_NAME:-}:${GITHUB_REF:-}" in
  workflow_dispatch:refs/heads/main|push:refs/tags/v[0-9]*) ;;
  *) deny ;;
esac
