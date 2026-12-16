use std::collections::HashSet;
use std::fs;
use std::net::{IpAddr, Ipv4Addr};
use std::str::FromStr;

pub fn suffix_match(set: &HashSet<String>, domain: &str) -> bool {
    if set.is_empty() {
        return false;
    }
    let mut d = domain;
    loop {
        if set.contains(d) {
            return true;
        }
        match d.find('.') {
            Some(i) => {
                d = &d[i + 1..];
                if d.is_empty() {
                    return false;
                }
            }
            None => return false,
        }
    }
}

pub fn normalize_domain(s: &str) -> String {
    let s = s.trim().trim_end_matches('.').to_ascii_lowercase();
    s.trim_start_matches('.').trim_start_matches("*.").to_string()
}

pub fn load_domain_file(path: &str) -> Result<HashSet<String>, String> {
    let raw = fs::read_to_string(path).map_err(|e| format!("read domain list {}: {}", path, e))?;
    let mut set = HashSet::new();
    for line in raw.lines() {
        let line = line.trim().trim_start_matches('\u{feff}');
        if line.is_empty() || line.starts_with('#') || line.starts_with('!') {
            continue;
        }
        // Keep only the first token (some lists carry comments after whitespace)
        let token = line.split_whitespace().next().unwrap_or("");
        if token.is_empty() {
            continue;
        }
        let d = normalize_domain(token);
        if !d.is_empty() {
            set.insert(d);
        }
    }
    Ok(set)
}

#[derive(Debug, Default, Clone)]
pub struct ChnRoute {
    ranges: Vec<(u32, u32)>,
}

impl ChnRoute {
    pub fn load(path: &str) -> Result<Self, String> {
        let raw = fs::read_to_string(path).map_err(|e| format!("read chnroute {}: {}", path, e))?;
        let mut ranges = Vec::new();
        for line in raw.lines() {
            let tok = line.trim().split_whitespace().next().unwrap_or("");
            if tok.is_empty() || tok.starts_with('#') {
                continue;
            }
            if let Some((s, e)) = parse_cidr_v4(tok) {
                ranges.push((s, e));
            }
        }
        ranges.sort_unstable();
        let mut merged: Vec<(u32, u32)> = Vec::with_capacity(ranges.len());
        for (s, e) in ranges {
            if let Some(last) = merged.last_mut() {
                if s <= last.1.saturating_add(1) {
                    if e > last.1 {
                        last.1 = e;
                    }
                    continue;
                }
            }
            merged.push((s, e));
        }
        Ok(ChnRoute { ranges: merged })
    }

    pub fn len(&self) -> usize {
        self.ranges.len()
    }

    pub fn is_empty(&self) -> bool {
        self.ranges.is_empty()
    }

    pub fn contains(&self, ip: IpAddr) -> bool {
        match ip {
            IpAddr::V4(v4) => self.contains_v4(v4),
            IpAddr::V6(_) => false,
        }
    }

    pub fn contains_v4(&self, ip: Ipv4Addr) -> bool {
        let n = u32::from(ip);
        let idx = self.ranges.partition_point(|r| r.0 <= n);
        if idx == 0 {
            return false;
        }
        n <= self.ranges[idx - 1].1
    }
}

fn parse_cidr_v4(tok: &str) -> Option<(u32, u32)> {
    let (ip_s, prefix) = match tok.split_once('/') {
        Some((a, b)) => (a, b.parse::<u32>().ok()?),
        None => (tok, 32),
    };
    if prefix > 32 {
        return None;
    }
    let ip = Ipv4Addr::from_str(ip_s).ok()?;
    let n = u32::from(ip);
    let mask = if prefix == 0 {
        0u32
    } else {
        u32::MAX << (32 - prefix)
    };
    let start = n & mask;
    let end = start | (!mask);
    Some((start, end))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn domain_suffix_matching() {
        let mut s = HashSet::new();
        s.insert("example.com".to_string());
        s.insert("cdn.test".to_string());
        assert!(suffix_match(&s, "example.com"));
        assert!(suffix_match(&s, "a.b.example.com"));
        assert!(!suffix_match(&s, "notexample.com"));
        assert!(!suffix_match(&s, "example.com.cn"));
    }

    #[test]
    fn chnroute_ranges() {
        let r = ChnRoute {
            ranges: vec![
                (u32::from(Ipv4Addr::new(1, 0, 1, 0)), u32::from(Ipv4Addr::new(1, 0, 3, 255))),
                (u32::from(Ipv4Addr::new(116, 62, 0, 0)), u32::from(Ipv4Addr::new(116, 62, 127, 255))),
            ],
        };
        assert!(r.contains(IpAddr::V4(Ipv4Addr::new(1, 0, 2, 5))));
        assert!(!r.contains(IpAddr::V4(Ipv4Addr::new(1, 0, 4, 0))));
        assert!(r.contains(IpAddr::V4(Ipv4Addr::new(116, 62, 127, 255))));
        assert!(!r.contains(IpAddr::V4(Ipv4Addr::new(116, 63, 0, 0))));
    }
}
