use crate::config::UpstreamConfig;
use crate::dns::{self, EcsSubnet, QueryInfo};
use std::net::{IpAddr, Ipv4Addr, Ipv6Addr, SocketAddr};
use std::str::FromStr;
use std::sync::atomic::{AtomicU32, Ordering};
use std::sync::{Arc, Mutex as StdMutex};
use std::time::{Duration, Instant, SystemTime, UNIX_EPOCH};
use tokio::io::{AsyncBufReadExt, AsyncRead, AsyncReadExt, AsyncWrite, AsyncWriteExt, BufReader};
use tokio::net::TcpStream;
use tokio::sync::Mutex as AsyncMutex;
use tokio_rustls::TlsConnector;

pub trait IoStream: AsyncRead + AsyncWrite + Unpin + Send {}
impl<T: AsyncRead + AsyncWrite + Unpin + Send> IoStream for T {}

static ID_COUNTER: AtomicU32 = AtomicU32::new(0x1357);

pub fn next_id() -> u16 {
    let nanos = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|d| d.subsec_nanos())
        .unwrap_or(0);
    let c = ID_COUNTER.fetch_add(1, Ordering::Relaxed);
    let v = (nanos ^ c.wrapping_mul(0x9E37_79B9)) as u16;
    if v == 0 {
        0x4242
    } else {
        v
    }
}

#[derive(Debug, Clone)]
struct DohUrl {
    host: String,
    port: u16,
    path_and_query: String,
    host_header: String,
    sni: String,
    is_json: bool,
}

fn parse_authority(authority: &str) -> Result<(String, u16), String> {
    if authority.is_empty() {
        return Err("empty host in DoH URL".to_string());
    }
    if let Some(rest) = authority.strip_prefix('[') {
        let (host, after) = rest
            .split_once(']')
            .ok_or_else(|| format!("invalid IPv6 host in URL: {}", authority))?;
        let port = match after.strip_prefix(':') {
            Some(p) => p.parse::<u16>().map_err(|_| format!("invalid port: {}", p))?,
            None => 443,
        };
        return Ok((host.to_string(), port));
    }
    if let Some((host, p)) = authority.rsplit_once(':') {
        if let Ok(port) = p.parse::<u16>() {
            return Ok((host.to_string(), port));
        }
    }
    Ok((authority.to_string(), 443))
}

fn parse_https(url: &str, host_override: Option<&str>) -> Result<DohUrl, String> {
    let rest = url
        .strip_prefix("https://")
        .ok_or_else(|| format!("DoH URL must start with https:// : {}", url))?;
    let (authority, path) = match rest.find('/') {
        Some(i) => (&rest[..i], &rest[i..]),
        None => (rest, "/"),
    };
    let (host, port) = parse_authority(authority)?;
    let path_and_query = if path.is_empty() { "/".to_string() } else { path.to_string() };
    let host_header = if port == 443 {
        host.clone()
    } else {
        format!("{}:{}", host, port)
    };
    let sni = host_override
        .filter(|s| !s.is_empty())
        .map(|s| s.to_string())
        .unwrap_or_else(|| host.clone());
    let path_only = path_and_query.split('?').next().unwrap_or("");
    let is_json = path_and_query.contains("dns-json")
        || path_only.ends_with("/resolve")
        || path_and_query.contains("/resolve?");
    Ok(DohUrl {
        host,
        port,
        path_and_query,
        host_header,
        sni,
        is_json,
    })
}

fn parse_proxy(s: &str) -> Result<SocketAddr, String> {
    let rest = s
        .strip_prefix("socks5h://")
        .or_else(|| s.strip_prefix("socks5://"))
        .ok_or_else(|| format!("unsupported proxy (expect socks5h://ip:port): {}", s))?;
    let rest = rest.trim_end_matches('/');
    rest.parse::<SocketAddr>()
        .map_err(|_| format!("invalid proxy address (need IP:port): {}", s))
}

struct HttpConn {
    reader: BufReader<Box<dyn IoStream>>,
}

