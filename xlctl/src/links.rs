use crate::util::{b64_decode_flexible, b64_encode, percent_decode, value_to_string};
use serde_json::Value;

fn strip_scheme<'a>(input: &'a str, scheme: &str) -> &'a str {
    let p = format!("{}://", scheme);
    input.strip_prefix(&p).unwrap_or(input)
}

fn parse_query(q: &str) -> Vec<(String, String)> {
    let mut out = Vec::new();
    for part in q.split('&') {
        if part.is_empty() {
            continue;
        }
        let (k, v) = part.split_once('=').unwrap_or((part, ""));
        out.push((k.to_string(), percent_decode(v)));
    }
    out
}

fn qval<'a>(q: &'a [(String, String)], key: &str) -> String {
    q.iter()
        .find(|(k, _)| k.eq_ignore_ascii_case(key))
        .map(|(_, v)| v.clone())
        .unwrap_or_default()
}

fn split_hostport(hostport: &str) -> (String, String) {
    let hostport = hostport.trim();
    if let Some(rest) = hostport.strip_prefix('[') {
        if let Some((host, after)) = rest.split_once(']') {
            let port = after.strip_prefix(':').unwrap_or("");
            return (percent_decode(host), port.to_string());
        }
    }
    match hostport.rsplit_once(':') {
        Some((h, p)) if !p.is_empty() && p.chars().all(|c| c.is_ascii_digit()) => {
            (percent_decode(h), p.to_string())
        }
        _ => (percent_decode(hostport), String::new()),
    }
}

fn split_link(rest: &str) -> (String, String, Vec<(String, String)>) {
    // rest = userinfo@host:port?query#fragment
    let (before_frag, remarks) = match rest.split_once('#') {
        Some((a, b)) => (a, percent_decode(b)),
        None => (rest, String::new()),
    };
    let (main, query_raw) = match before_frag.split_once('?') {
        Some((a, b)) => (a, b),
        None => (before_frag, ""),
    };
    let (userinfo, hostport) = match main.rsplit_once('@') {
        Some((u, h)) => (percent_decode(u), h),
        None => (String::new(), main),
    };
    let (host, port) = split_hostport(hostport);
    (remarks, userinfo, {
        let mut v = parse_query(query_raw);
        v.push(("__host".into(), host));
        v.push(("__port".into(), port));
        v
    })
}

fn parse_vmess(input: &str) -> Result<Vec<(String, String)>, String> {
    let raw = strip_scheme(input, "vmess");
    let bytes = b64_decode_flexible(raw)?;
    let text = String::from_utf8_lossy(&bytes).into_owned();
    let v: Value = serde_json::from_str(&text).map_err(|e| format!("bad vmess json: {}", e))?;
    let obj = v
        .as_object()
        .ok_or_else(|| "vmess payload is not a JSON object".to_string())?;
    let g = |k: &str| -> String {
        obj.get(k).map(value_to_string).unwrap_or_default().trim().to_string()
    };

    let ps_raw = g("ps");
    let ps = ps_raw.split_whitespace().collect::<Vec<_>>().join(" ");
    let add = g("add").chars().filter(|c| !c.is_whitespace()).collect::<String>();
    let port = g("port");
    let id = g("id");
    let aid = {
        let a = g("aid");
        if a.is_empty() { "0".to_string() } else { a }
    };
    let net = {
        let n = g("net");
        if n.is_empty() { "tcp".to_string() } else { n }
    };
    let hdr_type = {
        let t = g("type");
        if t.is_empty() { "none".to_string() } else { t }
    };
    let tls_raw = g("tls").to_ascii_lowercase();
    let tls = if tls_raw == "tls" || tls_raw == "true" {
        "tls".to_string()
    } else {
        "none".to_string()
    };
    let ver = g("v");
    let raw_host = g("host");
    let raw_path = g("path");
    let (host, path) = if ver == "2" {
        (raw_host, raw_path)
    } else {
        match net.as_str() {
            "tcp" => (raw_host, String::new()),
            "kcp" => (String::new(), raw_path),
            "ws" => {
                if raw_host.contains(';') {
                    let mut it = raw_host.splitn(2, ';');
                    (
                        it.next().unwrap_or("").to_string(),
                        it.next().unwrap_or("").to_string(),
                    )
                } else {
                    (raw_host, raw_path)
                }
            }
            "h2" => (String::new(), raw_path),
            "grpc" => (raw_host, raw_path),
            "xhttp" => (raw_host, raw_path),
            _ => (raw_host, raw_path),
        }
    };

    Ok(vec![
        ("v2ray_ps".into(), ps),
        ("v2ray_add".into(), add),
        ("v2ray_port".into(), port),
        ("v2ray_id".into(), id),
        ("v2ray_aid".into(), aid),
        ("v2ray_net".into(), net),
        ("v2ray_type".into(), hdr_type),
        ("v2ray_tls".into(), tls),
        ("v2ray_host".into(), host),
        ("v2ray_path".into(), path),
    ])
}

