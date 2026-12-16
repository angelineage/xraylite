use std::process::Command;

#[derive(Clone, Debug)]
pub struct CurlOutput {
    pub exit_code: i32,
    pub http_code: String,
    pub time_total: f64,
}

fn parse_writeout(stdout: &str) -> (String, f64) {
    let s = stdout.trim();
    let mut it = s.rsplitn(2, '|');
    let time = it.next().unwrap_or("").trim().parse::<f64>().unwrap_or(0.0);
    let code = it.next().unwrap_or("").trim().to_string();
    (code, time)
}

fn run_curl(args: &[String]) -> CurlOutput {
    let out = Command::new("curl").args(args).output();
    match out {
        Ok(o) => {
            let stdout = String::from_utf8_lossy(&o.stdout);
            let (http_code, time_total) = parse_writeout(&stdout);
            CurlOutput {
                exit_code: o.status.code().unwrap_or(-1),
                http_code,
                time_total,
            }
        }
        Err(_) => CurlOutput {
            exit_code: -1,
            http_code: String::new(),
            time_total: 0.0,
        },
    }
}

pub const PROBE_AGENT: &str = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10.9; rv:32.0) Gecko/20100101 Firefox/32.0";

/// HEAD request through a local SOCKS5 proxy (remote DNS resolution), matching old webtest curl.
pub fn curl_socks_head(url: &str, socks_port: u16, timeout_secs: u64) -> CurlOutput {
    let proxy = format!("127.0.0.1:{}", socks_port);
    let max_time = timeout_secs.to_string();
    let write_out = "%{http_code}|%{time_total}";
    let args: Vec<String> = vec![
        "-k".into(),
        "-A".into(),
        PROBE_AGENT.into(),
        "-I".into(),
        url.into(),
        "-o".into(),
        "/dev/null".into(),
        "--socks5-hostname".into(),
        proxy,
        "--connect-timeout".into(),
        max_time.clone(),
        "--max-time".into(),
        max_time,
        "--write-out".into(),
        write_out.into(),
        "-s".into(),
    ];
    run_curl(&args)
}

/// Simple GET through SOCKS5, used for status connectivity probes.
pub fn curl_socks_get(url: &str, socks_port: u16, timeout_secs: u64) -> CurlOutput {
    let proxy = format!("127.0.0.1:{}", socks_port);
    let max_time = timeout_secs.to_string();
    let args: Vec<String> = vec![
        "--socks5-hostname".into(),
        proxy,
        "-s".into(),
        "-o".into(),
        "/dev/null".into(),
        "-w".into(),
        "%{http_code}|%{time_total}".into(),
        "-m".into(),
        max_time,
        url.into(),
    ];
    run_curl(&args)
}

pub fn curl_direct_get(url: &str, timeout_secs: u64) -> CurlOutput {
    let max_time = timeout_secs.to_string();
    let args: Vec<String> = vec![
        "-s".into(),
        "-o".into(),
        "/dev/null".into(),
        "-w".into(),
        "%{http_code}|%{time_total}".into(),
        "-m".into(),
        max_time,
        url.into(),
    ];
    run_curl(&args)
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum ProbeOutcome {
    Ms(u64),
    Timeout,
}

/// Convert a curl result into old webtest semantics:
/// exit 28 => timeout; rc 0 and HTTP 200/204/301/302 => ms (rounded, >5000 => timeout); else failed (None).
pub fn parse_webtest_outcome(c: &CurlOutput) -> Option<ProbeOutcome> {
    if c.exit_code == 28 {
        return Some(ProbeOutcome::Timeout);
    }
    if c.exit_code == 0
        && matches!(c.http_code.as_str(), "200" | "204" | "301" | "302")
    {
        let ms = (c.time_total * 1000.0 + 0.5).floor() as u64;
        if ms > 5000 {
            Some(ProbeOutcome::Timeout)
        } else {
            Some(ProbeOutcome::Ms(ms))
        }
    } else {
        None
    }
}

fn pick_better(a: Option<ProbeOutcome>, b: Option<ProbeOutcome>) -> Option<ProbeOutcome> {
    match (a, b) {
        (None, x) => x,
        (x, None) => x,
        (Some(ProbeOutcome::Timeout), y) => y,
        (x, Some(ProbeOutcome::Timeout)) => x,
        (Some(ProbeOutcome::Ms(x)), Some(ProbeOutcome::Ms(y))) => {
            Some(ProbeOutcome::Ms(x.min(y)))
        }
    }
}

fn grade(ms: u64) -> &'static str {
    if ms <= 400 {
        "S"
    } else if ms <= 700 {
        "A"
    } else if ms <= 1000 {
        "B"
    } else if ms <= 1500 {
        "C"
    } else {
        "D"
    }
}

