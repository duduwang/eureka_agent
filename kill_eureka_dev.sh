#!/bin/bash
# macOS 版：Eureka dev 进程清理（对应 kill_eureka_dev.bat）
set -u

ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT" || exit 1

export PYTHONUTF8=1
export PYTHONIOENCODING=utf-8

# ---------- Homebrew 查找 / 自动安装 ----------
BREW=""

load_brew() {
  if [ -n "$BREW" ] && [ -x "$BREW" ]; then return 0; fi
  local c
  for c in /opt/homebrew/bin/brew /usr/local/bin/brew; do
    if [ -x "$c" ]; then BREW="$c"; return 0; fi
  done
  if command -v brew >/dev/null 2>&1; then
    BREW="$(command -v brew)"; return 0
  fi
  return 1
}

ensure_brew() {
  if load_brew; then
    eval "$("$BREW" shellenv 2>/dev/null)" 2>/dev/null || true
    return 0
  fi
  echo "[安装] 未找到 Homebrew，正在自动下载安装（可能需要输入管理员密码）..." >&2
  if ! command -v curl >/dev/null 2>&1; then
    echo "[失败] 系统缺少 curl，无法下载 Homebrew。" >&2
    return 1
  fi
  NONINTERACTIVE=1 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" >&2 || return 1
  load_brew || return 1
  eval "$("$BREW" shellenv 2>/dev/null)" 2>/dev/null || true
}

# ---------- Python 查找 / 自动安装（要求 >=3.13） ----------
python_usable() {
  [ -n "${1:-}" ] && [ -x "$1" ] && "$1" -c 'import sys; sys.exit(0 if sys.version_info >= (3, 13) else 1)' >/dev/null 2>&1
}

PY=""
ensure_python() {
  local c
  for c in "${EUREKA_PYTHON:-}" /opt/homebrew/bin/python3.13 /usr/local/bin/python3.13 /opt/homebrew/bin/python3 /usr/local/bin/python3 "$HOME/miniconda3/bin/python3" /opt/miniconda3/bin/python3; do
    if python_usable "$c"; then PY="$c"; return 0; fi
  done
  if c="$(command -v python3 2>/dev/null || true)" && [ -n "$c" ]; then
    if python_usable "$c"; then PY="$c"; return 0; fi
  fi

  echo "[安装] 未找到可用的 Python 3.13+，正在自动下载安装 python@3.13（Homebrew）..." >&2
  ensure_brew || return 1
  "$BREW" install python@3.13 >&2 || return 1
  eval "$("$BREW" shellenv 2>/dev/null)" 2>/dev/null || true
  for c in /opt/homebrew/bin/python3.13 /usr/local/bin/python3.13 /opt/homebrew/bin/python3 /usr/local/bin/python3; do
    if python_usable "$c"; then PY="$c"; return 0; fi
  done
  return 1
}

if ! ensure_python; then
  echo "[ERROR] python3 (>=3.13) not found and auto-install failed. Install Python 3.13+ and add it to PATH."
  exit 1
fi

NOPAUSE=0
for a in "$@"; do
  if [ "$a" = "--no-pause" ]; then NOPAUSE=1; fi
done

echo "============================================================"
echo "   Kill-clean Eureka dev processes (kernel / bridge / electron / HSG / residue)"
echo "============================================================"
echo

if [ "$#" -eq 0 ]; then
  echo "   hint: --dry-run | --json | --graceful (opt-in) | --max-rounds N | --timeout-s S"
  echo
fi

"$PY" "$ROOT/kill_eureka_dev.py" "$@"
RC=$?
echo

if [ "$NOPAUSE" = "1" ] || [ ! -t 0 ]; then
  exit "$RC"
fi

read -r -n 1 -s -p "按任意键继续..." _
echo
exit "$RC"
