# xlctl

XrayLite 控制面 Rust 工具（单文件静态二进制，无 C 依赖，仅 `serde_json` + `base64`）。
把原先分散在 3 个 shell 脚本里、最易出错的 JSON/URL/base64、进程编排和规则拼接逻辑收敛到一个可单测的 CLI。

当前版本：`xlctl 0.1.0`；发布二进制 `xraylite/bin/xlctl` 为 UPX 3.94 `--lzma -9` 压缩版（689,172 → 293,852 字节，42.6%）。

## 能力总览（P0–P3）

| 优先级 | 子命令 | 替代的原 shell 逻辑 | 接入位置 |
|---|---|---|---|
| P0 | `parse-link` | `xraylite_online_update.sh` 中 `get_vmess_config` / `get_vless_config` / `get_trojan_config` 的链接解析 | `online_update.sh` 三个 `get_*_config` 函数仅保留 `eval` 包装与原有入库/去重逻辑 |
| P0 | `json-server` | `xraylite_config.sh` 中 `resolve_node_ip4json` 读取自定义 JSON 节点协议与服务器地址（原 6 处 `jq -r`） | `resolve_node_ip4json` 调用 `eval "$(xlctl json-server "$V2RAY_CONFIG_FILE")"`，插件彻底移除 `jq` 依赖 |
| P0 | `render` | `xraylite_config.sh` 的 `create_v2ray_json` / `create_trojan_json` / `create_trojango_json` 约 600 行 heredoc JSON 拼接 | 三个函数改为调用 `xlctl render --kind ...`，仍保留 `xray -test` 校验 |
| P1 | `webtest` | `xraylite_webtest.sh` 约 800 行（临时配置、端口等待、进程起停、4 次 curl 探测、评分、清理） | `xraylite_webtest.sh` 只留 source、flock 与 `exec xlctl webtest` |
| P2 | `rules nat-base` | `apply_nat_rules()` 中 nat/mangle 基础链与策略路由部分 | `apply_nat_rules` 通过 `eval "$(xlctl rules nat-base [--mangle])"` 执行 |
| P2 | `rules dnsmasq` | `create_dnsmasq_conf()` 中 `/tmp/wblist.conf`、`/tmp/xlcdn.conf`、`/tmp/custom.conf` 生成 | `create_dnsmasq_conf` 调用后仍由 shell 建软链、处理回国模式 gfwlist |
| P3 | `health` | `xraylite_status.sh` 的国内外 curl 探测与 dbus 文本 | `xraylite_status.sh` 调用 `xlctl health --write-dbus`（仍由每分钟 cron 触发） |
| P3 | `status` | 手工排障（原无统一状态输出） | 输出 JSON/人类可读状态，含进程/端口/探测/看门狗状态 |
| P3 | `watchdog` | 新增能力（原来没有自动自愈） | `xraylite_status.sh` 每次运行附带 `xlctl watchdog --once --quiet` |

> 仍留在 shell 的部分是**依赖实时系统状态或 koolshare 外壳的胶水**：dbus 配置读写、nvram、规则执行顺序、ACL 动态规则、`KOOLPROXY`/`QOSO` 实时行号插入、DNS 劫持、`flush_nat` 的实时删除、dnsmasq 软链与重启。这些不是纯计算，改动收益低且风险高，XrayLite 继续保留。

## 构建与测试

```sh
cd xraylite-plugin/xlctl
cargo test                       # 25 个单元测试（host）
./build-arm.sh                   # target/armv7-unknown-linux-musleabi/release/xlctl
./build-arm.sh --upx             # 额外生成 xlctl.upx（UPX 3.94 --lzma -9）
```

- 目标必须是 `armv7-unknown-linux-musleabi`（ARMv7 软浮点 musl 静态），与 `xl_dns` 相同，禁止 `eabihf`。
- 共享工具链见 `D:/Documents/Buddy/toolchains/README.md`；`build-arm.sh` 自动使用其中 Zig/UPX 包装器。
- 本工具没有 C 依赖，交叉编译不需要 `ring`/`cc`；体积约 673 KB（未压缩）、287 KB（UPX）。
- 已在本机 Windows host 跑通全部单测；构建产物在 R6300v2 实机验证（见文末）。

