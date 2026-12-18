use crate::store::Store;
use crate::util::{
    b64_decode_flexible, first_host, parse_bool_switch, split_hosts,
};
use serde_json::{json, Map, Value};

#[derive(Clone, Debug)]
pub enum Profile {
    Runtime,
    Webtest { port: u16, log_path: String },
}

#[derive(Clone, Copy)]
pub enum Scope<'a> {
    Runtime,
    Node(&'a str),
}

impl<'a> Scope<'a> {
    fn key(&self, field: &str) -> String {
        match self {
            Scope::Runtime => format!("xraylite_basic_{}", field),
            Scope::Node(nu) => format!("xraylite_conf_{}_{}", field, nu),
        }
    }
}

fn get(s: &Store, scope: Scope, field: &str) -> String {
    s.get(&scope.key(field)).trim().to_string()
}

fn get_raw(s: &Store, scope: Scope, field: &str) -> String {
    s.get(&scope.key(field))
}

fn null_or_str(s: &str) -> Value {
    if s.is_empty() {
        Value::Null
    } else {
        Value::String(s.to_string())
    }
}

fn fingerprint(s: &Store, scope: Scope) -> Value {
    let f = get(s, scope, "fingerprint");
    if f.is_empty() || f.eq_ignore_ascii_case("none") {
        Value::Null
    } else {
        Value::String(f)
    }
}

fn parse_port(s: &Store, scope: Scope) -> Result<u64, String> {
    let p = get(s, scope, "port");
    p.parse::<u64>()
        .map_err(|_| format!("invalid node port: {:?}", p))
}

fn mux_concurrency(s: &Store, scope: Scope) -> u64 {
    let raw = get(s, scope, "v2ray_mux_concurrency");
    if raw.is_empty() {
        8
    } else {
        raw.parse::<u64>().unwrap_or(8)
    }
}

fn runtime_log() -> Value {
    json!({
        "access": "/dev/null",
        "error": "/tmp/v2ray_log.log",
        "loglevel": "error"
    })
}

fn runtime_inbounds() -> Value {
    json!([
        {
            "tag": "in-socks",
            "port": 23456,
            "listen": "0.0.0.0",
            "protocol": "socks",
            "settings": {
                "auth": "noauth",
                "udp": true,
                "ip": "127.0.0.1",
                "clients": null
            },
            "streamSettings": null
        },
        {
            "tag": "in-redir",
            "listen": "0.0.0.0",
            "port": 3333,
            "protocol": "dokodemo-door",
            "settings": {
                "network": "tcp,udp",
                "followRedirect": true
            }
        }
    ])
}

fn webtest_inbound(port: u16) -> Value {
    json!({
        "tag": "webtest-socks",
        "port": port,
        "listen": "127.0.0.1",
        "protocol": "socks",
        "settings": {
            "auth": "noauth",
            "udp": false,
            "ip": "127.0.0.1",
            "clients": null
        }
    })
}

fn profile_log(profile: &Profile) -> Value {
    match profile {
        Profile::Runtime => runtime_log(),
        Profile::Webtest { log_path, .. } => json!({
            "access": "/dev/null",
            "error": log_path,
            "loglevel": "error"
        }),
    }
}

fn fragment_outbound() -> Value {
    json!({
        "protocol": "freedom",
        "settings": {
            "fragment": {
                "interval": "10-20",
                "length": "50-100",
                "packets": "tlshello"
            },
            "noises": [
                {
                    "delay": "10-20",
                    "packet": "100-200",
                    "type": "rand"
                }
            ]
        },
        "streamSettings": {
            "network": "tcp",
            "security": "",
            "sockopt": {
                "TcpNoDelay": true,
                "mark": 255
            }
        },
        "tag": "fragment"
    })
}

fn fragment_enabled(s: &Store, scope: Scope) -> bool {
    get(s, scope, "fragment") == "1"
}

fn tcp_http_settings(host: String) -> Value {
    let hosts = if host.is_empty() {
        vec![String::new()]
    } else {
        split_hosts(&host)
    };
    json!({
        "connectionReuse": true,
        "header": {
            "type": "http",
            "request": {
                "version": "1.1",
                "method": "GET",
                "path": ["/"],
                "headers": {
                    "Host": hosts,
                    "User-Agent": [
                        "Mozilla/5.0 (Windows NT 10.0; WOW64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/55.0.2883.75 Safari/537.36",
                        "Mozilla/5.0 (iPhone; CPU iPhone OS 10_0_2 like Mac OS X) AppleWebKit/601.1 (KHTML, like Gecko) CriOS/53.0.2785.109 Mobile/14A456 Safari/601.1.46"
                    ],
                    "Accept-Encoding": ["gzip, deflate"],
                    "Connection": ["keep-alive"],
                    "Pragma": "no-cache"
                }
            },
            "response": {
                "version": "1.1",
                "status": "200",
                "reason": "OK",
                "headers": {
                    "Content-Type": ["application/octet-stream", "video/mpeg"],
                    "Transfer-Encoding": ["chunked"],
                    "Connection": ["keep-alive"],
                    "Pragma": "no-cache"
                }
            }
        }
    })
}

fn kcp_settings(s: &Store, scope: Scope) -> Value {
    let mut m = Map::new();
    m.insert("mtu".into(), json!(1350));
    m.insert("tti".into(), json!(50));
    m.insert("uplinkCapacity".into(), json!(12));
    m.insert("downlinkCapacity".into(), json!(100));
    m.insert("congestion".into(), json!(false));
    m.insert("readBufferSize".into(), json!(2));
    m.insert("writeBufferSize".into(), json!(2));
    let path = get(s, scope, "v2ray_network_path");
    if !path.is_empty() {
        m.insert("seed".into(), Value::String(path));
    }
    m.insert(
        "header".into(),
        json!({
            "type": get(s, scope, "v2ray_headtype_kcp"),
            "request": null,
            "response": null
        }),
    );
    Value::Object(m)
}

