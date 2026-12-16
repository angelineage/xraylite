mod dnsplan;
mod health;
mod links;
mod netprobe;
mod nodejson;
mod render;
mod rules;
mod store;
mod util;
mod webtest;

use serde_json::Value;
use std::fs;
use std::io::Write;
use std::path::Path;
use store::Store;
use util::sh_quote;

fn usage() {
    eprintln!(
        "xlctl {}\n\
Usage:\n\
  xlctl -V | -h\n\
  xlctl parse-link <vmess|vless|trojan> <link-or-base64-payload>\n\
  xlctl json-server <file|->\n\
  xlctl render [--kind auto|xray|trojan|trojango] --output <file|-> [--tmp <file>] [--settings <json>]\n\
  xlctl render --webtest-node <N> --port <P> --output <file|-> [--log <path>] [--settings <json>]\n\
  xlctl webtest [--node <N>] [--url <url>] [--jobs <n>] [--no-dbus] [--settings <json>] [--xray-bin <path>]\n\
  xlctl rules nat-base [--mangle]\n\
  xlctl health [--write-dbus] [--json]\n\
  xlctl status [--json] [--no-probe]\n\
  xlctl watchdog [--once|--daemon] [--interval <sec>] [--cooldown <sec>] [--quiet] [--no-restart] [--config-script <path>]\n",
        env!("CARGO_PKG_VERSION")
    );
}

fn take_arg(args: &[String], i: &mut usize, name: &str) -> Result<String, String> {
    *i += 1;
    args.get(*i)
        .cloned()
        .ok_or_else(|| format!("missing value for {}", name))
}

fn write_output(path: &str, value: &Value) -> Result<(), String> {
    let text = serde_json::to_string_pretty(value).map_err(|e| format!("serialize json: {}", e))?;
    write_text_output_mode(path, &(text + "\n"), 0o600)
}

fn write_text_output(path: &str, text: &str) -> Result<(), String> {
    write_text_output_mode(path, text, 0o600)
}

fn write_text_output_mode(path: &str, text: &str, mode: u32) -> Result<(), String> {
    if path == "-" {
        print!("{}", text);
        return Ok(());
    }
    let p = Path::new(path);
    let mut f = fs::File::create(p).map_err(|e| format!("create {}: {}", path, e))?;
    f.write_all(text.as_bytes())
        .map_err(|e| format!("write {}: {}", path, e))?;
    #[cfg(unix)]
    {
        use std::os::unix::fs::PermissionsExt;
        let _ = fs::set_permissions(p, fs::Permissions::from_mode(mode));
    }
    Ok(())
}

fn cmd_parse_link(args: &[String]) -> Result<(), String> {
    if args.len() < 2 {
        return Err("usage: xlctl parse-link <vmess|vless|trojan> <link>".to_string());
    }
    let kind = &args[0];
    let link = &args[1];
    let pairs = links::parse_link(kind, link)?;
    let mut out = String::new();
    for (k, v) in pairs {
        out.push_str(&k);
        out.push('=');
        out.push_str(&sh_quote(&v));
        out.push('\n');
    }
    print!("{}", out);
    Ok(())
}

fn cmd_json_server(args: &[String]) -> Result<(), String> {
    let path = args
        .first()
        .ok_or_else(|| "usage: xlctl json-server <file|->".to_string())?;
    let text = if path == "-" {
        let mut s = String::new();
        std::io::Read::read_to_string(&mut std::io::stdin(), &mut s)
            .map_err(|e| format!("read stdin: {}", e))?;
        s
    } else {
        fs::read_to_string(path).map_err(|e| format!("read {}: {}", path, e))?
    };
    let parsed = nodejson::extract_server(&text);
    match &parsed {
        Ok((protocol, server)) => {
            println!("node_protocol={}", sh_quote(protocol));
            println!("node_server={}", sh_quote(server));
            Ok(())
        }
        Err(e) => {
            // Keep the shell contract valid even on malformed JSON.
            println!("node_protocol=''");
            println!("node_server=''");
            Err(e.clone())
        }
    }
}

