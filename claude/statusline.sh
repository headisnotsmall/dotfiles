#!/usr/bin/env bash
# Claude Code statusline: 目錄 (branch) │ model │ context % │ session cost
input=$(cat)

dir=$(jq -r '.workspace.current_dir // .cwd // empty' <<<"$input")
model=$(jq -r '.model.display_name // .model.id // "?"' <<<"$input")
cost=$(jq -r '.cost.total_cost_usd // empty' <<<"$input")
pct=$(jq -r '.context_window.used_percentage // empty' <<<"$input")

# 舊版沒有 context_window.used_percentage 時，從 transcript 最後一筆 usage 推算
if [[ -z "$pct" ]]; then
  tp=$(jq -r '.transcript_path // empty' <<<"$input")
  size=$(jq -r '.context_window.context_window_size // 200000' <<<"$input")
  if [[ -f "$tp" ]]; then
    used=$(tac "$tp" 2>/dev/null | jq -rn --argjson s 0 '
      first(inputs | select(.type=="assistant" and .message.usage != null and (.isSidechain|not))
      | .message.usage | (.input_tokens // 0) + (.cache_read_input_tokens // 0) + (.cache_creation_input_tokens // 0))' 2>/dev/null)
    [[ -n "$used" && "$used" != "null" ]] && pct=$(( used * 100 / size ))
  fi
fi

short=${dir/#$HOME/\~}
branch=""
if [[ -n "$dir" ]] && b=$(git -C "$dir" symbolic-ref --short -q HEAD 2>/dev/null) && [[ "$dir" != "$HOME" ]]; then
  branch=" \033[35m($b)\033[0m"
fi

out="\033[01;34m${short}\033[0m${branch} │ \033[36m${model}\033[0m"

if [[ -n "$pct" ]]; then
  p=${pct%.*}
  if   (( p >= 70 )); then c="\033[31m"   # 紅：該 /clear 或 /compact 了
  elif (( p >= 40 )); then c="\033[33m"   # 黃
  else                     c="\033[32m"; fi
  out+=" │ ctx ${c}${p}%\033[0m"
fi

[[ -n "$cost" ]] && out+=" │ \$$(printf '%.2f' "$cost")"

printf '%b' "$out"
