use std::net::{IpAddr, Ipv4Addr, Ipv6Addr};
use std::str::FromStr;

pub const QTYPE_A: u16 = 1;
pub const QTYPE_CNAME: u16 = 5;
pub const QTYPE_AAAA: u16 = 28;
pub const QTYPE_OPT: u16 = 41;
pub const RCODE_NOERROR: u8 = 0;
pub const RCODE_FORMERR: u8 = 1;
pub const RCODE_SERVFAIL: u8 = 2;
pub const RCODE_NXDOMAIN: u8 = 3;
pub const RCODE_NOTIMP: u8 = 4;

#[derive(Debug, Clone)]
pub struct QueryInfo {
    pub id: u16,
    pub flags: u16,
    /// lowercase domain name without trailing dot
    pub qname: String,
    pub qname_wire: Vec<u8>,
    pub qtype: u16,
    pub qclass: u16,
    pub question_end: usize,
}

#[derive(Debug, Clone)]
pub struct EcsSubnet {
    pub family: u16,
    pub prefix: u8,
    pub addr: Vec<u8>,
}

impl EcsSubnet {
    /// Parse "ip/prefix" (IPv4 or IPv6).
    pub fn parse(s: &str) -> Option<Self> {
        let s = s.trim();
        let (ip_s, prefix_s) = s.split_once('/')?;
        let prefix: u8 = prefix_s.trim().parse().ok()?;
        let ip = IpAddr::from_str(ip_s.trim()).ok()?;
        let (family, mut bytes, max_bits) = match ip {
            IpAddr::V4(v4) => (1u16, v4.octets().to_vec(), 32u8),
            IpAddr::V6(v6) => (2u16, v6.octets().to_vec(), 128u8),
        };
        if prefix > max_bits {
            return None;
        }
        let nbytes = ((prefix as usize) + 7) / 8;
        bytes.truncate(nbytes);
        if prefix % 8 != 0 && !bytes.is_empty() {
            let mask = 0xFFu8 << (8 - (prefix % 8));
            if let Some(last) = bytes.last_mut() {
                *last &= mask;
            }
        }
        Some(EcsSubnet {
            family,
            prefix,
            addr: bytes,
        })
    }

    fn option_bytes(&self) -> Vec<u8> {
        let mut opt = Vec::with_capacity(4 + self.addr.len());
        opt.extend_from_slice(&8u16.to_be_bytes()); // EDNS option code: ECS
        opt.extend_from_slice(&((4 + self.addr.len()) as u16).to_be_bytes());
        opt.extend_from_slice(&self.family.to_be_bytes());
        opt.push(self.prefix);
        opt.push(0); // scope prefix
        opt.extend_from_slice(&self.addr);
        opt
    }
}

pub fn skip_name(buf: &[u8], mut pos: usize) -> Option<usize> {
    let mut hops = 0usize;
    while pos < buf.len() {
        let len = buf[pos];
        if len == 0 {
            return Some(pos + 1);
        }
        if len & 0xC0 == 0xC0 {
            return if pos + 2 <= buf.len() { Some(pos + 2) } else { None };
        }
        if len & 0xC0 != 0 {
            return None;
        }
        pos += 1 + len as usize;
        hops += 1;
        if hops > 128 || pos > buf.len() {
            return None;
        }
    }
    None
}

fn parse_qname(buf: &[u8]) -> Option<(String, usize)> {
    let mut pos = 12usize;
    let mut labels: Vec<String> = Vec::new();
    let mut total = 0usize;
    loop {
        if pos >= buf.len() {
            return None;
        }
        let len = buf[pos] as usize;
        if len == 0 {
            pos += 1;
            break;
        }
        if len & 0xC0 != 0 {
            return None;
        }
        pos += 1;
        if pos + len > buf.len() {
            return None;
        }
        total += len + 1;
        if total > 255 {
            return None;
        }
        let label = String::from_utf8_lossy(&buf[pos..pos + len]).to_ascii_lowercase();
        labels.push(label);
        pos += len;
    }
    Some((labels.join("."), pos))
}

