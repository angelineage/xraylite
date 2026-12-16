# xl_dns

XrayLite 专用 DNS 守护进程（Rust，静态单文件）：把原 `chinadns-ng`（分流/防污染）与 `https_dns_proxy`（DoH over SOCKS5）合并为一个二进制。

## 行为

- 监听地址/端口由 `listen` 指定（默认 `127.0.0.1:7913`，UDP+TCP）。
- `mode: "split"`：`chn`/`gfw` 域名名单后缀匹配（`chnlist_first` 可调），未命中时同时查询国内上游与可信上游，用返回 IP 是否全部落在 `chnroute` 前缀内决定采用哪边；支持判定缓存、答案缓存（TTL 递减）、过期缓存兜底（`cache_stale`）、AAAA 过滤、`no_ip_as_chn`、`default_tag`。
- `mode: "doh"`：所有查询转发到 `trust_upstreams`（对应原方案 6 纯 DoH）。
- 上游：`udp://IP[:port]`、`tcp://IP[:port]`（默认 53）、`https://host[:port]/path`（DoH，RFC8484 POST；`/resolve` 或 `dns-json` 的 JSON API 地址自动走 JSON 兼容模式，JSON 模式仅转换 A/AAAA/CNAME 答案，建议用 `/dns-query` 端点）。
- DoH 选项：`"proxy": "socks5h://127.0.0.1:23456"`（经 SOCKS5 代理，域名由代理端解析）、`"ecs": "IP/16"`（注入 EDNS Client Subnet）、`"host": "dns.google"`（URL 为 IP 时的 TLS SNI/证书主机名覆盖）。
- 每个 `lists` 项可带 `"ipset": "setname"`：命中该名单的查询解析出 IP 后按 `ipset -exist add` 写入集合（供 k3xray 之类防火墙分流复用）。
- `local_domains`：精确/后缀域名直接归入 `chn`（例如 `lan`、`localhost`、内网域名）。
- 直连 DoH 且上游为域名时用 `bootstrap_dns` 解析 DoH 主机名（默认 223.5.5.5 / 119.29.29.29 / 8.8.8.8 / 1.1.1.1）。

配置示例（xraylite 会生成 `/tmp/xl_dns.json`）：

```json
{
  "mode": "split",
  "listen": ["127.0.0.1:7913"],
  "timeout_ms": 5000,
  "repeat": 1,
  "no_ipv6": true,
  "no_ip_as_chn": false,
  "default_tag": "none",
  "cache_size": 4096,
  "cache_stale": 3600,
  "verdict_cache_size": 4096,
  "verdict_ttl": 3600,
  "chnlist_first": true,
  "china_upstreams": [{"url": "udp://192.168.1.1:53"}],
  "trust_upstreams": [{"url": "https://dns.google/dns-query", "proxy": "socks5h://127.0.0.1:23456", "ecs": "104.17.249.203/16"}],
  "lists": [
    {"tag": "chn", "file": "/koolshare/xraylite/rules/cdn.txt"},
    {"tag": "gfw", "file": "/tmp/gfwlist.txt"}
  ],
  "chnroute_file": "/koolshare/xraylite/rules/chnroute.txt",
  "bootstrap_dns": ["223.5.5.5", "119.29.29.29", "8.8.8.8", "1.1.1.1"],
  "log_file": "/tmp/xl_dns.log",
  "verbose": false
}
```

## 为 k3xray 预留的兼容点

- 独立配置文件（JSON）驱动，不依赖 koolshare dbus，可写入任意 `listen`（如 `0.0.0.0:10053`）。
- 多上游顺序故障转移；`tcp://`/`udp://`/`https://` 混合；DoH 支持 SOCKS5h + SNI 覆盖 + ECS；`lists[].ipset` 可把域名分流结果写入防火墙集合。
- 尚未覆盖 smartdns 的能力：DoT 上游、按任意命名分组的多套规则/上游、DNS 测速与最快 IP、完整的 JSON API 全类型转换、上游 `-fallback` 分组语义（当前以列表顺序作为主备）。

## 构建（交叉编译 armv7 musl 软浮点）

```sh
# 目标 armv7-unknown-linux-musleabi（R6300v2 / K3 均为 ARMv7 软浮点 ABI）
CC_armv7_unknown_linux_musleabi="<zigcc wrapper>" \
AR_armv7_unknown_linux_musleabi="<zig ar wrapper>" \
cargo build --release --target armv7-unknown-linux-musleabi
# 产物：target/armv7-unknown-linux-musleabi/release/xl_dns（约 1.4 MB，静态）
```

零依赖运行时；`xl_dns -V` 查看版本，`xl_dns --check -c <config>` 只校验配置与名单加载。
