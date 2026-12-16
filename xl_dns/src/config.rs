use serde::Deserialize;
use std::fs;

fn default_mode() -> String {
    "split".to_string()
}
fn default_timeout_ms() -> u64 {
    5000
}
fn default_repeat() -> u32 {
    1
}
fn default_no_ip_as_chn() -> bool {
    false
}
fn default_tag() -> String {
    "none".to_string()
}
fn default_cache_size() -> usize {
    4096
}
fn default_stale() -> u64 {
    3600
}
fn default_verdict_cache() -> usize {
    4096
}
fn default_verdict_ttl() -> u64 {
    3600
}
fn default_chn_first() -> bool {
    true
}
fn default_log() -> String {
    "/tmp/xl_dns.log".to_string()
}
fn default_bootstrap() -> Vec<String> {
    vec![
        "223.5.5.5".to_string(),
        "119.29.29.29".to_string(),
        "8.8.8.8".to_string(),
        "1.1.1.1".to_string(),
    ]
}

#[derive(Debug, Clone, Deserialize)]
pub struct UpstreamConfig {
    pub url: String,
    #[serde(default)]
    pub proxy: Option<String>,
    #[serde(default)]
    pub ecs: Option<String>,
    /// TLS SNI / certificate hostname override (for DoH URLs that use an IP literal).
    #[serde(default)]
    pub host: Option<String>,
}

#[derive(Debug, Clone, Deserialize)]
pub struct ListConfig {
    /// "chn" or "gfw"
    pub tag: String,
    pub file: String,
    /// Reserved for k3xray: add resolved IPs of this list to the given ipset.
    #[serde(default)]
    pub ipset: Option<String>,
}

#[derive(Debug, Clone, Deserialize)]
pub struct Config {
    #[serde(default = "default_mode")]
    pub mode: String,
    #[serde(default = "default_listen")]
    pub listen: Vec<String>,
    #[serde(default = "default_timeout_ms")]
    pub timeout_ms: u64,
    #[serde(default = "default_repeat")]
    pub repeat: u32,
    #[serde(default)]
    pub no_ipv6: bool,
    #[serde(default = "default_no_ip_as_chn")]
    pub no_ip_as_chn: bool,
    #[serde(default = "default_tag")]
    pub default_tag: String,
    #[serde(default = "default_cache_size")]
    pub cache_size: usize,
    #[serde(default = "default_stale")]
    pub cache_stale: u64,
    #[serde(default = "default_verdict_cache")]
    pub verdict_cache_size: usize,
    #[serde(default = "default_verdict_ttl")]
    pub verdict_ttl: u64,
    #[serde(default = "default_chn_first")]
    pub chnlist_first: bool,
    #[serde(default)]
    pub china_upstreams: Vec<UpstreamConfig>,
    #[serde(default)]
    pub trust_upstreams: Vec<UpstreamConfig>,
    #[serde(default)]
    pub lists: Vec<ListConfig>,
    #[serde(default)]
    pub chnroute_file: String,
    /// Exact-or-suffix domains that should be treated as chn (e.g. lan, localhost, lan_domain).
    #[serde(default)]
    pub local_domains: Vec<String>,
    #[serde(default)]
    pub bootstrap_dns: Vec<String>,
    #[serde(default = "default_log")]
    pub log_file: String,
    #[serde(default)]
    pub verbose: bool,
}

fn default_listen() -> Vec<String> {
    vec!["127.0.0.1:7913".to_string()]
}

impl Config {
    pub fn load(path: &str) -> Result<Self, String> {
        let raw = fs::read_to_string(path).map_err(|e| format!("read config {}: {}", path, e))?;
        let mut cfg: Config =
            serde_json::from_str(&raw).map_err(|e| format!("parse config {}: {}", path, e))?;
        if cfg.bootstrap_dns.is_empty() {
            cfg.bootstrap_dns = default_bootstrap();
        }
        if cfg.repeat == 0 {
            cfg.repeat = 1;
        }
        if cfg.repeat > 5 {
            cfg.repeat = 5;
        }
        if cfg.timeout_ms < 500 {
            cfg.timeout_ms = 500;
        }
        if cfg.timeout_ms > 60000 {
            cfg.timeout_ms = 60000;
        }
        if cfg.listen.is_empty() {
            cfg.listen = default_listen();
        }
        match cfg.mode.as_str() {
            "split" | "doh" => {}
            other => return Err(format!("invalid mode: {}", other)),
        }
        match cfg.default_tag.as_str() {
            "none" | "chn" | "gfw" => {}
            other => return Err(format!("invalid default_tag: {}", other)),
        }
        Ok(cfg)
    }
}