fn xhttp_settings(s: &Store, scope: Scope) -> Value {
    let raw_path = get(s, scope, "v2ray_network_path");
    let path = if raw_path.is_empty() {
        "/".to_string()
    } else {
        raw_path
    };
    let mode = {
        let m = get(s, scope, "v2ray_xhttp_mode");
        if m.is_empty() { "auto".to_string() } else { m }
    };
    let host = first_host(&get(s, scope, "v2ray_network_host"));
    let extra_raw = get_raw(s, scope, "v2ray_xhttp_extra");
    let extra_raw = extra_raw.trim();
    let extra_raw = if extra_raw.is_empty() { "{}" } else { extra_raw };
    let extra: Value = serde_json::from_str(extra_raw).unwrap_or_else(|_| json!({}));
    let mut m = Map::new();
    m.insert("path".into(), Value::String(path));
    m.insert("mode".into(), Value::String(mode));
    if !host.is_empty() {
        m.insert("host".into(), Value::String(host));
    }
    let extra_nonempty = match &extra {
        Value::Object(o) => !o.is_empty(),
        Value::Array(a) => !a.is_empty(),
        Value::String(s) => !s.is_empty(),
        Value::Number(n) => n.as_f64().map(|f| f != 0.0).unwrap_or(false),
        _ => false,
    };
    if extra_nonempty {
        m.insert("extra".into(), extra);
    }
    Value::Object(m)
}

fn derived_tlshost(s: &Store, scope: Scope, network: &str, host_raw: &str) -> String {
    let explicit = get(s, scope, "v2ray_network_tlshost");
    if !explicit.is_empty() {
        return explicit;
    }
    if matches!(network, "ws" | "h2" | "xhttp") {
        first_host(host_raw)
    } else {
        String::new()
    }
}

/// Stream settings for VMess / VLESS standard configs (runtime or webtest).
fn build_v2ray_stream(
    s: &Store,
    scope: Scope,
    _profile: &Profile,
) -> Result<Map<String, Value>, String> {
    let network_raw = get(s, scope, "v2ray_network");
    let network = if network_raw.is_empty() {
        "tcp".to_string()
    } else {
        network_raw
    };
    let mut security = get(s, scope, "v2ray_network_security");
    if security == "none" {
        security.clear();
    }
    let host_raw = get(s, scope, "v2ray_network_host");
    let path_raw = get(s, scope, "v2ray_network_path");
    let tlshost = derived_tlshost(s, scope, &network, &host_raw);
    let fp = fingerprint(s, scope);
    let allow_insecure = parse_bool_switch(&get(s, scope, "allowinsecure"));

    let tls = if security == "tls" {
        json!({
            "allowInsecure": allow_insecure,
            "fingerprint": fp,
            "serverName": tlshost
        })
    } else {
        Value::Null
    };
    let reality = if security == "reality" {
        json!({
            "serverName": tlshost,
            "fingerprint": fp,
            "publicKey": get(s, scope, "xray_publicKey"),
            "shortId": get(s, scope, "xray_shortId"),
            "spiderX": ""
        })
    } else {
        Value::Null
    };

    let tcp = if network == "tcp" && get(s, scope, "v2ray_headtype_tcp") == "http" {
        tcp_http_settings(host_raw.clone())
    } else {
        Value::Null
    };
    let kcp = if network == "kcp" {
        kcp_settings(s, scope)
    } else {
        Value::Null
    };
    let ws = if network == "ws" {
        let headers = if host_raw.is_empty() {
            Value::Null
        } else {
            json!({ "Host": host_raw })
        };
        json!({
            "connectionReuse": true,
            "fingerprint": fp,
            "path": null_or_str(&path_raw),
            "headers": headers
        })
    } else {
        Value::Null
    };
    let h2 = if network == "h2" {
        let hosts = split_hosts(&host_raw);
        let host_val = if hosts.is_empty() {
            Value::Null
        } else {
            json!(hosts)
        };
        json!({
            "fingerprint": fp,
            "path": null_or_str(&path_raw),
            "host": host_val
        })
    } else {
        Value::Null
    };
    let grpc = if network == "grpc" {
        let service = get(s, scope, "v2ray_serviceName");
        json!({
            "multiMode": true,
            "idle_timeout": 13,
            "fingerprint": fp,
            "serviceName": null_or_str(&service)
        })
    } else {
        Value::Null
    };
    let xhttp = if network == "xhttp" {
        xhttp_settings(s, scope)
    } else {
        Value::Null
    };

    let mut m = Map::new();
    m.insert("network".into(), Value::String(network));
    m.insert("security".into(), Value::String(security));
    if fragment_enabled(s, scope) {
        m.insert("sockopt".into(), json!({"dialerProxy": "fragment"}));
    }
    m.insert("tlsSettings".into(), tls);
    // VLESS keeps realitySettings even when null; VMess removes it in the caller.
    m.insert("realitySettings".into(), reality);
    m.insert("tcpSettings".into(), tcp);
    m.insert("kcpSettings".into(), kcp);
    m.insert("wsSettings".into(), ws);
    m.insert("httpSettings".into(), h2);
    m.insert("grpcSettings".into(), grpc);
    m.insert("xhttpSettings".into(), xhttp);
    Ok(m)
}