impl HttpConn {
    async fn read_line_limited(&mut self, out: &mut Vec<u8>, limit: usize) -> Result<(), String> {
        let mut line = Vec::new();
        let n = self
            .reader
            .read_until(b'\n', &mut line)
            .await
            .map_err(|e| format!("read: {}", e))?;
        if n == 0 {
            return Err("eof".to_string());
        }
        if out.len() + line.len() > limit {
            return Err("http header too large".to_string());
        }
        out.extend_from_slice(&line);
        Ok(())
    }

    async fn read_chunked(&mut self) -> Result<Vec<u8>, String> {
        let mut body = Vec::new();
        loop {
            let mut line = Vec::new();
            let n = self
                .reader
                .read_until(b'\n', &mut line)
                .await
                .map_err(|e| format!("chunk line: {}", e))?;
            if n == 0 {
                return Err("eof in chunked".to_string());
            }
            let s = String::from_utf8_lossy(&line);
            let size_hex = s.trim().split(';').next().unwrap_or("").trim();
            let size = usize::from_str_radix(size_hex, 16)
                .map_err(|_| format!("bad chunk size: {}", s.trim()))?;
            if size == 0 {
                // trailers until empty line
                loop {
                    let mut t = Vec::new();
                    let tn = self
                        .reader
                        .read_until(b'\n', &mut t)
                        .await
                        .map_err(|e| format!("trailer: {}", e))?;
                    if tn == 0 || t == b"\r\n" || t == b"\n" {
                        break;
                    }
                    if body.len() > 1_000_000 {
                        return Err("body too large".to_string());
                    }
                }
                break;
            }
            if body.len() + size > 1_000_000 {
                return Err("body too large".to_string());
            }
            let start = body.len();
            body.resize(start + size, 0);
            self.reader
                .read_exact(&mut body[start..])
                .await
                .map_err(|e| format!("chunk body: {}", e))?;
            let mut crlf = [0u8; 2];
            self.reader
                .read_exact(&mut crlf)
                .await
                .map_err(|e| format!("chunk crlf: {}", e))?;
        }
        Ok(body)
    }

    async fn roundtrip(&mut self, req: &[u8]) -> Result<(u16, Vec<u8>, bool), String> {
        self.reader
            .get_mut()
            .write_all(req)
            .await
            .map_err(|e| format!("write: {}", e))?;
        self.reader
            .get_mut()
            .flush()
            .await
            .map_err(|e| format!("flush: {}", e))?;

        let mut header_raw = Vec::new();
        // status line
        let mut first = Vec::new();
        let n = self
            .reader
            .read_until(b'\n', &mut first)
            .await
            .map_err(|e| format!("status line: {}", e))?;
        if n == 0 {
            return Err("eof on status".to_string());
        }
        header_raw.extend_from_slice(&first);
        let first_s = String::from_utf8_lossy(&first);
        let mut parts = first_s.trim().split_whitespace();
        let version = parts.next().unwrap_or("");
        let status: u16 = parts
            .next()
            .and_then(|s| s.parse().ok())
            .ok_or_else(|| format!("bad http status: {}", first_s.trim()))?;
        if !version.starts_with("HTTP/1.") {
            return Err(format!("bad http version: {}", version));
        }
        let mut content_length: Option<usize> = None;
        let mut chunked = false;
        let mut conn_close = false;
        loop {
            let mut line = Vec::new();
            let start_len = header_raw.len();
            self.reader
                .read_until(b'\n', &mut line)
                .await
                .map_err(|e| format!("header line: {}", e))?;
            if line.is_empty() || line == b"\r\n" || line == b"\n" {
                break;
            }
            header_raw.extend_from_slice(&line);
            if header_raw.len() > 32768 {
                return Err("http header too large".to_string());
            }
            let _ = start_len;
            let s = String::from_utf8_lossy(&line);
            if let Some((k, v)) = s.split_once(':') {
                let k = k.trim().to_ascii_lowercase();
                let v = v.trim().to_ascii_lowercase();
                match k.as_str() {
                    "content-length" => content_length = v.parse::<usize>().ok(),
                    "transfer-encoding" if v.contains("chunked") => chunked = true,
                    "connection" if v.contains("close") => conn_close = true,
                    _ => {}
                }
            }
        }
        let body = if chunked {
            self.read_chunked().await?
        } else if let Some(len) = content_length {
            if len > 1_000_000 {
                return Err("body too large".to_string());
            }
            let mut b = vec![0u8; len];
            self.reader
                .read_exact(&mut b)
                .await
                .map_err(|e| format!("body: {}", e))?;
            b
        } else {
            let mut b = Vec::new();
            (&mut self.reader)
                .take(1_000_000)
                .read_to_end(&mut b)
                .await
                .map_err(|e| format!("body to end: {}", e))?;
            b
        };
        let keepalive = !conn_close && (chunked || content_length.is_some());
        Ok((status, body, keepalive))
    }
}