pub fn parse_query(buf: &[u8]) -> Option<QueryInfo> {
    if buf.len() < 12 {
        return None;
    }
    let id = u16::from_be_bytes([buf[0], buf[1]]);
    let flags = u16::from_be_bytes([buf[2], buf[3]]);
    let qd = u16::from_be_bytes([buf[4], buf[5]]);
    if qd < 1 {
        return None;
    }
    let (qname, name_end) = parse_qname(buf)?;
    if name_end + 4 > buf.len() {
        return None;
    }
    let qtype = u16::from_be_bytes([buf[name_end], buf[name_end + 1]]);
    let qclass = u16::from_be_bytes([buf[name_end + 2], buf[name_end + 3]]);
    Some(QueryInfo {
        id,
        flags,
        qname,
        qname_wire: buf[12..name_end].to_vec(),
        qtype,
        qclass,
        question_end: name_end + 4,
    })
}

pub fn build_upstream_query(
    id: u16,
    q: &QueryInfo,
    ecs: Option<&EcsSubnet>,
    add_edns: bool,
) -> Vec<u8> {
    let mut v = Vec::with_capacity(64);
    v.extend_from_slice(&id.to_be_bytes());
    v.extend_from_slice(&0x0100u16.to_be_bytes()); // RD=1
    v.extend_from_slice(&1u16.to_be_bytes()); // QDCOUNT
    v.extend_from_slice(&0u16.to_be_bytes()); // ANCOUNT
    v.extend_from_slice(&0u16.to_be_bytes()); // NSCOUNT
    v.extend_from_slice(&if add_edns { 1u16 } else { 0u16 }.to_be_bytes());
    v.extend_from_slice(&q.qname_wire);
    v.extend_from_slice(&q.qtype.to_be_bytes());
    v.extend_from_slice(&q.qclass.to_be_bytes());
    if add_edns {
        v.push(0); // root name
        v.extend_from_slice(&QTYPE_OPT.to_be_bytes());
        v.extend_from_slice(&1232u16.to_be_bytes()); // UDP payload size
        v.extend_from_slice(&0u32.to_be_bytes()); // extended rcode / flags
        let opt = ecs.map(|e| e.option_bytes()).unwrap_or_default();
        v.extend_from_slice(&(opt.len() as u16).to_be_bytes());
        v.extend_from_slice(&opt);
    }
    v
}

#[derive(Debug, Clone)]
pub struct RespInfo {
    pub rcode: u8,
    pub tc: bool,
    pub ips: Vec<IpAddr>,
    /// minimum TTL among non-OPT records (0 if none)
    pub min_ttl: u32,
}

/// Parse a DNS response and extract answer IPs and minimum TTL.
/// Returns None if the buffer is not a well-formed response.
pub fn analyze_response(buf: &[u8]) -> Option<RespInfo> {
    if buf.len() < 12 {
        return None;
    }
    let flags = u16::from_be_bytes([buf[2], buf[3]]);
    if flags & 0x8000 == 0 {
        return None;
    }
    let rcode = (flags & 0x000F) as u8;
    let tc = flags & 0x0200 != 0;
    let qd = u16::from_be_bytes([buf[4], buf[5]]) as usize;
    let an = u16::from_be_bytes([buf[6], buf[7]]) as usize;
    let ns = u16::from_be_bytes([buf[8], buf[9]]) as usize;
    let ar = u16::from_be_bytes([buf[10], buf[11]]) as usize;

    let mut pos = 12usize;
    for _ in 0..qd {
        pos = skip_name(buf, pos)?;
        if pos + 4 > buf.len() {
            return None;
        }
        pos += 4;
    }
    let mut ips: Vec<IpAddr> = Vec::new();
    let mut min_ttl = u32::MAX;
    let mut saw_rr = false;
    let total = an + ns + ar;
    for idx in 0..total {
        let (next, rtype, class, ttl, rdata_start, rdata_len) = read_rr(buf, pos)?;
        if rtype != QTYPE_OPT {
            saw_rr = true;
            if idx < an && class == 1 {
                let rdata = &buf[rdata_start..rdata_start + rdata_len];
                if rtype == QTYPE_A && rdata_len == 4 {
                    ips.push(IpAddr::V4(Ipv4Addr::new(rdata[0], rdata[1], rdata[2], rdata[3])));
                } else if rtype == QTYPE_AAAA && rdata_len == 16 {
                    let mut o = [0u8; 16];
                    o.copy_from_slice(rdata);
                    ips.push(IpAddr::V6(Ipv6Addr::from(o)));
                }
            }
            if idx < an {
                min_ttl = min_ttl.min(ttl);
            }
        }
        if next > buf.len() {
            return None;
        }
        pos = next;
    }
    Some(RespInfo {
        rcode,
        tc,
        ips,
        min_ttl: if saw_rr && min_ttl != u32::MAX { min_ttl } else { 0 },
    })
}

