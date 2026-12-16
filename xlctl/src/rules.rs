/// Pure firewall rule planner for the static XrayLite NAT/mangle chains.
/// Mirrors the base part of `apply_nat_rules()` in `xraylite_config.sh`:
/// NAT mode chains + (optional) mangle TPROXY chains + policy routing.
/// Dynamic parts (ACL, KOOLPROXY insertion index, QOSO, PREROUTING insert) stay in shell.

pub fn plan_nat_base(mangle: bool) -> Vec<String> {
    let mut out: Vec<String> = Vec::new();
    let mut add = |s: &str| out.push(s.to_string());

    // NAT chains
    add("iptables -t nat -N XRAYLITE");
    add("iptables -t nat -N XRAYLITE_EXT");
    add("iptables -t nat -A XRAYLITE -p tcp -m set --match-set white_list dst -j RETURN");
    add("iptables -t nat -A XRAYLITE_EXT -p tcp -m set --match-set white_list dst -j RETURN");

    add("iptables -t nat -N XRAYLITE_GLO");
    add("iptables -t nat -A XRAYLITE_GLO -p tcp -j REDIRECT --to-ports 3333");

    add("iptables -t nat -N XRAYLITE_GFW");
    add("iptables -t nat -A XRAYLITE_GFW -p tcp -m set --match-set black_list dst -j REDIRECT --to-ports 3333");
    add("iptables -t nat -A XRAYLITE_GFW -p tcp -m set --match-set gfwlist dst -j REDIRECT --to-ports 3333");

    add("iptables -t nat -N XRAYLITE_CHN");
    add("iptables -t nat -A XRAYLITE_CHN -p tcp -m set --match-set black_list dst -j REDIRECT --to-ports 3333");
    add("iptables -t nat -A XRAYLITE_CHN -p tcp -m set ! --match-set chnroute dst -j REDIRECT --to-ports 3333");

    add("iptables -t nat -N XRAYLITE_GAM");
    add("iptables -t nat -A XRAYLITE_GAM -p tcp -m set --match-set black_list dst -j REDIRECT --to-ports 3333");
    add("iptables -t nat -A XRAYLITE_GAM -p tcp -m set ! --match-set chnroute dst -j REDIRECT --to-ports 3333");

    add("iptables -t nat -N XRAYLITE_HOM");
    add("iptables -t nat -A XRAYLITE_HOM -p tcp -m set --match-set black_list dst -j REDIRECT --to-ports 3333");
    add("iptables -t nat -A XRAYLITE_HOM -p tcp -m set --match-set chnroute dst -j REDIRECT --to-ports 3333");

    if mangle {
        add("ip rule add fwmark 0x07 table 310");
        add("ip route add local 0.0.0.0/0 dev lo table 310");
        add("iptables -t mangle -N XRAYLITE");
        add("iptables -t mangle -A XRAYLITE -p udp -m set --match-set white_list dst -j RETURN");
        for mc in ["GFW", "CHN", "GAM", "GLO", "HOM"] {
            add(&format!("iptables -t mangle -N XRAYLITE_{}", mc));
            add(&format!(
                "iptables -t mangle -A XRAYLITE_{} -p udp -m set --match-set black_list dst -j TPROXY --on-port 3333 --tproxy-mark 0x07",
                mc
            ));
        }
        add("iptables -t mangle -A XRAYLITE_GFW -p udp -m set --match-set gfwlist dst -j TPROXY --on-port 3333 --tproxy-mark 0x07");
        add("iptables -t mangle -A XRAYLITE_GLO -p udp -j TPROXY --on-port 3333 --tproxy-mark 0x07");
        add("iptables -t mangle -A XRAYLITE_CHN -p udp -m set ! --match-set chnroute dst -j TPROXY --on-port 3333 --tproxy-mark 0x07");
        add("iptables -t mangle -A XRAYLITE_GAM -p udp -m set ! --match-set chnroute dst -j TPROXY --on-port 3333 --tproxy-mark 0x07");
        add("iptables -t mangle -A XRAYLITE_HOM -p udp -m set --match-set chnroute dst -j TPROXY --on-port 3333 --tproxy-mark 0x07");
    }
    out
}

/// Action chain mapping shared with the plugin (0/1/2/3/5/6).
#[allow(dead_code)]
pub fn action_chain(mode: &str) -> Option<&'static str> {
    match mode {
        "0" => Some("RETURN"),
        "1" => Some("XRAYLITE_GFW"),
        "2" => Some("XRAYLITE_CHN"),
        "3" => Some("XRAYLITE_GAM"),
        "5" => Some("XRAYLITE_GLO"),
        "6" => Some("XRAYLITE_HOM"),
        _ => None,
    }
}

pub fn render_nat_base_script(mangle: bool) -> String {
    plan_nat_base(mangle).join("\n") + "\n"
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn nat_only_rule_shape() {
        let v = plan_nat_base(false);
        assert_eq!(v.len(), 18);
        assert_eq!(v[0], "iptables -t nat -N XRAYLITE");
        assert!(v.iter().all(|l| !l.contains("-t mangle")));
        assert!(v.iter().all(|l| !l.starts_with("ip rule")));
        assert!(v.iter().any(|l| l.contains("XRAYLITE_HOM") && l.contains("--match-set chnroute dst") && !l.contains("! --match-set")));
    }

    #[test]
    fn mangle_rules_added() {
        let v = plan_nat_base(true);
        assert_eq!(v.len(), 18 + 2 + 1 + 1 + 5 * 2 + 5);
        assert!(v.contains(&"ip rule add fwmark 0x07 table 310".to_string()));
        assert!(v.contains(&"ip route add local 0.0.0.0/0 dev lo table 310".to_string()));
        assert!(v.contains(&"iptables -t mangle -N XRAYLITE_GAM".to_string()));
        assert!(v.iter().any(|l| l.contains("XRAYLITE_GFW") && l.contains("gfwlist") && l.contains("TPROXY")));
        assert!(v.iter().any(|l| l.contains("XRAYLITE_CHN") && l.contains("! --match-set chnroute") && l.contains("TPROXY")));
        assert!(v.iter().any(|l| l.contains("XRAYLITE_HOM") && l.contains("--match-set chnroute") && !l.contains("!")));
    }

    #[test]
    fn chain_mapping() {
        assert_eq!(action_chain("0"), Some("RETURN"));
        assert_eq!(action_chain("3"), Some("XRAYLITE_GAM"));
        assert_eq!(action_chain("4"), None);
    }
}
