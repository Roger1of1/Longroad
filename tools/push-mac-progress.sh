#!/usr/bin/env bash
# 把 Mac 上所有 worktree 的进度（含未提交的改动与被忽略的 SDD 账本 .superpowers/）推到 GitHub，给云端会话接手。
# 用法（在 Mac 的 Longroad 仓库目录里，不需要 Claude）：
#   git fetch origin claude/gifted-ride-wodtmy && git show FETCH_HEAD:tools/push-mac-progress.sh > /tmp/push-mac.sh && bash /tmp/push-mac.sh
#
# 安全性：
# - 不切分支、不改工作目录、不动本地分支与暂存区：未提交的改动用临时索引打成快照提交（父提交 = 该 worktree 的 HEAD），直接推到远端。
# - 只推到 mac/ 名下：每个 worktree → mac/wt/<分支名>（detached HEAD 用 detached-<目录名>）；全部本地分支原样 → mac/br/<分支名>。
#   不推 main、不 force、不 rebase。
# - 不提交真机库的拷贝（*.store、*.sqlite 及其 -wal / -shm）；.env、令牌、健康数据导出本来就在 .gitignore 里。
# 跑完把最后「贴回给 Claude」下面的输出贴回云端会话。
set -u

top=$(git rev-parse --show-toplevel) || exit 1
tmp=$(mktemp -d)
git -C "$top" worktree list --porcelain | sed -n 's/^worktree //p' > "$tmp/worktrees"

while IFS= read -r w <&3; do
    cd "$w" || { echo "✘ 进不去：$w"; continue; }
    branch=$(git branch --show-current)
    [ -n "$branch" ] || branch="detached-$(basename "$w")"
    head=$(git rev-parse HEAD) || continue

    export GIT_INDEX_FILE="$tmp/index-$RANDOM-$RANDOM"
    git read-tree HEAD
    git add -A -- . \
        ':(exclude)*.store' ':(exclude)*.store-wal' ':(exclude)*.store-shm' \
        ':(exclude)*.sqlite' ':(exclude)*.sqlite-wal' ':(exclude)*.sqlite-shm'
    if [ -d .superpowers ]; then git add -f -- .superpowers; fi
    tree=$(git write-tree)
    unset GIT_INDEX_FILE

    if [ "$tree" = "$(git rev-parse "HEAD^{tree}")" ]; then
        target=$head
        note="没有未提交的改动"
    else
        target=$(git commit-tree "$tree" -p "$head" -m "wip: Mac 会话中断时的进度（${branch}：未提交的改动与 SDD 账本的快照）")
        note="未提交的改动已打成快照提交"
    fi
    if git push -q origin "$target:refs/heads/mac/wt/$branch"; then
        echo "✔ $w → mac/wt/$branch（$note）"
    else
        echo "✘ 推送失败：$w（$branch）"
    fi
done 3< "$tmp/worktrees"

cd "$top" || exit 1
if git push -q origin 'refs/heads/*:refs/heads/mac/br/*'; then
    echo "✔ 全部本地分支 → mac/br/*"
else
    echo "✘ 本地分支推送失败"
fi

echo
echo "---- 贴回给 Claude ----"
git worktree list
git ls-remote --heads origin 'mac/*' | awk '{ print substr($1, 1, 8), $2 }'
rm -rf "$tmp"
