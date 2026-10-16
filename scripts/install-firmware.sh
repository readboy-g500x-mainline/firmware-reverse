#!/usr/bin/env bash
#
# install-firmware.sh —— 在新装的 Linux 上安装 G500X (MSM8937) 设备固件。
#
# 用法:
#   sudo ./install-firmware.sh
#       自动: 优先用仓库里的 <repo>/firmware/，没有就从 GitHub Release 下载
#   sudo ./install-firmware.sh g500x-firmware.tar.gz    # 指定本地 tar 包
#   sudo ./install-firmware.sh --dir /path/to/firmware  # 从已解开的目录
#
# 做的事:
#   1. 把固件复制进 /usr/lib/firmware (Arch) 或 /lib/firmware
#   2. 规整权限: 目录 755 / 文件 644 / 属主 root
#   3. 重载 qcom_sns_reg 模块、重启 iio-sensor-proxy（存在才做）
#
set -euo pipefail

REPO_SLUG="readboy-g500x-mainline/firmware-reverse"
RELEASE_URL="https://github.com/$REPO_SLUG/releases/latest/download/g500x-firmware.tar.gz"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_FW="$(cd "$SCRIPT_DIR/.." 2>/dev/null && pwd)/firmware"

usage() {
    sed -n '3,10p' "$0"
    exit "${1:-1}"
}

# ---------- 1. 解析参数（只校验，不干活）----------
MODE=""
VALUE=""
case "${1:-}" in
    --dir)  MODE=dir;  VALUE="${2:?--dir 后面要给目录}" ;;
    ""|-h|--help) [ -z "${1:-}" ] && MODE=auto || usage 0 ;;
    *)      MODE=tar;  VALUE="$1" ;;
esac
[ "$MODE" = dir ] && [ ! -d "$VALUE" ] && { echo "错误: 目录不存在: $VALUE" >&2; exit 1; }
[ "$MODE" = tar ] && [ ! -f "$VALUE" ] && { echo "错误: 找不到文件: $VALUE" >&2; exit 1; }

# ---------- 2. 需要 root（在下载/解包之前切换，避免临时目录泄漏）----------
if [ "$(id -u)" -ne 0 ]; then
    echo "需要 root 权限，使用 sudo 重新执行 ..."
    exec sudo -E bash "$0" "$@"
fi

# ---------- 3. 解析固件来源 ----------
SRC=""
TMPROOT=""
cleanup() { [ -n "$TMPROOT" ] && rm -rf "$TMPROOT"; }
trap cleanup EXIT

extract_tar() {
    local tar="$1"
    TMPROOT="$(mktemp -d)"
    if [ ! -f "$tar" ]; then
        command -v curl >/dev/null 2>&1 || { echo "错误: 需要 curl 才能下载固件" >&2; exit 1; }
        tar="$TMPROOT/dl.tar.gz"
        echo "下载固件: $1"
        curl -fL --progress-bar "$1" -o "$tar" || { echo "错误: 下载失败" >&2; exit 1; }
    fi
    tar -xzf "$tar" -C "$TMPROOT"
    SRC="$(find "$TMPROOT" -maxdepth 3 -type d -name firmware -print -quit)"
    [ -n "$SRC" ] || { echo "错误: 包里没有 firmware/ 目录" >&2; exit 1; }
}

case "$MODE" in
    dir)  SRC="$VALUE" ;;
    tar)  extract_tar "$VALUE" ;;
    auto)
        if [ -d "$REPO_FW" ]; then
            SRC="$REPO_FW"
            echo "使用仓库固件目录: $SRC"
        else
            extract_tar "$RELEASE_URL"
        fi
        ;;
esac

# ---------- 4. 目标目录 ----------
if [ -n "${FW_TARGET:-}" ]; then
    TGT="$FW_TARGET"; mkdir -p "$TGT"        # 测试用
elif [ -d /usr/lib/firmware ]; then
    TGT=/usr/lib/firmware
else
    TGT=/lib/firmware; mkdir -p "$TGT"
fi

n=$(find "$SRC" \( -type f -o -type l \) | wc -l)
echo "固件来源: $SRC"
echo "安装到  : $TGT"
echo "文件数量: $n"

# ---------- 5. 权限规整 + 复制 ----------
find "$SRC" -type d -exec chmod 755 {} +
find "$SRC" -type f -exec chmod 644 {} +
cp -dR "$SRC/." "$TGT/"

echo "固件已安装到 $TGT"

# ---------- 6. 让传感器立即生效 ----------
if command -v modprobe >/dev/null 2>&1; then
    modprobe -r qcom_sns_reg 2>/dev/null || true
    modprobe    qcom_sns_reg 2>/dev/null || true
fi
if command -v systemctl >/dev/null 2>&1; then
    systemctl restart iio-sensor-proxy 2>/dev/null || true
fi

echo "完成。传感器注册表: $TGT/qcom/sensors/sns.reg"
