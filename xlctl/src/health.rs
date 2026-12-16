use crate::netprobe::{curl_direct_get, curl_socks_get, CurlOutput};
use crate::store::{dbus_set, Store};
use serde_json::json;
use std::fs;
use std::io::Write;
use std::process::Command;
use std::time::{Duration, SystemTime, UNIX_EPOCH};

pub const SOCKS_PORT: u16 = 23456;
pub const XL_DNS_PORT: u16 = 7913;
pub const WATCHDOG_LOG: &str = "/tmp/xlctl_watchdog.log";
pub const WATCHDOG_LOCK: &str = "/tmp/xlctl_watchdog.lock";
pub const WATCHDOG_STATE: &str = "/tmp/xlctl_watchdog.state";

fn unix_now() -> u64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|d| d.as_secs())
        .unwrap_or(0)
}

fn ms_from_time(t: f64) -> u64 {
    (t * 1000.0 + 0.5).floor() as u64
}

fn is_ok_code(code: &str) -> bool {
    matches!(code, "200" | "204" | "301" | "302")
}

pub fn format_foreign(c: &CurlOutput) -> String {
    let code = c.http_code.trim();
    if code.is_empty() || code == "000" {
        return "异常（代理无响应）".to_string();
    }
    if is_ok_code(code) {
        format!("正常（{}ms）", ms_from_time(c.time_total))
    } else {
        format!("异常（HTTP {}）", code)
    }
}

pub fn format_domestic(c: &CurlOutput) -> String {
    let code = c.http_code.trim();
    if code.is_empty() || code == "000" {
        return "异常（无响应）".to_string();
    }
    if matches!(code, "200" | "204") {
        format!("正常（{}ms）", ms_from_time(c.time_total))
    } else {
        format!("异常（HTTP {}）", code)
    }
}

pub fn probe_foreign() -> (String, CurlOutput) {
    let c = curl_socks_get(
        "https://www.gstatic.com/generate_204",
        SOCKS_PORT,
        8,
    );
    (format_foreign(&c), c)
}

pub fn probe_domestic() -> (String, CurlOutput) {
    let c = curl_direct_get("http://connect.rom.miui.com/generate_204", 6);
    (format_domestic(&c), c)
}

pub fn dbus_set_if_changed(key: &str, value: &str) {
    let old = Store::dbus_get_raw(key);
    if old != value {
        let _ = dbus_set(key, value);
    }
}

pub fn cmd_health(write_dbus: bool, as_json: bool) -> Result<(), String> {
    let (foreign, f_out) = probe_foreign();
    let (domestic, d_out) = probe_domestic();
    if write_dbus {
        dbus_set_if_changed("xraylite_status_foreign", &foreign);
        dbus_set_if_changed("xraylite_status_domestic", &domestic);
    }
    if as_json {
        let v = json!({
            "time": unix_now(),
            "foreign": {
                "status": foreign,
                "http_code": f_out.http_code,
                "exit_code": f_out.exit_code,
                "time_s": f_out.time_total
            },
            "domestic": {
                "status": domestic,
                "http_code": d_out.http_code,
                "exit_code": d_out.exit_code,
                "time_s": d_out.time_total
            }
        });
        println!("{}", serde_json::to_string_pretty(&v).unwrap_or_default());
    } else {
        println!("国外: {}", foreign);
        println!("国内: {}", domestic);
    }
    Ok(())
}

pub fn find_pid(comm: &str) -> Option<u32> {
    let entries = fs::read_dir("/proc").ok()?;
    for e in entries.flatten() {
        let name = e.file_name();
        let s = name.to_string_lossy();
        if !s.chars().all(|c| c.is_ascii_digit()) {
            continue;
        }
        if let Ok(comm_raw) = fs::read_to_string(e.path().join("comm")) {
            if comm_raw.trim() == comm {
                if let Ok(pid) = s.parse::<u32>() {
                    return Some(pid);
                }
            }
        }
    }
    None
}

/// Parse /proc/net/tcp{,6} for a listening (state 0A) local port.
pub fn tcp_listening(port: u16) -> bool {
    for path in ["/proc/net/tcp", "/proc/net/tcp6"] {
        if let Ok(text) = fs::read_to_string(path) {
            for line in text.lines().skip(1) {
                let mut it = line.split_whitespace();
                let _sl = it.next();
                let local = it.next().unwrap_or("");
                let _rem = it.next();
                let state = it.next().unwrap_or("");
                if state != "0A" {
                    continue;
                }
                if let Some((_, phex)) = local.rsplit_once(':') {
                    if u16::from_str_radix(phex, 16).ok() == Some(port) {
                        return true;
                    }
                }
            }
        }
    }
    false
}

