#!/usr/bin/env bash
#
# pack-firmware.sh —— 在「已经跑通的 G500X」上运行。
#
# 把 /lib/firmware 里「设备专有」的固件（= 不是 pacman 软件包提供的那部分）
# 打包成一个 tar.gz，拿到新装的 Linux 上用 install-firmware.sh 一键还原。
#
# 用法:
#   ./pack-firmware.sh                    # 输出 ./g500x-firmware-YYYYmmdd.tar.gz
#   ./pack-firmware.sh /path/out.tar.gz   # 指定输出文件
#   ./pack-firmware.sh --tree <目录>      # 不打包，直接写成目录树（用来更新仓库 firmware/）
#   ALL_QCOM=1 ./pack-firmware.sh         # 连 qcom/ 下的通用固件也一起打包
#
# 打包内容:
#   根目录分割固件  adsp.*  wcnss.*  modem.*  venus.*  widevine.*  ...  (remoteproc 直接加载这些)
#   modem/          modem 分区原始镜像 (含 modem_pr/mcfg 运营商配置)
#   modem_pr/       mcfg 配置
#   wlan/  persist/ system/          WLAN / 传感器 / 系统 NV
#   bluetooth/      .bt_nv.bin (蓝牙 NV)
#   qcom/sensors/   sns.reg 传感器注册表  +  qcom/a530_* GPU 固件
#
set -euo pipefail

FW=/usr/lib/firmware
[ -d "$FW" ] || FW=/lib/firmware
[ -d "$FW" ] || { echo "错误: 找不到固件目录 $FW" >&2; exit 1; }

OUT=""
MODE=tar
case "${1:-}" in
    --tree) MODE=tree; OUT="${2:?--tree 后面要给目录}" ;;
    *)      OUT="${1:-g500x-firmware-$(date +%Y%m%d).tar.gz}" ;;
esac
case "$OUT" in /*) ;; *) OUT="$PWD/$OUT" ;; esac

# 有些固件（如 bluetooth/.bt_nv.bin）是 root 只读，需要 root 才能打包
if [ "$(id -u)" -ne 0 ]; then
    echo "需要 root 权限读取固件，正在用 sudo 重新执行 ..."
    exec sudo -E bash "$0" "$@"
fi

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# 1) 软件包已经提供的固件（新系统装这些包即可，不必进包）
pacman -Ql $(pacman -Qq 2>/dev/null | grep -i firmware) 2>/dev/null \
    | awk '{print $2}' | grep -E "^$FW/" | LC_ALL=C sort -u > "$tmp/owned" || true

# 2) 实际存在的固件文件
find "$FW" \( -type f -o -type l \) | LC_ALL=C sort -u > "$tmp/actual"

# 3) 设备专有 = 实际存在 - 软件包提供
LC_ALL=C comm -23 "$tmp/actual" "$tmp/owned" > "$tmp/custom"

# 4) 过滤
if [ "${ALL_QCOM:-0}" = "1" ]; then
    cp "$tmp/custom" "$tmp/list"
else
    # qcom/ 下除 sensors 外基本都是 linux-firmware-qcom 提供的通用固件，剔除
    grep -vE "^$FW/qcom/" "$tmp/custom" > "$tmp/list" || true
    grep -E  "^$FW/qcom/sensors/" "$tmp/custom" >> "$tmp/list" || true
    # GPU 固件很小但是必须的，单独带上
    for f in qcom/a530_pm4.fw qcom/a530_pfp.fw qcom/a530v3_gpmu.fw2; do
        [ -e "$FW/$f" ] && echo "$FW/$f" >> "$tmp/list"
    done
fi
# 明显与本设备无关的 stock 固件
grep -vE "^$FW/(brcm/|regulatory\.db|skl_hda_dsp_generic-tplg\.bin)" "$tmp/list" \
    | LC_ALL=C sort -u > "$tmp/final"

count=$(wc -l < "$tmp/final")
[ "$count" -gt 0 ] || { echo "错误: 没找到任何设备专有固件" >&2; exit 1; }

# 5) 收集到临时目录，保持相对路径
stage="$tmp/stage"
mkdir -p "$stage/firmware"
while IFS= read -r f; do
    rel="${f#$FW/}"
    mkdir -p "$stage/firmware/$(dirname "$rel")"
    cp -a "$f" "$stage/firmware/$rel"
done < "$tmp/final"

# 6) 输出
if [ "$MODE" = tree ]; then
    rm -rf "$OUT"
    mkdir -p "$OUT"
    cp -a "$stage/firmware/." "$OUT/"
    echo "已写入 $count 个文件 -> $OUT/"
else
    tar -C "$stage" -czf "$OUT" firmware
    echo "已打包 $count 个文件"
    echo "  -> $OUT  ($(du -h "$OUT" | cut -f1))"
fi

echo
echo "顶层分布:"
sed 's#^/usr/lib/firmware/##' "$tmp/final" | sed 's#/.*##' \
    | LC_ALL=C sort | uniq -c | LC_ALL=C sort -rn | head -20
