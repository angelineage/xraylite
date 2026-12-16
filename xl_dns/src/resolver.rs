use crate::config::Config;
use crate::dns::{self, QueryInfo, RCODE_NOERROR, RCODE_SERVFAIL};
use crate::logger::Logger;
use crate::rules::{load_domain_file, normalize_domain, suffix_match, ChnRoute};
use crate::upstream::{build_upstream, query_group, response_usable, Upstream};
use std::collections::{HashMap, HashSet, VecDeque};
use std::net::IpAddr;
use std::sync::{Arc, Mutex};
use std::time::{Duration, Instant};
use tokio::sync::mpsc;

type Key = (String, u16);

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Verdict {
    Chn,
    Gfw,
}

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
enum Side {
    Chn,
    Gfw,
}

#[derive(Clone, Copy, Debug)]
enum Route {
    Chn,
    Gfw,
    Dual,
}

struct CacheEntry {
    resp: Vec<u8>,
    stored: Instant,
    min_ttl: u32,
}

struct AnswerCache {
    map: HashMap<Key, CacheEntry>,
    order: VecDeque<Key>,
    cap: usize,
}

impl AnswerCache {
    fn new(cap: usize) -> Self {
        AnswerCache {
            map: HashMap::new(),
            order: VecDeque::new(),
            cap,
        }
    }

    fn get_fresh(&self, key: &Key) -> Option<(Vec<u8>, u32)> {
        let e = self.map.get(key)?;
        let elapsed = e.stored.elapsed().as_secs() as u32;
        if elapsed < e.min_ttl.max(1) {
            Some((e.resp.clone(), elapsed))
        } else {
            None
        }
    }

    fn get_stale(&self, key: &Key, stale_secs: u32) -> Option<Vec<u8>> {
        let e = self.map.get(key)?;
        let elapsed = e.stored.elapsed().as_secs();
        if elapsed <= e.min_ttl as u64 + stale_secs as u64 {
            Some(e.resp.clone())
        } else {
            None
        }
    }

    fn insert(&mut self, key: Key, resp: Vec<u8>, min_ttl: u32) {
        if self.cap == 0 || min_ttl == 0 {
            return;
        }
        self.map.insert(
            key.clone(),
            CacheEntry {
                resp,
                stored: Instant::now(),
                min_ttl: min_ttl.min(86400),
            },
        );
        self.order.push_back(key);
        while self.map.len() > self.cap {
            if let Some(old) = self.order.pop_front() {
                self.map.remove(&old);
            } else {
                break;
            }
        }
    }
}

struct VerdictCache {
    map: HashMap<String, (Verdict, Instant)>,
    cap: usize,
    ttl: Duration,
}

impl VerdictCache {
    fn new(cap: usize, ttl_secs: u64) -> Self {
        VerdictCache {
            map: HashMap::new(),
            cap,
            ttl: Duration::from_secs(ttl_secs.max(1)),
        }
    }

    fn get(&self, domain: &str) -> Option<Verdict> {
        let (v, at) = self.map.get(domain)?;
        if at.elapsed() < self.ttl {
            Some(*v)
        } else {
            None
        }
    }

    fn insert(&mut self, domain: &str, v: Verdict) {
        if self.cap == 0 {
            return;
        }
        if self.map.len() >= self.cap * 2 {
            self.map.clear();
        }
        self.map.insert(domain.to_string(), (v, Instant::now()));
    }
}

pub struct Resolver {
    pub cfg: Config,
    china: Vec<Arc<Upstream>>,
    trust: Vec<Arc<Upstream>>,
    chn_set: HashSet<String>,
    gfw_set: HashSet<String>,
    local_set: HashSet<String>,
    chnroute: ChnRoute,
    chn_ipset: Option<String>,
    gfw_ipset: Option<String>,
    cache: Mutex<AnswerCache>,
    verdicts: Mutex<VerdictCache>,
    log: Arc<Logger>,
}

