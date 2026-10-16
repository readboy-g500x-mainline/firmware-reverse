# G500X 主线固件（原厂固件归档）

本仓库收集整理 G500X（Readboy G500X，MSM8937）在主线 Linux 使用所需的原厂固件。

## 用法

### 安装到系统（推荐）
```bash
git clone https://github.com/readboy-g500x-mainline/firmware-reverse.git
cd firmware-reverse
sudo ./scripts/install-firmware.sh
```
或直接下载 Release 中的 `g500x-firmware.tar.gz`：
```bash
curl -L https://github.com/readboy-g500x-mainline/firmware-reverse/releases/latest/download/g500x-firmware.tar.gz -o fw.tar.gz
sudo ./scripts/install-firmware.sh fw.tar.gz
```

### 生成 Release 包
```bash
sudo ./scripts/pack-firmware.sh        # 生成 g500x-firmware-YYYYmmdd.tar.gz
sudo ./scripts/pack-firmware.sh --tree # 导出 firmware 目录树
```

## 结构说明

- `firmware/` — 与 `/lib/firmware` 对应的最小可用集
  - 顶层：远程处理器固件（adsp、wcnss、venus、widevine、modem 等）
  - `modem/` — modem 相关
  - `modem_pr/` — 当前设备在用的运营商配置（mcfg）
  - `modem/image/modem_pr/` — stock 原始另一套运营商配置（保留备考）
  - `qcom/`、`wlan/`、`persist/`、`bluetooth/` — GPU、WLAN、NV、蓝牙等必要固件
- `scripts/` — 安装/打包脚本
- `docs/` — 设备移植相关文档

> 注：仓库已精简，删除了 `modem/image/` 下与顶层重复的实体文件。`system/` 内多余的 a530 副本也已剔除。

## 相关

- Phosh 补丁方案见 `/home/lkno/phosh-fix/`（仓库外）：打过补丁的 `wlroots0.20` 本地编译说明、PKGBUILD、rebuild 脚本。
