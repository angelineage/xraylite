# XrayLite 0.0.2 — 轻量 Xray 插件 for koolshare Merlin 380 ARM

基于 fancyss_arm380 精简重构：**仅保留 Xray 内核**，移除 SS / SSR / KoolGame / NaiveProxy / Hysteria2 / AnyTLS / haproxy 负载均衡等全部非 Xray 组件。

## 保留的能力

* **内核**：Xray（唯一内核，v26.6.1）
* **协议**：VLESS、VMess、Trojan、Trojan-Go（均由 Xray 处理）
* **传输**：TCP / WebSocket / HTTP/2 / gRPC / **XHTTP**（含 mode、extra）、XTLS Vision、Reality
* **功能**：Xray 本地聚合（leastPing / roundRobin / random）、多链接订阅、VLESS/VMess/Trojan 订阅导入
* **DNS**：ChinaDNS-NG + DoH（默认）或纯 DoH；保留 dnsmasq 域名分流。
* **分流**：gfwlist / chnroute / 大陆白名单 / 全局 / 回国模式、访问控制、DNS 劫持

## 已移除

SS/SSR 原生内核及其插件、Shadowsocks 2022 节点入口、KoolGame 专用通道、KCPTUN / UDPspeeder / UDP2raw、HAProxy 负载均衡页、NaiveProxy / Hysteria2 / AnyTLS / Trojan-Go 独立二进制及历史版本回滚。Xray 本地聚合与游戏模式的 UDP 分流仍保留。

> 旧的国外 DNS 方案会在插件启动时迁移到 ChinaDNS-NG + DoH。

## 内置组件

| 文件 | 体积 | 解压后 | 作用 |
|---|---|---|---|
| `bin/xray` | 4,541.8 KB | 19.7 MB | 代理内核 |
| `bin/jq` | 120.0 KB | 333.7 KB | JSON 解析（节点导入 / 测试 / 订阅） |
| `bin/https_dns_proxy` | 97.2 KB | 278.0 KB | DoH 客户端（唯一能经 socks 代理访问 DoH 的组件） |
| `bin/chinadns-ng` | 88.5 KB | 212.3 KB | DNS 分流与防污染 |
| `bin/xlbox` | 34.9 KB | 65.4 KB | 自编译多合一工具，见下 |

全部经 **UPX 3.94 `--lzma -9`** 压缩。不能改用 UPX 4/5：新版的 stub 需要 `memfd_create()` 或
`/dev/shm`+`O_TMPFILE`，2.6.36 内核都没有，压出来的程序会直接报
`UPX-5.0 wants memfd_create(), or needs /dev/shm`。3.94 的 LZMA 在本机实测可正常运行。

## xlbox applet 清单

`xlbox` 用 Zig 交叉编译（`arm-linux-musleabi`、`-mcpu=generic+v5t -Os -static -s`）成单个静态二进制，
按 `argv[0]` 分派到对应 applet；安装脚本创建 `base64` / `shuf` / `netstat` 三个软链指向它。
三个功能共用一份代码，因此压缩后只需 34.9 KB（原先的 koolbox 为 474 KB）。

| applet | 调用 | 能力 | 备注 |
|---|---|---|---|
| `base64` | `base64 [-d] [-w N] [FILE]` | 标准 base64 编解码，支持无填充与多行输入 | `-w` 默认 76（与其他 busybox 一致）；写入 dbus 前须 `\| tr -d '\n'` 去换行 |
| `shuf` | `shuf [-n N] [FILE]` | 行随机排列，取前 N 条 | 用于订阅中 `MAX=` 限制节点数量 |
| `netstat` | `netstat [-nltup]` | 列出监听端口，末列输出 `pid/comm` | 读 `/proc/net/{tcp,tcp6,udp,udp6}`，再用 `/proc/<pid>/fd` 反查 inode→pid |

源码：`build/xlbox/src/xlbox.c`（不在安装包内）。重新编译：

```sh
zig cc -target arm-linux-musleabi -mcpu=generic+v5t -Os -static -s \
       -o xlbox build/xlbox/src/xlbox.c
upx-3.94 --lzma -9 -o bin/xlbox xlbox
```

后期扩展约定：新增 applet 只需在 `main()` 里加一条 `strcmp` 分派并实现 `cmd_xxx()`，保持单文件、无第三方依赖；
单个 applet 体积增量应控制在 10 KB 以内，避免重新变成"什么都有"的 koolbox。

## 安装

离线安装包位于 `380_armv5_packge/latest/xraylite.tar.gz`（源码目录 `xraylite/`），仅适用于 koolshare 梅林 380（内核 2.6.36.4、armv7）平台。在软件中心选择离线安装即可。从旧版 shadowsocks 升级时，节点、订阅、模式、ACL 配置会自动迁移到 `xraylite_*` 命名空间。

支持机型：RT-AC56U / AC68U / AC66U-B1 / AC1900P / AC87U / AC88U / AC3100 / AC3200 / AC5300；Netgear R6300V2 / R6400 / R6900 / R7000 / R8000 / R8500；Linksys EA6200~EA6900；华为 WS880。

## 更新记录

### 0.0.2
- 修复：定时重启与“重启触发动作”变量名不一致导致功能不生效，并兼容旧键迁移。
- 修复：UDP 分流在 gfwlist / 大陆白名单 / 游戏 / 全局 / 回国模式下与对应 TCP 模式保持一致。
- 修复：TLS Hello Fragment 生成的 fragment 出站未接入主出站（VLESS / VMess / Trojan / Trojan-Go）。
- 修复：节点域名解析失败被误判为 IP 变化而重启插件，解析失败时改为跳过本轮检测。
- 修复：删除已取消订阅来源的节点；iptables 行号倒序清理；自定义 JSON 解析回退域名错误。
- 修复：节点测速端口等待与并发锁；内核更新失败清理与状态复位；LAN 掩码非 /24 时标记计算错误。
- 安全：`v2ray.json` 权限收紧为 600，订阅节点重排改为 base64 安全转义。
