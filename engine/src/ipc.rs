use crate::controllers::simulated_stadia_device;
use crate::model::{
    ControllerInputState, DeviceInfo, RemapProfile, SystemHealth, VirtualOutputFrame,
};
use crate::platform::{create_platform_backend, PlatformBackend};
use crate::remapper::RemapEngine;
use crate::storage::ProfileStore;
use anyhow::Result;
use futures_util::{SinkExt, StreamExt};
use serde::{Deserialize, Serialize};
use std::sync::{Arc, Mutex};
use std::time::{Duration, Instant};
use tokio::net::{TcpListener, TcpStream};
use tokio::sync::broadcast;
use tokio_tungstenite::tungstenite::Message;
use tracing::{error, info, warn};

pub const DEFAULT_IPC_PORT: u16 = 41937;

/// Commands sent from the Flutter UI (or CLI) over WebSocket JSON.
#[derive(Debug, Deserialize)]
#[serde(tag = "cmd", rename_all = "snake_case")]
pub enum ClientCommand {
    GetSnapshot,
    ScanDevices,
    SelectDevice { device_id: String },
    SelectProfile { profile_id: String },
    SaveProfile { profile: RemapProfile },
    DeleteProfile { profile_id: String },
    SetRemapEnabled { enabled: bool },
    /// Inject simulated physical controller input (for testing profiles without hardware).
    SetSimulatedInput { input: ControllerInputState },
    ResetSimulatedInput,
}

/// Messages pushed from the Rust engine to all connected Flutter UI clients.
#[derive(Debug, Clone, Serialize)]
#[serde(tag = "event", rename_all = "snake_case")]
pub enum ServerEvent {
    Snapshot {
        health: SystemHealth,
        devices: Vec<DeviceInfo>,
        profiles: Vec<RemapProfile>,
        selected_device_id: String,
        active_profile_id: String,
        remap_enabled: bool,
        last_error: Option<String>,
    },
    Telemetry {
        device_id: String,
        remap_enabled: bool,
        input: ControllerInputState,
        output: VirtualOutputFrame,
    },
    Error {
        message: String,
    },
}

struct EngineCore {
    backend: Box<dyn PlatformBackend>,
    store: ProfileStore,
    remapper: RemapEngine,
    devices: Vec<DeviceInfo>,
    profiles: Vec<RemapProfile>,
    selected_device_id: String,
    active_profile_id: String,
    remap_enabled: bool,
    simulated_input: ControllerInputState,
    last_input: ControllerInputState,
    last_output: VirtualOutputFrame,
    last_error: Option<String>,
}

impl EngineCore {
    fn new(store: ProfileStore) -> Result<Self> {
        let mut backend = create_platform_backend();
        let profiles = store.list()?;
        let active_profile_id = profiles
            .iter()
            .find(|p| p.id == "preset-xbox360")
            .or_else(|| profiles.iter().find(|p| p.id == "preset-stadia-xbox360"))
            .or_else(|| profiles.first())
            .map(|p| p.id.clone())
            .unwrap_or_default();

        let mut devices = backend.list_physical_devices();
        devices.push(simulated_stadia_device());
        let selected_device_id = devices[0].id.clone();

        Ok(Self {
            backend,
            store,
            remapper: RemapEngine::new(),
            devices,
            profiles,
            selected_device_id,
            active_profile_id,
            remap_enabled: false,
            simulated_input: ControllerInputState::default(),
            last_input: ControllerInputState::default(),
            last_output: VirtualOutputFrame::default(),
            last_error: None,
        })
    }

    fn active_profile(&self) -> Option<&RemapProfile> {
        self.profiles
            .iter()
            .find(|p| p.id == self.active_profile_id)
            .or_else(|| self.profiles.first())
    }

    fn snapshot_event(&self) -> ServerEvent {
        ServerEvent::Snapshot {
            health: self.backend.system_health(),
            devices: self.devices.clone(),
            profiles: self.profiles.clone(),
            selected_device_id: self.selected_device_id.clone(),
            active_profile_id: self.active_profile_id.clone(),
            remap_enabled: self.remap_enabled,
            last_error: self.last_error.clone(),
        }
    }

    /// Rescans physical USB/Bluetooth controllers and returns `true` if the detected set changed.
    fn rescan_devices(&mut self) -> bool {
        let old_ids: Vec<String> = self.devices.iter().map(|d| d.id.clone()).collect();
        let mut devs = self.backend.list_physical_devices();
        devs.push(simulated_stadia_device());

        let new_ids: Vec<String> = devs.iter().map(|d| d.id.clone()).collect();
        let changed = old_ids != new_ids;

        // Auto-switch from simulated pad to a newly connected physical controller,
        // or fall back cleanly if the selected physical controller disconnected.
        let currently_sim = self
            .devices
            .iter()
            .find(|d| d.id == self.selected_device_id)
            .map(|d| d.is_simulated)
            .unwrap_or(true);
        let still_exists = devs.iter().any(|d| d.id == self.selected_device_id);

        if !still_exists || (currently_sim && devs.iter().any(|d| !d.is_simulated)) {
            self.selected_device_id = devs[0].id.clone();
        }

        if changed {
            let real_count = devs.iter().filter(|d| !d.is_simulated).count();
            info!("Detected {real_count} physical controller(s)");
            for d in devs.iter().filter(|d| !d.is_simulated) {
                info!(
                    "  - {} [{:04X}:{:04X}] via {:?} ({})",
                    d.name, d.vendor_id, d.product_id, d.connection, d.id
                );
            }
        }

        self.devices = devs;
        changed
    }

