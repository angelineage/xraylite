use crate::netprobe::run_speed_test;
use crate::render::{config_has_observatory, render_node_webtest};
use crate::store::{dbus_remove, dbus_set, Store};
use std::collections::{BTreeSet, HashMap};
use std::fs;
use std::io::Write;
use std::net::TcpListener;
use std::net::TcpStream;
use std::path::PathBuf;
use std::process::{Child, Command, Stdio};
use std::sync::{Arc, Mutex};
use std::thread;
use std::time::Duration;

#[derive(Clone, Debug)]
pub struct WebtestOptions {
    pub node: Option<String>,
    pub url: Option<String>,
    pub jobs: usize,
    pub write_dbus: bool,
    pub xray_bin: String,
}

struct ChildGuard {
    child: Option<Child>,
    files: Vec<PathBuf>,
}

impl ChildGuard {
    fn new(files: Vec<PathBuf>) -> Self {
        ChildGuard { child: None, files }
    }
}

impl Drop for ChildGuard {
    fn drop(&mut self) {
        if let Some(mut c) = self.child.take() {
            let _ = c.kill();
            let _ = c.wait();
        }
        for f in &self.files {
            let _ = fs::remove_file(f);
        }
    }
}

fn pick_free_port() -> Result<u16, String> {
    let l = TcpListener::bind(("127.0.0.1", 0)).map_err(|e| format!("bind ephemeral: {}", e))?;
    let p = l.local_addr().map_err(|e| format!("local_addr: {}", e))?.port();
    drop(l);
    Ok(p)
}

fn write_private(path: &PathBuf, data: &[u8]) -> Result<(), String> {
    let mut f = fs::File::create(path).map_err(|e| format!("create {}: {}", path.display(), e))?;
    f.write_all(data)
        .map_err(|e| format!("write {}: {}", path.display(), e))?;
    #[cfg(unix)]
    {
        use std::os::unix::fs::PermissionsExt;
        let _ = fs::set_permissions(path, fs::Permissions::from_mode(0o600));
    }
    Ok(())
}

fn test_one_node(
    store: &Store,
    nu: &str,
    url: &str,
    xray_bin: &str,
) -> Result<String, String> {
    let mut last_err = String::new();
    for _attempt in 0..3 {
        let port = pick_free_port()?;
        let tag = format!("{}_{}", nu, port);
        let cfg_path = PathBuf::from(format!("/tmp/xraylite_webtest_{}.json", tag));
        let log_path = PathBuf::from(format!("/tmp/xraylite_webtest_{}.log", tag));
        let log_str = log_path.to_string_lossy().into_owned();
        let cfg = match render_node_webtest(store, nu, port, &log_str) {
            Ok(c) => c,
            Err(e) => return Err(format!("node {} render: {}", nu, e)),
        };
        let bytes = serde_json::to_vec_pretty(&cfg).map_err(|e| format!("serialize: {}", e))?;
        let mut guard = ChildGuard::new(vec![cfg_path.clone(), log_path.clone()]);
        write_private(&cfg_path, &bytes)?;
        let child = match Command::new(xray_bin)
            .arg("run")
            .arg(format!("-config={}", cfg_path.display()))
            .stdin(Stdio::null())
            .stdout(Stdio::null())
            .stderr(Stdio::null())
            .spawn()
        {
            Ok(c) => c,
            Err(e) => return Err(format!("spawn {}: {}", xray_bin, e)),
        };
        guard.child = Some(child);

        // Wait for SOCKS port readiness (max 20s) and fail fast if child exits.
        let mut ready = false;
        let mut exited = false;
        for _ in 0..400 {
            if let Some(child) = guard.child.as_mut() {
                match child.try_wait() {
                    Ok(Some(_)) => {
                        exited = true;
                        break;
                    }
                    Ok(None) => {}
                    Err(_) => {}
                }
            }
            if TcpStream::connect_timeout(
                &std::net::SocketAddr::from(([127, 0, 0, 1], port)),
                Duration::from_millis(150),
            )
            .is_ok()
            {
                ready = true;
                break;
            }
            thread::sleep(Duration::from_millis(50));
        }
        if !ready || exited {
            last_err = format!("node {} xray did not open port {} (exited={})", nu, port, exited);
            // guard drop kills and cleans; retry with another port
            continue;
        }
        if config_has_observatory(&cfg) {
            thread::sleep(Duration::from_secs(5));
        }
        // Old speed_test_curl starts with sleep 1 after startup.
        thread::sleep(Duration::from_secs(1));
        let result = run_speed_test(url, port);
        // guard drop performs kill/wait/cleanup
        return Ok(result);
    }
    Err(last_err)
}