pub struct DohClient {
    url: DohUrl,
    proxy: Option<SocketAddr>,
    ecs: Option<EcsSubnet>,
    ecs_raw: Option<String>,
    timeout: Duration,
    tls: Arc<rustls::ClientConfig>,
    server_name: rustls::pki_types::ServerName<'static>,
    bootstrap: Vec<SocketAddr>,
    resolved: StdMutex<Option<(IpAddr, Instant)>>,
    pool: AsyncMutex<Vec<HttpConn>>,
}

impl DohClient {
    pub fn new(
        cfg: &UpstreamConfig,
        timeout: Duration,
        bootstrap_dns: &[String],
        tls: Arc<rustls::ClientConfig>,
    ) -> Result<Self, String> {
        let url = parse_https(&cfg.url, cfg.host.as_deref())?;
        let proxy = match &cfg.proxy {
            Some(p) if !p.is_empty() => Some(parse_proxy(p)?),
            _ => None,
        };
        let ecs = match &cfg.ecs {
            Some(s) if !s.trim().is_empty() => Some(
                EcsSubnet::parse(s)
                    .ok_or_else(|| format!("invalid ecs subnet: {}", s))?,
            ),
            _ => None,
        };
        let server_name = if let Ok(ip) = IpAddr::from_str(&url.sni) {
            rustls::pki_types::ServerName::IpAddress(ip.into())
        } else {
            rustls::pki_types::ServerName::try_from(url.sni.clone())
                .map_err(|_| format!("invalid DoH server name: {}", url.sni))?
        };
        let mut bootstrap = Vec::new();
        for b in bootstrap_dns {
            let b = b.trim();
            if let Ok(sa) = b.parse::<SocketAddr>() {
                bootstrap.push(sa);
            } else if let Ok(ip) = IpAddr::from_str(b) {
                bootstrap.push(SocketAddr::new(ip, 53));
            }
        }
        Ok(DohClient {
            url,
            proxy,
            ecs_raw: cfg.ecs.clone(),
            ecs,
            timeout,
            tls,
            server_name,
            bootstrap,
            resolved: StdMutex::new(None),
            pool: AsyncMutex::new(Vec::new()),
        })
    }

    pub fn describe(&self) -> String {
        format!("https://{}:{}{}", self.url.host, self.url.port, self.url.path_and_query)
    }

    fn take_pooled(&self) -> Option<HttpConn> {
        let mut guard = self.pool.try_lock().ok()?;
        guard.pop()
    }

    fn put_pooled(&self, conn: HttpConn) {
        if let Ok(mut guard) = self.pool.try_lock() {
            if guard.len() < 4 {
                guard.push(conn);
            }
        }
    }

