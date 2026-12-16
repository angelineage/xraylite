use crate::config::UpstreamConfig;
use crate::dns::{self, QueryInfo};
use crate::doh::{build_tls_config, next_id, DohClient};
use std::net::{IpAddr, Ipv6Addr, SocketAddr};
use std::str::FromStr;
use std::sync::Arc;
use std::time::Duration;
use tokio::io::{AsyncReadExt, AsyncWriteExt};
use tokio::net::{TcpStream, UdpSocket};

pub enum Upstream {
    Plain(PlainUpstream),
    Doh(DohClient),
}

impl Upstream {
    pub async fn query(&self, q: &QueryInfo, timeout: Duration) -> Result<Vec<u8>, String> {
        match self {
            Upstream::Plain(p) => p.query(q, timeout).await,
            Upstream::Doh(d) => d.query(q, true).await,
        }
    }

    pub fn describe(&self) -> String {
        match self {
            Upstream::Plain(p) => p.describe(),
            Upstream::Doh(d) => d.describe(),
        }
    }
}

pub struct PlainUpstream {
    pub addr: SocketAddr,
    pub tcp: bool,
}

impl PlainUpstream {
    pub fn describe(&self) -> String {
        format!("{}://{}", if self.tcp { "tcp" } else { "udp" }, self.addr)
    }

    pub async fn query(&self, q: &QueryInfo, timeout: Duration) -> Result<Vec<u8>, String> {
        let qid = next_id();
        let query = dns::build_upstream_query(qid, q, None, false);
        if self.tcp {
            tokio::time::timeout(timeout, self.query_tcp(&query, qid))
                .await
                .map_err(|_| format!("{} timeout", self.describe()))?
        } else {
            let resp = tokio::time::timeout(timeout, self.query_udp(&query, qid))
                .await
                .map_err(|_| format!("{} timeout", self.describe()))??;
            // truncated -> retry over TCP
            if resp.len() >= 3 && (resp[2] & 0x02) != 0 {
                tokio::time::timeout(timeout, self.query_tcp(&query, qid))
                    .await
                    .map_err(|_| format!("{} tcp retry timeout", self.describe()))?
            } else {
                Ok(resp)
            }
        }
    }

    async fn query_udp(&self, query: &[u8], qid: u16) -> Result<Vec<u8>, String> {
        let sock = UdpSocket::bind("0.0.0.0:0")
            .await
            .map_err(|e| format!("udp bind: {}", e))?;
        sock.connect(self.addr)
            .await
            .map_err(|e| format!("udp connect {}: {}", self.addr, e))?;
        sock.send(query)
            .await
            .map_err(|e| format!("udp send: {}", e))?;
        let mut buf = [0u8; 4096];
        let n = sock
            .recv(&mut buf)
            .await
            .map_err(|e| format!("udp recv: {}", e))?;
        if n < 12 || buf[0..2] != qid.to_be_bytes() {
            return Err("udp response id mismatch".to_string());
        }
        Ok(buf[..n].to_vec())
    }

    async fn query_tcp(&self, query: &[u8], qid: u16) -> Result<Vec<u8>, String> {
        let mut stream = TcpStream::connect(self.addr)
            .await
            .map_err(|e| format!("tcp connect {}: {}", self.addr, e))?;
        let _ = stream.set_nodelay(true);
        let mut frame = Vec::with_capacity(2 + query.len());
        frame.extend_from_slice(&(query.len() as u16).to_be_bytes());
        frame.extend_from_slice(query);
        stream
            .write_all(&frame)
            .await
            .map_err(|e| format!("tcp write: {}", e))?;
        stream
            .flush()
            .await
            .map_err(|e| format!("tcp flush: {}", e))?;
        let mut lenb = [0u8; 2];
        stream
            .read_exact(&mut lenb)
            .await
            .map_err(|e| format!("tcp read len: {}", e))?;
        let len = u16::from_be_bytes(lenb) as usize;
        if len < 12 || len > 65535 {
            return Err("tcp bad response length".to_string());
        }
        let mut buf = vec![0u8; len];
        stream
            .read_exact(&mut buf)
            .await
            .map_err(|e| format!("tcp read body: {}", e))?;
        if buf[0..2] != qid.to_be_bytes() {
            return Err("tcp response id mismatch".to_string());
        }
        Ok(buf)
    }
}