fn parse_vless(input: &str) -> Result<Vec<(String, String)>, String> {
    let rest = strip_scheme(input, "vless");
    let (remarks, id, q) = split_link(rest);
    if id.is_empty() {
        return Err("vless link missing uuid".to_string());
    }
    let host = qval(&q, "__host");
    let port = qval(&q, "__port");
    Ok(vec![
        ("v2ray_ps".into(), remarks),
        ("v2ray_add".into(), host),
        ("v2ray_port".into(), port),
        ("v2ray_id".into(), id),
        ("v2ray_net".into(), qval(&q, "type")),
        ("v2ray_type".into(), qval(&q, "headerType")),
        ("v2ray_tls".into(), qval(&q, "security")),
        ("v2ray_flow".into(), qval(&q, "flow")),
        ("v2ray_path".into(), qval(&q, "path")),
        ("v2ray_seed".into(), qval(&q, "seed")),
        ("v2ray_host".into(), qval(&q, "host")),
        ("v2ray_tlshost".into(), qval(&q, "sni")),
        ("v2ray_serviceName".into(), qval(&q, "serviceName")),
        ("fingerprint".into(), qval(&q, "fp")),
        ("xray_publicKey".into(), qval(&q, "pbk")),
        ("xray_shortId".into(), qval(&q, "sid")),
        ("v2ray_xhttp_mode".into(), qval(&q, "mode")),
        ("v2ray_xhttp_extra".into(), qval(&q, "extra")),
    ])
}

fn parse_trojan(input: &str) -> Result<Vec<(String, String)>, String> {
    let rest = strip_scheme(input, "trojan");
    let (remarks, userinfo, q) = split_link(rest);
    let server = qval(&q, "__host");
    let port = qval(&q, "__port");
    if server.is_empty() || port.is_empty() {
        return Err("trojan link missing server or port".to_string());
    }
    let password_b64 = b64_encode(&userinfo);
    Ok(vec![
        ("remarks".into(), remarks),
        ("server".into(), server),
        ("server_port".into(), port),
        ("password".into(), password_b64),
        ("sni".into(), qval(&q, "sni")),
        ("peer".into(), qval(&q, "peer")),
        ("v2ray_net".into(), "0".into()),
        ("binary".into(), "Trojan".into()),
    ])
}

