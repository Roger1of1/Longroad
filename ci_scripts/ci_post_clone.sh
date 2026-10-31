#!/bin/sh
# Xcode Cloud runs this right after it clones the repository (Apple, "Writing custom build scripts"; docs/xcode-cloud.md).
# Longroad.xcodeproj is generated from project.yml and never committed (.gitignore), so make it before Xcode Cloud looks for it.
# A workflow may set DEVELOPMENT_TEAM in its environment; tools/generate-project.sh passes it to the project.
set -e
cd "$CI_PRIMARY_REPOSITORY_PATH"
export HOMEBREW_NO_AUTO_UPDATE=1
command -v xcodegen >/dev/null || brew install xcodegen
tools/generate-project.sh
