#![cfg_attr(all(windows, not(debug_assertions)), windows_subsystem = "windows")]

use anyhow::Result;
use openwasd_engine::ipc::{run_server, DEFAULT_IPC_PORT};
use openwasd_engine::storage::ProfileStore;
use tracing_subscriber::EnvFilter;

#[tokio::main(flavor = "current_thread")]
async fn main() -> Result<()> {
    tracing_subscriber::fmt()
        .with_env_filter(
            EnvFilter::try_from_default_env().unwrap_or_else(|_| EnvFilter::new("info")),
        )
        .init();

    let mut port = DEFAULT_IPC_PORT;
    let args: Vec<String> = std::env::args().collect();
    if let Some(pos) = args.iter().position(|a| a == "--port") {
        if let Some(p) = args.get(pos + 1).and_then(|s| s.parse::<u16>().ok()) {
            port = p;
        }
    }

    let store = ProfileStore::open_default()?;
    run_server(port, store).await
}