    async fn resolve_host_ip(&self) -> Result<IpAddr, String> {
        if let Ok(ip) = IpAddr::from_str(&self.url.host) {
            return Ok(ip);
        }
        {
            if let Ok(guard) = self.resolved.lock() {
                if let Some((ip, at)) = *guard {
                    if at.elapsed() < Duration::from_secs(300) {
                        return Ok(ip);
                    }
                }
            }
        }
        let host = self.url.host.clone();
        let mut q = Vec::new();
        let id = next_id();
        q.extend_from_slice(&id.to_be_bytes());
        q.extend_from_slice(&0x0100u16.to_be_bytes());
        q.extend_from_slice(&1u16.to_be_bytes());
        q.extend_from_slice(&0u16.to_be_bytes());
        q.extend_from_slice(&0u16.to_be_bytes());
        q.extend_from_slice(&0u16.to_be_bytes());
        q.extend_from_slice(&dns::encode_name(&host));
        q.extend_from_slice(&1u16.to_be_bytes());
        q.extend_from_slice(&1u16.to_be_bytes());

        for bs in &self.bootstrap {
            let sock = match tokio::net::UdpSocket::bind("0.0.0.0:0").await {
                Ok(s) => s,
                Err(_) => continue,
            };
            if sock.connect(bs).await.is_err() {
                continue;
            }
            if sock.send(&q).await.is_err() {
                continue;
            }
            let mut buf = [0u8; 4096];
            match tokio::time::timeout(Duration::from_secs(2), sock.recv(&mut buf)).await {
                Ok(Ok(n)) if n >= 12 => {
                    if buf[0..2] != id.to_be_bytes() {
                        continue;
                    }
                    if let Some(info) = dns::analyze_response(&buf[..n]) {
                        if let Some(ip) = info.ips.iter().find(|ip| ip.is_ipv4()) {
                            if let Ok(mut guard) = self.resolved.lock() {
                                *guard = Some((*ip, Instant::now()));
                            }
                            return Ok(*ip);
                        }
                    }
                }
                _ => continue,
            }
        }
        Err(format!("bootstrap resolve failed for {}", host))
    }

    async fn dial(&self) -> Result<HttpConn, String> {
        let tcp = if let Some(proxy) = self.proxy {
            let mut t = tokio::time::timeout(self.timeout, TcpStream::connect(proxy))
                .await
                .map_err(|_| "proxy connect timeout".to_string())?
                .map_err(|e| format!("proxy connect: {}", e))?;
            socks5_connect(&mut t, &self.url.host, self.url.port).await?;
            t
        } else {
            let ip = self.resolve_host_ip().await?;
            tokio::time::timeout(self.timeout, TcpStream::connect((ip, self.url.port)))
                .await
                .map_err(|_| "connect timeout".to_string())?
                .map_err(|e| format!("connect: {}", e))?
        };
        let _ = tcp.set_nodelay(true);
        let connector = TlsConnector::from(self.tls.clone());
        let tls = tokio::time::timeout(
            self.timeout,
            connector.connect(self.server_name.clone(), tcp),
        )
        .await
        .map_err(|_| "tls handshake timeout".to_string())?
        .map_err(|e| format!("tls handshake: {}", e))?;
        Ok(HttpConn {
            reader: BufReader::new(Box::new(tls) as Box<dyn IoStream>),
        })
    }

    pub async fn query(
        &self,
        q: &QueryInfo,
        query_flags_rd: bool,
    ) -> Result<Vec<u8>, String> {
        let _ = query_flags_rd;
        let qid = next_id();
        let wire_query = dns::build_upstream_query(qid, q, self.ecs.as_ref(), true);
        let req = if self.url.is_json {
            self.build_json_request(q, qid)?
        } else {
            self.build_wire_request(&wire_query)?
        };
        let mut last_err = String::new();
        for attempt in 0..2 {
            let mut conn = if attempt == 0 {
                match self.take_pooled() {
                    Some(c) => c,
                    None => match tokio::time::timeout(self.timeout, self.dial()).await {
                        Ok(Ok(c)) => c,
                        Ok(Err(e)) => {
                            last_err = e;
                            continue;
                        }
                        Err(_) => {
                            last_err = "dial timeout".to_string();
                            continue;
                        }
                    },
                }
            } else {
                match tokio::time::timeout(self.timeout, self.dial()).await {
                    Ok(Ok(c)) => c,
                    Ok(Err(e)) => {
                        last_err = e;
                        continue;
                    }
                    Err(_) => {
                        last_err = "dial timeout".to_string();
                        continue;
                    }
                }
            };
            let res = tokio::time::timeout(self.timeout, conn.roundtrip(&req)).await;
            match res {
                Ok(Ok((status, body, keepalive))) => {
                    if status != 200 {
                        last_err = format!("http status {}", status);
                        continue;
                    }
                    let parsed = if self.url.is_json {
                        json_to_wire(&body, q, qid)
                    } else {
                        if body.len() < 12 || body[0..2] != qid.to_be_bytes() {
                            Err("response id mismatch".to_string())
                        } else if dns::analyze_response(&body).is_none() {
                            Err("malformed dns response".to_string())
                        } else {
                            Ok(body)
                        }
                    };
                    match parsed {
                        Ok(resp) => {
                            if keepalive {
                                self.put_pooled(conn);
                            }
                            return Ok(resp);
                        }
                        Err(e) => {
                            last_err = e;
                        }
                    }
                }
                Ok(Err(e)) => last_err = e,
                Err(_) => last_err = "http timeout".to_string(),
            }
        }
        Err(format!("doh {}: {}", self.describe(), last_err))
    }

