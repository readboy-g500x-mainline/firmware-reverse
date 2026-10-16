#!/usr/bin/env bash
#
# install-firmware.sh —— 在新装的 Linux 上安装 G500X 设备固件。
#
# 用法:
#   sudo ./install-firmware.sh g500x-firmware.tar.gz   # 从 pack-firmware.sh 打出来的包安装
#   sudo ./install-firmware.sh --dir /path/to/firmware # 从已解开的 firmware/ 目录安装
#
# 做的事:
#   1. 把固件复制进 /usr/lib/firmware (Arch) 或 /lib/firmware
#   2. 规整权限: 目录 755 / 文件 644 / 属主 root
#   3. 重载 qcom_sns_reg 模块、重启 iio-sensor-proxy（存在才做）
#
set -euo pipefail

usage() {
    sed -n '3,11p' "$0"
    exit "${1:-1}"
}

SRC=""
TARBALL=""
case "${1:-}" in
    --dir)
        SRC="${2:?--dir 后面要给目录}"
        [ -d "$SRC" ] || { echo "错误: 目录不存在: $SRC" >&2; exit 1; }
        ;;
    ""|-h|--help)
        usage 0
        ;;
    *)
        TARBALL="$1"
        [ -f "$TARBALL" ] || { echo "错误: 找不到文件: $TARBALL" >&2; exit 1; }
        ;;
esac

# 需要 root（在解包之前就切换，避免临时目录泄漏）
if [ "$(id -u)" -ne 0 ]; then
    echo "需要 root 权限，使用 sudo 重新执行 ..."
    exec sudo -E bash "$0" "$@"
fi

TMP=""
if [ -n "$TARBALL" ]; then
    TMP="$(mktemp -d)"
    trap 'rm -rf "$TMP"' EXIT
    tar -xzf "$TARBALL" -C "$TMP"
    SRC="$(find "$TMP" -maxdepth 3 -type d -name firmware -print -quit)"
    [ -n "$SRC" ] || { echo "错误: 压缩包里没找到 firmware/ 目录" >&2; exit 1; }
fi

if [ -n "${FW_TARGET:-}" ]; then
    # 测试用: FW_TARGET=/tmp/xxx sudo -E ./install-firmware.sh ...
    TGT="$FW_TARGET"
    mkdir -p "$TGT"
elif [ -d /usr/lib/firmware ]; then
    TGT=/usr/lib/firmware
else
    TGT=/lib/firmware
    mkdir -p "$TGT"
fi

n=$(find "$SRC" \( -type f -o -type l \) | wc -l)
echo "固件来源: $SRC"
echo "安装到  : $TGT"
echo "文件数量: $n"
echo

# 权限规整（只动我们自己这份源）
find "$SRC" -type d -exec chmod 755 {} +
find "$SRC" -type f -exec chmod 644 {} +

# 复制: -d 保留符号链接, -R 递归; 以 root 运行所以新文件属主是 root
cp -dR "$SRC/." "$TGT/"

echo "固件已安装到 $TGT"

# 尽量让传感器立即生效
if command -v modprobe >/dev/null 2>&1; then
    modprobe -r qcom_sns_reg 2>/dev/null || true
    modprobe    qcom_sns_reg 2>/dev/null || true
fi
if command -v systemctl >/dev/null 2>&1; then
    systemctl restart iio-sensor-proxy 2>/dev/null || true
fi

echo "完成。传感器注册表: $TGT/qcom/sensors/sns.reg"
