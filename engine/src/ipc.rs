use crate::controllers::simulated_stadia_device;
use crate::model::{
    ControllerInputState, DeviceInfo, RemapProfile, SystemHealth, VirtualOutputFrame,
};
use crate::platform::{create_platform_backend, PlatformBackend};
use crate::remapper::remap_frame;
use crate::storage::ProfileStore;
use anyhow::Result;
use futures_util::{SinkExt, StreamExt};
use serde::{Deserialize, Serialize};
use std::sync::{Arc, Mutex};
use std::time::Duration;
use tokio::net::{TcpListener, TcpStream};
use tokio::sync::broadcast;
use tokio_tungstenite::tungstenite::Message;
use tracing::{error, info, warn};

pub const DEFAULT_IPC_PORT: u16 = 41937;

/// Commands sent from the Flutter UI over local WebSocket JSON.
#[derive(Debug, Deserialize)]
#[serde(tag = "cmd", rename_all = "snake_case")]
pub enum ClientCommand {
    GetSnapshot,
    ScanDevices,
    SelectDevice { device_id: String },
    SelectProfile { profile_id: String },
    SetRemapEnabled { enabled: bool },
    /// Inject simulated controller input for testing without physical hardware.
    SetSimulatedInput { input: ControllerInputState },
    ResetSimulatedInput,
}