impl Resolver {
    pub fn new(cfg: Config, log: Arc<Logger>) -> Result<Arc<Self>, String> {
        let timeout = Duration::from_millis(cfg.timeout_ms);
        let tls = crate::doh::build_tls_config();
        let china = cfg
            .china_upstreams
            .iter()
            .map(|c| build_upstream(c, timeout, &cfg.bootstrap_dns, &tls).map(Arc::new))
            .collect::<Result<Vec<_>, String>>()?;
        let trust = cfg
            .trust_upstreams
            .iter()
            .map(|c| build_upstream(c, timeout, &cfg.bootstrap_dns, &tls).map(Arc::new))
            .collect::<Result<Vec<_>, String>>()?;

        if cfg.mode == "split" {
            if china.is_empty() {
                return Err("split mode requires china_upstreams".to_string());
            }
            if trust.is_empty() {
                return Err("split mode requires trust_upstreams".to_string());
            }
        } else if trust.is_empty() {
            return Err("doh mode requires trust_upstreams".to_string());
        }

        let mut chn_set = HashSet::new();
        let mut gfw_set = HashSet::new();
        let mut chn_ipset = None;
        let mut gfw_ipset = None;
        for l in &cfg.lists {
            let set = load_domain_file(&l.file)?;
            match l.tag.as_str() {
                "chn" => {
                    log.info(&format!("loaded china list {} domains from {}", set.len(), l.file));
                    chn_set = set;
                    chn_ipset = l.ipset.clone().filter(|s| !s.is_empty());
                }
                "gfw" => {
                    log.info(&format!("loaded gfw list {} domains from {}", set.len(), l.file));
                    gfw_set = set;
                    gfw_ipset = l.ipset.clone().filter(|s| !s.is_empty());
                }
                other => return Err(format!("unknown list tag: {}", other)),
            }
        }
        let local_set: HashSet<String> = cfg
            .local_domains
            .iter()
            .map(|s| normalize_domain(s))
            .filter(|s| !s.is_empty())
            .collect();
        let chnroute = if cfg.chnroute_file.trim().is_empty() {
            ChnRoute::default()
        } else {
            let r = ChnRoute::load(&cfg.chnroute_file)?;
            log.info(&format!("loaded chnroute {} merged ranges from {}", r.len(), cfg.chnroute_file));
            r
        };

        Ok(Arc::new(Resolver {
            cache: Mutex::new(AnswerCache::new(cfg.cache_size)),
            verdicts: Mutex::new(VerdictCache::new(cfg.verdict_cache_size, cfg.verdict_ttl)),
            chn_set,
            gfw_set,
            local_set,
            chnroute,
            chn_ipset,
            gfw_ipset,
            china,
            trust,
            log,
            cfg,
        }))
    }

    pub fn summary(&self) -> String {
        let china: Vec<String> = self.china.iter().map(|u| u.describe()).collect();
        let trust: Vec<String> = self.trust.iter().map(|u| u.describe()).collect();
        format!(
            "mode={} listen={:?} china=[{}] trust=[{}] lists chn={} gfw={} chnroute={} timeout={}ms",
            self.cfg.mode,
            self.cfg.listen,
            china.join(", "),
            trust.join(", "),
            self.chn_set.len(),
            self.gfw_set.len(),
            self.chnroute.len(),
            self.cfg.timeout_ms
        )
    }

    fn route_for(&self, domain: &str) -> Route {
        if suffix_match(&self.local_set, domain) {
            return Route::Chn;
        }
        let in_chn = suffix_match(&self.chn_set, domain);
        let in_gfw = suffix_match(&self.gfw_set, domain);
        let listed = if self.cfg.chnlist_first {
            if in_chn {
                Some(Route::Chn)
            } else if in_gfw {
                Some(Route::Gfw)
            } else {
                None
            }
        } else if in_gfw {
            Some(Route::Gfw)
        } else if in_chn {
            Some(Route::Chn)
        } else {
            None
        };
        if let Some(r) = listed {
            return r;
        }
        match self.cfg.default_tag.as_str() {
            "chn" => return Route::Chn,
            "gfw" => return Route::Gfw,
            _ => {}
        }
        if let Ok(v) = self.verdicts.lock() {
            if let Some(verdict) = v.get(domain) {
                return match verdict {
                    Verdict::Chn => Route::Chn,
                    Verdict::Gfw => Route::Gfw,
                };
            }
        }
        Route::Dual
    }

    fn add_ips_to_ipset(&self, side: Side, ips: &[IpAddr], rcode: u8) {
        if rcode != RCODE_NOERROR || ips.is_empty() {
            return;
        }
        let set = match side {
            Side::Chn => self.chn_ipset.clone(),
            Side::Gfw => self.gfw_ipset.clone(),
        };
        let set = match set {
            Some(s) => s,
            None => return,
        };
        let ips: Vec<IpAddr> = ips.to_vec();
        tokio::task::spawn_blocking(move || {
            for ip in ips {
                let _ = std::process::Command::new("ipset")
                    .args(["-exist", "add", &set, &ip.to_string()])
                    .output();
            }
        });
    }

