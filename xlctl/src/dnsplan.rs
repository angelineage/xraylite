use crate::store::Store;
use crate::util::b64_decode_flexible;
use std::collections::BTreeSet;

pub struct DnsmasqOptions {
    pub mode: String,
    pub cdn: String,
    pub foreign_dns: String,
    pub direct_user: String,
    pub dnsf_port: String,
    pub dnsc_port: String,
    pub acl_chn: bool,
    pub acl_all: bool,
    pub cdn_file_content: String,
}

pub struct DnsmasqPlan {
    pub wblist: Option<String>,
    pub xlcdn: Option<String>,
    pub custom: Option<String>,
    pub warnings: Vec<String>,
}

fn detect_domain(token: &str) -> bool {
    // Mirrors shell detect_domain(): must contain '.', and must not start with
    // http:// / https://, contain "www" or contain '/'.
    if !token.contains('.') {
        return false;
    }
    if token.starts_with("http://") || token.starts_with("https://") {
        return false;
    }
    if token.contains("www") || token.contains('/') {
        return false;
    }
    true
}

fn decode_list(store: &Store, key: &str) -> String {
    let raw = store.get(key);
    if raw.trim().is_empty() {
        return String::new();
    }
    match b64_decode_flexible(&raw) {
        Ok(b) => String::from_utf8_lossy(&b).into_owned(),
        Err(_) => String::new(),
    }
}

fn push_pair(out: &mut String, domain: &str, dns: &str, ipset: &str) {
    out.push_str(&format!("server=/.{}/{}\n", domain, dns));
    out.push_str(&format!("ipset=/.{}/{}\n", domain, ipset));
}

