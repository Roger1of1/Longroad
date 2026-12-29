#!/usr/bin/env bash
# One line on Roger's Mac from the checks to the upload window (28 December 2026). This is its first version: it runs the round
# before an archive and then waits. When the branch brings its next version (the widget's check, the wait for a fix, the archive
# and the Organizer), it pulls it and goes on with that one, so the line is pasted once.
#
# Usage: cd ~/Longroad && git fetch origin && git checkout <work branch> && git pull --rebase && tools/mac-beta.sh
#   Stop it with ^C at any time. Written for the bash 3.2 macOS ships; wrapped in { ... } so that a pull that changes this file
#   cannot make it run half old and half new lines.
{
set -u
cd "$(git rev-parse --show-toplevel)" || exit 1
BRANCH=$(git symbolic-ref --quiet --short HEAD || true)
case "${BRANCH}" in
  '' | main) echo "mac-beta: check out the work branch first (this is '${BRANCH:-a detached head}')" >&2; exit 2 ;;
esac
SELF=$(git hash-object tools/mac-beta.sh)
trap 'echo; echo "停了。想接着来，再贴同一行就行。"; exit 130' INT

echo "== 第 1 步：编译和测试（第一次大约一小时）"
bash tools/mac-close-out.sh --with-app --skip-replay
echo
echo "== 第 1 步跑完了，结果在上面，也已经报到分支上。这个窗口别关：下一步从云端一到，它自己接着跑。想停就按 Control+C。"
while :; do
  git pull -q --rebase origin "${BRANCH}" || true
  if [ "$(git hash-object tools/mac-beta.sh)" != "${SELF}" ]; then
    echo "== 下一步到了，接着跑"
    exec bash tools/mac-beta.sh
  fi
  sleep "${LONGROAD_BETA_POLL:-30}"
done
}
