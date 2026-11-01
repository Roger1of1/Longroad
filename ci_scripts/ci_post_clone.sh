#!/bin/sh
# Xcode Cloud runs this right after it clones the repository (Apple, "Writing custom build scripts"; docs/xcode-cloud.md).
# Longroad.xcodeproj is generated from project.yml and never committed (.gitignore), so make it before Xcode Cloud looks for it.
# A workflow may set DEVELOPMENT_TEAM in its environment; tools/generate-project.sh passes it to the project.
set -e
cd "$CI_PRIMARY_REPOSITORY_PATH"
export HOMEBREW_NO_AUTO_UPDATE=1
command -v xcodegen >/dev/null || brew install xcodegen
# An older macOS image's Homebrew can be out of date and pour an XcodeGen below project.yml's minimum (Xcode Cloud, Xcode 26.3
# on macOS 15.6, 1 November 2026: 2.45.4 against 2.46.0). Then update Homebrew once and upgrade it.
required=$(sed -n 's/^ *minimumXcodeGenVersion: *"*\([0-9.]*\)"*.*/\1/p' project.yml | head -1)
version=$(xcodegen --version 2>/dev/null | awk '{print $NF}')
if [ -n "$required" ] && [ "$(printf '%s\n%s\n' "$required" "$version" | sort -V | head -1)" != "$required" ]; then
    echo "ci_post_clone: XcodeGen ${version:-missing} is older than project.yml's $required; updating Homebrew"
    HOMEBREW_NO_AUTO_UPDATE= brew update
    brew upgrade xcodegen || brew install xcodegen
    xcodegen --version
fi
tools/generate-project.sh