fn mux_obj(s: &Store, scope: Scope) -> Value {
    json!({
        "enabled": parse_bool_switch(&get(s, scope, "v2ray_mux_enable")),
        "concurrency": mux_concurrency(s, scope)
    })
}

fn render_xray_standard(
    s: &Store,
    scope: Scope,
    profile: &Profile,
) -> Result<Value, String> {
    let protocol = get(s, scope, "v2ray_protocol");
    if protocol != "vmess" && protocol != "vless" {
        return Err(format!(
            "unsupported xray protocol (expect vmess/vless): {:?}",
            protocol
        ));
    }
    let address = get(s, scope, "server");
    let port = parse_port(s, scope)?;
    let uuid = get(s, scope, "v2ray_uuid");
    let security = {
        let v = get(s, scope, "v2ray_security");
        if v.is_empty() { "auto".to_string() } else { v }
    };
    let mut stream = build_v2ray_stream(s, scope, profile)?;
    if protocol == "vmess" {
        stream.remove("realitySettings");
    }
    let flow_raw = get(s, scope, "v2ray_network_flow");
    let flow = if flow_raw.is_empty() || flow_raw == "none" {
        None
    } else {
        Some(flow_raw)
    };

    let user = if protocol == "vmess" {
        let alter_id: u64 = get(s, scope, "v2ray_alterid").parse().unwrap_or(0);
        json!({
            "id": uuid,
            "alterId": alter_id,
            "security": security
        })
    } else {
        let mut u = Map::new();
        u.insert("id".into(), Value::String(uuid));
        u.insert("level".into(), json!(1));
        if let Some(f) = flow {
            u.insert("flow".into(), Value::String(f));
        }
        u.insert("encryption".into(), Value::String("none".into()));
        Value::Object(u)
    };

    let outbound = json!({
        "tag": "agentout",
        "protocol": protocol,
        "settings": {
            "vnext": [
                {
                    "address": address,
                    "port": port,
                    "users": [user]
                }
            ],
            "servers": null
        },
        "streamSettings": Value::Object(stream),
        "mux": mux_obj(s, scope)
    });

    let mut outbounds = vec![outbound];
    if fragment_enabled(s, scope) {
        outbounds.push(fragment_outbound());
    }
    let inbounds = match profile {
        Profile::Runtime => runtime_inbounds(),
        Profile::Webtest { port, .. } => Value::Array(vec![webtest_inbound(*port)]),
    };
    Ok(json!({
        "log": profile_log(profile),
        "inbounds": inbounds,
        "outbounds": outbounds
    }))
}

fn decode_custom_json(s: &Store, scope: Scope) -> Result<Value, String> {
    let raw_b64 = get_raw(s, scope, "v2ray_json");
    let trimmed = raw_b64.trim();
    if trimmed.is_empty() {
        return Err("v2ray_use_json=1 but v2ray_json is empty".to_string());
    }
    let bytes = b64_decode_flexible(trimmed)?;
    let text = String::from_utf8_lossy(&bytes).into_owned();
    serde_json::from_str(&text).map_err(|e| format!("custom v2ray_json parse: {}", e))
}

fn extract_outbounds(v: &Value) -> Vec<Value> {
    if let Some(Value::Array(a)) = v.get("outbounds") {
        return a.clone();
    }
    if let Some(ob) = v.get("outbound") {
        if !ob.is_null() {
            return vec![ob.clone()];
        }
    }
    Vec::new()
}

fn tag_of(v: &Value) -> String {
    v.get("tag").and_then(|x| x.as_str()).unwrap_or("").to_string()
}

fn render_custom(
    s: &Store,
    scope: Scope,
    profile: &Profile,
) -> Result<Value, String> {
    let user = decode_custom_json(s, scope)?;
    let outbounds = extract_outbounds(&user);
    let is_xagg = outbounds.iter().any(|o| tag_of(o).starts_with("xagg_"));

    let (inbound_val, log_val) = match profile {
        Profile::Runtime => (runtime_inbounds(), runtime_log()),
        Profile::Webtest { port, log_path } => (
            Value::Array(vec![webtest_inbound(*port)]),
            json!({
                "access": "/dev/null",
                "error": log_path,
                "loglevel": "debug"
            }),
        ),
    };

    if is_xagg {
        let strategy = outbounds
            .iter()
            .find(|o| tag_of(o) == "xagg_meta")
            .and_then(|o| o.get("settings"))
            .and_then(|s| s.get("strategy"))
            .and_then(|s| s.as_str())
            .filter(|s| !s.is_empty())
            .unwrap_or("leastPing")
            .to_string();
        let (final_outbounds, tags) = match profile {
            Profile::Runtime => {
                let real: Vec<Value> = outbounds
                    .iter()
                    .filter(|o| tag_of(o) != "xagg_meta")
                    .cloned()
                    .collect();
                let tags: Vec<String> = real.iter().map(tag_of).filter(|t| !t.is_empty()).collect();
                (real, tags)
            }
            Profile::Webtest { .. } => {
                let tags: Vec<String> = outbounds
                    .iter()
                    .map(tag_of)
                    .filter(|t| t.starts_with("xagg_") && t != "xagg_meta")
                    .collect();
                (outbounds.clone(), tags)
            }
        };
        let inbound_tags: Vec<String> = match profile {
            Profile::Runtime => vec!["in-socks".into(), "in-redir".into()],
            Profile::Webtest { .. } => vec!["webtest-socks".into()],
        };
        let probe_interval = match profile {
            Profile::Runtime => "30s",
            Profile::Webtest { .. } => "3s",
        };
        let strategy_type = match profile {
            Profile::Runtime => strategy,
            Profile::Webtest { .. } => "leastPing".to_string(),
        };
        return Ok(json!({
            "log": log_val,
            "inbounds": inbound_val,
            "outbounds": final_outbounds,
            "routing": {
                "domainStrategy": "AsIs",
                "balancers": [
                    {
                        "tag": "balancer-main",
                        "selector": tags,
                        "strategy": { "type": strategy_type }
                    }
                ],
                "rules": [
                    {
                        "type": "field",
                        "inboundTag": inbound_tags,
                        "balancerTag": "balancer-main"
                    }
                ]
            },
            "observatory": {
                "subjectSelector": tags,
                "probeURL": "https://www.gstatic.com/generate_204",
                "probeInterval": probe_interval
            }
        }));
    }

    // Non-xagg custom config
    match profile {
        Profile::Runtime => Ok(json!({
            "log": runtime_log(),
            "inbounds": runtime_inbounds(),
            "outbounds": outbounds
        })),
        Profile::Webtest { port, .. } => {
            let mut cfg = user;
            let mut new_in = vec![webtest_inbound(*port)];
            if let Some(Value::Array(old)) = cfg.get("inbounds") {
                new_in.extend(old.clone());
            }
            if let Some(obj) = cfg.as_object_mut() {
                obj.insert("inbounds".into(), Value::Array(new_in));
            }
            Ok(cfg)
        }
    }
}