/// Messages pushed from the Rust engine to connected Flutter UI clients.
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
        Self::with_backend(create_platform_backend(), store)
    }

    fn with_backend(mut backend: Box<dyn PlatformBackend>, store: ProfileStore) -> Result<Self> {
        let profiles = store.list()?;
        let active_profile_id = profiles
            .iter()
            .find(|p| p.id == "preset-xbox360")
            .or_else(|| profiles.first())
            .map(|p| p.id.clone())
            .unwrap_or_default();

        let mut devices = backend.list_physical_devices();
        devices.push(simulated_stadia_device());
        let selected_device_id = devices[0].id.clone();

        Ok(Self {
            backend,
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

    /// Rescans physical USB/Bluetooth controllers; returns `true` if the detected set changed
    /// or if the active physical controller disconnected.
    fn rescan_devices(&mut self) -> bool {
        let old_ids: Vec<String> = self.devices.iter().map(|d| d.id.clone()).collect();
        let mut devs = self.backend.list_physical_devices();
        devs.push(simulated_stadia_device());

        let new_ids: Vec<String> = devs.iter().map(|d| d.id.clone()).collect();
        let changed = old_ids != new_ids;

        let currently_sim = self
            .devices
            .iter()
            .find(|d| d.id == self.selected_device_id)
            .map(|d| d.is_simulated)
            .unwrap_or(true);
        let still_exists = devs.iter().any(|d| d.id == self.selected_device_id);
        let active_disconnected = !currently_sim && !still_exists;

        // If the active physical controller was unplugged/powered off, immediately stop converting
        // and unplug the virtual ViGEmBus/uinput controller so it doesn't stay active.
        if active_disconnected {
            info!(
                "Active physical controller disconnected ({}); stopping virtual output.",
                self.selected_device_id
            );
            self.set_remap_enabled(false);
            self.last_input = ControllerInputState::default();
            self.last_output = VirtualOutputFrame::default();
        }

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
        changed || active_disconnected
    }

    fn set_remap_enabled(&mut self, enabled: bool) {
        self.last_error = None;
        if !enabled {
            self.backend.stop_virtual_output();
            self.last_input = ControllerInputState::default();
            self.last_output = VirtualOutputFrame::default();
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
            warn!("Virtual output driver unavailable (preview mode): {e}");
            self.last_error = Some(format!("Preview mode active (virtual driver notice: {e})"));
        }

        self.last_output = VirtualOutputFrame::default();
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
                    if self.remap_enabled {
                        self.set_remap_enabled(true);
                    }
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

    /// Polls the active controller, emits virtual output ONLY when converting and changed
    /// (or mouse moving), and returns `(telemetry_event, state_changed, disconnected_now)`.
    fn tick(&mut self) -> (ServerEvent, bool, bool) {
        let is_sim = self
            .devices
            .iter()
            .find(|d| d.id == self.selected_device_id)
            .map(|d| d.is_simulated)
            .unwrap_or(true);

        let mut disconnected_now = false;
        let polled_input = if is_sim {
            self.simulated_input.clone()
        } else {
            match self.backend.poll_device(&self.selected_device_id) {
                Some(st) => st,
                None => {
                    info!(
                        "Active physical controller lost during poll ({}); stopping conversion.",
                        self.selected_device_id
                    );
                    self.set_remap_enabled(false);
                    self.last_input = ControllerInputState::default();
                    self.last_output = VirtualOutputFrame::default();
                    self.rescan_devices();
                    disconnected_now = true;
                    ControllerInputState::default()
                }
            }
        };

        // When stopped, drain physical HID queues above (so disconnects are still caught),
        // but report neutral input to the UI so the controller icon & monitor stay idle.
        let input = if self.remap_enabled || is_sim {
            polled_input
        } else {
            ControllerInputState::default()
        };

        let output = if !disconnected_now && self.remap_enabled {
            if let Some(profile) = self.active_profile() {
                remap_frame(profile, &input)
            } else {
                VirtualOutputFrame::default()
            }
        } else {
            VirtualOutputFrame::default()
        };

        let input_changed = input != self.last_input;
        let output_changed = output != self.last_output;
        let mouse_moving = output.mouse_delta_x.abs() > 0.01
            || output.mouse_delta_y.abs() > 0.01
            || output.mouse_scroll_y != 0;

        // Avoid redundant kernel driver calls when the controller is idle
        if self.remap_enabled && (output_changed || mouse_moving) {
            if let Err(e) = self.backend.emit_output(&output) {
                warn!("Virtual output emit warning: {e}");
            }
        }

        self.last_input = input.clone();
        self.last_output = output.clone();

        let event = ServerEvent::Telemetry {
            device_id: self.selected_device_id.clone(),
            remap_enabled: self.remap_enabled,
            input,
            output,
        };
        (event, input_changed || output_changed || disconnected_now, disconnected_now)
    }
}

/// Run the OpenWASD WebSocket IPC server + 125 Hz polling loop.
pub async fn run_server(port: u16, store: ProfileStore) -> Result<()> {
    let core = Arc::new(Mutex::new(EngineCore::new(store)?));
    let (tx, _) = broadcast::channel::<String>(32);

    // 125 Hz polling loop; emits virtual output & UI telemetry only on input/output changes
    let loop_core = Arc::clone(&core);
    let loop_tx = tx.clone();
    tokio::spawn(async move {
        let mut interval = tokio::time::interval(Duration::from_millis(8));
        let mut frame_counter: u32 = 0;

        loop {
            interval.tick().await;
            frame_counter = frame_counter.wrapping_add(1);

            let (telemetry_ev, changed, hotplug_snapshot) = {
                let mut guard = loop_core.lock().expect("engine mutex poisoned");
                // Automatically detect plugged-in USB or paired Bluetooth controllers every ~1.5s
                let mut snapshot = if frame_counter % 187 == 0 && guard.rescan_devices() {
                    Some(guard.snapshot_event())
                } else {
                    None
                };
                let (ev, ch, disconnected_now) = guard.tick();
                if disconnected_now {
                    snapshot = Some(guard.snapshot_event());
                }
                (ev, ch, snapshot)
            };

            if let Some(snap) = hotplug_snapshot {
                if loop_tx.receiver_count() > 0 {
                    if let Ok(json) = serde_json::to_string(&snap) {
                        let _ = loop_tx.send(json);
                    }
                }
            }

            // Stream telemetry immediately on state change (capped cleanly) or 1 Hz idle heartbeat
            let should_send = changed || frame_counter % 125 == 0;
            if should_send && loop_tx.receiver_count() > 0 {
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

#[cfg(test)]
mod tests {
    use super::*;
    use crate::model::{ConnectionType, ControllerKind, LogicalButton, VirtualTargetType};
    use std::sync::atomic::{AtomicBool, AtomicUsize, Ordering};

    struct MockBackend {
        connected: Arc<AtomicBool>,
        poll_present: Arc<AtomicBool>,
        stop_calls: Arc<AtomicUsize>,
    }

    impl PlatformBackend for MockBackend {
        fn system_health(&self) -> SystemHealth {
            SystemHealth {
                os: "windows".into(),
                virtual_gamepad_available: true,
                virtual_gamepad_driver: "MockViGEm".into(),
                device_hiding_available: false,
                device_hiding_driver: "None".into(),
                keyboard_mouse_available: true,
                warnings: vec![],
                setup_steps: vec![],
            }
        }

        fn list_physical_devices(&mut self) -> Vec<DeviceInfo> {
            if !self.connected.load(Ordering::SeqCst) {
                return vec![];
            }
            vec![DeviceInfo {
                id: "hid:stadia-bt".into(),
                name: "Google Stadia Controller".into(),
                vendor_id: 0x18D1,
                product_id: 0x9400,
                kind: ControllerKind::GoogleStadia,
                connection: ConnectionType::Bluetooth,
                connected: true,
                is_simulated: false,
                battery_percent: None,
            }]
        }

        fn poll_device(&mut self, device_id: &str) -> Option<ControllerInputState> {
            if device_id == "hid:stadia-bt" && self.poll_present.load(Ordering::SeqCst) {
                let mut st = ControllerInputState::default();
                st.set_button(LogicalButton::South, true);
                Some(st)
            } else {
                None
            }
        }

        fn start_virtual_output(
            &mut self,
            _target: VirtualTargetType,
            _hide_device_id: Option<&str>,
        ) -> Result<()> {
            Ok(())
        }

        fn emit_output(&mut self, _frame: &VirtualOutputFrame) -> Result<()> {
            Ok(())
        }

        fn stop_virtual_output(&mut self) {
            self.stop_calls.fetch_add(1, Ordering::SeqCst);
        }
    }

    #[test]
    fn disconnecting_active_controller_stops_conversion_on_rescan() {
        let dir = std::env::temp_dir().join("openwasd_test_disconnect_rescan");
        let _ = std::fs::remove_dir_all(&dir);
        let store = ProfileStore::open_dir(dir.clone()).unwrap();

        let connected = Arc::new(AtomicBool::new(true));
        let poll_present = Arc::new(AtomicBool::new(true));
        let stop_calls = Arc::new(AtomicUsize::new(0));

        let backend = Box::new(MockBackend {
            connected: Arc::clone(&connected),
            poll_present: Arc::clone(&poll_present),
            stop_calls: Arc::clone(&stop_calls),
        });

        let mut core = EngineCore::with_backend(backend, store).unwrap();
        assert_eq!(core.selected_device_id, "hid:stadia-bt");
        core.set_remap_enabled(true);
        assert!(core.remap_enabled);
        let _ = core.tick();
        assert!(core.last_input.is_pressed(LogicalButton::South));

        // Simulate controller disconnecting before next rescan
        connected.store(false, Ordering::SeqCst);
        poll_present.store(false, Ordering::SeqCst);
        assert!(core.rescan_devices());

        assert!(!core.remap_enabled);
        assert!(stop_calls.load(Ordering::SeqCst) >= 1);
        assert!(!core.last_input.is_pressed(LogicalButton::South));
        assert!(core.last_output.gamepad_buttons.is_empty());

        let _ = std::fs::remove_dir_all(&dir);
    }

    #[test]
    fn disconnecting_active_controller_stops_conversion_on_poll_loss() {
        let dir = std::env::temp_dir().join("openwasd_test_disconnect_poll");
        let _ = std::fs::remove_dir_all(&dir);
        let store = ProfileStore::open_dir(dir.clone()).unwrap();

        let connected = Arc::new(AtomicBool::new(true));
        let poll_present = Arc::new(AtomicBool::new(true));
        let stop_calls = Arc::new(AtomicUsize::new(0));

        let backend = Box::new(MockBackend {
            connected: Arc::clone(&connected),
            poll_present: Arc::clone(&poll_present),
            stop_calls: Arc::clone(&stop_calls),
        });

        let mut core = EngineCore::with_backend(backend, store).unwrap();
        core.set_remap_enabled(true);
        let _ = core.tick();
        assert!(core.remap_enabled);

        // Simulate HID read error returning None immediately during poll
        connected.store(false, Ordering::SeqCst);
        poll_present.store(false, Ordering::SeqCst);
        let (_ev, changed, disconnected_now) = core.tick();

        assert!(disconnected_now);
        assert!(changed);
        assert!(!core.remap_enabled);
        assert!(stop_calls.load(Ordering::SeqCst) >= 1);
        assert!(!core.last_input.is_pressed(LogicalButton::South));

        let _ = std::fs::remove_dir_all(&dir);
    }

    #[test]
    fn stopping_conversion_clears_input_and_output_telemetry() {
        let dir = std::env::temp_dir().join("openwasd_test_stop_clears_telemetry");
        let _ = std::fs::remove_dir_all(&dir);
        let store = ProfileStore::open_dir(dir.clone()).unwrap();

        let connected = Arc::new(AtomicBool::new(true));
        let poll_present = Arc::new(AtomicBool::new(true));
        let stop_calls = Arc::new(AtomicUsize::new(0));

        let backend = Box::new(MockBackend {
            connected: Arc::clone(&connected),
            poll_present: Arc::clone(&poll_present),
            stop_calls: Arc::clone(&stop_calls),
        });

        let mut core = EngineCore::with_backend(backend, store).unwrap();
        core.set_remap_enabled(true);
        let _ = core.tick();
        assert!(core.last_input.is_pressed(LogicalButton::South));
        assert!(core.last_output.gamepad_buttons.contains(&LogicalButton::South));

        // Clicking Stop must unplug virtual output and suppress active physical input telemetry
        core.set_remap_enabled(false);
        assert!(!core.remap_enabled);
        assert!(stop_calls.load(Ordering::SeqCst) >= 1);
        assert!(core.last_input.buttons.is_empty());
        assert!(core.last_output.gamepad_buttons.is_empty());

        // Subsequent ticks while stopped keep controller outline and virtual output idle
        let (ev, _changed, disconnected_now) = core.tick();
        assert!(!disconnected_now);
        match ev {
            ServerEvent::Telemetry {
                remap_enabled,
                input,
                output,
                ..
            } => {
                assert!(!remap_enabled);
                assert!(input.buttons.is_empty());
                assert!(output.gamepad_buttons.is_empty());
            }
            _ => panic!("expected telemetry event"),
        }

        let _ = std::fs::remove_dir_all(&dir);
    }
}