    pub async fn handle_query(self: &Arc<Self>, raw: &[u8]) -> Option<Vec<u8>> {
        let q = dns::parse_query(raw)?;
        if (q.flags >> 11) & 0x0f != 0 {
            return Some(dns::build_response(raw, dns::RCODE_NOTIMP));
        }
        if self.cfg.no_ipv6 && q.qtype == dns::QTYPE_AAAA {
            return Some(dns::build_response(raw, RCODE_NOERROR));
        }
        let key: Key = (q.qname.clone(), q.qtype);
        if let Ok(cache) = self.cache.lock() {
            if let Some((mut resp, elapsed)) = cache.get_fresh(&key) {
                dns::rewrite_ttls(&mut resp, elapsed, false);
                dns::set_id(&mut resp, q.id);
                self.log.debug(&format!("cache hit {} type {}", q.qname, q.qtype));
                return Some(resp);
            }
        }

        let timeout = Duration::from_millis(self.cfg.timeout_ms);
        let repeat = self.cfg.repeat.max(1);
        let result: Result<(Vec<u8>, Side, Option<Verdict>), String> = if self.cfg.mode == "doh" {
            match query_group(&self.trust, &q, timeout, repeat).await {
                Ok(resp) => Ok((resp, Side::Gfw, None)),
                Err(e) => Err(e),
            }
        } else {
            match self.route_for(&q.qname) {
                Route::Chn => match query_group(&self.china, &q, timeout, repeat).await {
                    Ok(resp) => Ok((resp, Side::Chn, None)),
                    Err(e) => {
                        self.log.warn(&format!(
                            "china upstream failed for {} ({}), falling back to trust",
                            q.qname, e
                        ));
                        match query_group(&self.trust, &q, timeout, repeat).await {
                            Ok(resp) => Ok((resp, Side::Gfw, None)),
                            Err(e2) => Err(e2),
                        }
                    }
                },
                Route::Gfw => match query_group(&self.trust, &q, timeout, repeat).await {
                    Ok(resp) => Ok((resp, Side::Gfw, None)),
                    Err(e) => Err(e),
                },
                Route::Dual => match self.resolve_dual(&q).await {
                    Ok((resp, verdict)) => {
                        let side = match verdict {
                            Some(Verdict::Chn) => Side::Chn,
                            _ => Side::Gfw,
                        };
                        Ok((resp, side, verdict))
                    }
                    Err(e) => Err(e),
                },
            }
        };

        match result {
            Ok((mut resp, side, verdict)) => {
                let info = dns::analyze_response(&resp);
                if let Some(v) = verdict {
                    if let Ok(mut vc) = self.verdicts.lock() {
                        vc.insert(&q.qname, v);
                    }
                }
                if let Some(info) = &info {
                    self.add_ips_to_ipset(side, &info.ips, info.rcode);
                    if info.rcode == RCODE_NOERROR && info.min_ttl > 0 && !info.ips.is_empty() {
                        if let Ok(mut cache) = self.cache.lock() {
                            cache.insert(key, resp.clone(), info.min_ttl);
                        }
                    }
                }
                dns::set_id(&mut resp, q.id);
                Some(resp)
            }
            Err(e) => {
                self.log.warn(&format!("resolve {} type {} failed: {}", q.qname, q.qtype, e));
                if let Ok(cache) = self.cache.lock() {
                    if let Some(mut stale) = cache.get_stale(&key, self.cfg.cache_stale as u32) {
                        dns::rewrite_ttls(&mut stale, 0, true);
                        dns::set_id(&mut stale, q.id);
                        self.log.info(&format!("served stale for {}", q.qname));
                        return Some(stale);
                    }
                }
                Some(dns::build_response(raw, RCODE_SERVFAIL))
            }
        }
    }