fn render_xray(s: &Store, scope: Scope, profile: &Profile) -> Result<Value, String> {
    if get(s, scope, "v2ray_use_json") == "1" {
        render_custom(s, scope, profile)
    } else {
        render_xray_standard(s, scope, profile)
    }
}

/// Load-balance node (kind=lb): render one outbound per member node and add
/// Xray's native balancer + observatory. Members are ordinary VLESS/Trojan nodes.
fn render_lb(s: &Store, profile: &Profile) -> Result<Value, String> {
    let strategy = {
        let v = get(s, Scope::Runtime, "lb_strategy");
        match v.as_str() {
            "" | "leastPing" => "leastPing".to_string(),
            // v26.6.1 merlin_client build: roundRobin/random ignore observatory health and may
            // pick dead members. Normalize legacy values to leastPing so old configs still start.
            "roundRobin" | "random" => "leastPing".to_string(),
            other => return Err(format!("unsupported lb strategy: {} (only leastPing is supported)", other)),
        }
    };

    let members_raw = get(s, Scope::Runtime, "lb_members");
    let members: Vec<String> = members_raw
        .split(|c| c == ',' || c == ' ' || c == '\t')
        .map(|x| x.trim().to_string())
        .filter(|x| !x.is_empty())
        .collect();
    if members.len() < 2 {
        return Err(format!("lb node needs at least 2 members, got {}", members.len()));
    }
    if members.len() > 8 {
        return Err(format!("lb node supports at most 8 members, got {}", members.len()));
    }
    for (idx, m) in members.iter().enumerate() {
        if members[..idx].iter().any(|x| x == m) {
            return Err(format!("lb member {} is duplicated", m));
        }
    }

    let mut tags: Vec<String> = Vec::with_capacity(members.len());
    let mut outbounds: Vec<Value> = Vec::with_capacity(members.len() * 2);
    for (i, nu) in members.iter().enumerate() {
        if get(s, Scope::Node(nu), "kind") == "lb" {
            return Err(format!("lb member {} is itself a lb node", nu));
        }
        let ty = get(s, Scope::Node(nu), "type");
        let has_trojan = !get(s, Scope::Node(nu), "trojan_binary").is_empty();
        let mut cfg = if ty == "4" || (ty.is_empty() && has_trojan) {
            if get(s, Scope::Node(nu), "trojan_binary").starts_with("Trojan-Go") {
                return Err(format!("lb member {} is Trojan-Go (not supported)", nu));
            }
            render_trojan(s, Scope::Node(nu), profile)?
        } else if ty == "3" || ty.is_empty() {
            if get(s, Scope::Node(nu), "v2ray_use_json") == "1" {
                return Err(format!("lb member {} uses custom JSON (not supported)", nu));
            }
            let proto = get(s, Scope::Node(nu), "v2ray_protocol");
            if proto != "vless" {
                return Err(format!("lb member {} protocol {} (only vless/trojan)", nu, proto));
            }
            render_xray_standard(s, Scope::Node(nu), profile)?
        } else {
            return Err(format!("lb member {} has unsupported type {}", nu, ty));
        };
        let arr = match cfg.get_mut("outbounds") {
            Some(Value::Array(a)) => std::mem::take(a),
            _ => return Err(format!("lb member {} rendered no outbounds", nu)),
        };
        let mut member_out = arr
            .first()
            .cloned()
            .ok_or_else(|| format!("lb member {} rendered empty outbounds", nu))?;
        let tag = format!("lb-{}", i);
        if let Some(obj) = member_out.as_object_mut() {
            obj.insert("tag".into(), Value::String(tag.clone()));
        }
        // fragment is a helper outbound of a single member; give it a unique tag
        // so multiple members can each keep their own dialerProxy.
        if fragment_enabled(s, Scope::Node(nu)) {
            let frag_tag = format!("lb-frag-{}", i);
            if let Some(obj) = member_out.as_object_mut() {
                if let Some(ss) = obj.get_mut("streamSettings").and_then(|v| v.as_object_mut()) {
                    ss.insert("sockopt".into(), json!({"dialerProxy": frag_tag}));
                }
            }
            let mut helper = arr
                .get(1)
                .cloned()
                .ok_or_else(|| format!("lb member {} missing fragment outbound", nu))?;
            if let Some(h) = helper.as_object_mut() {
                h.insert("tag".into(), Value::String(frag_tag));
            }
            tags.push(tag);
            outbounds.push(member_out);
            outbounds.push(helper);
        } else {
            tags.push(tag);
            outbounds.push(member_out);
        }
    }

    let inbound_tags: Vec<String> = match profile {
        Profile::Runtime => vec!["in-socks".into(), "in-redir".into()],
        Profile::Webtest { .. } => vec!["webtest-socks".into()],
    };
    let probe_interval = match profile {
        Profile::Runtime => "15s",
        Profile::Webtest { .. } => "3s",
    };
    let strategy_type = match profile {
        Profile::Runtime => strategy,
        // Webtest of a lb node is not used; keep leastPing for a valid config.
        Profile::Webtest { .. } => "leastPing".to_string(),
    };
    let (inbound_val, log_val) = match profile {
        Profile::Runtime => (runtime_inbounds(), runtime_log()),
        Profile::Webtest { port, log_path } => (
            Value::Array(vec![webtest_inbound(*port)]),
            json!({"access": "/dev/null", "error": log_path, "loglevel": "debug"}),
        ),
    };
    Ok(json!({
        "log": log_val,
        "inbounds": inbound_val,
        "outbounds": outbounds,
        "routing": {
            "domainStrategy": "AsIs",
            "balancers": [{
                "tag": "balancer-main",
                "selector": tags,
                "strategy": { "type": strategy_type }
            }],
            "rules": [{
                "type": "field",
                "inboundTag": inbound_tags,
                "balancerTag": "balancer-main"
            }]
        },
        "observatory": {
            "subjectSelector": tags,
            "probeURL": "https://www.gstatic.com/generate_204",
            "probeInterval": probe_interval
        }
    }))
}