    fn build_wire_request(&self, wire_query: &[u8]) -> Result<Vec<u8>, String> {
        let mut req = Vec::with_capacity(256 + wire_query.len());
        req.extend_from_slice(
            format!(
                "POST {} HTTP/1.1\r\nHost: {}\r\nAccept: application/dns-message\r\nContent-Type: application/dns-message\r\nContent-Length: {}\r\nConnection: keep-alive\r\nUser-Agent: xl_dns/{}\r\n\r\n",
                self.url.path_and_query,
                self.url.host_header,
                wire_query.len(),
                env!("CARGO_PKG_VERSION")
            )
            .as_bytes(),
        );
        req.extend_from_slice(wire_query);
        Ok(req)
    }

    fn build_json_request(&self, q: &QueryInfo, _qid: u16) -> Result<Vec<u8>, String> {
        let mut p = self.url.path_and_query.clone();
        if p.contains('?') {
            if !p.ends_with('?') && !p.ends_with('&') {
                p.push('&');
            }
        } else {
            p.push('?');
        }
        p.push_str("name=");
        p.push_str(&urlencode(&q.qname));
        p.push_str("&type=");
        p.push_str(qtype_name(q.qtype));
        if let Some(ecs) = &self.ecs_raw {
            if !ecs.trim().is_empty() {
                p.push_str("&edns_client_subnet=");
                p.push_str(&urlencode(ecs.trim()));
            }
        }
        let req = format!(
            "GET {} HTTP/1.1\r\nHost: {}\r\nAccept: application/dns-json\r\nConnection: keep-alive\r\nUser-Agent: xl_dns/{}\r\n\r\n",
            p,
            self.url.host_header,
            env!("CARGO_PKG_VERSION")
        );
        Ok(req.into_bytes())
    }
}

fn urlencode(s: &str) -> String {
    let mut out = String::with_capacity(s.len() + 8);
    for b in s.bytes() {
        match b {
            b'A'..=b'Z' | b'a'..=b'z' | b'0'..=b'9' | b'-' | b'_' | b'.' | b'~' => {
                out.push(b as char)
            }
            _ => out.push_str(&format!("%{:02X}", b)),
        }
    }
    out
}

fn qtype_name(t: u16) -> &'static str {
    match t {
        1 => "A",
        2 => "NS",
        5 => "CNAME",
        6 => "SOA",
        12 => "PTR",
        15 => "MX",
        16 => "TXT",
        28 => "AAAA",
        33 => "SRV",
        64 => "SVCB",
        65 => "HTTPS",
        257 => "CAA",
        _ => "A",
    }
}