    async fn resolve_dual(
        self: &Arc<Self>,
        q: &QueryInfo,
    ) -> Result<(Vec<u8>, Option<Verdict>), String> {
        let timeout = Duration::from_millis(self.cfg.timeout_ms);
        let repeat = self.cfg.repeat.max(1);
        let (tx, mut rx) = mpsc::channel::<(Side, Result<Vec<u8>, String>)>(4);
        let tx1 = tx.clone();
        let tx2 = tx;
        let china = self.china.clone();
        let trust = self.trust.clone();
        let q1 = q.clone();
        let q2 = q.clone();
        tokio::spawn(async move {
            let r = query_group(&china, &q1, timeout, repeat).await;
            let _ = tx1.send((Side::Chn, r)).await;
        });
        tokio::spawn(async move {
            let r = query_group(&trust, &q2, timeout, repeat).await;
            let _ = tx2.send((Side::Gfw, r)).await;
        });

        let mut china_res: Option<Result<Vec<u8>, String>> = None;
        let mut trust_res: Option<Result<Vec<u8>, String>> = None;
        let mut china_done = false;
        let mut trust_done = false;
        let deadline = Instant::now() + timeout + Duration::from_millis(800);
        let mut grace_deadline: Option<Instant> = None;

        loop {
            let now = Instant::now();
            if now >= deadline {
                break;
            }
            tokio::select! {
                _ = tokio::time::sleep_until(tokio::time::Instant::from_std(deadline)) => {
                    break;
                }
                _ = async {
                    if let Some(g) = grace_deadline {
                        tokio::time::sleep_until(tokio::time::Instant::from_std(g)).await;
                    } else {
                        std::future::pending::<()>().await;
                    }
                }, if grace_deadline.is_some() => {
                    // Trust result already arrived and grace window for a fast china verdict passed.
                    break;
                }
                msg = rx.recv(), if !(china_done && trust_done) => {
                    match msg {
                        None => break,
                        Some((Side::Chn, r)) => {
                            china_done = true;
                            if let Ok(resp) = &r {
                                if response_usable(resp) {
                                    if let Some((is_chn, _info)) = self.china_verdict(resp) {
                                        if is_chn {
                                            return Ok((resp.clone(), Some(Verdict::Chn)));
                                        }
                                    }
                                }
                            }
                            china_res = Some(r);
                            if trust_done {
                                return choose_final(trust_res, china_res);
                            }
                        }
                        Some((Side::Gfw, r)) => {
                            trust_done = true;
                            let usable = matches!(&r, Ok(resp) if response_usable(resp));
                            trust_res = Some(r);
                            if china_done {
                                return choose_final(trust_res, china_res);
                            }
                            if usable {
                                grace_deadline = Some(Instant::now() + Duration::from_millis(150));
                            }
                        }
                    }
                }
            }
        }

        // Deadline / grace expired: prefer trust when usable.
        if let Some(trust_res) = trust_res {
            if let Ok(resp) = trust_res {
                if response_usable(&resp) {
                    return Ok((resp, Some(Verdict::Gfw)));
                }
            }
        }
        if let Some(Ok(resp)) = china_res {
            if response_usable(&resp) {
                if let Some((true, _)) = self.china_verdict(&resp) {
                    return Ok((resp, Some(Verdict::Chn)));
                }
            }
        }
        Err("dual query failed or timed out".to_string())
    }

    /// Returns Some((is_chn, has_ip_info)).
    fn china_verdict(&self, resp: &[u8]) -> Option<(bool, bool)> {
        let info = dns::analyze_response(resp)?;
        if info.rcode != RCODE_NOERROR && info.rcode != dns::RCODE_NXDOMAIN {
            return None;
        }
        if !info.ips.is_empty() {
            let is_chn = info.ips.iter().all(|ip| self.chnroute.contains(*ip));
            return Some((is_chn, true));
        }
        // no-ip reply: only treat NODATA NOERROR as chn when no_ip_as_chn is enabled
        Some((self.cfg.no_ip_as_chn && info.rcode == RCODE_NOERROR, false))
    }
}

fn choose_final(
    trust_res: Option<Result<Vec<u8>, String>>,
    china_res: Option<Result<Vec<u8>, String>>,
) -> Result<(Vec<u8>, Option<Verdict>), String> {
    if let Some(Ok(resp)) = trust_res {
        if response_usable(&resp) {
            return Ok((resp, Some(Verdict::Gfw)));
        }
    }
    if let Some(Ok(resp)) = china_res {
        // Only reached when trust is unusable; avoid returning potentially poisoned answer.
        let _ = resp;
    }
    Err("dual query: trust upstream failed".to_string())
}
