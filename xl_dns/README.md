# xl_dns

独立、单进程的 DNS 分流 + DoH 守护进程（Rust，静态单文件，运行期零外部依赖）。
把原 `chinadns-ng`（国内/国外名单分流、防污染判定）与 `https_dns_proxy`（经 SOCKS5 的 DoH）合并为一个二进制，内置配置为 JSON，便于被 XrayLite、k3xray 或其他需要「国内直查 + 国外加密查询」的嵌入式项目复用。

当前版本：`xl_dns 0.1.0`（自 XrayLite 0.0.3 随插件发布，0.0.4 继续沿用；源码在 `xraylite-plugin/xl_dns/`）。

## 目录

- [1. 它做什么、不做什么](#1-它做什么不做什么)
- [2. 快速开始](#2-快速开始)
- [3. 配置文件参考](#3-配置文件参考)
- [4. 查询处理流程](#4-查询处理流程)
- [5. 上游协议与实现细节](#5-上游协议与实现细节)
- [6. 源码导读](#6-源码导读)
- [7. 集成与移植](#7-集成与移植)
- [8. 二次开发与增强](#8-二次开发与增强)
- [9. 运维与排查](#9-运维与排查)
- [10. 已知限制与路线图](#10-已知限制与路线图)

---

## 1. 它做什么、不做什么

**做：**

- 监听一个或多个 `UDP + TCP` 地址，接收普通 DNS 查询（UDP/TCP 53 风格，带 2 字节长度前缀的 TCP 帧）。
- `split` 模式：按域名名单（`chn` / `gfw`）、`local_domains`、`default_tag` 决定走国内上游还是可信上游；名单未命中时同时查询两边，用答案 IP 是否全部落在 `chnroute` 内判断归属。
- `doh` 模式：所有查询直接转发到可信上游（DoH / 普通 UDP/TCP 都可以配，通常配 DoH）。
- 上游支持 `udp://`、`tcp://`、`https://`（DoH wireformat，兼容旧 JSON API 地址）；DoH 可经 SOCKS5（无认证）代理，可注入 EDNS Client Subnet，可覆盖 TLS SNI。
- 上游顺序故障转移、同上游重试（`repeat`）；答案缓存（TTL 递减）、域名判定缓存、上游失败时过期缓存兜底。
- AAAA 过滤（`no_ipv6`），可与 `no_ip_as_chn` 组合控制「无 IP 答案」的归属判定。
- 名单命中并解析出 IP 后，可把 IP 写入指定 `ipset` 集合（`lists[].ipset`），供防火墙/路由分流复用（为 k3xray 预留）。

**不做：**

- 不是递归解析器；不做 DNSSEC 验证、不做全局广告过滤、不做域名重写/CNAME 伪造。
- 不做 DHCP、不生成/管理 dnsmasq、不管 iptables。
- 不做热重载（名单和配置只在进程启动时加载，改完需重启进程）。
- 不测速、不做最快 IP 选择、不支持 DoT/DoQ、不支持多分组（多套域名规则 × 多套上游）。
- 仅支持 IPv4 的 `chnroute` 判定与 `ipset` 写入；不做 `ipset6` / `nftset`。

---

## 2. 快速开始

### 2.1 文件与产物

| 路径 | 说明 |
|---|---|
| `src/` | Rust 源码（8 个模块，见[源码导读](#6-源码导读)） |
| `Cargo.toml` / `Cargo.lock` | 依赖锁定（tokio、serde、rustls+ring、tokio-rustls、webpki-roots） |
| `build-arm.sh` | 交叉编译脚本：默认构建，加 `--upx` 同时产出 UPX 压缩版 |
| `examples/split.json` | XrayLite 方案 10（分流 + DoH）示例 |
| `examples/doh.json` | XrayLite 方案 6（纯 DoH）示例 |
| `examples/k3xray-split.json` | k3xray 独立接入示例（LAN 监听 + ipset） |

构建产物在 `target/armv7-unknown-linux-musleabi/release/xl_dns`；`--upx` 会另外生成 `xl_dns.upx`。
发布包 `xraylite/bin/xl_dns` 是静态链接的 ARMv7 ELF，未压缩 1,386,780 字节，经 UPX 3.94 `--lzma -9` 压缩后为 576,084 字节（41.5%），解压运行后 RSS 约 6–12 MB（视缓存与名单规模）。UPX 压缩版已在 R6300v2 上实测 `-V`、`--check` 与实际解析正常。

### 2.2 构建

目标平台是 **ARMv7 软浮点 musl ABI**，Rust 目标三元组 `armv7-unknown-linux-musleabi`。R6300v2 / K3（ARMv7、kernel 2.6.36）必须用 `musleabi`，不要用 `musleabihf`，否则可能 SIGILL 或无法启动。

**本机归集的工具链**（详见 `D:/Documents/Buddy/toolchains/README.md`）：

- Rust/cargo 1.100.1（`~/.cargo`，已装 `armv7-unknown-linux-musleabi`）
- Zig 0.17.1（`/d/Documents/Buddy/toolchains/zig/zig-x86_64-windows-0.17.1/`），通过 `wrappers/` 充当 ARM 交叉 `cc/ar/linker`
- UPX 3.94（`/d/Documents/Buddy/toolchains/upx/upx394w/`）；**不要用 UPX 4/5**，其 stub 需要 `memfd_create()` 或 `/dev/shm`+`O_TMPFILE`，2.6.36 内核没有，会直接报 `UPX-5.0 wants memfd_create(), or needs /dev/shm`

在 Git Bash 里一条命令（依赖已配好的全局 `~/.cargo/config.toml` 和公共工具目录）：

```sh
cd /d/Documents/Buddy/spaces/2026_11_14_20-23-30/xraylite-plugin/xl_dns
./build-arm.sh            # 构建未压缩版
./build-arm.sh --upx      # 构建并生成 target/armv7-unknown-linux-musleabi/release/xl_dns.upx
```

脚本内部做的事，手动执行等价于（Linux/macOS 或已 `source env.sh` 的环境）：

```sh
. /d/Documents/Buddy/toolchains/env.sh   # 导出 PATH 及 CC/AR/linker 变量
cargo build --release --target armv7-unknown-linux-musleabi
upx-3.94 --lzma -9 target/armv7-unknown-linux-musleabi/release/xl_dns   # 可选，建议先复制一份
```

要点：

- `ring`（rustls 的加密实现）含 C/汇编，需要 C 编译器；这里由 `zig cc -target arm-linux-musleabi` 经 `CC_armv7_unknown_linux_musleabi` / `AR_armv7_unknown_linux_musleabi` 完成，`wrappers/zigcc_wrap.py` 会过滤 cc-rs 传进来的 `--target=armv7-unknown-linux-musleabi`（Zig 不认 `armv7` 这个拼写）。
- 不要用 UPX 5 或 4；UPX 3.94 `--lzma -9` 已在本机 R6300v2 上实测：`-V`、`--check`、实际解析均正常。
- `--ultra-brute` 对这份二进制反而更大（约 695 KB），直接用 `--lzma -9` 即可。

### 2.3 运行与命令行

```sh
xl_dns -c /path/to/config.json          # 前台运行，日志写入 log_file，不 daemonize
xl_dns --check -c /path/to/config.json  # 只加载配置/名单/chnroute 并打印摘要，不监听端口
xl_dns -V                               # 打印 xl_dns 0.1.0
xl_dns -h                               # 用法
```

- 正常启动会向 stdout 和日志各写一行摘要：`xl_dns starting: mode=split listen=[...] china=[...] trust=[...] lists chn=N gfw=N chnroute=N timeout=5000ms`。
- 没有配置文件或参数错误退出码 2；配置/名单/端口错误退出码 1。
- 插件里通常用 `nohup ... -c /tmp/xl_dns.json >/dev/null 2>&1 &` 或启动脚本的 `&` 后台运行。
- 运行前先用 `--check` 验证：它会检查 JSON 合法性、`mode`/`default_tag` 取值、必需上游、域名名单与 `chnroute` 文件是否可读；不发起任何网络请求。

最小运行示例（单文件，复制即可用 `examples/split.json` 修改）：

```json
{
  "mode": "split",
  "listen": ["127.0.0.1:7913"],
  "china_upstreams": [{"url": "udp://192.168.1.1:53"}],
  "trust_upstreams": [{"url": "https://dns.google/dns-query", "proxy": "socks5h://127.0.0.1:23456"}],
  "lists": [
    {"tag": "chn", "file": "/koolshare/xraylite/rules/cdn.txt"},
    {"tag": "gfw", "file": "/tmp/gfwlist.txt"}
  ],
  "chnroute_file": "/koolshare/xraylite/rules/chnroute.txt"
}
```

---

## 3. 配置文件参考

配置是一个 JSON 对象。未填字段取默认值；除 `mode`、`default_tag` 外，加载时还会对部分数值做钳制（见「约束」列）。

### 3.1 顶层字段

| 字段 | 类型 | 默认值 | 约束/说明 |
|---|---|---|---|
| `mode` | string | `"split"` | 只能是 `split` 或 `doh` |
| `listen` | string[] | `["127.0.0.1:7913"]` | 每个地址同时监听 UDP 和 TCP；可写 `0.0.0.0:10053`、`192.168.50.1:10053`、`[::]:10053`；空数组回退默认值 |
| `timeout_ms` | number | `5000` | 单个上游单次尝试超时；钳制到 `500..60000` |
| `repeat` | number | `1` | 每个上游在切换下一个之前重试几次；0→1，>5→5 |
| `no_ipv6` | bool | `false` | true 时所有 AAAA 查询直接返回空 `NOERROR`（不查上游，不做 EDNS/DNSSEC 处理） |
| `no_ip_as_chn` | bool | `false` | 仅影响 split 双查判定：国内上游返回无 IP 的 `NOERROR`（NODATA）是否算「国内」。`false` 时不算，继续看可信上游 |
| `default_tag` | string | `"none"` | 名单和判定缓存都未命中时的归属：`none`=双查、`chn`=直接国内、`gfw`=直接可信 |
| `cache_size` | number | `4096` | 答案缓存条目上限（FIFO 淘汰）；`0` 关闭答案缓存 |
| `cache_stale` | number | `3600` | 过期缓存兜底窗口（秒）：条目过期后，在 `min_ttl + cache_stale` 内且上游全部失败时可返回，TTL 置 1 |
| `verdict_cache_size` | number | `4096` | 域名判定（chn/gfw）缓存上限；`0` 关闭 |
| `verdict_ttl` | number | `3600` | 判定缓存有效秒数（最小 1） |
| `chnlist_first` | bool | `true` | 同时命中 chn 与 gfw 名单时谁优先；false 时 gfw 优先 |
| `china_upstreams` | object[] | `[]` | 国内上游组（见 3.2）。`split` 模式必须非空 |
| `trust_upstreams` | object[] | `[]` | 可信上游组（见 3.2）。两种模式都必须非空 |
| `lists` | object[] | `[]` | 域名名单（见 3.3）；缺文件会在启动时报错退出 |
| `chnroute_file` | string | `""` | IPv4 CIDR 列表文件；空字符串表示空表（双查时任何答案都不算国内）。文件不存在会报错 |
| `local_domains` | string[] | `[]` | 精确/后缀域名，直接归为 `chn`（优先于所有名单）；如 `lan`、`localhost`、`home.arpa`、内网域名 |
| `bootstrap_dns` | string[] | `["223.5.5.5","119.29.29.29","8.8.8.8","1.1.1.1"]` | 直连 DoH（未配 `proxy`）且 URL 用域名时，用来解析 DoH 主机名；空数组回退默认。支持 `IP` 或 `IP:port` |
| `log_file` | string | `"/tmp/xl_dns.log"` | 日志文件；空字符串或 `/dev/null` 不写文件 |
| `verbose` | bool | `false` | true 时输出 `DEBUG`（目前只有答案缓存命中一行） |

### 3.2 上游对象（`china_upstreams[]` / `trust_upstreams[]`）

| 字段 | 类型 | 默认 | 说明 |
|---|---|---|---|
| `url` | string | 必填 | `udp://IP[:port]`、`tcp://IP[:port]`、`https://host[:port][/path]`；也可写裸 `IP` / `IP:port`（按 UDP，端口默认 53）。`http://` 会被拒绝 |
| `proxy` | string | 无 | 仅 DoH 使用：`socks5h://IP:port` 或 `socks5://IP:port`（两者都走远端域名解析，只支持无认证）。普通 UDP/TCP 上游忽略此字段 |
| `ecs` | string | 无 | 仅 DoH 使用：`IP/prefix`（IPv4 或 IPv6），以 EDNS0 option 8 注入；仅对 wireformat 请求生效 |
| `host` | string | 无 | 仅 DoH 使用：URL 里写 IP 时覆盖 TLS SNI 和证书校验主机名。**注意 `Host` HTTP 头仍是 URL 里的主机（IP）**；如果服务端不认 IP 形式的 Host，请直接用域名 URL |

**URL 规则（`src/upstream.rs` / `src/doh.rs`）：**

- `udp://` / `tcp://` / 裸 IP：必须是 IP 字面量，不会解析域名。IPv6 用 `[::1]:53`。普通 UDP 查询每次新建 socket、随机 ID；收到 `TC` 截断位会用同一上游自动改走 TCP 重试一次。
- `https://`：DoH，默认 443 端口；路径缺省 `/`；建议使用 RFC8484 的 `/dns-query`。
- 旧 JSON API 兼容：路径包含 `dns-json`、以 `/resolve` 结尾或包含 `/resolve?` 时自动走 `GET ...&name=...&type=...` 的 JSON 模式。JSON 模式只转换 `A` / `AAAA` / `CNAME` 三类答案，其他记录类型会丢失，且不带 Authority/Additional 段；新配置请直接用 `/dns-query`。
- 直连 DoH 主机名解析：用 `bootstrap_dns` 发 A 查询，结果缓存 300 秒；不做重试轮换。配了 `proxy` 时不走 bootstrap，域名交给 SOCKS5 服务端解析（ATYP=DOMAIN）。
- 上游按数组顺序串行尝试：前一个全部失败/超时才切下一个；没有健康检查或失败退避。**一个长期挂掉的首个上游会在每次查询上叠加 `repeat × timeout_ms` 的延迟**，移植时请把最可靠的上游放前面，或缩短 `timeout_ms`。

### 3.3 名单对象（`lists[]`）

| 字段 | 类型 | 必填 | 说明 |
|---|---|---|---|
| `tag` | string | 是 | `chn` 或 `gfw`（其他值启动报错） |
| `file` | string | 是 | 每行一个域名；空行、`#`、`!` 开头行忽略；取行内第一个空白分隔 token；忽略大小写、首尾点、前导 `.` 或 `*.` |
| `ipset` | string | 否 | 该名单命中的查询解析出 IP 且最终胜出属于该侧时，对每个 IP 执行 `ipset -exist add <ipset> <ip>` |

- 域名按**后缀**匹配：名单里写 `example.com` 会命中 `example.com` 及其所有子域，不命中 `notexample.com`；不是任意通配符。
- 同一 `tag` 出现多次时，**后一个覆盖前一个**（包括其 `ipset` 设置）。
- `local_domains` 使用同样的后缀匹配规则，且永远最先判定为 `chn`。
- `chnroute_file` 每行一个 IPv4 CIDR（也接受裸 IPv4，按 /32）；支持 `#` 注释；加载时排序并合并区间，二分查找；IPv6 行被忽略，IPv6 答案在判定中视为「非国内」。
- 名单文件只在启动时读入；规则在线更新后必须重启 `xl_dns` 才生效。

---

## 4. 查询处理流程

```
dnsmasq/客户端
   │  UDP/TCP 53
   ▼
 dnsmasq ──(可选 gfwlist/域名分流、ipset 等由 dnsmasq 自己处理)──► xl_dns listen (如 127.0.0.1:7913)
                                                                   │
                 ┌─────────────────────────────────────────────────┴──────────────────────────────┐
                 │ 1. 解析查询(失败则丢弃) 2. opcode!=0 → NOTIMP 3. no_ipv6 且 AAAA → 空 NOERROR      │
                 │ 4. 答案缓存命中 → 递减 TTL、回写客户端 ID、返回                                      │
                 │ 5. route_for(domain)：local_domains > chn/gfw 名单(chnlist_first) > default_tag > 判定缓存 > Dual │
                 └──────────────────────────────────────────────────────────────────────────────────┘
          split 路由结果：
            Chn  → query_group(china_upstreams)（失败则整体回退到 trust_upstreams）
            Gfw  → query_group(trust_upstreams)
            Dual → 同时查国内组与可信组，竞速判定（见下）
          doh 模式：所有查询都走 query_group(trust_upstreams)
```

### 4.1 路由优先级（`src/resolver.rs` `route_for`）

1. `local_domains` 命中 → **Chn**
2. `chnlist_first=true`：命中 `chn` 名单 → Chn；否则命中 `gfw` → Gfw。`chnlist_first=false` 则 gfw 优先。
3. `default_tag` 为 `chn`/`gfw` → 直接返回对应侧；`none` 继续。
4. 域名判定缓存（之前双查得出的结论）命中 → 对应侧。
5. 否则 **Dual**（双查）。

### 4.2 双查竞速（`resolve_dual`）

- 同时启动国内组与可信组查询（各自走 `query_group`，包含上游顺序与 `repeat`）。
- 国内组返回可用答案（`NOERROR`/`NXDOMAIN`）且 `china_verdict` 判定为「国内」：立即采用国内答案，记录判定 `Chn`。
  - 判定规则：有 IP 时，所有 A/AAAA 答案 IP 都在 `chnroute` 内才算 Chn；没有 IP 时，只有 `no_ip_as_chn=true` 且返回 `NOERROR`（NODATA）才算 Chn。
- 可信组先返回可用答案时，最多再等 150ms 看国内组是否会给出「国内」结论；若没有，就采用可信答案并记录判定 `Gfw`。
- 总超时 `timeout_ms + 800ms`；超时后优先返回可信组的可用答案；可信组不可用则算失败（不会拿未判定的国内答案冒险）。
- 判定结果写入 `verdict_cache`，过期时间 `verdict_ttl`；后续同一域名直接走单侧，不再双查。
- 只有 `Dual` 路径的结果会写判定缓存；名单直接命中或 `default_tag` 命中不写。

### 4.3 上游组查询（`query_group`）

- 按数组顺序遍历上游；对每个上游最多尝试 `repeat` 次，每次整体超时 `timeout_ms + 500ms`。
- 一次响应被视为可用当且仅当：DNS 报文可解析且 `RCODE` 为 `NOERROR` 或 `NXDOMAIN`；`SERVFAIL`、`REFUSED`、格式错误都算失败，继续重试/切下一个上游。
- 每个上游自身校验响应 ID 与格式（普通 UDP 校验 ID；DoH wireformat 校验 ID 与结构；HTTP 状态非 200 或解析失败会触发 DoH 内部第二次连接重试）。

### 4.4 成功路径的收尾（`handle_query`）

- 解析答案，拿到 `rcode`、最小 TTL、所有 A/AAAA 答案 IP。
- 若有 `verdict`（双查产生）写入判定缓存。
- 若 `rcode==NOERROR` 且答案 IP 非空，且胜出侧对应的名单配置了 `ipset`，异步对每个 IP 执行 `ipset -exist add <set> <ip>`（`spawn_blocking`，不阻塞应答）。
- 若 `rcode==NOERROR`、`min_ttl>0` 且答案 IP 非空，写入答案缓存（key 为 `(小写域名, qtype)`，`min_ttl` 上限 86400 秒）。
- 最后把响应 ID 改回客户端查询 ID 并返回（问题段保持上游原样）。

### 4.5 失败与过期兜底

- 所有路径都失败时：若答案缓存里有该 `(qname,qtype)` 且仍在 `min_ttl + cache_stale` 内，返回旧答案并把所有记录 TTL 置 1（标记为不缓存），返回 `INFO served stale for ...`；否则返回 `SERVFAIL`（带客户端问题段）。
- 缓存命中路径会扣减 TTL（`saturating_sub`），并记录 `DEBUG cache hit ...`（仅 `verbose=true` 可见）；**缓存命中不会写 ipset**（ipset 只在真正访问上游并胜出时写入，见已知限制）。

---

## 5. 上游协议与实现细节

### 5.1 监听与 DNS 报文

- `src/main.rs`：Tokio 多线程运行时（`worker_threads = 2`）；每个 `listen` 地址起一个 UDP 循环和一个 TCP accept 循环。
- UDP：每次收到报文把 query 复制出来 `tokio::spawn` 异步处理，并发查询互不阻塞；单包缓冲 4096 字节。
- TCP：每连接独立任务，处理带 2 字节大端长度前缀的 DNS 帧（RFC 1035 TCP），连接读超时 15 秒；响应为空/出错则断开。客户端若需要 TC 重试，由上游普通 UDP 路径处理。
- `dns::parse_query` 仅支持标准单问题（QDCOUNT≥1）且问题名不压缩；解析失败直接不回包（UDP 丢弃/TCP 断开）。
- 非零 opcode 返回 `NOTIMP`；查询 class 不参与路由和缓存键（缓存键只有 qname+qtype），非 IN 类查询也会被转发。
- 发往上游的查询重新构造：`RD=1`、`ARCOUNT=1` 且带 EDNS0 OPT（UDP payload 1232）仅用于 DoH；普通 UDP/TCP 上游不带 EDNS。ECS 只在 DoH wireformat 中附加。
- 响应解析 `analyze_response`：只提取 Answer 段中 class=1 的 A/AAAA RDATA 作为 IP 列表，并统计 Answer 段非 OPT 记录的最小 TTL；用于判定、缓存、ipset。

### 5.2 DoH 客户端（`src/doh.rs`）

- 自实现 HTTP/1.1 客户端：`POST <path> HTTP/1.1`，`Accept: application/dns-message`，`Content-Type: application/dns-message`，`User-Agent: xl_dns/<version>`。
- TLS：rustls 0.23 + ring + `webpki-roots` 内置根证书；支持 TLS 1.2/1.3；按 `host` 覆盖或 URL 主机做 SNI 与证书校验。
- 连接池：每个上游最多保留 4 条 keep-alive 连接（`Mutex<Vec<HttpConn>>`），支持 `Content-Length`、`Transfer-Encoding: chunked`、读到连接关闭三种响应体；有 1MB 体积上限防护。
- 失败重试：一次 `query` 内最多 2 次尝试（优先复用池中连接，失败/超时会重新拨号）。
- SOCKS5：支持 `socks5h://` 与 `socks5://`（都按向代理发送域名处理，代理端解析），仅实现无认证方法（`0x00`）；用户名密码认证（`0x02`）未实现，需要认证的代理会报 `socks method rejected`。
- 直连（无 proxy）时若 URL 主机不是 IP，则通过 `bootstrap_dns` 发 UDP A 查询获取 IPv4 地址，缓存 300 秒；只取第一个 A 记录。
- JSON API 兼容模式：把 `Status` 转成 rcode，仅重建 Answer 中的 A/AAAA/CNAME；丢失 Authority/Additional 和其他记录类型。新部署建议 RFC8484 `/dns-query`。
- `src/upstream.rs` 中 `PlainUpstream`：UDP 每次新建 socket `connect+send+recv`（单次超时由外层控制）；TCP 发送 2 字节长度帧并校验响应 ID；UDP 收到 `TC=1` 时改走 TCP 重试一次。

### 5.3 日志（`src/logger.rs`）

- 格式：`[unix秒时间戳] LEVEL 消息`，追加写 `log_file`。
- 级别：`INFO`（启动摘要、名单加载、监听、stale 命中、DoH 回退等）、`WARN`（上游失败、解析失败）、`DEBUG`（缓存命中，需 `verbose=true`）；`ERROR` 级别函数存在但当前未使用。
- 打开日志文件失败时静默降级为不写文件，不影响 DNS 服务；空路径或 `/dev/null` 明确关闭。

---

## 6. 源码导读

| 文件 | 规模 | 职责与关键点 |
|---|---|---|
| `src/main.rs` | ~210 行 | CLI 解析（`-c/--config`、`--check`、`-V`、`-h`）、日志/Resolver 初始化、UDP/TCP 监听循环、`--check` 提前返回 |
| `src/config.rs` | ~150 行 | `Config`、`UpstreamConfig`、`ListConfig` 的 serde 反序列化、默认值与钳制、模式/标签合法性校验 |
| `src/dns.rs` | ~450 行 | DNS 报文编解码：`parse_query`、`build_upstream_query`（EDNS/ECS 注入）、`analyze_response`（rcode/TTL/IP）、`rewrite_ttls`、`set_id`、`build_response`（错误/空响应）、`EcsSubnet`、`encode_name`；含单元测试 |
| `src/rules.rs` | ~160 行 | 域名名单加载与规范化、`suffix_match` 后缀匹配、`ChnRoute`（IPv4 CIDR 解析、合并、二分查找）；含单元测试 |
| `src/upstream.rs` | ~215 行 | `Upstream` 枚举（`Plain` / `Doh`）、`build_upstream` URL 分派、`PlainUpstream` UDP/TCP 查询、`query_group` 顺序故障转移与 `repeat`、`response_usable` |
| `src/doh.rs` | ~716 行 | `DohClient`：URL/代理/ECS 解析、TLS 配置、SOCKS5 握手、HTTP/1.1 收发与连接池、JSON→wire 转换、bootstrap 解析 |
| `src/resolver.rs` | ~520 行 | `Resolver`：名单/chnroute 加载、`route_for`、`handle_query`、`resolve_dual`、`china_verdict`、答案缓存 `AnswerCache`、判定缓存 `VerdictCache`、ipset 写入 |
| `src/logger.rs` | ~54 行 | 简单线程安全文件日志器 |

**阅读顺序建议**：`config.rs` → `main.rs`（进程骨架）→ `resolver.rs`（业务核心）→ `dns.rs`（报文辅助）→ `rules.rs`（名单/路由）→ `upstream.rs` → `doh.rs`（最复杂但相对独立）。

**关键数据结构：**

- `Resolver` 创建后内部不可变（`Arc<Resolver>`），可变状态只有两个 `Mutex`：答案缓存 `cache: Mutex<AnswerCache>` 与判定缓存 `verdicts: Mutex<VerdictCache>`。
- `AnswerCache`：`HashMap<(qname,qtype), CacheEntry>` + `VecDeque` 做 FIFO 淘汰；`CacheEntry { resp, stored: Instant, min_ttl }`。
- `VerdictCache`：`HashMap<String, (Verdict, Instant)>`，超过 2 倍容量时清空。
- `RespInfo { rcode, tc, ips, min_ttl }` 是判定/缓存/ipset 的统一输入。

---

## 7. 集成与移植

### 7.1 XrayLite 当前如何用

`xraylite/ss/xraylite_config.sh` 的 `start_dns()` 负责生成 `/tmp/xl_dns.json` 并启动 `/koolshare/bin/xl_dns -c /tmp/xl_dns.json &`：

- 方案 10「分流 + DoH」：`mode: "split"`，`listen: ["127.0.0.1:7913"]`，`china_upstreams` 为 `udp://<国内DNS>:53`，`trust_upstreams` 为所选 DoH（默认预设 `/dns-query` 端点）；`chn` 名单指向 `/koolshare/xraylite/rules/cdn.txt`，`gfw` 名单为 `/tmp/gfwlist.txt`（由 `gfwlist.conf` 现场转换生成），`chnroute_file` 为 `/koolshare/xraylite/rules/chnroute.txt`。
- 方案 6「纯 DoH」：`mode: "doh"`，`no_ipv6` 强制 `false`（保持原 `https_dns_proxy` 行为，不过滤 AAAA）；仅用 `trust_upstreams`。
- DoH 代理：`xraylite_doh_via_proxy != 0` 时给 `trust_upstreams[0]` 加 `"proxy": "socks5h://127.0.0.1:23456"`（Xray 的 SOCKS 入站端口，实际视插件配置）。
- ECS：`xraylite_doh_ecs == 1` 时注入 `"ecs": "<节点IP>/16"`；若节点 IP 在中国 chnroute 内（ipset 测试）则回退 `8.8.8.8`。
- 其余字段由原 ChinaDNS-NG 设置项映射：`timeout_ms = timeout×1000`、`repeat`、`no_ipv6`、`no_ip_as_chn`、`default_tag`、`cache_size`、`cache_stale`、`verdict_cache_size`、`chnlist_first` 等。
- 插件侧 `dnsmasq.postconf` 将 dnsmasq 上游指向 `127.0.0.1:7913`；dnsmasq 仍负责 53 端口、DHCP、名单分流和自身缓存。停止/重启插件用 `pidof xl_dns`/`killall xl_dns`，不再有 1055 端口与 `chinadns-ng` / `https_dns_proxy` 进程。

### 7.2 移植到 k3xray（当前仍用 smartdns）

k3xray 的 `k3xray/dns.sh` 目前生成 smartdns 配置：监听 `0.0.0.0:<dns_port>`（UDP+TCP）、`k3china`/`k3trust`/`k3local` 三组、`k3xr_cn`/`k3xr_gfw` 两个 ipset、SOCKS 代理 `127.0.0.1:<socks_port>`、`domain-set` 规则、LAN 域名直连等。`xl_dns` 已按这些接口预留，但**不是 100% 等价替换**，接入时推荐按下表逐项映射：

| k3xray / smartdns | xl_dns 配置 | 说明 |
|---|---|---|
| `bind 0.0.0.0:<dns_port>` / `bind-tcp` | `"listen": ["0.0.0.0:<dns_port>"]` | 一个 listen 同时开 UDP+TCP；可用 LAN IP 限制来源，或依赖防火墙 |
| `server ... -group k3china`（UDP/TCP） | `"china_upstreams": [{"url": "udp://<ip>:53"}]` | 仅接受 IP 字面量；`wan` 关键字和逗号分隔地址需要脚本展开为多个 `udp://`/`tcp://` 对象；`bypass` 的 `-set-mark` 未实现（需要策略路由时在外部处理） |
| `server-https ... -group k3trust -proxy k3node` | `"trust_upstreams": [{"url": "https://dns.google/dns-query", "proxy": "socks5h://127.0.0.1:<socks_port>"}]` | 建议直接用域名 URL（proxy 下由 SOCKS 端解析并自带 SNI）；若坚持用 IP URL（如 `https://8.8.8.8/dns-query`），`host` 只能改 SNI/证书名，`Host` 头仍是 IP，能否通过取决于 DoH 服务端。曾用 smartdns 的 `-tls-host-verify` 映射为 `host` |
| `domain-set -name k3china -file chn-domains` | `{"tag": "chn", "file": "<chn-domains>", "ipset": "k3xr_cn"}` | 名单文件名/路径需从 k3xray 的 `$run` 生成目录指向实际文件（默认 `/tmp/k3xray/chn-domains`；若 `$data/rules-*` 生效，`chnroute_file`/名单源也需指向对应规则目录） |
| `domain-set -name k3trust -file gfw-domains` | `{"tag": "gfw", "file": "<gfw-domains>", "ipset": "k3xr_gfw"}` | 同上；`black_domains`/`white_domains` 合并逻辑需先在脚本里生成最终两份名单 |
| `domain-rules ... -p #4:ipset` | `lists[].ipset` | 只在本次查询真正走上游并胜出时添加 IP；ipset 需提前由启动脚本创建（`k3xr_cn`/`k3xr_gfw`） |
| `nameserver /lan/k3local`、`lan_domain` | `"local_domains": ["lan","local","localhost","home.arpa","in-addr.arpa","ip6.arpa","<lan_domain>"]` | `local_domains` 直接归类 Chn，仍会向国内上游查询 |
| `chnroute` | `"chnroute_file": "<rules/chnroute.txt>"` | k3xray 仓库已有该文件；IPv4 only |
| `force-AAAA-SOA yes` | `"no_ipv6": true` | 注意语义差异：`xl_dns` 对 AAAA 返回空 `NOERROR`（无 SOA 记录），不是 SOA |
| `cache-size 8192` / `serve-expired` | `cache_size: 8192` / `cache_stale: 60` | 仅内存缓存，无 `cache-persist`、无 `prefetch-domain`；`serve-expired-ttl` 对应过期窗口 `cache_stale` |
| `speed-check-mode none` / `dualstack-ip-selection no` | 不需要配置 | xl_dns 不做测速和最快速 IP 选择 |
| `k3local` 之外的默认策略 | `default_tag: "none"`（默认） | 未命中名单时双查（国内/可信竞速 + chnroute 判定），通常最接近原意 |
| 多组上游、fallback 语义 | `china_upstreams[]` / `trust_upstreams[]` 数组顺序 | 数组顺序即主备；无独立 `-fallback` 分组 |
| `proxy-server socks5://127.0.0.1:<port> -name k3node` | `"proxy": "socks5h://127.0.0.1:<socks_port>"` | 仅支持无认证 SOCKS5；带用户名密码的代理不可用 |

可直接参考 `examples/k3xray-split.json`。接入时的最小改动路径：

1. 在 k3xray 的 `dns.sh` 增加一个生成 `$run/xl_dns.json` 的函数（参考 `write_dns_config`），把上面的映射填进去；写临时文件再原子 `mv`。
2. 启动命令从 `"$root/smartdns" -f -p - -c "$run/dns.conf"` 换成 `"$root/xl_dns" -c "$run/xl_dns.json"`（保持 `nohup ... &`、pid 记录与端口就绪检查）；先 `"$root/xl_dns" --check -c ...` 做启动前校验。
3. 保留 k3xray 的 ipset 创建/销毁和防火墙逻辑；`dns_ready` 的端口检测同样适用（UDP+TCP 同时监听）。
4. 把 `stop_dns`/`uninstall` 中针对 `smartdns` 的进程与文件替换成 `xl_dns`；确认重启插件时旧进程会被杀掉（二进制名不同，不能复用 `pkill smartdns`）。
5. 部署前确认以下差异已被接受：无 DoT 上游、无域名规则改写/广告过滤、无缓存持久化/预取、无测速选 IP、仅 IPv4 chnroute/ipset、无 `-set-mark`、AAAA 返回空 NOERROR 而非 SOA。

### 7.3 其他项目最小接入步骤

1. 目标机器能运行 ARMv7 静态 ELF 或为本机重新 `cargo build --release`（目标三元组按平台选；x86 Linux 直接用系统 gcc 即可）。
2. 准备一份 JSON 配置（可从 `examples/` 复制），确保 `lists[].file`、`chnroute_file` 路径存在且可读。
3. 先运行 `xl_dns --check -c config.json` 确认加载成功。
4. 启动 `xl_dns -c config.json`（建议用 init 脚本/守护进程管理），把 dnsmasq 或系统解析器的上游指到 `listen` 地址。
5. 观察 `log_file` 中的启动摘要和 WARN 行；若要用 ipset 能力，确保系统有 `ipset` 命令且目标集合已创建。

---

## 8. 二次开发与增强

### 8.1 加配置字段

1. 在 `src/config.rs` 的 `Config` 加字段并写 `#[serde(default = "...")]` 默认函数；如需要范围校验，在 `Config::load` 中钳制。
2. 在 `src/resolver.rs`（或对应模块）消费该字段；如果只在启动时读一次，直接存在 `Resolver` 的字段里。
3. 同步更新本 README 字段表和 `examples/`；`--check` 会自动覆盖新字段的加载检查。

### 8.2 加一个名单标签（如 `ads` / 自定义组）

- `Config` 的 `ListConfig.tag` 目前注释与 `Resolver::new` 的 `match` 写死为 `chn`/`gfw`，需要同时扩展 `chn_set`/`gfw_set` 类似字段、`route_for` 的优先级、`add_ips_to_ipset` 的 `Side` 映射。
- 注意目前同 tag 重复配置是「后者覆盖前者」语义，新增多套名单时可能需要改成 `Vec` 或合并 `HashSet`。
- 域名加载与匹配可复用 `rules::load_domain_file`、`rules::suffix_match`。

### 8.3 加一个上游协议（DoT/DoQ/HTTP2）

- 在 `src/upstream.rs` 的 `enum Upstream` 增加变体，并实现 `query(&QueryInfo, timeout)` 与 `describe()`。
- 在 `build_upstream` 增加 URL 前缀分派（如 `tls://IP[:port]`、`quic://`）；`query_group` 只要求返回「格式正确且 rcode 为 NOERROR/NXDOMAIN」的 DNS 响应。
- DoT 可复用 `doh::build_tls_config()`、`DohClient` 里的 bootstrap 解析思路（建议把 `resolve_host_ip` 抽成公共函数），TLS 流上按 RFC 7858 加 2 字节长度前缀收发即可。注意国内网络到境外 853 常被阻断，DoT 实际可用性取决于线路。
- 新协议需自行校验响应 ID/长度（参考 `PlainUpstream::query_tcp` 与 `DohClient::query`）。

### 8.4 扩展 DoH 能力

- **HTTP/2**：当前只实现 HTTP/1.1；多数 DoH 服务端同时支持 1.1，若必须 h2 需引入 `h2`/`hyper` 或自行实现并改用 `ALPN`（`rustls` 配置 `alpn_protocols`）。
- **JSON API 更多记录类型**：`src/doh.rs` 的 `json_to_wire` 目前只处理 A/AAAA/CNAME；扩展 MX/TXT/SRV/PTR 等需按 RFC 1035 写 RDATA 编码并处理名称压缩/转义（建议仍优先用 wireformat）。
- **代理认证**：`socks5_connect` 只做无认证握手；加用户名密码需在 greeting 中提供 `0x02` 方法，并按 RFC 1929 发送认证子协商。
- **Host 头覆盖**：`url.host_header` 目前来自 URL；若要让 `host` 同时改 Host 头，可在 `parse_https` 里用 `host_override` 替换 `host_header`（需确认不破坏现有行为）。

### 8.5 缓存、ipset 与路由逻辑增强

- 缓存命中不写 ipset：在 `handle_query` 的缓存命中分支里调用 `add_ips_to_ipset`（需要从缓存条目里能判断当时胜出的侧；可在 `CacheEntry` 里加 `side` 字段）。k3xray 若依赖 ipset 时效，需要这个改造或依赖 ipset 自身的 timeout。
- 想加 nftset/ipset6：改 `add_ips_to_ipset`（`src/resolver.rs`），目前只拼 `ipset -exist add` 命令；`RespInfo.ips` 已经包含 IPv6 地址。
- 双查竞速的 150ms 宽限和 +800ms 硬编码在 `resolve_dual` 中，可按设备性能调参或改成配置项。
- 负缓存、CNAME-only 缓存：`handle_query` 目前只缓存 `NOERROR && min_ttl>0 && !ips.is_empty()`；如需缓存空答案/NXDOMAIN，需要给 `CacheEntry` 增加 rcode 与负 TTL 语义。
- 热重载：`main.rs` 是无限 `sleep` 循环且未启用信号处理；可以监听 SIGHUP 重新构造 `Resolver`（`Arc` 替换）或简单地由外部脚本 kill+重启。当前 `tokio` features 未开 `signal`。

### 8.6 测试与验证

- `src/dns.rs` 与 `src/rules.rs` 含单元测试（query 往返、ECS 编码、响应分析/TTL 改写、域名后缀、chnroute 范围）；主机上 `cargo test` 需要本机 C 工具链能给 `ring` 编 host 库（Windows 上可用 `zigcc_host.cmd` 配 `CC_x86_64_pc_windows_gnu` 或直接在 Linux 上跑）。
- 交叉编译后无法在 Windows 直接运行 ARM 二进制；验证方式：上传路由器后先 `xl_dns -V`、`xl_dns --check -c ...`，再用隔离端口启动临时实例并用 `dig`/脚本查询（避免覆盖生产端口）。
- 变更路由/缓存/DoH 后至少回归：国内域名（应命中 chn 答案）、国外域名（应走 trust 且 DoH 成功）、未命中域名（双查 + chnroute 判定）、`AAAA`（`no_ipv6` 开关两种）、TCP 查询、上游全部失败时的 stale 兜底与 SERVFAIL。

---

## 9. 运维与排查

```sh
# 版本 / 配置自检
xl_dns -V
xl_dns --check -c /tmp/xl_dns.json

# 查询验证（替换端口）
dig @127.0.0.1 -p 7913 www.baidu.com A
dig @127.0.0.1 -p 7913 google.com A
dig @127.0.0.1 -p 7913 example.com AAAA
dig @127.0.0.1 -p 7913 +tcp example.com A

# 路由器上（BusyBox 无 ps aux，用 ps w；无 dig 时用 nslookup）
ps w | grep xl_dns
tail -n 20 /tmp/xl_dns.log
cat /tmp/xl_dns.json
```

常见问题：

| 现象 | 原因/处理 |
|---|---|
| 启动即退出，日志 `split mode requires china_upstreams` / `doh mode requires trust_upstreams` | 对应模式缺少上游组，补配置 |
| `parse config ...` / `invalid mode` / `unknown list tag` | 配置 JSON 错误、mode 不是 `split`/`doh`、tag 不是 `chn`/`gfw`；用 `--check` 看具体报错 |
| `read domain list ...` / `read chnroute ...` | 名单/chnroute 路径不存在或不可读；检查生成脚本或路径 |
| `bind udp ... failed` / `bind tcp ... failed` | 端口被占用或地址非法；检查旧进程残留和 `listen` |
| 查询超时/很慢 | 看日志 WARN：某个上游失败会按列表顺序重试；把挂掉的上游移除/后置，或减小 `timeout_ms`/`repeat`；直连 DoH 失败检查 `bootstrap_dns` 与 443 出站；经 SOCKS 失败检查代理地址与端口 |
| DoH 报 `http status 4xx` 或解析失败 | 地址可能用了 `/resolve` 等 JSON 端点以外的旧格式，改用 `/dns-query`；或 URL 用 IP 导致 TLS SNI/证书校验失败，加 `host`；或服务端不接受 IP `Host` 头 |
| 域名判定总走可信/总走国内 | 检查 `lists` 是否加载成功（启动日志会打印各名单条数）、`chnlist_first`、`default_tag`、`chnroute_file` 是否为空；判定缓存最多 `verdict_ttl` 秒，改配置需重启 |
| 明明有名单但 ipset 没更新 | ipset 只在真实上游查询胜出时写，缓存命中不写；确认 `lists[].ipset` 已配、系统 `ipset` 命令存在且集合已创建；查看日志是否有 `ipset` 失败（当前静默忽略错误） |
| 路由器上二进制起不来（SIGILL/Exec format） | 目标必须 `armv7-unknown-linux-musleabi` 软浮点，不能用 `musleabihf`；UPX 必须 3.94，不能用 4/5 |
| 改完名单/配置不生效 | 进程只在启动时读取，重启 `xl_dns`（或重启插件） |

---

## 10. 已知限制与路线图

**限制（当前版本）：**

- 仅 IPv4 chnroute 判定、仅 IPv4 ipset；AAAA 过滤返回空 NOERROR（无 SOA）。
- 无 DoT/DoQ、无 HTTP/2、无 SOCKS5 用户名密码认证、DoH 仅支持 POST wireformat（JSON API 仅兼容 A/AAAA/CNAME）。
- 无多分组（一套规则 × 一组国内上游 × 一组可信上游）；`default_tag` 只有全局开关。
- 无测速/最快速 IP、无域名重写/广告过滤/自定义 hosts、无缓存预热与持久化。
- 缓存命中不刷新 ipset；无上游健康检查，故障上游每次查询都吃满超时；无热重载；无指标/控制接口。
- 进程不做守护化，依赖启动脚本；无 PID 文件（插件用 `pidof`/`killall`）。
- `--check` 不校验上游网络连通性，只做静态配置加载。

**后续可增强方向（按对 k3xray/复用价值排序）：**

1. DoT 上游 + JSON API 全记录类型（或统一要求 wireformat）。
2. 多分组/多套规则（`route` 表）、上游健康标记与短期退避，避免死上游反复超时。
3. 缓存命中刷新 ipset（需要记录 side）、nftset/ipset6 支持、可配置双查宽限与硬超时。
4. SIGHUP 热重载名单与配置；简单统计接口（QPS/缓存命中率/各上游失败计数）。
5. 可选 HTTP/2 DoH、SOCKS5 认证、DoH GET、负缓存/预取。

---

## 11. 示例文件与版本

- `examples/split.json`：XrayLite 方案 10（国内 UDP + DoH via SOCKS5 + ECS + 三类名单）。
- `examples/doh.json`：XrayLite 方案 6（纯 DoH，不过滤 AAAA）。
- `examples/k3xray-split.json`：k3xray 独立部署（监听 LAN 端口、ipset 写入、WAN DNS 列表占位）。

版本对应：`xl_dns 0.1.0` ↔ XrayLite 0.0.3 起（0.0.4 未改功能版本；`Cargo.toml` 的 `version`，`xl_dns -V` 可查）。发布包内 `xl_dns` 为 UPX 3.94 `--lzma -9` 压缩（1,386,780 → 576,076 字节），构建时可用 `./build-arm.sh --upx` 复现。
