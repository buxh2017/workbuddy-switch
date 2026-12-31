#!/usr/bin/env bash
set -euo pipefail

REPO="buxh2017/workbuddy-switch"
ASSET="wb-switch-linux-x64"
INSTALL_DIR="${INSTALL_DIR:-/usr/local/bin}"
INSTALL_PATH="${INSTALL_DIR}/workbuddy-switch"
TAG="${1:-}"

if [ "$(uname -s)" != "Linux" ]; then
  echo "错误：此脚本仅支持 Linux / WSL（当前系统：$(uname -s)）。" >&2
  exit 1
fi

ARCH="$(uname -m)"
if [ "$ARCH" != "x86_64" ] && [ "$ARCH" != "amd64" ]; then
  echo "错误：当前仅提供 x86_64 二进制（当前架构：${ARCH}）。" >&2
  exit 1
fi

if ! command -v curl >/dev/null 2>&1; then
  echo "错误：未找到 curl，请先安装 curl。" >&2
  exit 1
fi

# 未指定版本时，自动查找最新的 server-v* Release
if [ -z "$TAG" ]; then
  TAG="$(
    curl -fsSL "https://api.github.com/repos/${REPO}/releases?per_page=20" \
      | grep -oE '"tag_name":[[:space:]]*"server-v[^"]+"' \
      | head -n 1 \
      | sed -E 's/.*"([^"]+)"$/\1/' \
      || true
  )"
fi

if [ -z "$TAG" ]; then
  echo "错误：未能获取最新的 server-v* Release 版本，请手动传入版本号，例如：bash install-linux.sh server-v0.1.62" >&2
  exit 1
fi

DOWNLOAD_URL="https://github.com/${REPO}/releases/download/${TAG}/${ASSET}"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

echo "正在下载 ${ASSET} (${TAG})..."
curl -fL --progress-bar "$DOWNLOAD_URL" -o "${TMP_DIR}/${ASSET}"

if [ ! -s "${TMP_DIR}/${ASSET}" ]; then
  echo "错误：下载的文件为空，请检查 Release 是否包含 ${ASSET}。" >&2
  exit 1
fi

chmod +x "${TMP_DIR}/${ASSET}"

# 若存在旧版全局 npm 包，自动卸载避免命令冲突
if command -v npm >/dev/null 2>&1; then
  if npm list -g --depth=0 workbuddy-switch >/dev/null 2>&1; then
    echo "检测到旧版全局 npm 包 workbuddy-switch，正在卸载..."
    npm uninstall -g workbuddy-switch
  fi
fi

# 安装到目标目录（无写权限时自动使用 sudo）
if [ -d "$INSTALL_DIR" ] && [ -w "$INSTALL_DIR" ]; then
  mv -f "${TMP_DIR}/${ASSET}" "$INSTALL_PATH"
elif [ "$(id -u)" -eq 0 ]; then
  mkdir -p "$INSTALL_DIR"
  mv -f "${TMP_DIR}/${ASSET}" "$INSTALL_PATH"
else
  sudo mkdir -p "$INSTALL_DIR"
  sudo mv -f "${TMP_DIR}/${ASSET}" "$INSTALL_PATH"
fi

echo
echo "安装完成：${INSTALL_PATH}"
"$INSTALL_PATH" version || true
echo
echo "常用启动命令："
echo "  workbuddy-switch                    # 默认监听 0.0.0.0:57890，不打开浏览器"
echo "  workbuddy-switch --host 127.0.0.1   # 仅限本机访问"
echo "  workbuddy-switch --port 8080        # 指定端口"
echo "  workbuddy-switch --open             # 需要时显式打开浏览器"