fn read_rr(buf: &[u8], mut pos: usize) -> Option<(usize, u16, u16, u32, usize, usize)> {
    pos = skip_name(buf, pos)?;
    if pos + 10 > buf.len() {
        return None;
    }
    let rtype = u16::from_be_bytes([buf[pos], buf[pos + 1]]);
    let class = u16::from_be_bytes([buf[pos + 2], buf[pos + 3]]);
    let ttl = u32::from_be_bytes([buf[pos + 4], buf[pos + 5], buf[pos + 6], buf[pos + 7]]);
    let rdlen = u16::from_be_bytes([buf[pos + 8], buf[pos + 9]]) as usize;
    let rdata_start = pos + 10;
    let next = rdata_start.checked_add(rdlen)?;
    if next > buf.len() {
        return None;
    }
    Some((next, rtype, class, ttl, rdata_start, rdlen))
}

/// Rewrite TTLs of all non-OPT records: subtract `elapsed` seconds (or set to 1 when `stale`).
pub fn rewrite_ttls(buf: &mut [u8], elapsed: u32, stale: bool) {
    let qd = match buf.get(4..6) {
        Some(b) => u16::from_be_bytes([b[0], b[1]]) as usize,
        None => return,
    };
    let an = match buf.get(6..8) {
        Some(b) => u16::from_be_bytes([b[0], b[1]]) as usize,
        None => return,
    };
    let ns = match buf.get(8..10) {
        Some(b) => u16::from_be_bytes([b[0], b[1]]) as usize,
        None => return,
    };
    let ar = match buf.get(10..12) {
        Some(b) => u16::from_be_bytes([b[0], b[1]]) as usize,
        None => return,
    };
    let mut pos = 12usize;
    for _ in 0..qd {
        pos = match skip_name(buf, pos) {
            Some(p) => p,
            None => return,
        };
        pos += 4;
        if pos > buf.len() {
            return;
        }
    }
    for _ in 0..(an + ns + ar) {
        let name_end = match skip_name(buf, pos) {
            Some(p) => p,
            None => return,
        };
        if name_end + 10 > buf.len() {
            return;
        }
        let rtype = u16::from_be_bytes([buf[name_end], buf[name_end + 1]]);
        let ttl_off = name_end + 4;
        let rdlen = u16::from_be_bytes([buf[name_end + 8], buf[name_end + 9]]) as usize;
        let next = match name_end.checked_add(10).and_then(|v| v.checked_add(rdlen)) {
            Some(v) if v <= buf.len() => v,
            _ => return,
        };
        if rtype != QTYPE_OPT {
            let ttl = u32::from_be_bytes([
                buf[ttl_off],
                buf[ttl_off + 1],
                buf[ttl_off + 2],
                buf[ttl_off + 3],
            ]);
            let new_ttl = if stale { 1 } else { ttl.saturating_sub(elapsed) };
            buf[ttl_off..ttl_off + 4].copy_from_slice(&new_ttl.to_be_bytes());
        }
        pos = next;
    }
}

pub fn set_id(buf: &mut [u8], id: u16) {
    if buf.len() >= 2 {
        buf[0..2].copy_from_slice(&id.to_be_bytes());
    }
}

/// Build an empty response (NOERROR for filtered AAAA, or an error rcode) mirroring the query.
pub fn build_response(query: &[u8], rcode: u8) -> Vec<u8> {
    if query.len() < 12 {
        return Vec::new();
    }
    let qflags = u16::from_be_bytes([query[2], query[3]]);
    let mut out = Vec::with_capacity(64);
    out.extend_from_slice(&query[0..2]); // id
    let rf: u16 = 0x8000 | 0x0080 | (qflags & 0x7900) | ((rcode & 0x0F) as u16);
    out.extend_from_slice(&rf.to_be_bytes());
    if let Some(q) = parse_query(query) {
        out.extend_from_slice(&1u16.to_be_bytes()); // QDCOUNT
        out.extend_from_slice(&0u16.to_be_bytes()); // ANCOUNT
        out.extend_from_slice(&0u16.to_be_bytes()); // NSCOUNT
        out.extend_from_slice(&0u16.to_be_bytes()); // ARCOUNT
        out.extend_from_slice(&query[12..q.question_end]);
    } else {
        out.extend_from_slice(&0u16.to_be_bytes());
        out.extend_from_slice(&0u16.to_be_bytes());
        out.extend_from_slice(&0u16.to_be_bytes());
        out.extend_from_slice(&0u16.to_be_bytes());
    }
    out
}