pub fn cmd_status(as_json: bool, no_probe: bool) -> Result<(), String> {
    let enabled = Store::dbus_get_raw("xraylite_basic_enable") == "1";
    let basic_mode = Store::dbus_get_raw("xraylite_basic_mode");
    let foreign_dns = Store::dbus_get_raw("xraylite_foreign_dns");
    let xray_pid = find_pid("xray");
    let xl_dns_pid = find_pid("xl_dns");
    let dnsmasq_pid = find_pid("dnsmasq");
    let socks_listen = tcp_listening(SOCKS_PORT);
    let xl_dns_listen = tcp_listening(XL_DNS_PORT);
    let redir_listen = tcp_listening(3333);

    let mut val = json!({
        "time": unix_now(),
        "enabled": enabled,
        "basic_mode": basic_mode,
        "foreign_dns": foreign_dns,
        "processes": {
            "xray": xray_pid,
            "xl_dns": xl_dns_pid,
            "dnsmasq": dnsmasq_pid
        },
        "ports": {
            "23456_tcp": socks_listen,
            "7913_tcp": xl_dns_listen,
            "3333_tcp": redir_listen
        },
        "last_watchdog_restart": read_last_restart()
    });
    if !no_probe {
        let (foreign, f_out) = probe_foreign();
        let (domestic, d_out) = probe_domestic();
        val["probe"] = json!({
            "foreign": {
                "status": foreign,
                "http_code": f_out.http_code,
                "exit_code": f_out.exit_code,
                "time_s": f_out.time_total
            },
            "domestic": {
                "status": domestic,
                "http_code": d_out.http_code,
                "exit_code": d_out.exit_code,
                "time_s": d_out.time_total
            }
        });
    }
    if as_json {
        println!("{}", serde_json::to_string_pretty(&val).unwrap_or_default());
    } else {
        println!(
            "enabled={} xray={:?} xl_dns={:?} dnsmasq={:?} ports[23456={},7913={},3333={}]",
            enabled,
            xray_pid,
            xl_dns_pid,
            dnsmasq_pid,
            socks_listen,
            xl_dns_listen,
            redir_listen
        );
        if let Some(p) = val.get("probe") {
            println!(
                "国外: {} 国内: {}",
                p["foreign"]["status"].as_str().unwrap_or(""),
                p["domestic"]["status"].as_str().unwrap_or("")
            );
        }
    }
    Ok(())
}

fn append_log(line: &str) {
    if let Ok(mut f) = fs::OpenOptions::new()
        .create(true)
        .append(true)
        .open(WATCHDOG_LOG)
    {
        let _ = writeln!(f, "[{}] {}", unix_now(), line);
    }
}

fn read_last_restart() -> u64 {
    if let Ok(s) = fs::read_to_string(WATCHDOG_STATE) {
        for line in s.lines() {
            if let Some(v) = line.strip_prefix("last_restart=") {
                if let Ok(n) = v.trim().parse::<u64>() {
                    return n;
                }
            }
        }
    }
    0
}

fn write_last_restart(now: u64) {
    let _ = fs::write(WATCHDOG_STATE, format!("last_restart={}\n", now));
}

struct LockGuard {
    path: String,
}

impl LockGuard {
    fn acquire(path: &str) -> Option<Self> {
        let pid = std::process::id();
        for _ in 0..2 {
            match fs::OpenOptions::new()
                .write(true)
                .create_new(true)
                .open(path)
            {
                Ok(mut f) => {
                    let _ = write!(f, "{}", pid);
                    return Some(LockGuard {
                        path: path.to_string(),
                    });
                }
                Err(_) => {
                    // stale lock older than 120s can be removed
                    let stale = fs::metadata(path)
                        .and_then(|m| m.modified())
                        .ok()
                        .and_then(|t| t.elapsed().ok())
                        .map(|d| d > Duration::from_secs(120))
                        .unwrap_or(false);
                    if stale {
                        let _ = fs::remove_file(path);
                    } else {
                        return None;
                    }
                }
            }
        }
        None
    }
}

impl Drop for LockGuard {
    fn drop(&mut self) {
        let _ = fs::remove_file(&self.path);
    }
}