## 子命令参考

### 1. `parse-link <vmess|vless|trojan> <link>`

把一条订阅节点解析为可直接被 POSIX shell `eval` 的 `变量='值'` 行（单引号转义，支持任意字符）。

- `vmess`：输入为 `vmess://` 后的 base64（v2rayN JSON）或完整 `vmess://`；支持 `v=="2"` 新格式与旧字段；
- `vless`：输入为完整 `vless://uuid@host:port?...#remarks` 或去掉 scheme 的主体；支持 IPv6 `[::1]`、percent-encoding；
- `trojan`：输入为 `trojan://password@host:port?sni=...#remarks`；输出 `password` 为 base64 后的值（与原 shell 入库格式一致）。

输出变量与原脚本保持一致：

- vmess：`v2ray_ps/v2ray_add/v2ray_port/v2ray_id/v2ray_aid/v2ray_net/v2ray_type/v2ray_tls/v2ray_host/v2ray_path`
- vless：上面公共字段 + `v2ray_flow/v2ray_seed/v2ray_tlshost/v2ray_serviceName/fingerprint/xray_publicKey/xray_shortId/v2ray_xhttp_mode/v2ray_xhttp_extra`
- trojan：`remarks/server/server_port/password/sni/peer/v2ray_net/binary`

`online_update.sh` 调用方式：

```sh
unset v2ray_ps v2ray_add ...            # 防止上一节点残留
_link_out=$(/koolshare/bin/xlctl parse-link vless "$decode_link" 2>/dev/null) || return 1
eval "$_link_out"
```

测试样例见 `src/links.rs` 的 `tests`（VLESS xhttp/reality/IPv6、VMess、Trojan）。

### 1b. `json-server <file|->`

读取用户自定义 Xray JSON（`type=3 && use_json=1`），输出可直接 `eval` 的 shell 赋值：

```sh
eval "$(/koolshare/bin/xlctl json-server "$V2RAY_CONFIG_FILE" 2>/dev/null || true)"
# node_protocol='vless'
# node_server='example.com'
```

- 等价于原脚本中的 `jq -r .outbounds[0].protocol` 与按协议读取 `settings.vnext[0].address`（vmess/vless）或 `settings.servers[0].address`（socks/trojan/xraylite）；
- 缺失字段输出空字符串（旧 jq 会输出 `null`）；非法 JSON 仍输出两个空赋值并返回非零，`|| true` 下 shell 变量被安全重置为空；
- 支持 `<file>` 或 `-`（stdin）。插件已不再携带 `/koolshare/bin/jq`（原 120 KB），也不再在卸载时删除全局 `jq` 以避免影响其他插件。

### 2. `render`

#### 运行态配置（替代 create_*_json）

```sh
xlctl render --kind xray|trojan|trojango|auto \
  --output /koolshare/xraylite/v2ray.json [--tmp /tmp/v2ray_tmp.json]
```

- 默认从 `dbus list xraylite_basic_` 读取设置；`password`、`v2ray_json` 等敏感键在 `dbus list` 中不可见，会按需回退到 `dbus get`。
- 输出使用 `serde_json` 构造，不会出现 shell 引号/转义破坏 JSON 的问题；文件权限 0600。
- `--settings <json>` 可完全脱离 dbus 用 JSON 键值对测试（键名为完整 dbus 键名）。
- 与旧生成器行为对齐的要点：
  - Xray 标准节点（VMess/VLESS）：`log/inbounds(in-socks:23456, in-redir:3333)/outbounds(agentout + 可选 fragment)`；支持 `tcp/kcp/ws/h2/grpc/xhttp`、`tls/reality/none`、`allowInsecure`、`fingerprint`、`flow`、`mux`、`xhttp.mode/extra`；多 host 按逗号拆数组（h2/tcp http）；`none` 视为关闭 TLS；`xhttp` 空 path 回退 `/`、mode 回退 `auto`、extra 非法回退 `{}`。
  - 自定义 JSON（`v2ray_use_json=1`）：base64 解码；兼容 `outbounds` 与单个 `outbound`；若存在 `xagg_` 标签则重建 `routing.balancers/observatory`（剔除 `xagg_meta`，读取其 `settings.strategy`，默认 `leastPing`，`probeInterval 30s`）。
  - Trojan：`protocol=trojan`，`servers[0]` 密码为 dbus base64 解码后的明文，TLS `serverName=trojan_sni`。
  - Trojan-Go：`protocol=trojan-go`，`trojanGoMux` 使用 `v2ray_mux_enable/mux_concurrency`，支持 `trojan_network=1` 的 WS（路径补 `/`），SNI 为空时回退 `v2ray_network_host`，`alpn=["http/1.1"]`。
  - fragment：`freedom` 出站 + fish fragment/noises 参数 + `sockopt.dialerProxy` 引用，均按旧参数值生成。