pub fn encode_name(name: &str) -> Vec<u8> {
    let trimmed = name.trim().trim_end_matches('.');
    let mut out = Vec::new();
    if trimmed.is_empty() {
        out.push(0);
        return out;
    }
    for label in trimmed.split('.') {
        if label.is_empty() {
            continue;
        }
        let bytes = label.as_bytes();
        let l = bytes.len().min(63);
        out.push(l as u8);
        out.extend_from_slice(&bytes[..l]);
    }
    out.push(0);
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    fn sample_query(name: &str, qtype: u16) -> Vec<u8> {
        let mut v = vec![0x12, 0x34, 0x01, 0x00, 0x00, 0x01, 0, 0, 0, 0, 0, 0];
        v.extend_from_slice(&encode_name(name));
        v.extend_from_slice(&qtype.to_be_bytes());
        v.extend_from_slice(&1u16.to_be_bytes());
        v
    }

    #[test]
    fn query_roundtrip() {
        let raw = sample_query("WWW.Google.COM", 1);
        let q = parse_query(&raw).unwrap();
        assert_eq!(q.qname, "www.google.com");
        assert_eq!(q.qtype, 1);
        assert_eq!(q.qclass, 1);
        let up = build_upstream_query(0xABCD, &q, None, false);
        let q2 = parse_query(&up).unwrap();
        assert_eq!(q2.id, 0xABCD);
        assert_eq!(q2.qname, "www.google.com");
    }

    #[test]
    fn ecs_option_encoding() {
        let e = EcsSubnet::parse("104.17.249.203/16").unwrap();
        assert_eq!(e.family, 1);
        assert_eq!(e.prefix, 16);
        assert_eq!(e.addr, vec![104, 17]);
        let opt = e.option_bytes();
        assert_eq!(&opt[0..2], &8u16.to_be_bytes());
        assert_eq!(opt.len(), 4 + 2 + 4);
        let raw = sample_query("dns.google", 1);
        let q = parse_query(&raw).unwrap();
        let up = build_upstream_query(1, &q, Some(&e), true);
        // ARCOUNT = 1
        assert_eq!(u16::from_be_bytes([up[10], up[11]]), 1);
        assert!(up.windows(2).any(|w| w == [104, 17]));
    }

    #[test]
    fn response_analysis_and_ttl() {
        // response: header + question + one A record (93.184.216.34, ttl 300)
        let mut r = vec![0x00, 0x01, 0x81, 0x80, 0x00, 0x01, 0x00, 0x01, 0x00, 0x00, 0x00, 0x00];
        r.extend_from_slice(&encode_name("example.com"));
        r.extend_from_slice(&1u16.to_be_bytes());
        r.extend_from_slice(&1u16.to_be_bytes());
        r.extend_from_slice(&[0xC0, 0x0C]); // pointer to question name
        r.extend_from_slice(&1u16.to_be_bytes()); // A
        r.extend_from_slice(&1u16.to_be_bytes()); // IN
        r.extend_from_slice(&300u32.to_be_bytes());
        r.extend_from_slice(&4u16.to_be_bytes());
        r.extend_from_slice(&[93, 184, 216, 34]);
        let info = analyze_response(&r).unwrap();
        assert_eq!(info.rcode, 0);
        assert_eq!(info.min_ttl, 300);
        assert_eq!(info.ips, vec![IpAddr::V4(Ipv4Addr::new(93, 184, 216, 34))]);
        let mut r2 = r.clone();
        rewrite_ttls(&mut r2, 100, false);
        let info2 = analyze_response(&r2).unwrap();
        assert_eq!(info2.min_ttl, 200);
        rewrite_ttls(&mut r2, 0, true);
        assert_eq!(analyze_response(&r2).unwrap().min_ttl, 1);
    }

    #[test]
    fn empty_response_keeps_question() {
        let raw = sample_query("www.baidu.com", 28);
        let resp = build_response(&raw, 0);
        let q = parse_query(&resp).unwrap();
        assert_eq!(q.qname, "www.baidu.com");
        assert_eq!(u16::from_be_bytes([resp[6], resp[7]]), 0);
        assert_eq!(resp[2] & 0x80, 0x80);
    }
}
