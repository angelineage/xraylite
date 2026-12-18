# XrayLite 0.0.5 — 轻量 Xray 插件 for koolshare Merlin 380 ARM

基于 fancyss_arm380 精简重构：**仅保留 Xray 内核**，移除 SS / SSR / KoolGame / NaiveProxy / Hysteria2 / AnyTLS / haproxy 负载均衡等全部非 Xray 组件。

## 保留的能力

* **内核**：Xray（唯一内核，v26.6.1）
* **协议**：VLESS、VMess、Trojan、Trojan-Go（均由 Xray 处理）
* **传输**：TCP / WebSocket / HTTP/2 / gRPC / **XHTTP**（含 mode、extra）、XTLS Vision、Reality
* **功能**：负载均衡节点（leastPing，2-8 个 VLESS/Trojan 成员；按健康探测选择最低延迟可用节点，重启后约 15s 完成首轮探测）、多链接订阅、VLESS/VMess/Trojan 订阅导入
* **DNS**：`xl_dns`（Rust 单二进制，分流 + DoH，默认）或纯 DoH；保留 dnsmasq 域名分流与逐域名例外。
* **分流**：gfwlist / chnroute / 大陆白名单 / 全局 / 回国模式、访问控制、DNS 劫持

## 已移除

SS/SSR 原生内核及其插件、Shadowsocks 2022 节点入口、KoolGame 专用通道、KCPTUN / UDPspeeder / UDP2raw、HAProxy 负载均衡页、NaiveProxy / Hysteria2 / AnyTLS / Trojan-Go 独立二进制及历史版本回滚。负载均衡节点与游戏模式的 UDP 分流仍保留。

> 旧的国外 DNS 方案会在插件启动时迁移到 `xl_dns` 分流 + DoH。

## 内置组件

| 文件 | 体积 | 解压后 | 作用 |
|---|---|---|---|
| `bin/xray` | 4,541.8 KB | 19.7 MB | 代理内核 |
| `bin/xl_dns` | 562.6 KB | 1.4 MB | 自研 DNS 分流 + 内置 DoH（替代 ChinaDNS-NG 与 https_dns_proxy） |
| `bin/xlctl` | 287.0 KB | 673.1 KB | 控制面工具（节点/订阅解析、配置渲染、测速编排、规则规划、健康看门狗，Rust） |
| `bin/xlbox` | 34.9 KB | 65.4 KB | 自编译多合一工具，见下 |

`xray` / `xlbox` / `xl_dns` / `xlctl` 经 **UPX 3.94 `--lzma -9`** 压缩（`xl_dns`：1,386,780 → 576,076 字节，41.5%；`xlctl`：689,172 → 293,852 字节，42.6%）。原 `jq` 已移除，自定义 JSON 节点识别由 `xlctl json-server` 完成。不能改用 UPX 4/5：新版的 stub 需要 `memfd_create()` 或
`/dev/shm`+`O_TMPFILE`，2.6.36 内核都没有，压出来的程序会直接报
`UPX-5.0 wants memfd_create(), or needs /dev/shm`。3.94 的 LZMA 在本机实测可正常运行。

## xl_dns（DNS 分流 + DoH）

源码位于 `xl_dns/`（Rust，静态单文件，运行期无额外依赖）。插件在启动时生成 `/tmp/xl_dns.json`，由一个 `xl_dns` 进程同时承担：

- 方案 10「分流 + DoH」：`cdn.txt` / `gfwlist.txt` 名单分流，未命中域名双查国内上游与 DoH，按 `chnroute` 判定；支持答案缓存 / 判定缓存 / stale 兜底、AAAA 过滤。
- 方案 6「纯 DoH」：全部查询转发到所选 DoH。
- DoH 可经 `socks5h://127.0.0.1:23456`（Xray SOCKS）出站，并可注入 ECS（节点 IP/16）；旧版保存的 `/resolve?` JSON 地址会自动映射到同服务的 `/dns-query`。
- 已移除旧的 `chinadns-ng`、`https_dns_proxy` 二进制；配置文件格式与 k3xray 复用要点见 `xl_dns/README.md`。

## xlctl（控制面工具）

源码位于 `xlctl/`（Rust，单文件静态二进制，UPX 后约 287 KB，仅依赖 `serde_json` + `base64`）。把原先分散在 shell 中的高复杂度数据处理与进程编排收敛为可单测的 CLI：

- `parse-link` / `json-server` / `render`：订阅节点（VMess/VLESS/Trojan）解析、自定义 JSON 节点协议/服务器读取、运行态 Xray/Trojan/Trojan-Go 配置渲染（含自定义 JSON/xagg、fragment、mux、xhttp/reality）；输出与旧脚本完全一致。
- `webtest`：并发节点测速编排（独立临时端口/配置/日志、RAII 进程清理、4 次 curl 探测与 S/A/B/C/D 评分、dbus 结果写入），替代约 800 行 shell。
- `rules nat-base` / `rules dnsmasq`：纯规则规划器，生成 NAT/mangle 基础链与策略路由、dnsmasq 的 `/tmp/wblist.conf`、`/tmp/xlcdn.conf`、`/tmp/custom.conf`。
- `health` / `status` / `watchdog`：每分钟国内外连通性探测（同格式 dbus 状态）与进程/端口看门狗自愈（300s 冷却、锁、日志）；已实机验证 kill `xl_dns` 后自动重启恢复。