    fn set_remap_enabled(&mut self, enabled: bool) {
        self.last_error = None;
        if !enabled {
            self.backend.stop_virtual_output();
            self.remapper.reset();
            self.remap_enabled = false;
            return;
        }

        let Some(profile) = self.active_profile().cloned() else {
            self.last_error = Some("No active profile selected.".into());
            return;
        };

        let is_sim = self
            .devices
            .iter()
            .find(|d| d.id == self.selected_device_id)
            .map(|d| d.is_simulated)
            .unwrap_or(true);

        let hide_id = if !is_sim && profile.hide_physical_device {
            Some(self.selected_device_id.as_str())
        } else {
            None
        };

        if let Err(e) = self.backend.start_virtual_output(profile.target, hide_id) {
            // Still allow live remap preview in UI even when OS virtual driver isn't installed yet!
            warn!("Virtual output driver unavailable (running in preview/software mode): {e}");
            self.last_error = Some(format!(
                "Preview mode active (virtual driver notice: {e})"
            ));
        }

        self.remapper.reset();
        self.remap_enabled = true;
    }

    fn handle_command(&mut self, cmd: ClientCommand) -> ServerEvent {
        match cmd {
            ClientCommand::GetSnapshot => self.snapshot_event(),
            ClientCommand::ScanDevices => {
                self.rescan_devices();
                self.snapshot_event()
            }
            ClientCommand::SelectDevice { device_id } => {
                if self.devices.iter().any(|d| d.id == device_id) {
                    self.selected_device_id = device_id;
                    if self.remap_enabled {
                        self.set_remap_enabled(true);
                    }
                }
                self.snapshot_event()
            }
            ClientCommand::SelectProfile { profile_id } => {
                if self.profiles.iter().any(|p| p.id == profile_id) {
                    self.active_profile_id = profile_id;
                    self.remapper.reset();
                    if self.remap_enabled {
                        self.set_remap_enabled(true);
                    }
                }
                self.snapshot_event()
            }
            ClientCommand::SaveProfile { profile } => {
                if let Err(e) = self.store.save(&profile) {
                    return ServerEvent::Error {
                        message: format!("Failed to save profile: {e}"),
                    };
                }
                if let Some(existing) = self.profiles.iter_mut().find(|p| p.id == profile.id) {
                    *existing = profile.clone();
                } else {
                    self.profiles.push(profile.clone());
                }
                self.profiles.sort_by(|a, b| a.name.cmp(&b.name));
                if self.active_profile_id == profile.id && self.remap_enabled {
                    self.set_remap_enabled(true);
                }
                self.snapshot_event()
            }
            ClientCommand::DeleteProfile { profile_id } => {
                if self.profiles.len() <= 1 {
                    return ServerEvent::Error {
                        message: "Cannot delete the last remaining profile.".into(),
                    };
                }
                if let Err(e) = self.store.delete(&profile_id) {
                    return ServerEvent::Error {
                        message: format!("Failed to delete profile: {e}"),
                    };
                }
                self.profiles.retain(|p| p.id != profile_id);
                if self.active_profile_id == profile_id {
                    self.active_profile_id = self.profiles[0].id.clone();
                }
                self.snapshot_event()
            }
            ClientCommand::SetRemapEnabled { enabled } => {
                self.set_remap_enabled(enabled);
                self.snapshot_event()
            }
            ClientCommand::SetSimulatedInput { input } => {
                self.simulated_input = input;
                self.snapshot_event()
            }
            ClientCommand::ResetSimulatedInput => {
                self.simulated_input = ControllerInputState::default();
                self.snapshot_event()
            }
        }
    }

    fn tick(&mut self, dt_ms: u32) -> ServerEvent {
        let is_sim = self
            .devices
            .iter()
            .find(|d| d.id == self.selected_device_id)
            .map(|d| d.is_simulated)
            .unwrap_or(true);

        let input = if is_sim {
            self.simulated_input.clone()
        } else {
            self.backend
                .poll_device(&self.selected_device_id)
                .unwrap_or_default()
        };

        let output = if let Some(profile) = self.active_profile().cloned() {
            let frame = self.remapper.tick(&profile, &input, dt_ms);
            if self.remap_enabled {
                if let Err(e) = self.backend.emit_output(&frame) {
                    warn!("Virtual output emit warning: {e}");
                }
            }
            frame
        } else {
            VirtualOutputFrame::default()
        };

        self.last_input = input.clone();
        self.last_output = output.clone();

        ServerEvent::Telemetry {
            device_id: self.selected_device_id.clone(),
            remap_enabled: self.remap_enabled,
            input,
            output,
        }
    }
}