/// Four probes (warmup, score1, score2, score3) with 5s timeouts, identical to old speed_test_curl.
pub fn run_speed_test(url: &str, socks_port: u16) -> String {
    let mut has_timeout = false;
    let mut take = |timeout: u64| -> Option<ProbeOutcome> {
        let out = curl_socks_head(url, socks_port, timeout);
        let r = parse_webtest_outcome(&out);
        if r == Some(ProbeOutcome::Timeout) {
            has_timeout = true;
        }
        r
    };
    let _warm = take(5);
    let score1 = take(5);
    let score2 = take(5);
    let score3 = take(5);
    let best = pick_better(score2, score3).or(score1);
    match best {
        Some(ProbeOutcome::Timeout) => "timeout".to_string(),
        Some(ProbeOutcome::Ms(ms)) => format!("{} ms [{}]", ms, grade(ms)),
        None => {
            if has_timeout {
                "timeout".to_string()
            } else {
                "failed".to_string()
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn co(rc: i32, code: &str, t: f64) -> CurlOutput {
        CurlOutput {
            exit_code: rc,
            http_code: code.into(),
            time_total: t,
        }
    }

    #[test]
    fn outcome_parsing() {
        assert_eq!(parse_webtest_outcome(&co(28, "000", 5.0)), Some(ProbeOutcome::Timeout));
        assert_eq!(parse_webtest_outcome(&co(0, "204", 0.1234)), Some(ProbeOutcome::Ms(123)));
        assert_eq!(parse_webtest_outcome(&co(0, "403", 0.1)), None);
        assert_eq!(parse_webtest_outcome(&co(7, "000", 0.0)), None);
        assert_eq!(parse_webtest_outcome(&co(0, "204", 5.2)), Some(ProbeOutcome::Timeout));
    }

    #[test]
    fn grading_thresholds() {
        assert_eq!(grade(0), "S");
        assert_eq!(grade(400), "S");
        assert_eq!(grade(401), "A");
        assert_eq!(grade(700), "A");
        assert_eq!(grade(701), "B");
        assert_eq!(grade(1000), "B");
        assert_eq!(grade(1001), "C");
        assert_eq!(grade(1500), "C");
        assert_eq!(grade(1501), "D");
    }

    #[test]
    fn pick_better_semantics() {
        let m10 = Some(ProbeOutcome::Ms(10));
        let m20 = Some(ProbeOutcome::Ms(20));
        assert_eq!(pick_better(m20, m10), m10);
        assert_eq!(pick_better(Some(ProbeOutcome::Timeout), m10), m10);
        assert_eq!(pick_better(m10, Some(ProbeOutcome::Timeout)), m10);
        assert_eq!(pick_better(Some(ProbeOutcome::Timeout), Some(ProbeOutcome::Timeout)), Some(ProbeOutcome::Timeout));
        assert_eq!(pick_better(None, m10), m10);
        assert_eq!(pick_better(m10, None), m10);
        assert_eq!(pick_better(None, None), None);
    }
}