fn normalize_trojan_path(raw: &str) -> String {
    if raw.is_empty() {
        return String::new();
    }
    let joined = format!("/{}", raw);
    if let Some(rest) = joined.strip_prefix("//") {
        format!("/{}", rest)
    } else {
        joined
    }
}

fn render_trojan_impl(
    s: &Store,
    scope: Scope,
    profile: &Profile,
    trojan_go: bool,
) -> Result<Value, String> {
    let address = get(s, scope, "server");
    let port = parse_port(s, scope)?;
    let password = s.get_b64_decoded(&scope.key("password"));
    let mut server_name = get(s, scope, "trojan_sni");
    if server_name.is_empty() && trojan_go {
        server_name = get(s, scope, "v2ray_network_host");
    }
    let network = if trojan_go && get(s, scope, "trojan_network") == "1" {
        "ws"
    } else {
        "tcp"
    };
    let host_raw = get(s, scope, "v2ray_network_host");
    let path_raw = get(s, scope, "v2ray_network_path");
    let allow_insecure = parse_bool_switch(&get(s, scope, "allowinsecure"));
    let fp = fingerprint(s, scope);

    let tls = if trojan_go {
        json!({
            "allowInsecure": allow_insecure,
            "serverName": server_name,
            "alpn": ["http/1.1"],
            "fingerprint": fp
        })
    } else {
        json!({
            "allowInsecure": allow_insecure,
            "serverName": server_name
        })
    };

    let mut stream = Map::new();
    stream.insert("network".into(), Value::String(network.to_string()));
    stream.insert("security".into(), Value::String("tls".to_string()));
    if fragment_enabled(s, scope) {
        stream.insert("sockopt".into(), json!({"dialerProxy": "fragment"}));
    }
    stream.insert("tlsSettings".into(), tls);
    if trojan_go {
        let ws = if network == "ws" {
            json!({
                "path": normalize_trojan_path(&path_raw),
                "headers": { "Host": host_raw }
            })
        } else {
            Value::Null
        };
        stream.insert("wsSettings".into(), ws);
    }

    let outbound = if trojan_go {
        let conc = mux_concurrency(s, scope);
        json!({
            "tag": "agentout",
            "protocol": "trojan-go",
            "settings": {
                "trojanGoMux": {
                    "enabled": parse_bool_switch(&get(s, scope, "v2ray_mux_enable")),
                    "concurrency": conc,
                    "idle_timeout": 60
                },
                "servers": [
                    {
                        "address": address,
                        "port": port,
                        "password": password
                    }
                ]
            },
            "streamSettings": Value::Object(stream),
            "mux": { "enabled": false, "concurrency": 1 }
        })
    } else {
        json!({
            "tag": "agentout",
            "protocol": "trojan",
            "settings": {
                "servers": [
                    {
                        "address": address,
                        "port": port,
                        "password": password
                    }
                ]
            },
            "streamSettings": Value::Object(stream)
        })
    };

    let mut outbounds = vec![outbound];
    if fragment_enabled(s, scope) {
        outbounds.push(fragment_outbound());
    }
    let inbounds = match profile {
        Profile::Runtime => runtime_inbounds(),
        Profile::Webtest { port, .. } => Value::Array(vec![webtest_inbound(*port)]),
    };
    Ok(json!({
        "log": profile_log(profile),
        "inbounds": inbounds,
        "outbounds": outbounds
    }))
}

fn render_trojan(s: &Store, scope: Scope, profile: &Profile) -> Result<Value, String> {
    render_trojan_impl(s, scope, profile, false)
}

fn render_trojango(s: &Store, scope: Scope, profile: &Profile) -> Result<Value, String> {
    render_trojan_impl(s, scope, profile, true)
}

