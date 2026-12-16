use crate::util::value_to_string;
use serde_json::Value;

/// Extract the protocol and server address of the first outbound in a user-supplied
/// Xray JSON config. Mirrors the previous `jq -r` lookups:
/// - `vmess` / `vless`: `outbounds[0].settings.vnext[0].address`
/// - `socks` / `trojan` / `xraylite`: `outbounds[0].settings.servers[0].address`
/// Missing fields yield empty strings instead of `"null"`.
pub fn extract_server(json_text: &str) -> Result<(String, String), String> {
    let value: Value = serde_json::from_str(json_text).map_err(|e| format!("invalid json: {}", e))?;
    let outbound = value
        .get("outbounds")
        .and_then(|v| v.as_array())
        .and_then(|a| a.first());
    let protocol = outbound
        .and_then(|o| o.get("protocol"))
        .map(value_to_string)
        .unwrap_or_default();
    let address_holder = match protocol.as_str() {
        "vmess" | "vless" => "vnext",
        "socks" | "trojan" | "xraylite" => "servers",
        _ => "",
    };
    let server = if address_holder.is_empty() {
        String::new()
    } else {
        outbound
            .and_then(|o| o.get("settings"))
            .and_then(|s| s.get(address_holder))
            .and_then(|v| v.as_array())
            .and_then(|a| a.first())
            .and_then(|entry| entry.get("address"))
            .map(value_to_string)
            .unwrap_or_default()
    };
    Ok((protocol, server))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn vless_vnext() {
        let j = r#"{"outbounds":[{"protocol":"vless","settings":{"vnext":[{"address":"example.com","port":443}]}}]}"#;
        assert_eq!(extract_server(j).unwrap(), ("vless".to_string(), "example.com".to_string()));
    }

    #[test]
    fn trojan_servers() {
        let j = r#"{"outbounds":[{"protocol":"trojan","settings":{"servers":[{"address":"1.2.3.4","port":443}]}}]}"#;
        assert_eq!(extract_server(j).unwrap(), ("trojan".to_string(), "1.2.3.4".to_string()));
    }

    #[test]
    fn missing_and_unknown_protocol() {
        let j = r#"{"outbounds":[{"protocol":"freedom"}]}"#;
        assert_eq!(extract_server(j).unwrap(), ("freedom".to_string(), String::new()));
        let j = r#"{"outbounds":[]}"#;
        assert_eq!(extract_server(j).unwrap(), (String::new(), String::new()));
    }

    #[test]
    fn invalid_json() {
        assert!(extract_server("{not json").is_err());
    }
}