/// Pure generator for the content of /tmp/wblist.conf, /tmp/xlcdn.conf and /tmp/custom.conf.
pub fn plan_dnsmasq(store: &Store, o: &DnsmasqOptions) -> DnsmasqPlan {
    let mut warnings = Vec::new();
    let mode = o.mode.trim();
    let mut w = String::new();
    let mut has_w = false;

    // Router-itself domains (non return mode)
    if mode != "6" {
        has_w = true;
        w.push_str("#for router itself\n");
        for d in [
            ".google.com.tw",
            "dns.google.com",
            ".github.com",
            ".github.io",
            ".raw.githubusercontent.com",
            ".adblockplus.org",
            ".entware.net",
            ".apnic.net",
        ] {
            w.push_str(&format!("server=/{}/127.0.0.1#7913\n", d));
            w.push_str(&format!("ipset=/{}/router\n", d));
        }
    }

    // White domains (base64 in dbus)
    let white_raw = store.get("xraylite_wan_white_domain");
    if !white_raw.trim().is_empty() {
        has_w = true;
        w.push_str("#for white_domain\n");
        let decoded = decode_list(store, "xraylite_wan_white_domain");
        for tok in decoded.split_whitespace() {
            if !detect_domain(tok) {
                warnings.push(format!("检测到域名白名单内的【{}】不是域名格式，此条将不会添加", tok));
                continue;
            }
            if mode != "6" {
                push_pair(&mut w, tok, &format!("{}#53", o.cdn), "white_list");
            } else {
                push_pair(&mut w, tok, &o.direct_user, "white_list");
            }
        }
    }

    // Non-return mode: mandatory China DNS special sites
    if mode != "6" {
        has_w = true;
        w.push_str("#for special site (Mandatory China DNS)\n");
        for d in ["apple.com", "microsoft.com", "dns.msftncsi.com"] {
            push_pair(&mut w, d, &format!("{}#{}", o.cdn, o.dnsc_port), "white_list");
        }
    }

    // Black domains
    let black_raw = store.get("xraylite_wan_black_domain");
    if !black_raw.trim().is_empty() {
        has_w = true;
        w.push_str("#for black_domain\n");
        let decoded = decode_list(store, "xraylite_wan_black_domain");
        for tok in decoded.split_whitespace() {
            if !detect_domain(tok) {
                warnings.push(format!("检测到域名黑名单内的【{}】不是域名格式，此条将不会添加", tok));
                continue;
            }
            if mode != "6" {
                push_pair(
                    &mut w,
                    tok,
                    &format!("127.0.0.1#{}", o.dnsf_port),
                    "black_list",
                );
            } else {
                push_pair(
                    &mut w,
                    tok,
                    &format!("{}#{}", o.cdn, o.dnsc_port),
                    "black_list",
                );
            }
        }
    }

    // CDN accelerator list (only some modes)
    let mut xlcdn: Option<String> = None;
    if mode != "6" {
        let skip_cdn = mode == "1" && !o.acl_chn && !o.acl_all;
        if !skip_cdn && o.foreign_dns != "10" {
            let mut lines: BTreeSet<String> = BTreeSet::new();
            for line in o.cdn_file_content.lines() {
                lines.insert(format!(
                    "server=/.{}/{}#{}",
                    line, o.cdn, o.dnsc_port
                ));
            }
            let mut out = String::from("#for china site CDN acclerate\n");
            for l in lines {
                out.push_str(&l);
                out.push('\n');
            }
            xlcdn = Some(out);
        }
    }

    // User custom dnsmasq lines (base64 in xraylite_dnsmasq, sort -u)
    let custom_raw = store.get("xraylite_dnsmasq");
    let custom = if !custom_raw.trim().is_empty() {
        let text = match b64_decode_flexible(&custom_raw) {
            Ok(b) => String::from_utf8_lossy(&b).into_owned(),
            Err(_) => String::new(),
        };
        let mut set: BTreeSet<String> = BTreeSet::new();
        for line in text.lines() {
            set.insert(line.to_string());
        }
        let mut out = String::new();
        for l in set {
            out.push_str(&l);
            out.push('\n');
        }
        Some(out)
    } else {
        None
    };

    DnsmasqPlan {
        wblist: if has_w { Some(w) } else { None },
        xlcdn,
        custom,
        warnings,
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

    fn opts() -> DnsmasqOptions {
        DnsmasqOptions {
            mode: "2".into(),
            cdn: "192.168.1.1".into(),
            foreign_dns: "10".into(),
            direct_user: "8.8.8.8#53".into(),
            dnsf_port: "7913".into(),
            dnsc_port: "53".into(),
            acl_chn: false,
            acl_all: false,
            cdn_file_content: "".into(),
        }
    }

    #[test]
    fn mode2_router_and_special_sites() {
        let s = store(&[]);
        let o = opts();
        let p = plan_dnsmasq(&s, &o);
        let w = p.wblist.unwrap();
        assert!(w.starts_with("#for router itself\nserver=/.google.com.tw/127.0.0.1#7913\n"));
        assert!(w.contains("#for special site (Mandatory China DNS)\nserver=/.apple.com/192.168.1.1#53\nipset=/.apple.com/white_list\n"));
        assert!(p.xlcdn.is_none());
        assert!(p.custom.is_none());
    }

    #[test]
    fn white_black_domains_and_invalid_filter() {
        let white = crate::util::b64_encode("a.example.com www.bad.com http://x.com notdomain");
        let black = crate::util::b64_encode("blocked.example.net");
        let s = store(&[
            ("xraylite_wan_white_domain", &white),
            ("xraylite_wan_black_domain", &black),
            ("xraylite_dnsmasq", &crate::util::b64_encode("server=/a/1.1.1.1\nserver=/a/1.1.1.1\naddress=/x/0.0.0.0\n")),
        ]);
        let p = plan_dnsmasq(&s, &opts());
        let w = p.wblist.unwrap();
        assert!(w.contains("#for white_domain\nserver=/.a.example.com/192.168.1.1#53\nipset=/.a.example.com/white_list\n"));
        assert!(!w.contains("www.bad.com"));
        assert!(!w.contains("http://x.com"));
        assert!(w.contains("#for black_domain\nserver=/.blocked.example.net/127.0.0.1#7913\nipset=/.blocked.example.net/black_list\n"));
        assert_eq!(p.warnings.len(), 3);
        let c = p.custom.unwrap();
        assert_eq!(c, "address=/x/0.0.0.0\nserver=/a/1.1.1.1\n");
    }

    #[test]
    fn mode6_skips_router_cdn_and_uses_direct_user() {
        let white = crate::util::b64_encode("home.example.com");
        let s = store(&[("xraylite_wan_white_domain", &white)]);
        let mut o = opts();
        o.mode = "6".into();
        o.direct_user = "8.8.8.8#53".into();
        let p = plan_dnsmasq(&s, &o);
        let w = p.wblist.unwrap();
        assert!(!w.contains("#for router itself"));
        assert!(!w.contains("Mandatory"));
        assert!(w.contains("server=/.home.example.com/8.8.8.8#53\n"));
        assert!(p.xlcdn.is_none());
    }

    #[test]
    fn cdn_generation_conditions() {
        let s = store(&[]);
        let mut o = opts();
        o.foreign_dns = "6".into();
        o.cdn_file_content = "b.com\na.com\n".into();
        let p = plan_dnsmasq(&s, &o);
        let c = p.xlcdn.unwrap();
        assert_eq!(c, "#for china site CDN acclerate\nserver=/.a.com/192.168.1.1#53\nserver=/.b.com/192.168.1.1#53\n");
        // mode 1 without ACL -> skip cdn
        o.mode = "1".into();
        let p2 = plan_dnsmasq(&s, &o);
        assert!(p2.xlcdn.is_none());
        // mode 1 with chn ACL -> generate
        o.acl_chn = true;
        let p3 = plan_dnsmasq(&s, &o);
        assert!(p3.xlcdn.is_some());
    }
}