pub fn render_runtime(s: &Store) -> Result<Value, String> {
    if get(s, Scope::Runtime, "kind") == "lb" {
        return render_lb(s, &Profile::Runtime);
    }
    let mut ty = s.get("xraylite_basic_type");
    if ty.trim().is_empty() {
        let trojan_bin = s.get("xraylite_basic_trojan_binary");
        ty = if trojan_bin.trim().is_empty() {
            "3".to_string()
        } else {
            "4".to_string()
        };
    }
    let profile = Profile::Runtime;
    if ty.trim() == "4" {
        let tb = s.get("xraylite_basic_trojan_binary");
        if tb.trim().starts_with("Trojan-Go") {
            render_trojango(s, Scope::Runtime, &profile)
        } else {
            render_trojan(s, Scope::Runtime, &profile)
        }
    } else {
        render_xray(s, Scope::Runtime, &profile)
    }
}

/// Render runtime config with an explicit kind (`auto`, `xray`, `trojan`, `trojango`).
pub fn render_runtime_with_kind(s: &Store, kind: &str) -> Result<Value, String> {
    let profile = Profile::Runtime;
    if get(s, Scope::Runtime, "kind") == "lb" {
        return render_lb(s, &profile);
    }
    match kind {
        "auto" => render_runtime(s),
        "lb" => render_lb(s, &profile),
        "xray" => render_xray(s, Scope::Runtime, &profile),
        "trojan" => render_trojan(s, Scope::Runtime, &profile),
        "trojango" => render_trojango(s, Scope::Runtime, &profile),
        other => Err(format!("unsupported render kind: {}", other)),
    }
}

pub fn render_node_webtest(s: &Store, nu: &str, port: u16, log_path: &str) -> Result<Value, String> {
    let scope = Scope::Node(nu);
    if get(s, scope, "kind") == "lb" {
        return Err(format!(
            "node {} is a load-balance node; single-node webtest is not supported",
            nu
        ));
    }
    let ty = get(s, scope, "type");
    let profile = Profile::Webtest {
        port,
        log_path: log_path.to_string(),
    };
    if ty == "4" {
        let tb = get(s, scope, "trojan_binary");
        if tb.starts_with("Trojan-Go") {
            render_trojango(s, scope, &profile)
        } else {
            render_trojan(s, scope, &profile)
        }
    } else if ty == "3" {
        render_xray(s, scope, &profile)
    } else {
        Err(format!("unsupported node type {:?} for node {}", ty, nu))
    }
}