- 当前 R6300v2 运行态配置已与旧生成器输出做**完整 JSON 语义比对（含密钥 ID）结果完全相等**，且 `xray -test` 通过。

#### 测速用节点配置（调试/测试）

```sh
xlctl render --webtest-node <N> --port <P> --output - [--log /tmp/x.log] [--settings settings.json]
```

使用 `xraylite_conf_*_<N>` 节点字段；固定使用 `webtest-socks` inbound（listen `127.0.0.1`，`udp=false`），端口由调用方指定（webtest 并发时每个节点用独立临时端口，避免共用 23458 冲突）。自定义 JSON 节点沿用旧逻辑（普通节点在 inbounds 前插入测速 socks；xagg 节点重建 `leastPing` + 3s observatory）。

### 3. `webtest`

```sh
xlctl webtest [--node <N>] [--url <url>] [--jobs <n>] [--no-dbus] [--settings <json>] [--xray-bin <path>]
```

- 节点选择：`--node` > dbus `xraylite_conf_test_node`（非 0）> 所有 `xraylite_conf_name_<N>` 节点（数字排序）。
- URL：`--url` > dbus `xraylite_conf_test_domain` 映射（`google.com.hk/` → `www.google.com/generate_204`；`gstatic` → `www.gstatic.com/generate_204`；其他 → `www.google.com/generate_204`）。
- 每次运行先删除所有 `xraylite_conf_webtest_*`（`--no-dbus` 时不删不写）。
- 流程（与旧 `speed_test_curl` 语义一致）：
  1. 为节点分配临时 TCP 端口（`127.0.0.1:0`），渲染临时配置并 `chmod 600`，`/tmp/xraylite_webtest_<nu>_<port>.json`；
  2. `xray run -config=<tmp>` 启动，轮询 TCP 端口就绪（最多 20 秒，进程提前退出则快速失败并换端口重试，最多 3 次）；
  3. 配置含非空 `observatory` 时 `sleep 5`；随后 `sleep 1`（旧行为）；
  4. 4 次 curl（warmup/score1/score2/score3，各 5 秒超时），`-k -I -o /dev/null --socks5-hostname 127.0.0.1:<port> -w "%{http_code}|%{time_total}"`；
  5. 评分：exit 28 或超过 5s 为 `timeout`；非 200/204/301/302 或 curl 失败为空；后两次取优者，空则回退 score1；最终 `"<ms> ms [S|A|B|C|D]"`，无值时有超时则 `timeout`，否则 `failed`；
  6. 无论成功失败均由 RAII guard `kill + wait` 子进程并删除临时配置/日志；结果由主线程按节点顺序写 `dbus set xraylite_conf_webtest_<N>=<结果>`。
- 并发：默认 2 个线程（可用 `--jobs` 或环境变量 `XLCTL_WEBTEST_JOBS`，1–8）。并发下每个节点独立端口/配置/日志；旧脚本的 23458 端口与临时文件共享问题不再存在。
- `xray` 路径默认 `/koolshare/bin/xray`（`--xray-bin` 或环境变量 `XLCTL_XRAY` 可覆盖）；curl 通过 PATH 调用（脚本包含 `/koolshare/bin:/usr/sbin:/usr/bin:/sbin:/bin`）。
- 入口脚本 `xraylite_webtest.sh` 只保留 `source base.sh` 与 `flock`，然后 `exec xlctl webtest`。

