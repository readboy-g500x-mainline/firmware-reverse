# scripts

G500X (MSM8937) 设备固件打包 / 还原脚本。

## 背景

主线 Linux 下，`/lib/firmware` 里有一批**设备专有**固件（不是 pacman 软件包提供的），
比如从原厂 ROM 提取出来的分割固件，缺了它们传感器 / WiFi / 蓝牙 / GPU 都不工作：

| 内容 | 说明 |
| --- | --- |
| `adsp.*` `wcnss.*` `modem.*` `venus.*` `widevine.*` … | 根目录分割固件，remoteproc / ADSP / WCNSS 直接加载 |
| `modem/` | modem 分区原始镜像（含 `modem_pr/mcfg` 运营商配置） |
| `wlan/` `persist/` `system/` | WLAN / 传感器 / 系统 NV |
| `bluetooth/.bt_nv.bin` | 蓝牙 NV |
| `qcom/sensors/sns.reg` | 传感器注册表（关键，缺失则加速度计/方向不工作） |
| `qcom/a530_pm4.fw` `qcom/a530_pfp.fw` | Adreno GPU 固件 |

`qcom/` 下其它内容由软件包 `linux-firmware-qcom` 提供，不需要打包。

## 用法

### 1. 在已跑通的设备上打包

```bash
./pack-firmware.sh                      # 生成 g500x-firmware-YYYYmmdd.tar.gz
./pack-firmware.sh /tmp/g500x.tar.gz    # 指定输出路径
ALL_QCOM=1 ./pack-firmware.sh           # 连 qcom/ 通用固件也一起打包
```

### 2. 在新系统上还原

```bash
sudo ./install-firmware.sh g500x-firmware.tar.gz
# 或者固件已经解开了:
sudo ./install-firmware.sh --dir /path/to/firmware
```

脚本会把固件复制进 `/usr/lib/firmware`（或 `/lib/firmware`），
规整为 `root:root` / 目录 `755` / 文件 `644`，
然后重载 `qcom_sns_reg` 并重启 `iio-sensor-proxy`。

新系统建议先装好这几个包：

```bash
sudo pacman -S linux-firmware linux-firmware-qcom
```

## 说明

- 固件只认 `/lib/firmware`，与内核版本无关；换内核不用重新装。
- 传感器只需 `qcom/sensors/sns.reg`，G500X 用自己那份（`g500` / `g500s` 是另一份，别混用）。
- 触摸旋转守护脚本（`xfce-touch-rotate`）不在这里，属于系统配置。
