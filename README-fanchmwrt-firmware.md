# fanchmwrt 版 HG5382A 固件本体备份（昨晚编译）

- 基础：fanchmwrt OpenWrt 25.12.7（内核 6.12）
- 定制：去无线、OpenClash、ZeroTier、默认 LAN IP 192.168.10.1、登录 root/password
- 本地构建树已删除释放空间，固件本体备份于此

## 文件
- HG5382A-fanchmwrt-sysupgrade.itb — 正常升级固件
- HG5382A-fanchmwrt-recovery.itb — 救砖恢复固件
- SHA256SUMS-fanchmwrt.txt — 校验值

## 刷机
断电按住 reset 上电 → U-Boot Web（192.168.1.1）刷 sysupgrade.itb
默认地址 192.168.10.1，登录 root/password

定制源码备份见分支 backup/fanchmwrt-src