### 4. `rules`

#### `rules nat-base [--mangle]`

纯计算并输出基础防火墙命令（一行一条），与旧 `apply_nat_rules` 中基础段逐条一致（18 条 NAT 规则；`--mangle` 另加 19 条 mangle + `ip rule`/`ip route`）：

- NAT：`XRAYLITE`、`XRAYLITE_EXT`、`XRAYLITE_GFW`、`XRAYLITE_CHN`、`XRAYLITE_GAM`、`XRAYLITE_GLO`、`XRAYLITE_HOM` 的创建与 white/black/gfwlist/chnroute 跳转；
- mangle：`fwmark 0x07 table 310`、`local 0.0.0.0/0 dev lo table 310`、`XRAYLITE` 及五个模式链的 TPROXY 规则。

`xraylite_config.sh` 中接入：

```sh
if [ "$mangle" == "1" ]; then load_tproxy; fi
_rules=$(/koolshare/bin/xlctl rules nat-base [--mangle]) || close_in_five
eval "$_rules"
```

动态部分仍由 shell 处理：`lan_acess_control`（按 ACL dbus 逐条生成）、默认链跳转、路由器自身规则、UDP 默认链、`KOOLPROXY` 插入点、`QOSO` 处理、`dns_hijack_control` 等。

#### `rules dnsmasq`

纯计算 `/tmp/custom.conf`、`/tmp/wblist.conf`、`/tmp/xlcdn.conf` 内容并写出（0644），保持与旧 `create_dnsmasq_conf` 行级一致：

```sh
xlctl rules dnsmasq --mode "$xraylite_basic_mode" --cdn "$CDN" \
  --foreign-dns "$xraylite_foreign_dns" --direct-user "$xraylite_direct_user" \
  --dnsf-port "$DNSF_PORT" --dnsc-port "$DNSC_PORT" \
  --acl-chn "$_acl_chn" --acl-all "$_acl_all" \
  --cdn-file /koolshare/xraylite/rules/cdn.txt \
  --wblist-out /tmp/wblist.conf --cdn-out /tmp/xlcdn.conf --custom-out /tmp/custom.conf
```

- 从 `dbus list xraylite`（含 secret 回退）读取 `xraylite_wan_white_domain`、`xraylite_wan_black_domain`、`xraylite_dnsmasq` 并 base64 解码；
- 复刻规则：非回国模式的 router 内置域名（google.com.tw/dns.google/github/...）、white/black 域名格式校验（同旧 `detect_domain`）、非回国模式的 apple/microsoft/msftncsi 强制国内 DNS、回国模式差异、`foreign_dns != 10` 且非「模式1 无相关 ACL」时生成 CDN 加速列表（按行排序去重）；
- 旧 `create_dnsmasq_conf` 中的 CDN 自动选择、文件清理、`ln -sf` 软链、回国模式 `gfwlist.conf` 替换与 `direct_user` 格式校正仍在 shell；
- 当前实机模式（大陆白名单 2 / xl_dns 方案 10）生成的 `/tmp/wblist.conf` 与旧输出 **889 字节逐字节相同**；重建后 dnsmasq 重启正常。

在 `create_dnsmasq_conf` 中仍保留 `rm -f` 清理与后半段软链逻辑，仅中间生成内容改由 `xlctl rules dnsmasq` 写入；输出文件权限 0644（dnsmasq 以 nobody 运行可读）。

### 5. `health` / `status` / `watchdog`

```sh
xlctl health [--write-dbus] [--json]      # 国外（socks 23456 → gstatic generate_204，8s）与国内（connect.rom.miui.com，6s）
xlctl status [--json] [--no-probe]        # 进程/PID、23456/7913/3333 TCP 监听、dbus 模式、探测、看门狗状态
xlctl watchdog [--once|--daemon] [--interval 60] [--cooldown 300] [--quiet] [--no-restart] [--config-script <path>]
```

