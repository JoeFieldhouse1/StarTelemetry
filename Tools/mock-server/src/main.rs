//! star-telemetry-mock: the SDK's mock telemetry server on a fixed port.
//!
//! The SDK's `MockServer` binds a random loopback port. This wrapper starts it, then forwards
//! a fixed address (default 127.0.0.1:2942, like the game) to it, so the Swift CLI, the iOS
//! Simulator, or (with --bind 0.0.0.0) an iPhone on the same network can connect to it.
//!
//!   cargo run --release -- [--port 2942] [--bind 127.0.0.1] [--passphrase test-passphrase]
//!                          [--replay capture.pb] [--interval-ms 50] [--no-actions]
//!   cargo run --release -- --write-capture scenario.pb

mod scenario;

use std::{path::PathBuf, process::exit, time::Duration};

use sc_telemetry_mock::{ListActions, MockServer};
use sc_telemetry_proto::v1::TriggerableAction;
use tokio::net::{TcpListener, TcpStream};

struct Options {
    port: u16,
    bind: String,
    passphrase: String,
    replay: Option<PathBuf>,
    write_capture: Option<PathBuf>,
    interval_ms: u64,
    actions: bool,
}

fn usage() -> ! {
    eprintln!(
        "Usage: star-telemetry-mock [--port N] [--bind ADDR] [--passphrase P] [--replay FILE]\n\
         \x20                          [--interval-ms N] [--no-actions] [--write-capture FILE]\n\
         Defaults: --port 2942 --bind 127.0.0.1 --passphrase test-passphrase --interval-ms 50"
    );
    exit(2)
}

fn parse() -> Options {
    let mut options = Options {
        port: 2942,
        bind: "127.0.0.1".into(),
        passphrase: "test-passphrase".into(),
        replay: None,
        write_capture: None,
        interval_ms: 50,
        actions: true,
    };
    let mut args = std::env::args().skip(1);
    while let Some(arg) = args.next() {
        let mut value = || args.next().unwrap_or_else(|| usage());
        match arg.as_str() {
            "--port" => options.port = value().parse().unwrap_or_else(|_| usage()),
            "--bind" => options.bind = value(),
            "--passphrase" => options.passphrase = value(),
            "--replay" => options.replay = Some(value().into()),
            "--write-capture" => options.write_capture = Some(value().into()),
            "--interval-ms" => options.interval_ms = value().parse().unwrap_or_else(|_| usage()),
            "--no-actions" => options.actions = false,
            "-h" | "--help" => usage(),
            other => {
                eprintln!("Unknown option {other}");
                usage()
            }
        }
    }
    options
}

fn sample_actions() -> Vec<TriggerableAction> {
    [
        ("v_ifcs_reset_gmeter_max", "spaceship_general", false),
        ("v_toggle_landing_system", "spaceship_general", false),
        ("v_master_mode_set_scm", "spaceship_general", false),
        ("v_master_mode_set_stealth", "spaceship_general", false),
        ("v_lights", "spaceship_general", false),
        ("v_invoke_ping", "spaceship_radar", true),
    ]
    .into_iter()
    .map(|(name, category, holdable)| TriggerableAction {
        action_name: name.into(),
        category: category.into(),
        holdable,
    })
    .collect()
}

#[tokio::main]
async fn main() {
    let options = parse();

    if let Some(path) = &options.write_capture {
        let frames = scenario::frames(options.interval_ms);
        if let Err(error) = sc_telemetry_mock::capture::write_file(path, &frames) {
            eprintln!("Can't write {}: {error}", path.display());
            exit(1);
        }
        println!("Wrote {} frames to {}", frames.len(), path.display());
        return;
    }

    let mut builder = MockServer::builder()
        .interval(Duration::from_millis(options.interval_ms))
        .passphrase(options.passphrase.clone());
    builder = match &options.replay {
        Some(path) => builder.replay_file(path),
        None => builder.frames(scenario::frames(options.interval_ms)),
    };
    if options.actions {
        builder = builder.list_actions(ListActions::Ok(sample_actions()));
    }
    let mock = builder.start().await;
    let upstream = mock.addr();

    let listen = format!("{}:{}", options.bind, options.port);
    let listener = match TcpListener::bind(&listen).await {
        Ok(listener) => listener,
        Err(error) => {
            eprintln!("Can't listen on {listen}: {error}");
            exit(1);
        }
    };
    println!("Mock telemetry on {listen} (passphrase: {})", options.passphrase);
    match &options.replay {
        Some(path) => println!("Replaying {}", path.display()),
        None => println!("Serving the scripted session ({} frames)", scenario::frames(options.interval_ms).len()),
    }
    println!("Each new stream starts at the first frame; after the last, it repeats that frame. Ctrl-C to stop.");

    loop {
        tokio::select! {
            accepted = listener.accept() => {
                let Ok((mut inbound, peer)) = accepted else { continue };
                println!("Client connected: {peer}");
                tokio::spawn(async move {
                    match TcpStream::connect(upstream).await {
                        Ok(mut outbound) => {
                            let _ = tokio::io::copy_bidirectional(&mut inbound, &mut outbound).await;
                        }
                        Err(error) => eprintln!("Can't reach the mock: {error}"),
                    }
                    println!("Client disconnected: {peer}");
                });
            }
            _ = tokio::signal::ctrl_c() => break,
        }
    }
    let counters = mock.counters();
    println!("Stopping. {counters:?}");
    mock.shutdown().await;
}