fn parse_plain(url: &str, default_tcp: bool) -> Result<PlainUpstream, String> {
    let (tcp, rest) = if let Some(r) = url.strip_prefix("udp://") {
        (false, r)
    } else if let Some(r) = url.strip_prefix("tcp://") {
        (true, r)
    } else {
        (default_tcp, url)
    };
    let rest = rest.trim().trim_end_matches('/');
    let addr = if let Some(r) = rest.strip_prefix('[') {
        let (host, after) = r
            .split_once(']')
            .ok_or_else(|| format!("invalid IPv6 upstream address: {}", url))?;
        let ip = Ipv6Addr::from_str(host).map_err(|_| format!("invalid IPv6: {}", host))?;
        let port = after
            .strip_prefix(':')
            .and_then(|p| p.parse::<u16>().ok())
            .unwrap_or(53);
        SocketAddr::new(IpAddr::V6(ip), port)
    } else if let Some((host, p)) = rest.rsplit_once(':') {
        if let Ok(port) = p.parse::<u16>() {
            let ip = IpAddr::from_str(host).map_err(|_| format!("upstream must use IP: {}", url))?;
            SocketAddr::new(ip, port)
        } else {
            let ip = IpAddr::from_str(rest).map_err(|_| format!("upstream must use IP: {}", url))?;
            SocketAddr::new(ip, 53)
        }
    } else {
        let ip = IpAddr::from_str(rest).map_err(|_| format!("upstream must use IP: {}", url))?;
        SocketAddr::new(ip, 53)
    };
    Ok(PlainUpstream { addr, tcp })
}

pub fn build_upstream(
    cfg: &UpstreamConfig,
    timeout: Duration,
    bootstrap_dns: &[String],
    tls: &Arc<rustls::ClientConfig>,
) -> Result<Upstream, String> {
    let url = cfg.url.trim();
    if url.starts_with("https://") {
        let d = DohClient::new(cfg, timeout, bootstrap_dns, tls.clone())?;
        Ok(Upstream::Doh(d))
    } else if url.starts_with("udp://") || url.starts_with("tcp://") {
        Ok(Upstream::Plain(parse_plain(url, false)?))
    } else if url.starts_with("http://") {
        Err(format!("plain http DoH is not supported: {}", url))
    } else {
        Ok(Upstream::Plain(parse_plain(url, false)?))
    }
}

pub fn response_usable(resp: &[u8]) -> bool {
    match dns::analyze_response(resp) {
        Some(info) => info.rcode == dns::RCODE_NOERROR || info.rcode == dns::RCODE_NXDOMAIN,
        None => false,
    }
}

pub async fn query_group(
    upstreams: &[Arc<Upstream>],
    q: &QueryInfo,
    timeout: Duration,
    repeat: u32,
) -> Result<Vec<u8>, String> {
    if upstreams.is_empty() {
        return Err("no upstream configured".to_string());
    }
    let mut last_err = String::new();
    for up in upstreams {
        let attempts = repeat.max(1);
        for _ in 0..attempts {
            match tokio::time::timeout(timeout + Duration::from_millis(500), up.query(q, timeout))
                .await
            {
                Ok(Ok(resp)) => {
                    if response_usable(&resp) {
                        return Ok(resp);
                    }
                    let rcode = dns::analyze_response(&resp).map(|i| i.rcode).unwrap_or(0xff);
                    last_err = format!("{} returned rcode {}", up.describe(), rcode);
                }
                Ok(Err(e)) => last_err = e,
                Err(_) => last_err = format!("{} timeout", up.describe()),
            }
        }
    }
    Err(last_err)
}

pub fn make_tls_config() -> Arc<rustls::ClientConfig> {
    build_tls_config()
}