- `health --write-dbus` 生成与原脚本完全相同的文本：`正常（123ms）` / `异常（代理无响应）` / `异常（无响应）` / `异常（HTTP xxx）`，仅在值变化时写 `xraylite_status_foreign` / `xraylite_status_domestic`。
- 连通性探测仍调用系统 `curl`（带 PATH），不引入 TLS/HTTP 依赖以保持二进制体积；超时/状态码判定与旧脚本一致，毫秒取 `%{time_total}`。
- `watchdog --once`（cron 每分钟通过 `xraylite_status.sh` 调用）：
  - 仅当 `xraylite_basic_enable=1` 时工作；
  - 健康条件：`/proc/*/comm` 存在 `xray` 与 `xl_dns`，且 `/proc/net/tcp{,6}` 中 23456、7913 处于 LISTEN；
  - 异常时获取 `/tmp/xlctl_watchdog.lock`（含 PID，超过 120 秒视为陈旧锁可清理），读取 `/tmp/xlctl_watchdog.state` 的 `last_restart`；未满冷却期（默认 300s）不重启；
  - 触发方式：后台执行 `sh /koolshare/xraylite/xraylite_config.sh restart`，输出追加到 `/tmp/xlctl_watchdog.log`；
  - `--no-restart` 可演练；`--daemon --interval N` 可作为独立守护进程使用（默认不入插件启动项，避免与 cron 重复）。
- 实机验证：手动 kill `xl_dns` 后执行 `watchdog --once`，日志记录 `xl_dns 进程缺失；7913 TCP 未监听`，随后插件自动重启恢复（新 xray/xl_dns PID、端口与 DNS 正常）；冷却状态文件写入 `last_restart`。

## 源码结构

| 文件 | 说明 |
|---|---|
| `src/main.rs` | CLI 解析与各子命令参数、输出（JSON/文本/文件权限） |
| `src/store.rs` | 设置来源：`dbus list <prefix>` 一次性加载 + 敏感键（password/v2ray_json/dnsmasq）按需 `dbus get`；也支持 `--settings` JSON |
| `src/util.rs` | base64（容忍 URL-safe/缺 padding/空白）、percent decode、shell 单引号转义、host 拆分、bool/数值转换 |
| `src/links.rs` | `parse-link`：VMess/VLESS/Trojan 解析与测试 |
| `src/nodejson.rs` | `json-server`：自定义 Xray JSON 协议/服务器地址提取与测试 |
| `src/render.rs` | Xray 配置模型：运行态/测速、标准协议/自定义 JSON/xagg、Trojan/Trojan-Go、fragment；含测试 |
| `src/netprobe.rs` | curl 封装（socks/direct）、webtest 评分算法、阈值与测试 |
| `src/webtest.rs` | 测速编排：节点枚举、临时端口/配置/日志、xray 进程 guard、并发线程、dbus 结果写入 |
| `src/rules.rs` | `nat-base` 纯规则规划与测试 |
| `src/dnsplan.rs` | `dnsmasq` 规划器（wblist/cdn/custom 内容生成）与测试 |
| `src/health.rs` | health 文本/探测、status 采集、进程/端口检测、watchdog 锁/冷却/重启 |
| `Cargo.toml` / `Cargo.lock` | 依赖仅 `serde_json`、`base64`（版本锁定） |
| `build-arm.sh` | ARMv7 交叉构建 + 可选 UPX 3.94 `--lzma -9` |

## 扩展/修改提示

- **新增/修改节点字段**：同时更新 `src/render.rs` 的字段读取与旧脚本的 dbus 字段名；运行态与 webtest 使用同一 `Scope`（Runtime=`xraylite_basic_<field>`，Node=`xraylite_conf_<field>_<N>`）。改完先加单元测试，再在路由器对比生成 JSON（规范化后逐字段语义比对）与 `xray -test`。
- **新增规则**：优先加到 `src/dnsplan.rs` / `src/rules.rs` 的纯函数并补测试；shell 只做执行/软链/日志。不要将实时 iptables 查询硬塞进规划器。
- **新增上游/测速参数**：评分逻辑在 `src/netprobe.rs`；webtest 临时端口与清理在 `src/webtest.rs`。不要恢复固定 23458 端口。
- **dbus 接口**：读取通过 `Store`；写状态/结果通过 `dbus_set`（`key=value` 单参数，自动处理空格）。敏感键识别在 `store.rs` 的 `is_secret_key`，如新增被 `dbus list` 隐藏的键需加入此函数，否则会读到空值。
- **不要用 `sh -n` 验证 Rust 改动**；变更后跑 `cargo test`、`./build-arm.sh --upx`，上传 `/koolshare/bin/xlctl` 后按文末清单回归。

