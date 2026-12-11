#!/usr/bin/env python3
"""PreToolUse(Bash)：homelab 部署界線。

docker compose up/restart/build/down/stop/start 與 docker restart 只允許在授權專案目錄
（見 ~/.claude/CLAUDE.md「Homelab 部署界線」）。heredoc、引號內的文字不算指令。
"""
import json, os, re, sys

HOME = os.path.expanduser("~")
ALLOWED = [f"{HOME}/ro-idle", f"{HOME}/cpbl-bot"]
ALLOWED_CONTAINERS = {"ro-idle"}

data = json.load(sys.stdin)
cmd = data.get("tool_input", {}).get("command", "") or ""
cwd = data.get("cwd") or HOME

# 去掉 heredoc 內容與引號字串，避免把文件文字當指令
cmd = re.sub(r"<<-?\s*['\"]?(\w+)['\"]?.*?\n.*?\n\1\b", " ", cmd, flags=re.S)
cmd = re.sub(r"'[^']*'|\"[^\"]*\"", " Q ", cmd)

segments = re.split(r"&&|\|\||[;&|\n]", cmd)
cur = cwd
blocked = []


def resolve(p, base):
    p = os.path.expanduser(p)
    return os.path.normpath(p if p.startswith("/") else os.path.join(base, p))


def allowed_dir(d):
    return any(d == a or d.startswith(a + "/") for a in ALLOWED)


for seg in segments:
    words = seg.split()
    if not words:
        continue
    while words and (words[0] in ("sudo", "time", "env") or "=" in words[0]):
        words = words[1:]
    if not words:
        continue
    if words[0] in ("cd", "pushd") and len(words) > 1:
        cur = resolve(words[1], cur)
        continue
    if words[0] == "docker-compose":
        words = ["docker", "compose"] + words[1:]
    if words[0] != "docker" or len(words) < 2:
        continue
    if words[1] == "compose":
        if not any(w in ("up", "restart", "build", "down", "stop", "start") for w in words[2:]):
            continue
        d = cur
        for flag in ("-f", "--file", "--project-directory"):
            if flag in words:
                i = words.index(flag)
                if i + 1 < len(words):
                    d = resolve(words[i + 1], cur)
        if not allowed_dir(d):
            blocked.append(f"docker compose（目錄 {d}）")
    elif words[1] == "restart" or words[1:3] == ["container", "restart"]:
        names = [w for w in words[2:] if not w.startswith("-") and w != "restart"]
        bad = [n for n in names if n not in ALLOWED_CONTAINERS]
        if bad:
            blocked.append("docker restart " + " ".join(bad))

if blocked:
    print("部署界線：" + "、".join(blocked) + " 要由使用者自己跑。請把指令給使用者，不要執行。", file=sys.stderr)
    sys.exit(2)