fn json_to_wire(body: &[u8], q: &QueryInfo, qid: u16) -> Result<Vec<u8>, String> {
    let v: serde_json::Value =
        serde_json::from_slice(body).map_err(|e| format!("bad json: {}", e))?;
    let status = v.get("Status").and_then(|x| x.as_u64()).unwrap_or(2) as u8;
    let rcode = if status <= 15 { status } else { 2 };
    let mut rrs: Vec<Vec<u8>> = Vec::new();
    if let Some(arr) = v.get("Answer").and_then(|a| a.as_array()) {
        for a in arr {
            let rtype = a.get("type").and_then(|x| x.as_u64()).unwrap_or(0) as u16;
            let ttl = a.get("TTL").and_then(|x| x.as_u64()).unwrap_or(60) as u32;
            let data = a.get("data").and_then(|x| x.as_str()).unwrap_or("");
            let name = a.get("name").and_then(|x| x.as_str()).unwrap_or("");
            let rdata: Option<Vec<u8>> = match rtype {
                1 => Ipv4Addr::from_str(data).ok().map(|ip| ip.octets().to_vec()),
                28 => Ipv6Addr::from_str(data).ok().map(|ip| ip.octets().to_vec()),
                5 => Some(dns::encode_name(data)),
                _ => None,
            };
            if let Some(rd) = rdata {
                let mut rr = Vec::new();
                rr.extend_from_slice(&dns::encode_name(name));
                rr.extend_from_slice(&rtype.to_be_bytes());
                rr.extend_from_slice(&1u16.to_be_bytes());
                rr.extend_from_slice(&ttl.to_be_bytes());
                rr.extend_from_slice(&(rd.len() as u16).to_be_bytes());
                rr.extend_from_slice(&rd);
                rrs.push(rr);
            }
        }
    }
    let mut out = Vec::with_capacity(64);
    out.extend_from_slice(&qid.to_be_bytes());
    let rd = q.flags & 0x0100;
    let flags: u16 = 0x8080 | rd | (rcode as u16 & 0x0f);
    out.extend_from_slice(&flags.to_be_bytes());
    out.extend_from_slice(&1u16.to_be_bytes());
    out.extend_from_slice(&(rrs.len() as u16).to_be_bytes());
    out.extend_from_slice(&0u16.to_be_bytes());
    out.extend_from_slice(&0u16.to_be_bytes());
    out.extend_from_slice(&q.qname_wire);
    out.extend_from_slice(&q.qtype.to_be_bytes());
    out.extend_from_slice(&q.qclass.to_be_bytes());
    for rr in rrs {
        out.extend_from_slice(&rr);
    }
    Ok(out)
}

async fn socks5_connect(stream: &mut TcpStream, host: &str, port: u16) -> Result<(), String> {
    // greeting: VER=5, NMETHODS=1, METHOD=0 (no auth)
    stream
        .write_all(&[0x05, 0x01, 0x00])
        .await
        .map_err(|e| format!("socks write greeting: {}", e))?;
    let mut greply = [0u8; 2];
    stream
        .read_exact(&mut greply)
        .await
        .map_err(|e| format!("socks read greeting: {}", e))?;
    if greply[0] != 0x05 || greply[1] != 0x00 {
        return Err(format!("socks method rejected: {:?}", greply));
    }
    let mut req = Vec::with_capacity(32);
    req.extend_from_slice(&[0x05, 0x01, 0x00]);
    if let Ok(ip) = Ipv4Addr::from_str(host) {
        req.push(0x01);
        req.extend_from_slice(&ip.octets());
    } else if let Ok(ip) = Ipv6Addr::from_str(host) {
        req.push(0x04);
        req.extend_from_slice(&ip.octets());
    } else {
        let hb = host.as_bytes();
        if hb.len() > 255 {
            return Err("socks hostname too long".to_string());
        }
        req.push(0x03);
        req.push(hb.len() as u8);
        req.extend_from_slice(hb);
    }
    req.extend_from_slice(&port.to_be_bytes());
    stream
        .write_all(&req)
        .await
        .map_err(|e| format!("socks write connect: {}", e))?;
    let mut head = [0u8; 4];
    stream
        .read_exact(&mut head)
        .await
        .map_err(|e| format!("socks read reply: {}", e))?;
    if head[0] != 0x05 {
        return Err(format!("socks bad version: {}", head[0]));
    }
    if head[1] != 0x00 {
        return Err(format!("socks connect failed: reply={}", head[1]));
    }
    let remain = match head[3] {
        0x01 => 4usize,
        0x04 => 16usize,
        0x03 => {
            let mut l = [0u8; 1];
            stream
                .read_exact(&mut l)
                .await
                .map_err(|e| format!("socks read domain len: {}", e))?;
            l[0] as usize
        }
        other => return Err(format!("socks bad atyp: {}", other)),
    };
    let mut skip = vec![0u8; remain + 2];
    stream
        .read_exact(&mut skip)
        .await
        .map_err(|e| format!("socks read bound addr: {}", e))?;
    Ok(())
}

pub fn build_tls_config() -> Arc<rustls::ClientConfig> {
    let mut roots = rustls::RootCertStore::empty();
    roots.extend(webpki_roots::TLS_SERVER_ROOTS.iter().cloned());
    Arc::new(
        rustls::ClientConfig::builder()
            .with_root_certificates(roots)
            .with_no_client_auth(),
    )
}
