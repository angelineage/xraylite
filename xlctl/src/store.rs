use crate::util::{trim_newline, value_to_string};
use std::collections::HashMap;
use std::process::Command;
use std::sync::Mutex;

/// Key/value settings source. Default implementation is backed by koolshare `dbus`.
/// `dbus list <prefix>` omits sensitive keys (password / custom v2ray_json), so those
/// are fetched on demand with `dbus get`.
pub struct Store {
    map: HashMap<String, String>,
    use_dbus: bool,
    secret_cache: Mutex<HashMap<String, String>>,
}

fn is_secret_key(key: &str) -> bool {
    key.contains("password")
        || key.ends_with("v2ray_json")
        || key.contains("v2ray_json_")
        || key.ends_with("dnsmasq")
}

impl Store {
    pub fn from_dbus(prefix: &str) -> Self {
        let mut map = HashMap::new();
        if let Ok(out) = Command::new("dbus").arg("list").arg(prefix).output() {
            if out.status.success() {
                let text = String::from_utf8_lossy(&out.stdout);
                for line in text.lines() {
                    if let Some((k, v)) = line.split_once('=') {
                        map.insert(k.to_string(), v.to_string());
                    }
                }
            }
        }
        Store {
            map,
            use_dbus: true,
            secret_cache: Mutex::new(HashMap::new()),
        }
    }

    pub fn from_map(map: HashMap<String, String>) -> Self {
        Store {
            map,
            use_dbus: false,
            secret_cache: Mutex::new(HashMap::new()),
        }
    }

    pub fn from_json_file(path: &str) -> Result<Self, String> {
        let raw = std::fs::read_to_string(path)
            .map_err(|e| format!("read settings {}: {}", path, e))?;
        let v: serde_json::Value =
            serde_json::from_str(&raw).map_err(|e| format!("parse settings {}: {}", path, e))?;
        let obj = v
            .as_object()
            .ok_or_else(|| "settings JSON must be an object".to_string())?;
        let mut map = HashMap::new();
        for (k, val) in obj {
            map.insert(k.clone(), value_to_string(val));
        }
        Ok(Store::from_map(map))
    }

    pub fn dbus_get_raw(key: &str) -> String {
        Command::new("dbus")
            .arg("get")
            .arg(key)
            .output()
            .ok()
            .filter(|o| o.status.success())
            .map(|o| trim_newline(&String::from_utf8_lossy(&o.stdout)))
            .unwrap_or_default()
    }

    pub fn get(&self, key: &str) -> String {
        if let Some(v) = self.map.get(key) {
            return v.clone();
        }
        if self.use_dbus && is_secret_key(key) {
            if let Ok(cache) = self.secret_cache.lock() {
                if let Some(v) = cache.get(key) {
                    return v.clone();
                }
            }
            let v = Self::dbus_get_raw(key);
            if let Ok(mut cache) = self.secret_cache.lock() {
                cache.insert(key.to_string(), v.clone());
            }
            return v;
        }
        String::new()
    }

    pub fn get_b64_decoded(&self, key: &str) -> String {
        let raw = self.get(key);
        if raw.trim().is_empty() {
            return String::new();
        }
        match crate::util::b64_decode_flexible(&raw) {
            Ok(bytes) => String::from_utf8_lossy(&bytes).into_owned(),
            Err(_) => raw,
        }
    }

    pub fn keys(&self) -> Vec<String> {
        self.map.keys().cloned().collect()
    }
}

pub fn dbus_set(key: &str, value: &str) -> Result<(), String> {
    let out = Command::new("dbus")
        .arg("set")
        .arg(format!("{}={}", key, value))
        .output()
        .map_err(|e| format!("dbus set {}: {}", key, e))?;
    if out.status.success() {
        Ok(())
    } else {
        Err(format!(
            "dbus set {} failed: {}",
            key,
            String::from_utf8_lossy(&out.stderr).trim()
        ))
    }
}

pub fn dbus_remove(key: &str) -> Result<(), String> {
    let out = Command::new("dbus")
        .arg("remove")
        .arg(key)
        .output()
        .map_err(|e| format!("dbus remove {}: {}", key, e))?;
    if out.status.success() {
        Ok(())
    } else {
        Err(format!(
            "dbus remove {} failed: {}",
            key,
            String::from_utf8_lossy(&out.stderr).trim()
        ))
    }
}
