#!/usr/bin/env bash
# PreToolUse：工具要碰 ~/2ndBrain 時自動 git pull（5 分鐘內只 pull 一次）。
# 失敗不擋工具，只提醒（離線、本地有未 commit 衝突等）。
input=$(cat)
grep -q '2ndBrain' <<<"$(jq -c '.tool_input' <<<"$input")" || \
  [[ "$(jq -r '.cwd // ""' <<<"$input")" == "$HOME/2ndBrain"* ]] || exit 0

stamp=/tmp/claude-2ndbrain-pull.stamp
if [[ -f $stamp ]] && (( $(date +%s) - $(stat -c %Y "$stamp") < 300 )); then exit 0; fi

if msg=$(timeout 30 git -C "$HOME/2ndBrain" pull --ff-only -q 2>&1); then
  touch "$stamp"
else
  jq -n --arg m "2ndBrain 自動 git pull 失敗，請先處理再編輯：$msg" \
    '{systemMessage:$m, hookSpecificOutput:{hookEventName:"PreToolUse", additionalContext:$m}}'
fi
exit 0