详细命令、字段、构建/测试、扩展与已知边界见 `xlctl/README.md`。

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

### 0.0.5
- 参考 k3xray 的负载均衡节点设计：入口合并到「添加节点」面板的「添加负载均衡」标签页，选择 2-8 个 VLESS/Trojan 成员、名称与策略即可生成 `kind=lb` 节点；节点列表的编辑按钮以弹窗编辑负载均衡节点（名称 / 策略 / 成员）；「账号设置」页选中负载均衡节点时隐藏服务器/端口/密码字段，改为直接编辑调度策略与成员节点，保存&应用会同步写回节点配置。仅支持最低延迟（leastPing）策略：v26.6.1 的 merlin_client 内核下轮询/随机无法避开失效节点，已移除；leastLoad 被内核禁用，也不提供。
- 修复负载均衡节点名称被 Base64 编码、编辑已启用负载均衡节点时策略/成员未同步到运行配置的问题；成员被引用时禁止删除（订阅自动清理与节点重排也会保护成员引用）；`webtest` 与延迟测试下拉框跳过负载均衡节点。
- 移除旧的「Xray 本地聚合」页面、菜单入口与相关 UI；旧 xagg JSON 配置仍可渲染兼容。
- 升级 `xlctl` 渲染器支持 `kind=lb` 节点生成原生 balancer + observatory 配置（探测间隔 15s），支持成员启用 fragment（每成员独立 `lb-frag-N` 出站），拒绝重复成员；旧配置中的 roundRobin/random 归一化为 leastPing，leastLoad 等其它值报错；`webtest` 明确拒绝单测负载均衡节点。
- 内核维持 v26.6.1：复测官方 v26.11.9（去掉 `-gcflags=all=-l=4`）隔离吞吐仍约 20 Mbps（v26.6.1 约 32 Mbps），确认性能差距非编译内联参数所致，不升级。

### 0.0.4
- 新增 `xlctl`（Rust，静态单文件）：节点/订阅链接解析、Xray/Trojan/Trojan-Go 配置渲染、节点测速编排、NAT 与 dnsmasq 规则规划、国内外连通性检测与进程看门狗；移除 `jq` 依赖（`json-server` 替代自定义 JSON 节点识别）。
- 修复聚合页读取节点字段前缀错误导致节点列表为空的问题。
- 修复删除订阅节点、清理失效节点或整理节点序号时未迁移/清理 `XHTTP` 字段（`v2ray_xhttp_mode` / `v2ray_xhttp_extra`）与残留 `use_kcp` 字段的问题。
- 清理已被 `xlctl` 取代的未使用 shell 函数、死代码与冗余参数，不改变既有配置格式与功能。
- 内核保持 v26.6.1：期间测试官方 v26.11.9 完整自编译内核，功能正常但 R6300v2 实测最大吞吐约 25 Mbps（旧版约 40 Mbps）且内存占用更高，已回退，不纳入本版。
- 已在 R6300v2 实机通过离线安装升级与回归验证（DNS、代理、聚合、测速、状态/看门狗）。

### 0.0.3
- 新增 `xl_dns`（Rust）：合并原 `chinadns-ng` + `https_dns_proxy`，一个进程支持「分流+DoH」(10) 与「纯 DoH」(6)；移除两个旧二进制与 7913/1055 双进程链路。
- 国内 DNS / 节点解析 DNS 菜单移除 114、CNNIC 选项（旧值自动迁移到阿里 DNS）；运营商自动获取直接采用上游下发地址（不过滤私有地址）。
- DoH 默认端点改为 RFC8484 `/dns-query`，代理/ECS 语义保持不变；DNS 分流配置为 `xl_dns` 预留 k3xray 兼容（独立 JSON 配置、可监听 LAN、per-list ipset 写入）。

### 0.0.2
- 修复：定时重启与“重启触发动作”变量名不一致导致功能不生效，并兼容旧键迁移。
- 修复：UDP 分流在 gfwlist / 大陆白名单 / 游戏 / 全局 / 回国模式下与对应 TCP 模式保持一致。
- 修复：TLS Hello Fragment 生成的 fragment 出站未接入主出站（VLESS / VMess / Trojan / Trojan-Go）。
- 修复：节点域名解析失败被误判为 IP 变化而重启插件，解析失败时改为跳过本轮检测。
- 修复：删除已取消订阅来源的节点；iptables 行号倒序清理；自定义 JSON 解析回退域名错误。
- 修复：节点测速端口等待与并发锁；内核更新失败清理与状态复位；LAN 掩码非 /24 时标记计算错误。
- 安全：`v2ray.json` 权限收紧为 600，订阅节点重排改为 base64 安全转义。
