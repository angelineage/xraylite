mod config;
mod dns;
mod doh;
mod logger;
mod resolver;
mod rules;
mod upstream;

use crate::config::Config;
use crate::logger::Logger;
use crate::resolver::Resolver;
use std::sync::Arc;
use std::time::Duration;
use tokio::io::{AsyncReadExt, AsyncWriteExt};
use tokio::net::{TcpListener, UdpSocket};

fn usage() {
    eprintln!(
        "xl_dns {}\nUsage: xl_dns -c <config.json> [--check]\n       xl_dns -V\n",
        env!("CARGO_PKG_VERSION")
    );
}

#[tokio::main(flavor = "multi_thread", worker_threads = 2)]
async fn main() {
    let args: Vec<String> = std::env::args().collect();
    let mut config_path: Option<String> = None;
    let mut check_only = false;
    let mut i = 1;
    while i < args.len() {
        match args[i].as_str() {
            "-V" | "--version" => {
                println!("xl_dns {}", env!("CARGO_PKG_VERSION"));
                return;
            }
            "-h" | "--help" => {
                usage();
                return;
            }
            "-c" | "--config" => {
                i += 1;
                if i >= args.len() {
                    usage();
                    std::process::exit(2);
                }
                config_path = Some(args[i].clone());
            }
            "--check" => check_only = true,
            other => {
                eprintln!("unknown argument: {}", other);
                usage();
                std::process::exit(2);
            }
        }
        i += 1;
    }
    let config_path = match config_path {
        Some(p) => p,
        None => {
            usage();
            std::process::exit(2);
        }
    };

    #[allow(deprecated)] // ring provider is required for static musl ARM builds
    let _ = rustls::crypto::ring::default_provider().install_default();

    let cfg = match Config::load(&config_path) {
        Ok(c) => c,
        Err(e) => {
            eprintln!("xl_dns: {}", e);
            std::process::exit(1);
        }
    };
    let log_file = cfg.log_file.clone();
    let verbose = cfg.verbose;
    let listens = cfg.listen.clone();
    let logger = Arc::new(Logger::new(&log_file, verbose));
    let resolver = match Resolver::new(cfg, logger.clone()) {
        Ok(r) => r,
        Err(e) => {
            let msg = format!("init failed: {}", e);
            logger.warn(&msg);
            eprintln!("xl_dns: {}", msg);
            std::process::exit(1);
        }
    };
    let summary = resolver.summary();
    println!("xl_dns starting: {}", summary);
    logger.info(&format!("xl_dns {} starting: {}", env!("CARGO_PKG_VERSION"), summary));
    if check_only {
        println!("config OK");
        return;
    }

    let mut bound = 0usize;
    for addr in &listens {
        let udp = match UdpSocket::bind(addr).await {
            Ok(s) => Arc::new(s),
            Err(e) => {
                let msg = format!("bind udp {} failed: {}", addr, e);
                logger.warn(&msg);
                eprintln!("xl_dns: {}", msg);
                std::process::exit(1);
            }
        };
        let tcp = match TcpListener::bind(addr).await {
            Ok(l) => l,
            Err(e) => {
                let msg = format!("bind tcp {} failed: {}", addr, e);
                logger.warn(&msg);
                eprintln!("xl_dns: {}", msg);
                std::process::exit(1);
            }
        };
        bound += 1;
        logger.info(&format!("listening on {}/udp + tcp", addr));

        // UDP server
        {
            let resolver = resolver.clone();
            let sock = udp.clone();
            tokio::spawn(async move {
                let mut buf = vec![0u8; 4096];
                loop {
                    match sock.recv_from(&mut buf).await {
                        Ok((n, peer)) => {
                            if n == 0 {
                                continue;
                            }
                            let query = buf[..n].to_vec();
                            let resolver = resolver.clone();
                            let sock = sock.clone();
                            tokio::spawn(async move {
                                if let Some(resp) = resolver.handle_query(&query).await {
                                    let _ = sock.send_to(&resp, peer).await;
                                }
                            });
                        }
                        Err(_) => {
                            tokio::time::sleep(Duration::from_millis(20)).await;
                        }
                    }
                }
            });
        }

        // TCP server
        {
            let resolver = resolver.clone();
            tokio::spawn(async move {
                loop {
                    match tcp.accept().await {
                        Ok((mut stream, _peer)) => {
                            let resolver = resolver.clone();
                            tokio::spawn(async move {
                                let _ = stream.set_nodelay(true);
                                loop {
                                    let mut lenb = [0u8; 2];
                                    match tokio::time::timeout(
                                        Duration::from_secs(15),
                                        stream.read_exact(&mut lenb),
                                    )
                                    .await
                                    {
                                        Ok(Ok(_)) => {}
                                        _ => break,
                                    }
                                    let len = u16::from_be_bytes(lenb) as usize;
                                    if len == 0 || len > 65535 {
                                        break;
                                    }
                                    let mut query = vec![0u8; len];
                                    match tokio::time::timeout(
                                        Duration::from_secs(15),
                                        stream.read_exact(&mut query),
                                    )
                                    .await
                                    {
                                        Ok(Ok(_)) => {}
                                        _ => break,
                                    }
                                    let resp = match resolver.handle_query(&query).await {
                                        Some(r) if !r.is_empty() => r,
                                        _ => break,
                                    };
                                    let mut frame = Vec::with_capacity(2 + resp.len());
                                    frame.extend_from_slice(&(resp.len() as u16).to_be_bytes());
                                    frame.extend_from_slice(&resp);
                                    if stream.write_all(&frame).await.is_err() {
                                        break;
                                    }
                                    if stream.flush().await.is_err() {
                                        break;
                                    }
                                }
                            });
                        }
                        Err(_) => {
                            tokio::time::sleep(Duration::from_millis(50)).await;
                        }
                    }
                }
            });
        }
    }
    if bound == 0 {
        eprintln!("xl_dns: no listen address");
        std::process::exit(1);
    }
    logger.info("xl_dns ready");
    loop {
        tokio::time::sleep(Duration::from_secs(3600)).await;
    }
}
