use std::fs::{File, OpenOptions};
use std::io::Write;
use std::sync::Mutex;
use std::time::{SystemTime, UNIX_EPOCH};

pub struct Logger {
    file: Option<Mutex<File>>,
    pub verbose: bool,
}

impl Logger {
    pub fn new(path: &str, verbose: bool) -> Self {
        let file = if path.trim().is_empty() || path.trim() == "/dev/null" {
            None
        } else {
            OpenOptions::new()
                .create(true)
                .append(true)
                .open(path)
                .ok()
                .map(Mutex::new)
        };
        Logger { file, verbose }
    }

    fn write_line(&self, level: &str, msg: &str) {
        if level == "DEBUG" && !self.verbose {
            return;
        }
        let ts = SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .map(|d| d.as_secs())
            .unwrap_or(0);
        if let Some(f) = &self.file {
            if let Ok(mut guard) = f.lock() {
                let _ = writeln!(guard, "[{}] {} {}", ts, level, msg);
            }
        }
    }

    pub fn info(&self, msg: &str) {
        self.write_line("INFO", msg);
    }
    pub fn warn(&self, msg: &str) {
        self.write_line("WARN", msg);
    }
    #[allow(dead_code)]
    pub fn error(&self, msg: &str) {
        self.write_line("ERROR", msg);
    }
    pub fn debug(&self, msg: &str) {
        self.write_line("DEBUG", msg);
    }
}
