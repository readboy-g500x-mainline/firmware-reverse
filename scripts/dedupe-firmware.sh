#!/usr/bin/env bash
#
# dedupe-firmware.sh —— 把 firmware/ 里「内容完全相同」的重复固件改成相对符号链接。
#
# 这与上游 linux-firmware 的做法一致：/lib/firmware 里到处是
#   xxx.bin -> ../../somewhere/xxx.bin
# 这样的软链接。内核的固件加载器会正常跟随软链接。
#
# 规则：一组相同内容的文件里，选路径层级最少（其次字典序最小）的那个作为
#       规范文件，其余全部替换成指向它的相对软链接。
#
# 用法:
#   ./dedupe-firmware.sh [固件目录]     # 默认 firmware/
#   DRY_RUN=1 ./dedupe-firmware.sh      # 只看会改什么，不动文件
#
set -euo pipefail

FW="${1:-firmware}"
DRY="${DRY_RUN:-0}"

[ -d "$FW" ] || { echo "错误: 找不到目录 $FW" >&2; exit 1; }

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# 1) 所有普通文件按内容哈希排序（相同内容会挨在一起）
find "$FW" -type f -print0 | xargs -0 sha256sum | LC_ALL=C sort -k1,1 > "$tmp/sums"

# 2) 逐组处理
group=()
links=0
bytes=0

flush_group() {
    [ "${#group[@]}" -lt 2 ] && { group=(); return 0; }

    # 选规范文件：层级最少，其次字典序最小
    local canon="" best=999999 p d
    for p in "${group[@]}"; do
        d=$(awk -F/ '{print NF}' <<<"$p")
        if [ "$d" -lt "$best" ] || { [ "$d" -eq "$best" ] && [[ "$p" < "$canon" ]]; }; then
            best=$d
            canon="$p"
        fi
    done

    for p in "${group[@]}"; do
        [ "$p" = "$canon" ] && continue
        rel="$(realpath --relative-to="$(dirname "$p")" "$canon")"
        size=$(stat -c%s "$canon")
        if [ "$DRY" = 1 ]; then
            echo "  $p -> $rel"
        else
            rm -f "$p"
            ln -s "$rel" "$p"
        fi
        links=$((links + 1))
        bytes=$((bytes + size))
    done
    group=()
}

while IFS= read -r line; do
    hash="${line%% *}"
    path="${line#* }"
    if [ "$hash" != "${cur:-}" ]; then
        flush_group
        cur="$hash"
    fi
    group+=("$path")
done < "$tmp/sums"
flush_group

if [ "$DRY" = 1 ]; then
    echo
    echo "DRY RUN：共 ${links} 个文件会被换成软链接（可省 $((bytes / 1048576)) MiB）"
else
    echo "完成：${links} 个重复文件已改为软链接（省下 $((bytes / 1048576)) MiB）"
fi
