# scripts

G500X (MSM8937) 设备固件打包 / 安装脚本。

## 装机（最快）

```bash
git clone https://github.com/readboy-g500x-mainline/firmware-reverse.git
cd firmware-reverse
sudo ./scripts/install-firmware.sh
```

脚本会自动用仓库里的 `firmware/`（`firmware/` 就是 `/lib/firmware` 的内容），
复制到 `/usr/lib/firmware`（或 `/lib/firmware`），规整权限，
然后重载 `qcom_sns_reg` 并重启 `iio-sensor-proxy`。

如果只想要脚本、不想 clone 整个仓库，也可以走 Release：

```bash
curl -fLO https://github.com/readboy-g500x-mainline/firmware-reverse/releases/latest/download/install-firmware.sh
sudo bash install-firmware.sh        # 没找到本地 firmware/ 时会自动从 Release 下载固件
```

## 固件内容

`firmware/` 里都是**设备专有**固件（不是 pacman 软件包提供的），缺了它们
传感器 / WiFi / 蓝牙 / GPU 都不工作：

| 内容 | 说明 |
| --- | --- |
| `adsp.*` `wcnss.*` `modem.*` `venus.*` `widevine.*` … | 根目录分割固件，remoteproc / ADSP / WCNSS 直接加载 |
| `modem/image/` | modem 分区原始镜像（含 `modem_pr/mcfg` 运营商配置） |
| `modem_pr/` | mcfg 配置 |
| `wlan/` `persist/` `system/` | WLAN / 传感器 / 系统 NV |
| `bluetooth/.bt_nv.bin` | 蓝牙 NV |
| `qcom/sensors/sns.reg` | 传感器注册表（关键，缺失则加速度计/方向不工作） |
| `qcom/a530_pm4.fw` `qcom/a530_pfp.fw` | Adreno GPU 固件 |

新系统建议先装好：

```bash
sudo pacman -S linux-firmware linux-firmware-qcom
```

## 脚本

### install-firmware.sh

```bash
sudo ./install-firmware.sh                          # 自动: 仓库 firmware/ 或 Release 下载
sudo ./install-firmware.sh g500x-firmware.tar.gz    # 指定 tar 包
sudo ./install-firmware.sh --dir /path/to/firmware  # 指定目录
```

### pack-firmware.sh

在**已经跑通的设备**上生成/更新固件包：

```bash
./pack-firmware.sh                        # 生成 g500x-firmware-YYYYmmdd.tar.gz
./pack-firmware.sh --tree ../firmware     # 直接写成仓库的 firmware/ 目录树
ALL_QCOM=1 ./pack-firmware.sh             # 连 qcom/ 通用固件也一起打包
```

## 说明

- 固件只认 `/lib/firmware`，与内核版本无关；换内核不用重装。
- 传感器只需 `qcom/sensors/sns.reg`；G500X 用自己那份（`g500` / `g500s` 是另一份，别混用）。
- `firmware/` 里有个别指向 `/data/misc/wifi/...` 的老符号链接（原厂遗留），新系统上是死链，不影响。
- 触摸旋转守护脚本（`xfce-touch-rotate`）不在这里，属于系统配置。