pub fn parse_link(kind: &str, link: &str) -> Result<Vec<(String, String)>, String> {
    match kind {
        "vmess" => parse_vmess(link),
        "vless" => parse_vless(link),
        "trojan" => parse_trojan(link),
        other => Err(format!("unsupported link kind: {}", other)),
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::util::sh_quote;

    fn map_of(v: Vec<(String, String)>) -> std::collections::HashMap<String, String> {
        v.into_iter().collect()
    }

    #[test]
    fn vless_xhttp_parse() {
        let link = "vless://11111111-2222-3333-4444-555555555555@104.17.249.203:443?encryption=none&security=tls&sni=t5820.lineage.dpdns.org&fp=chrome&type=xhttp&host=t5820.lineage.dpdns.org&path=%2F%3Fed%3D2560&mode=stream-one&extra=%7B%22xmux%22%3A%7B%22maxConcurrency%22%3A0%7D%7D#Test%20Node";
        let m = map_of(parse_link("vless", link).unwrap());
        assert_eq!(m["v2ray_ps"], "Test Node");
        assert_eq!(m["v2ray_id"], "11111111-2222-3333-4444-555555555555");
        assert_eq!(m["v2ray_add"], "104.17.249.203");
        assert_eq!(m["v2ray_port"], "443");
        assert_eq!(m["v2ray_net"], "xhttp");
        assert_eq!(m["v2ray_tls"], "tls");
        assert_eq!(m["v2ray_tlshost"], "t5820.lineage.dpdns.org");
        assert_eq!(m["fingerprint"], "chrome");
        assert_eq!(m["v2ray_path"], "/?ed=2560");
        assert_eq!(m["v2ray_xhttp_mode"], "stream-one");
        assert_eq!(m["v2ray_xhttp_extra"], "{\"xmux\":{\"maxConcurrency\":0}}");
    }

    #[test]
    fn vless_reality_parse() {
        let link = "vless://uuid@[2001:db8::1]:443?security=reality&sni=www.example.com&fp=chrome&pbk=PUBKEY&sid=abcd&flow=xtls-rprx-vision&type=tcp&headerType=none#Reality";
        let m = map_of(parse_link("vless", link).unwrap());
        assert_eq!(m["v2ray_add"], "2001:db8::1");
        assert_eq!(m["v2ray_port"], "443");
        assert_eq!(m["v2ray_tls"], "reality");
        assert_eq!(m["xray_publicKey"], "PUBKEY");
        assert_eq!(m["xray_shortId"], "abcd");
        assert_eq!(m["v2ray_flow"], "xtls-rprx-vision");
        assert_eq!(m["v2ray_type"], "none");
    }

    #[test]
    fn vmess_parse() {
        let json = r#"{"v":"2","ps":"HK 01","add":"hk.example.com","port":"443","id":"abc-def","aid":"0","scy":"auto","net":"ws","type":"none","host":"cdn.example.com","path":"/ws","tls":"tls"}"#;
        let enc = b64_encode(json);
        let m = map_of(parse_link("vmess", &enc).unwrap());
        assert_eq!(m["v2ray_ps"], "HK 01");
        assert_eq!(m["v2ray_add"], "hk.example.com");
        assert_eq!(m["v2ray_port"], "443");
        assert_eq!(m["v2ray_id"], "abc-def");
        assert_eq!(m["v2ray_net"], "ws");
        assert_eq!(m["v2ray_tls"], "tls");
        assert_eq!(m["v2ray_host"], "cdn.example.com");
        assert_eq!(m["v2ray_path"], "/ws");
    }

    #[test]
    fn trojan_parse() {
        let link = "trojan://p%40ssw0rd@tj.example.com:443?sni=tj.example.com#TJ";
        let m = map_of(parse_link("trojan", link).unwrap());
        assert_eq!(m["server"], "tj.example.com");
        assert_eq!(m["server_port"], "443");
        assert_eq!(m["remarks"], "TJ");
        assert_eq!(m["sni"], "tj.example.com");
        assert_eq!(m["password"], "cEBzc3cwcmQ=");
        assert_eq!(m["v2ray_net"], "0");
    }

    #[test]
    fn quote_roundtrip_safe() {
        assert_eq!(sh_quote("a'b c"), "'a'\\''b c'");
        assert_eq!(sh_quote(""), "''");
    }
}
