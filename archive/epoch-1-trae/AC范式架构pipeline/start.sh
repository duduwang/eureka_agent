#!/bin/bash
# macOS 版启动脚本（对应 start.bat）；缺少 Python / 依赖时自动下载安装
set -u

cd "$(dirname "$0")" || exit 1

pause_any() {
  if [ ! -t 0 ]; then
    return 0
  fi
  read -r -n 1 -s -p "按任意键继续..." _
  echo
}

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

# ---------- Python 查找 / 自动安装 ----------
python_usable() {
  [ -n "${1:-}" ] && [ -x "$1" ] && "$1" -c 'import sys; sys.exit(0 if sys.version_info >= (3, 10) else 1)' >/dev/null 2>&1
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

  echo "[安装] 未找到可用的 Python 3.10+，正在自动下载安装 python@3.13（Homebrew）..." >&2
  ensure_brew || return 1
  "$BREW" install python@3.13 >&2 || return 1
  eval "$("$BREW" shellenv 2>/dev/null)" 2>/dev/null || true
  for c in /opt/homebrew/bin/python3.13 /usr/local/bin/python3.13 /opt/homebrew/bin/python3 /usr/local/bin/python3; do
    if python_usable "$c"; then PY="$c"; return 0; fi
  done
  return 1
}

# 确保 pip 可用
ensure_pip() {
  if "$PY" -m pip --version >/dev/null 2>&1; then return 0; fi
  echo "[安装] 未找到 pip，正在自动安装..." >&2
  if "$PY" -m ensurepip --upgrade >&2 2>/dev/null; then return 0; fi
  if ensure_brew && "$BREW" install python >&2; then
    eval "$("$BREW" shellenv 2>/dev/null)" 2>/dev/null || true
    "$PY" -m pip --version >/dev/null 2>&1 && return 0
  fi
  return 1
}

echo "========================================"
echo "  需求结构化分析管道 v5.2"
echo "  Requirements Structuring Pipeline"
echo "========================================"
echo

echo "[1/3] 检查Python环境..."
if ! ensure_python; then
  echo "❌ 错误: 未找到 python3，且自动安装失败。请先安装 Python 3.8+"
  pause_any
  exit 1
fi
echo "✅ Python环境检查通过 ($PY)"
echo

echo "[2/3] 检查依赖..."
if [ ! -f "requirements.txt" ]; then
  echo "⚠️  警告: 未找到requirements.txt"
else
  if "$PY" -c "import streamlit" >/dev/null 2>&1; then
    echo "✅ 依赖已安装"
  else
    echo "[安装] 依赖缺失，正在自动执行 pip install -r requirements.txt ..."
    if ! ensure_pip; then
      echo "❌ 错误: pip 不可用，无法自动安装依赖"
      pause_any
      exit 1
    fi
    if ! "$PY" -m pip install -r requirements.txt; then
      echo "[安装] pip 安装失败，尝试 --break-system-packages 重试..."
      if ! "$PY" -m pip install --break-system-packages -r requirements.txt; then
        echo "❌ 错误: 依赖安装失败，请检查网络后重试"
        pause_any
        exit 1
      fi
    fi
    echo "✅ 依赖安装完成"
  fi
fi
echo

echo "[3/3] 启动Streamlit UI..."
echo
echo "========================================"
echo "  启动中，请稍候..."
echo "  访问地址以 boot.py 输出为准"
echo "========================================"
echo

"$PY" interfaces/boot.py ui
RC=$?

if [ "$RC" -ne 0 ]; then
  echo
  echo "❌ 启动失败，请检查错误信息"
  pause_any
  exit "$RC"
fi