/// True if a rendered config has a non-null observatory block (needs startup grace).
pub fn config_has_observatory(v: &Value) -> bool {
    match v.get("observatory") {
        Some(Value::Null) | None => false,
        Some(Value::Object(o)) => !o.is_empty(),
        Some(_) => true,
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::collections::HashMap;

    fn store(pairs: &[(&str, &str)]) -> Store {
        Store::from_map(
            pairs
                .iter()
                .map(|(k, v)| (k.to_string(), v.to_string()))
                .collect::<HashMap<_, _>>(),
        )
    }

    #[test]
    fn runtime_vless_xhttp_render_matches_shape() {
        let s = store(&[
            ("xraylite_basic_type", "3"),
            ("xraylite_basic_v2ray_use_json", "0"),
            ("xraylite_basic_v2ray_protocol", "vless"),
            ("xraylite_basic_v2ray_uuid", "uuid-1"),
            ("xraylite_basic_server", "104.17.249.203"),
            ("xraylite_basic_port", "443"),
            ("xraylite_basic_v2ray_network", "xhttp"),
            ("xraylite_basic_v2ray_network_security", "tls"),
            ("xraylite_basic_v2ray_network_host", "t5820.lineage.dpdns.org"),
            ("xraylite_basic_v2ray_network_tlshost", "t5820.lineage.dpdns.org"),
            ("xraylite_basic_v2ray_network_path", "/?ed=2560"),
            ("xraylite_basic_v2ray_xhttp_mode", "stream-one"),
            ("xraylite_basic_v2ray_xhttp_extra", "{\"xmux\":{\"maxConnections\":3}}"),
            ("xraylite_basic_allowinsecure", "0"),
            ("xraylite_basic_fingerprint", "chrome"),
            ("xraylite_basic_v2ray_mux_enable", "0"),
            ("xraylite_basic_v2ray_mux_concurrency", "8"),
            ("xraylite_basic_fragment", "0"),
        ]);
        let cfg = render_runtime(&s).unwrap();
        let ob = &cfg["outbounds"][0];
        assert_eq!(ob["protocol"], "vless");
        assert_eq!(ob["settings"]["vnext"][0]["port"], 443);
        let stream = &ob["streamSettings"];
        assert_eq!(stream["network"], "xhttp");
        assert_eq!(stream["security"], "tls");
        assert_eq!(stream["tlsSettings"]["serverName"], "t5820.lineage.dpdns.org");
        assert_eq!(stream["tlsSettings"]["fingerprint"], "chrome");
        assert_eq!(stream["xhttpSettings"]["mode"], "stream-one");
        assert_eq!(stream["xhttpSettings"]["host"], "t5820.lineage.dpdns.org");
        assert!(stream["xhttpSettings"]["extra"].is_object());
        assert!(stream["wsSettings"].is_null());
        assert!(ob["settings"]["vnext"][0]["users"][0].get("flow").is_none());
    }

    #[test]
    fn webtest_uses_dynamic_port_and_node_keys() {
        let s = store(&[
            ("xraylite_conf_type_3", "3"),
            ("xraylite_conf_v2ray_use_json_3", "0"),
            ("xraylite_conf_v2ray_protocol_3", "vless"),
            ("xraylite_conf_v2ray_uuid_3", "uuid-3"),
            ("xraylite_conf_server_3", "1.2.3.4"),
            ("xraylite_conf_port_3", "443"),
            ("xraylite_conf_v2ray_network_3", "tcp"),
            ("xraylite_conf_v2ray_network_security_3", "reality"),
            ("xraylite_conf_v2ray_network_tlshost_3", "www.example.com"),
            ("xraylite_conf_v2ray_network_flow_3", "xtls-rprx-vision"),
            ("xraylite_conf_xray_publicKey_3", "PUB"),
            ("xraylite_conf_xray_shortId_3", "abcd"),
            ("xraylite_conf_fingerprint_3", "chrome"),
            ("xraylite_conf_allowinsecure_3", "0"),
            ("xraylite_conf_v2ray_network_flow_3", "xtls-rprx-vision"),
        ]);
        let cfg = render_node_webtest(&s, "3", 23999, "/tmp/wt.log").unwrap();
        assert_eq!(cfg["inbounds"][0]["port"], 23999);
        let st = &cfg["outbounds"][0]["streamSettings"];
        assert_eq!(st["security"], "reality");
        assert_eq!(st["realitySettings"]["publicKey"], "PUB");
        assert_eq!(st["realitySettings"]["shortId"], "abcd");
        assert_eq!(st["tlsSettings"], Value::Null);
        assert_eq!(cfg["outbounds"][0]["settings"]["vnext"][0]["users"][0]["flow"], "xtls-rprx-vision");
    }

    #[test]
    fn xagg_custom_webtest_routing() {
        let custom = r#"{"outbounds":[{"tag":"xagg_1","protocol":"vless","settings":{},"streamSettings":{"network":"tcp"}},{"tag":"xagg_meta","settings":{"strategy":"roundRobin"}}]}"#;
        let b64 = crate::util::b64_encode(custom);
        let s = store(&[
            ("xraylite_conf_type_2", "3"),
            ("xraylite_conf_v2ray_use_json_2", "1"),
            ("xraylite_conf_v2ray_json_2", &b64),
        ]);
        let cfg = render_node_webtest(&s, "2", 24001, "/tmp/wt2.log").unwrap();
        assert_eq!(cfg["routing"]["balancers"][0]["selector"], json!(["xagg_1"]));
        assert_eq!(cfg["routing"]["balancers"][0]["strategy"]["type"], "leastPing");
        assert_eq!(cfg["observatory"]["probeInterval"], "3s");
        assert_eq!(cfg["outbounds"].as_array().unwrap().len(), 2);
        assert_eq!(cfg["inbounds"][0]["port"], 24001);
    }

    fn lb_member_pairs() -> Vec<(&'static str, &'static str)> {
        vec![
            ("xraylite_conf_type_1", "3"),
            ("xraylite_conf_v2ray_protocol_1", "vless"),
            ("xraylite_conf_v2ray_use_json_1", "0"),
            ("xraylite_conf_server_1", "1.1.1.1"),
            ("xraylite_conf_port_1", "443"),
            ("xraylite_conf_v2ray_uuid_1", "uuid-1"),
            ("xraylite_conf_v2ray_network_1", "ws"),
            ("xraylite_conf_v2ray_network_security_1", "tls"),
            ("xraylite_conf_v2ray_network_host_1", "a.example.com"),
            ("xraylite_conf_v2ray_network_path_1", "/ws"),
            ("xraylite_conf_v2ray_mux_concurrency_1", "8"),
            ("xraylite_conf_fragment_1", "0"),
            ("xraylite_conf_type_2", "4"),
            ("xraylite_conf_trojan_binary_2", "Trojan"),
            ("xraylite_conf_v2ray_use_json_2", "0"),
            ("xraylite_conf_server_2", "2.2.2.2"),
            ("xraylite_conf_port_2", "443"),
            ("xraylite_conf_trojan_sni_2", "b.example.com"),
            ("xraylite_conf_v2ray_network_2", "tcp"),
            ("xraylite_conf_v2ray_network_security_2", "tls"),
            ("xraylite_conf_fragment_2", "0"),
        ]
    }

    #[test]
    fn lb_node_renders_balancer_and_observatory() {
        let mut pairs = lb_member_pairs();
        pairs.push(("xraylite_basic_kind", "lb"));
        pairs.push(("xraylite_basic_lb_strategy", "leastPing"));
        pairs.push(("xraylite_basic_lb_members", "1,2"));
        let s = store(&pairs);
        let cfg = render_runtime(&s).unwrap();
        assert_eq!(cfg["outbounds"].as_array().unwrap().len(), 2);
        assert_eq!(cfg["outbounds"][0]["tag"], "lb-0");
        assert_eq!(cfg["outbounds"][1]["tag"], "lb-1");
        assert_eq!(cfg["outbounds"][0]["protocol"], "vless");
        assert_eq!(cfg["outbounds"][1]["protocol"], "trojan");
        let bal = &cfg["routing"]["balancers"][0];
        assert_eq!(bal["tag"], "balancer-main");
        assert_eq!(bal["selector"], json!(["lb-0", "lb-1"]));
        assert_eq!(bal["strategy"]["type"], "leastPing");
        assert_eq!(cfg["routing"]["rules"][0]["balancerTag"], "balancer-main");
        assert_eq!(cfg["observatory"]["subjectSelector"], json!(["lb-0", "lb-1"]));
        assert_eq!(cfg["observatory"]["probeInterval"], "15s");
    }

    #[test]
    fn lb_node_only_supports_least_ping() {
        // empty defaults to leastPing
        let mut pairs = lb_member_pairs();
        pairs.push(("xraylite_basic_kind", "lb"));
        pairs.push(("xraylite_basic_lb_members", "1,2"));
        let cfg = render_runtime(&store(&pairs)).unwrap();
        assert_eq!(cfg["routing"]["balancers"][0]["strategy"]["type"], "leastPing");

        // legacy roundRobin/random are normalized to leastPing (v26.6.1 cannot evade dead members)
        for legacy in ["roundRobin", "random"] {
            let mut pairs = lb_member_pairs();
            pairs.push(("xraylite_basic_kind", "lb"));
            pairs.push(("xraylite_basic_lb_strategy", legacy));
            pairs.push(("xraylite_basic_lb_members", "1,2"));
            let cfg = render_runtime(&store(&pairs)).unwrap();
            assert_eq!(cfg["routing"]["balancers"][0]["strategy"]["type"], "leastPing");
        }
    }

    #[test]
    fn lb_node_rejects_bad_members() {
        let mut pairs = lb_member_pairs();
        pairs.push(("xraylite_basic_kind", "lb"));
        pairs.push(("xraylite_basic_lb_members", "1"));
        let s = store(&pairs);
        assert!(render_runtime(&s).is_err());

        let mut pairs = lb_member_pairs();
        pairs.push(("xraylite_basic_kind", "lb"));
        pairs.push(("xraylite_basic_lb_members", "1,9"));
        pairs.push(("xraylite_conf_type_9", "3"));
        pairs.push(("xraylite_conf_v2ray_protocol_9", "vmess"));
        let s = store(&pairs);
        assert!(render_runtime(&s).is_err());

        let mut pairs = lb_member_pairs();
        pairs.push(("xraylite_basic_kind", "lb"));
        pairs.push(("xraylite_basic_lb_strategy", "bogus"));
        pairs.push(("xraylite_basic_lb_members", "1,2"));
        let s = store(&pairs);
        assert!(render_runtime(&s).is_err());

        let mut pairs = lb_member_pairs();
        pairs.push(("xraylite_basic_kind", "lb"));
        pairs.push(("xraylite_basic_lb_members", "1,1"));
        let s = store(&pairs);
        assert!(render_runtime(&s).is_err());

        // leastLoad is disabled in the v26.6.1 merlin_client kernel build.
        let mut pairs = lb_member_pairs();
        pairs.push(("xraylite_basic_kind", "lb"));
        pairs.push(("xraylite_basic_lb_strategy", "leastLoad"));
        pairs.push(("xraylite_basic_lb_members", "1,2"));
        let s = store(&pairs);
        assert!(render_runtime(&s).is_err());
    }

    #[test]
    fn lb_node_keeps_member_fragment_outbound() {
        let mut pairs = lb_member_pairs();
        pairs.push(("xraylite_conf_fragment_1", "1"));
        pairs.push(("xraylite_basic_kind", "lb"));
        pairs.push(("xraylite_basic_lb_members", "1,2"));
        let s = store(&pairs);
        let cfg = render_runtime(&s).unwrap();
        let obs = cfg["outbounds"].as_array().unwrap();
        assert_eq!(obs.len(), 3);
        assert_eq!(obs[0]["tag"], "lb-0");
        assert_eq!(obs[0]["streamSettings"]["sockopt"]["dialerProxy"], "lb-frag-0");
        assert_eq!(obs[1]["tag"], "lb-frag-0");
        assert_eq!(obs[2]["tag"], "lb-1");
        assert_eq!(cfg["routing"]["balancers"][0]["selector"], json!(["lb-0", "lb-1"]));
        assert_eq!(cfg["observatory"]["subjectSelector"], json!(["lb-0", "lb-1"]));
    }

    #[test]
    fn lb_node_cannot_be_webtested_alone() {
        let s = store(&[("xraylite_conf_kind_1", "lb")]);
        let err = render_node_webtest(&s, "1", 24001, "/tmp/wt.log").unwrap_err();
        assert!(err.contains("load-balance node"));
    }

    #[test]
    fn trojan_go_ws_render() {
        let s = store(&[
            ("xraylite_basic_type", "4"),
            ("xraylite_basic_trojan_binary", "Trojan-Go"),
            ("xraylite_basic_server", "tj.example.com"),
            ("xraylite_basic_port", "443"),
            ("xraylite_basic_password", &crate::util::b64_encode("secret")),
            ("xraylite_basic_trojan_network", "1"),
            ("xraylite_basic_v2ray_network_path", "ws"),
            ("xraylite_basic_v2ray_network_host", "cdn.example.com"),
            ("xraylite_basic_trojan_sni", ""),
            ("xraylite_basic_allowinsecure", "1"),
            ("xraylite_basic_fingerprint", "chrome"),
            ("xraylite_basic_v2ray_mux_enable", "1"),
            ("xraylite_basic_v2ray_mux_concurrency", "4"),
            ("xraylite_basic_fragment", "0"),
        ]);
        let cfg = render_runtime(&s).unwrap();
        let ob = &cfg["outbounds"][0];
        assert_eq!(ob["protocol"], "trojan-go");
        assert_eq!(ob["settings"]["servers"][0]["password"], "secret");
        assert_eq!(ob["streamSettings"]["network"], "ws");
        assert_eq!(ob["streamSettings"]["tlsSettings"]["serverName"], "cdn.example.com");
        assert_eq!(ob["streamSettings"]["wsSettings"]["path"], "/ws");
        assert_eq!(ob["settings"]["trojanGoMux"]["concurrency"], 4);
    }
}