fn cmd_render(args: &[String]) -> Result<(), String> {
    let mut kind = "auto".to_string();
    let mut output: Option<String> = None;
    let mut tmp: Option<String> = None;
    let mut settings: Option<String> = None;
    let mut webtest_node: Option<String> = None;
    let mut port: Option<u16> = None;
    let mut log_path: Option<String> = None;
    let mut i = 0usize;
    while i < args.len() {
        match args[i].as_str() {
            "--kind" => kind = take_arg(args, &mut i, "--kind")?,
            "--output" | "-o" => output = Some(take_arg(args, &mut i, "--output")?),
            "--tmp" => tmp = Some(take_arg(args, &mut i, "--tmp")?),
            "--settings" => settings = Some(take_arg(args, &mut i, "--settings")?),
            "--webtest-node" => webtest_node = Some(take_arg(args, &mut i, "--webtest-node")?),
            "--port" => {
                let p = take_arg(args, &mut i, "--port")?;
                port = Some(p.parse::<u16>().map_err(|_| format!("invalid port: {}", p))?);
            }
            "--log" => log_path = Some(take_arg(args, &mut i, "--log")?),
            other => return Err(format!("render: unknown argument {}", other)),
        }
        i += 1;
    }
    let output = output.ok_or_else(|| "render requires --output <file|->".to_string())?;
    let st = match &settings {
        Some(p) => Store::from_json_file(p)?,
        None => {
            if webtest_node.is_some() {
                Store::from_dbus("xraylite_conf_")
            } else {
                Store::from_dbus("xraylite_basic_")
            }
        }
    };
    let value = if let Some(nu) = webtest_node {
        let p = port.unwrap_or(23458);
        let lp = log_path.unwrap_or_else(|| format!("/tmp/v2ray_webtest_log.log"));
        render::render_node_webtest(&st, &nu, p, &lp)?
    } else {
        render::render_runtime_with_kind(&st, &kind)?
    };
    if let Some(t) = &tmp {
        if t != &output {
            write_output(t, &value)?;
        }
    }
    write_output(&output, &value)?;
    Ok(())
}

fn cmd_webtest(args: &[String]) -> Result<(), String> {
    let mut node: Option<String> = None;
    let mut url: Option<String> = None;
    let mut jobs = std::env::var("XLCTL_WEBTEST_JOBS")
        .ok()
        .and_then(|v| v.parse::<usize>().ok())
        .unwrap_or(2);
    let mut write_dbus = true;
    let mut settings: Option<String> = None;
    let mut xray_bin = std::env::var("XLCTL_XRAY")
        .ok()
        .filter(|v| !v.trim().is_empty())
        .unwrap_or_else(|| "/koolshare/bin/xray".to_string());
    let mut i = 0usize;
    while i < args.len() {
        match args[i].as_str() {
            "--node" => node = Some(take_arg(args, &mut i, "--node")?),
            "--url" => url = Some(take_arg(args, &mut i, "--url")?),
            "--jobs" => {
                let j = take_arg(args, &mut i, "--jobs")?;
                jobs = j.parse::<usize>().map_err(|_| format!("invalid jobs: {}", j))?;
            }
            "--no-dbus" => write_dbus = false,
            "--settings" => settings = Some(take_arg(args, &mut i, "--settings")?),
            "--xray-bin" => xray_bin = take_arg(args, &mut i, "--xray-bin")?,
            other => return Err(format!("webtest: unknown argument {}", other)),
        }
        i += 1;
    }
    let st = match &settings {
        Some(p) => Store::from_json_file(p)?,
        None => Store::from_dbus("xraylite_conf_"),
    };
    webtest::run_webtest(
        std::sync::Arc::new(st),
        webtest::WebtestOptions {
            node,
            url,
            jobs,
            write_dbus,
            xray_bin,
        },
    )
}

fn cmd_rules(args: &[String]) -> Result<(), String> {
    match args.first().map(|s| s.as_str()) {
        Some("nat-base") => {
            let mut mangle = false;
            for a in &args[1..] {
                match a.as_str() {
                    "--mangle" => mangle = true,
                    other => return Err(format!("rules nat-base: unknown argument {}", other)),
                }
            }
            print!("{}", rules::render_nat_base_script(mangle));
            Ok(())
        }
        Some("dnsmasq") => cmd_rules_dnsmasq(&args[1..]),
        _ => Err(
            "usage: xlctl rules nat-base [--mangle] | xlctl rules dnsmasq --mode <m> --cdn <ip> [...]"
                .to_string(),
        ),
    }
}