/// Run the OpenWASD WebSocket IPC server + 125 Hz polling & remapping loop.
pub async fn run_server(port: u16, store: ProfileStore) -> Result<()> {
    let core = Arc::new(Mutex::new(EngineCore::new(store)?));
    let (tx, _) = broadcast::channel::<String>(64);

    // 125 Hz polling & remapping loop; pushes telemetry at ~30 Hz (or immediately on change)
    let loop_core = Arc::clone(&core);
    let loop_tx = tx.clone();
    tokio::spawn(async move {
        let mut interval = tokio::time::interval(Duration::from_millis(8));
        let mut last_tick = Instant::now();
        let mut frame_counter: u32 = 0;

        loop {
            interval.tick().await;
            let now = Instant::now();
            let dt_ms = now.duration_since(last_tick).as_millis().clamp(1, 100) as u32;
            last_tick = now;
            frame_counter = frame_counter.wrapping_add(1);

            let (telemetry_ev, hotplug_snapshot) = {
                let mut guard = loop_core.lock().expect("engine mutex poisoned");
                // Automatically detect plugged-in USB or connected Bluetooth controllers every ~1.5s
                let snapshot = if frame_counter % 187 == 0 && guard.rescan_devices() {
                    Some(guard.snapshot_event())
                } else {
                    None
                };
                (guard.tick(dt_ms), snapshot)
            };

            if let Some(snap) = hotplug_snapshot {
                if loop_tx.receiver_count() > 0 {
                    if let Ok(json) = serde_json::to_string(&snap) {
                        let _ = loop_tx.send(json);
                    }
                }
            }

            // Broadcast telemetry at ~31 Hz to keep UI silky smooth without flooding JSON
            if frame_counter % 4 == 0 && loop_tx.receiver_count() > 0 {
                if let Ok(json) = serde_json::to_string(&telemetry_ev) {
                    let _ = loop_tx.send(json);
                }
            }
        }
    });

    let addr = format!("127.0.0.1:{port}");
    let listener = TcpListener::bind(&addr).await?;
    info!("OpenWASD Engine IPC listening on ws://{addr}");

    loop {
        tokio::select! {
            accept_res = listener.accept() => {
                match accept_res {
                    Ok((stream, peer)) => {
                        info!("UI client connected from {peer}");
                        let c = Arc::clone(&core);
                        let btx = tx.clone();
                        tokio::spawn(handle_client(stream, c, btx));
                    }
                    Err(e) => error!("TCP accept error: {e}"),
                }
            }
            _ = tokio::signal::ctrl_c() => {
                info!("Shutting down OpenWASD Engine...");
                if let Ok(mut guard) = core.lock() {
                    guard.set_remap_enabled(false);
                }
                break;
            }
        }
    }
    Ok(())
}

async fn handle_client(
    stream: TcpStream,
    core: Arc<Mutex<EngineCore>>,
    btx: broadcast::Sender<String>,
) {
    let Ok(ws_stream) = tokio_tungstenite::accept_async(stream).await else {
        return;
    };
    let (mut ws_write, mut ws_read) = ws_stream.split();
    let mut rx = btx.subscribe();

    // Send initial full snapshot on connect
    let initial_json = {
        let guard = core.lock().expect("engine mutex poisoned");
        serde_json::to_string(&guard.snapshot_event()).ok()
    };
    if let Some(msg) = initial_json {
        if ws_write.send(Message::Text(msg)).await.is_err() {
            return;
        }
    }

    loop {
        tokio::select! {
            incoming = ws_read.next() => {
                match incoming {
                    Some(Ok(Message::Text(text))) => {
                        let response = match serde_json::from_str::<ClientCommand>(&text) {
                            Ok(cmd) => {
                                let mut guard = core.lock().expect("engine mutex poisoned");
                                guard.handle_command(cmd)
                            }
                            Err(e) => ServerEvent::Error {
                                message: format!("Invalid command JSON: {e}"),
                            },
                        };
                        if let Ok(json) = serde_json::to_string(&response) {
                            let _ = btx.send(json);
                        }
                    }
                    Some(Ok(Message::Ping(payload))) => {
                        let _ = ws_write.send(Message::Pong(payload)).await;
                    }
                    Some(Ok(Message::Close(_))) | None => break,
                    _ => {}
                }
            }
            broadcast_msg = rx.recv() => {
                match broadcast_msg {
                    Ok(msg) => {
                        if ws_write.send(Message::Text(msg)).await.is_err() {
                            break;
                        }
                    }
                    Err(broadcast::error::RecvError::Lagged(_)) => continue,
                    Err(broadcast::error::RecvError::Closed) => break,
                }
            }
        }
    }
}