pub fn run_webtest(store: Arc<Store>, opts: WebtestOptions) -> Result<(), String> {
    let test_node = store.get("xraylite_conf_test_node").trim().to_string();
    let mut nodes: Vec<String> = Vec::new();
    if let Some(n) = opts.node.as_ref() {
        nodes.push(n.clone());
    } else if !test_node.is_empty() && test_node != "0" {
        nodes.push(test_node);
    } else {
        let mut set = BTreeSet::new();
        for k in store.keys() {
            if let Some(suf) = k.strip_prefix("xraylite_conf_name_") {
                if !suf.is_empty() && suf.chars().all(|c| c.is_ascii_digit()) {
                    // lb nodes have no single outbound to test; skip them.
                    if store.get(&format!("xraylite_conf_kind_{}", suf)).trim() == "lb" {
                        continue;
                    }
                    if let Ok(n) = suf.parse::<u64>() {
                        set.insert(n);
                    }
                }
            }
        }
        nodes = set.into_iter().map(|n| n.to_string()).collect();
    }
    if nodes.is_empty() {
        return Err("没有可测试的节点".to_string());
    }

    if opts.write_dbus {
        for k in store.keys() {
            if k.starts_with("xraylite_conf_webtest_") {
                let _ = dbus_remove(&k);
            }
        }
    }

    let url = match opts.url.clone() {
        Some(u) if !u.trim().is_empty() => u,
        _ => {
            let td = store.get("xraylite_conf_test_domain");
            match td.trim() {
                "https://www.google.com.hk/" => "https://www.google.com/generate_204".to_string(),
                "https://www.gstatic.com/generate_204" => {
                    "https://www.gstatic.com/generate_204".to_string()
                }
                _ => "https://www.google.com/generate_204".to_string(),
            }
        }
    };

    let jobs = opts.jobs.clamp(1, 8).min(nodes.len());
    let queue = Arc::new(Mutex::new(nodes.iter().cloned().collect::<std::collections::VecDeque<_>>()));
    let results: Arc<Mutex<HashMap<String, String>>> = Arc::new(Mutex::new(HashMap::new()));
    let store = Arc::new(store);

    let mut handles = Vec::new();
    for _ in 0..jobs {
        let q = queue.clone();
        let res = results.clone();
        let st = store.clone();
        let u = url.clone();
        let xb = opts.xray_bin.clone();
        handles.push(thread::spawn(move || loop {
            let nu = {
                let mut guard = match q.lock() {
                    Ok(g) => g,
                    Err(_) => break,
                };
                guard.pop_front()
            };
            let nu = match nu {
                Some(n) => n,
                None => break,
            };
            let result = match test_one_node(&st, &nu, &u, &xb) {
                Ok(r) => r,
                Err(e) => {
                    eprintln!("webtest node {}: {}", nu, e);
                    "failed".to_string()
                }
            };
            if let Ok(mut m) = res.lock() {
                m.insert(nu, result);
            }
        }));
    }
    for h in handles {
        let _ = h.join();
    }

    let map = results.lock().map_err(|_| "results lock poisoned".to_string())?.clone();
    for nu in &nodes {
        if let Some(r) = map.get(nu) {
            println!("node {}: {}", nu, r);
            if opts.write_dbus {
                let key = format!("xraylite_conf_webtest_{}", nu);
                if let Err(e) = dbus_set(&key, r) {
                    eprintln!("{}", e);
                }
            }
        }
    }
    Ok(())
}