#[derive(Clone, Debug)]
pub struct WatchdogOptions {
    pub interval: u64,
    pub cooldown: u64,
    pub quiet: bool,
    pub no_restart: bool,
    pub daemon: bool,
    pub config_script: String,
}

impl Default for WatchdogOptions {
    fn default() -> Self {
        WatchdogOptions {
            interval: 60,
            cooldown: 300,
            quiet: false,
            no_restart: false,
            daemon: false,
            config_script: "/koolshare/xraylite/xraylite_config.sh".to_string(),
        }
    }
}

/// Returns (healthy, reason).
fn check_runtime() -> (bool, String) {
    let xray = find_pid("xray");
    let xl_dns = find_pid("xl_dns");
    let socks = tcp_listening(SOCKS_PORT);
    let dns_tcp = tcp_listening(XL_DNS_PORT);
    let mut issues = Vec::new();
    if xray.is_none() {
        issues.push("xray 进程缺失".to_string());
    }
    if xl_dns.is_none() {
        issues.push("xl_dns 进程缺失".to_string());
    }
    if !socks {
        issues.push(format!("{} TCP 未监听", SOCKS_PORT));
    }
    if !dns_tcp {
        issues.push(format!("{} TCP 未监听", XL_DNS_PORT));
    }
    if issues.is_empty() {
        (true, String::new())
    } else {
        (false, issues.join("；"))
    }
}

pub fn watchdog_once(opts: &WatchdogOptions) -> bool {
    // Only act when plugin is enabled in dbus.
    if Store::dbus_get_raw("xraylite_basic_enable") != "1" {
        return true;
    }
    let (healthy, reason) = check_runtime();
    if healthy {
        if !opts.quiet {
            println!("watchdog: healthy");
        }
        return true;
    }
    if !opts.quiet {
        println!("watchdog: unhealthy: {}", reason);
    }
    let _lock = match LockGuard::acquire(WATCHDOG_LOCK) {
        Some(l) => l,
        None => return false,
    };
    let now = unix_now();
    let last = read_last_restart();
    if last > 0 && now >= last && now - last < opts.cooldown {
        let msg = format!(
            "unhealthy [{}] but restart cooldown active ({}s left)",
            reason,
            opts.cooldown - (now - last)
        );
        if !opts.quiet {
            println!("watchdog: {}", msg);
        }
        return false;
    }
    if opts.no_restart {
        append_log(&format!("unhealthy [{}]; --no-restart set, not restarting", reason));
        if !opts.quiet {
            println!("watchdog: would restart (--no-restart)");
        }
        return false;
    }
    write_last_restart(now);
    let script = opts.config_script.replace('\'', "'\\''");
    let cmdline = format!(
        "sh '{}' restart >> '{}' 2>&1 &",
        script, WATCHDOG_LOG
    );
    let log_msg = format!("unhealthy [{}]; triggering plugin restart", reason);
    append_log(&log_msg);
    if !opts.quiet {
        println!("watchdog: {}", log_msg);
    }
    match Command::new("/bin/sh").arg("-c").arg(&cmdline).spawn() {
        Ok(mut child) => {
            let _ = child.wait();
        }
        Err(e) => {
            append_log(&format!("failed to spawn restart: {}", e));
        }
    }
    false
}

pub fn cmd_watchdog(opts: &WatchdogOptions) -> Result<(), String> {
    if opts.daemon {
        loop {
            let _ = watchdog_once(opts);
            std::thread::sleep(Duration::from_secs(opts.interval.max(5)));
        }
    } else {
        let _ = watchdog_once(opts);
        Ok(())
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::netprobe::CurlOutput;

    fn co(rc: i32, code: &str, t: f64) -> CurlOutput {
        CurlOutput { exit_code: rc, http_code: code.into(), time_total: t }
    }

    #[test]
    fn foreign_status_text() {
        assert_eq!(format_foreign(&co(0, "204", 0.123)), "正常（123ms）");
        assert_eq!(format_foreign(&co(7, "000", 0.0)), "异常（代理无响应）");
        assert_eq!(format_foreign(&co(0, "", 0.0)), "异常（代理无响应）");
        assert_eq!(format_foreign(&co(0, "403", 0.05)), "异常（HTTP 403）");
    }

    #[test]
    fn domestic_status_text() {
        assert_eq!(format_domestic(&co(0, "204", 0.054)), "正常（54ms）");
        assert_eq!(format_domestic(&co(28, "000", 6.0)), "异常（无响应）");
        assert_eq!(format_domestic(&co(0, "502", 0.2)), "异常（HTTP 502）");
    }
}
