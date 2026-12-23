#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
case "${1:-}" in
    verify|archive|beta) ;;
    *) echo "Usage: ./release.sh verify|archive|beta" >&2; exit 2 ;;
esac

# Noninteractive RVM shells can inherit an older Ruby and its gem paths.
version=$(cat .ruby-version)
if [[ -x "$HOME/.rvm/rubies/ruby-$version/bin/ruby" ]]; then
    unset GEM_HOME GEM_PATH RUBYOPT RUBYLIB
    export PATH="$HOME/.rvm/rubies/ruby-$version/bin:$PATH"
fi
export BUNDLE_PATH="${SUNFOLD_BUNDLE_PATH:-vendor/bundle}" BUNDLE_FROZEN=true
export FASTLANE_SKIP_UPDATE_CHECK=1 FASTLANE_OPT_OUT=1
bundle check || bundle install
exec bundle exec fastlane ios "$1"
