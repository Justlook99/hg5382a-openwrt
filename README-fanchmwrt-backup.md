# fanchmwrt 版定制源码备份（昨晚编译的 HG5382A 固件）

这是 fanchmwrt 路线（OpenWrt 25.12.7，内核 6.12）HG5382A 定制固件的全部定制源码备份。
本地构建树已删除以释放空间，此分支保留源码以便后续需要时恢复重编。

## 包含内容
- `package/luci-app-zerotier/` — 重写的 ZeroTier 原生 JS 界面
- `target/linux/airoha/patches-6.12/` — PON/NAND 内核补丁（608~999）
- `target/linux/airoha/dts/` — HG5382A 设备树
- `package/base-files/files/bin/config_generate` — 默认 LAN IP 192.168.10.1
- 其他设备定义、网络配置、fwxd 定制

## 恢复方法
1. clone fanchmwrt 上游仓库（分支 fanchmwrt-25.12.7）
2. 把本目录的 fanchmwrt-custom-src/ 内容覆盖回去
3. 重新编译

固件本体（sysupgrade.itb / recovery.itb）另存于本地交付目录或 GitHub Release。