## 已知边界

- P2 规则规划器覆盖的是**静态可确定性规则**与 dnsmasq 配置文件内容；依赖实时系统状态的 ACL、KOOLPROXY/QOSO 插入、DNS 劫持、flush_nat 与软链仍由 shell 承担。
- `status` 的 `--json` 输出格式目前未做兼容性承诺（供排障脚本使用）。
- 本工具不修改 `xray` 配置语义之外的行为；`resolve_node_ip4json` 已改用 `xlctl json-server`，插件不再依赖 `jq`。
- 自 XrayLite 0.0.4 起随插件发布并打包；0.0.5 新增 lb 节点渲染（`xraylite/bin/xlctl`，UPX 3.94 `--lzma -9`）。

## 实机回归记录（R6300v2，2026-12-16）

- `render` 运行态：与旧 `v2ray.json` 全量语义比对完全一致（含密钥），`xray -test` OK；`webtest` 渲染配置 `xray -test` OK。
- `rules nat-base [--mangle]`：重启前后 `iptables -S -t nat` / `mangle` 中 XRAYLITE 规则集合完全一致。
- `rules dnsmasq`：`/tmp/wblist.conf` 与原文件 889 字节完全一致；dnsmasq 以 nobody 正常读取并重启。
- `webtest`：脚本入口可带锁运行，node 1/3/4/5 分别得到 `4650 ms [D]`、`277 ms [S]`、`645 ms [A]`、`1945 ms [D]`；无残留临时文件或额外 xray 进程。
- `json-server`：已移除 `/koolshare/bin/jq` 后重启插件与回归 DNS/节点测速，`resolve_node_ip4json` 的 vmess/vless/socks/trojan/xraylite/非法 JSON 分支输出均符合预期。
- `health`/`status`：dbus 文本与旧格式一致，进程/端口探测正常。
- `watchdog`：kill `xl_dns` 后自动检测并重启插件，恢复 xray/xl_dns 进程与 53 端口解析。
- 原脚本已备份于路由器 `/tmp/xlctl_rollback/`（仅本次调试用，可随时清理）。


## 负载均衡节点（0.0.5 新增）

- 运行时 `xraylite_basic_kind=lb` 时，`render --kind xray|lb|auto` 统一走 `render_lb`；从 `xraylite_basic_lb_members` 读取成员节点编号（2-8 个），从 `xraylite_conf_*_<id>` 读取每个成员的协议/传输/凭据。
- 成员仅支持 VLESS 与 Trojan（非 Trojan-Go、非自定义 JSON），2-8 个且不能重复；每个成员生成一个 `lb-N` 出站，统一挂到 `balancer-main` 与 `observatory`（不把成员放进 selector 的辅助出站计入）。
- 成员启用 fragment 时保留其 fragment 辅助出站，并重命名为唯一的 `lb-frag-N`，同时将该成员 `streamSettings.sockopt.dialerProxy` 指向它。
- 策略：仅支持 `leastPing`（默认），由 `xraylite_basic_lb_strategy` 指定；旧配置中的 `roundRobin` / `random` 会归一化为 `leastPing`，其他值（含内核禁用的 `leastLoad`）报错。轮询/随机在 v26.6.1 `merlin_client` 内核下无法避开失效节点，UI 与渲染器均不再提供。
- UI 入口：节点页「添加节点」面板的「添加负载均衡」标签页；列表编辑按钮打开负载均衡节点编辑弹窗；「账号设置」页选中负载均衡节点时可直接编辑策略与成员。旧 xagg 页面已移除，但 `render_custom` 仍兼容旧的 `xagg_*` 自定义 JSON 配置。
- `webtest` 批量模式自动跳过 `kind=lb` 节点；对负载均衡节点单独测速会返回明确错误，延迟测试下拉框也不再列出负载均衡节点。