fn cmd_rules_dnsmasq(args: &[String]) -> Result<(), String> {
    let mut mode = String::new();
    let mut cdn = String::new();
    let mut foreign_dns = String::new();
    let mut direct_user = String::new();
    let mut dnsf_port = "7913".to_string();
    let mut dnsc_port = "53".to_string();
    let mut acl_chn = false;
    let mut acl_all = false;
    let mut cdn_file = "/koolshare/xraylite/rules/cdn.txt".to_string();
    let mut wblist_out = "/tmp/wblist.conf".to_string();
    let mut cdn_out = "/tmp/xlcdn.conf".to_string();
    let mut custom_out = "/tmp/custom.conf".to_string();
    let mut i = 0usize;
    while i < args.len() {
        match args[i].as_str() {
            "--mode" => mode = take_arg(args, &mut i, "--mode")?,
            "--cdn" => cdn = take_arg(args, &mut i, "--cdn")?,
            "--foreign-dns" => foreign_dns = take_arg(args, &mut i, "--foreign-dns")?,
            "--direct-user" => direct_user = take_arg(args, &mut i, "--direct-user")?,
            "--dnsf-port" => dnsf_port = take_arg(args, &mut i, "--dnsf-port")?,
            "--dnsc-port" => dnsc_port = take_arg(args, &mut i, "--dnsc-port")?,
            "--acl-chn" => {
                acl_chn = take_arg(args, &mut i, "--acl-chn")? == "1";
            }
            "--acl-all" => {
                acl_all = take_arg(args, &mut i, "--acl-all")? == "1";
            }
            "--cdn-file" => cdn_file = take_arg(args, &mut i, "--cdn-file")?,
            "--wblist-out" => wblist_out = take_arg(args, &mut i, "--wblist-out")?,
            "--cdn-out" => cdn_out = take_arg(args, &mut i, "--cdn-out")?,
            "--custom-out" => custom_out = take_arg(args, &mut i, "--custom-out")?,
            other => return Err(format!("rules dnsmasq: unknown argument {}", other)),
        }
        i += 1;
    }
    if mode.is_empty() {
        return Err("rules dnsmasq requires --mode".to_string());
    }
    if cdn.is_empty() {
        return Err("rules dnsmasq requires --cdn".to_string());
    }
    let st = Store::from_dbus("xraylite");
    let cdn_content = fs::read_to_string(&cdn_file).unwrap_or_default();
    let plan = dnsplan::plan_dnsmasq(
        &st,
        &dnsplan::DnsmasqOptions {
            mode,
            cdn,
            foreign_dns,
            direct_user,
            dnsf_port,
            dnsc_port,
            acl_chn,
            acl_all,
            cdn_file_content: cdn_content,
        },
    );
    for w in &plan.warnings {
        println!("!! {}", w);
    }
    if let Some(s) = &plan.custom {
        write_text_output_mode(&custom_out, s, 0o644)?;
    }
    if let Some(s) = &plan.wblist {
        write_text_output_mode(&wblist_out, s, 0o644)?;
    }
    if let Some(s) = &plan.xlcdn {
        write_text_output_mode(&cdn_out, s, 0o644)?;
    }
    Ok(())
}

fn cmd_health(args: &[String]) -> Result<(), String> {
    let mut write = false;
    let mut json = false;
    for a in args {
        match a.as_str() {
            "--write-dbus" => write = true,
            "--json" => json = true,
            other => return Err(format!("health: unknown argument {}", other)),
        }
    }
    health::cmd_health(write, json)
}

fn cmd_status(args: &[String]) -> Result<(), String> {
    let mut json = false;
    let mut no_probe = false;
    for a in args {
        match a.as_str() {
            "--json" => json = true,
            "--no-probe" => no_probe = true,
            other => return Err(format!("status: unknown argument {}", other)),
        }
    }
    health::cmd_status(json, no_probe)
}

fn cmd_watchdog(args: &[String]) -> Result<(), String> {
    let mut opts = health::WatchdogOptions::default();
    let mut i = 0usize;
    while i < args.len() {
        match args[i].as_str() {
            "--once" => opts.daemon = false,
            "--daemon" => opts.daemon = true,
            "--quiet" => opts.quiet = true,
            "--no-restart" => opts.no_restart = true,
            "--interval" => {
                let v = take_arg(args, &mut i, "--interval")?;
                opts.interval = v.parse().map_err(|_| format!("invalid interval: {}", v))?;
            }
            "--cooldown" => {
                let v = take_arg(args, &mut i, "--cooldown")?;
                opts.cooldown = v.parse().map_err(|_| format!("invalid cooldown: {}", v))?;
            }
            "--config-script" => opts.config_script = take_arg(args, &mut i, "--config-script")?,
            other => return Err(format!("watchdog: unknown argument {}", other)),
        }
        i += 1;
    }
    health::cmd_watchdog(&opts)
}

fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    if args.is_empty() {
        usage();
        std::process::exit(2);
    }
    let res = match args[0].as_str() {
        "-V" | "--version" => {
            println!("xlctl {}", env!("CARGO_PKG_VERSION"));
            Ok(())
        }
        "-h" | "--help" => {
            usage();
            Ok(())
        }
        "parse-link" => cmd_parse_link(&args[1..]),
        "json-server" => cmd_json_server(&args[1..]),
        "render" => cmd_render(&args[1..]),
        "webtest" => cmd_webtest(&args[1..]),
        "rules" => cmd_rules(&args[1..]),
        "health" => cmd_health(&args[1..]),
        "status" => cmd_status(&args[1..]),
        "watchdog" => cmd_watchdog(&args[1..]),
        other => Err(format!("unknown command: {}", other)),
    };
    if let Err(e) = res {
        eprintln!("xlctl: {}", e);
        std::process::exit(1);
    }
}
