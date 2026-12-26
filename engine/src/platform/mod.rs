use crate::model::{
    ControllerInputState, DeviceInfo, SystemHealth, VirtualOutputFrame, VirtualTargetType,
};
use anyhow::Result;

#[cfg(target_os = "linux")]
pub mod linux;
#[cfg(target_os = "macos")]
pub mod macos;
#[cfg(target_os = "windows")]
pub mod windows;

/// Cross-platform OS driver abstraction for reading physical controllers
/// and emitting virtual Xbox 360 / DualShock 4 / Keyboard & Mouse events.
pub trait PlatformBackend: Send {
    /// Inspect driver & OS permission readiness (ViGEmBus/HidHide on Windows, uinput on Linux, etc.).
    fn system_health(&self) -> SystemHealth;

    /// Enumerate all connected physical USB & Bluetooth controllers.
    fn list_physical_devices(&mut self) -> Vec<DeviceInfo>;

    /// Poll the latest normalized input snapshot for a physical controller by ID.
    fn poll_device(&mut self, device_id: &str) -> Option<ControllerInputState>;

    /// Activate the virtual output device (e.g., plug in Virtual Xbox 360 via ViGEmBus or uinput).
    fn start_virtual_output(
        &mut self,
        target: VirtualTargetType,
        hide_device_id: Option<&str>,
    ) -> Result<()>;

    /// Push a remapped virtual output frame (gamepad + keyboard + mouse).
    fn emit_output(&mut self, frame: &VirtualOutputFrame) -> Result<()>;

    /// Unplug virtual output devices and release any grabbed physical devices.
    fn stop_virtual_output(&mut self);
}

pub fn create_platform_backend() -> Box<dyn PlatformBackend> {
    #[cfg(target_os = "windows")]
    {
        Box::new(windows::WindowsBackend::new())
    }
    #[cfg(target_os = "linux")]
    {
        Box::new(linux::LinuxBackend::new())
    }
    #[cfg(target_os = "macos")]
    {
        Box::new(macos::MacOsBackend::new())
    }
    #[cfg(not(any(target_os = "windows", target_os = "linux", target_os = "macos")))]
    {
        Box::new(FallbackBackend)
    }
}

#[cfg(not(any(target_os = "windows", target_os = "linux", target_os = "macos")))]
struct FallbackBackend;

#[cfg(not(any(target_os = "windows", target_os = "linux", target_os = "macos")))]
impl PlatformBackend for FallbackBackend {
    fn system_health(&self) -> SystemHealth {
        SystemHealth {
            os: std::env::consts::OS.into(),
            virtual_gamepad_available: false,
            virtual_gamepad_driver: "None".into(),
            device_hiding_available: false,
            device_hiding_driver: "None".into(),
            keyboard_mouse_available: false,
            warnings: vec!["Unsupported OS for hardware drivers; simulated mode available.".into()],
            setup_steps: vec![],
        }
    }
    fn list_physical_devices(&mut self) -> Vec<DeviceInfo> {
        vec![]
    }
    fn poll_device(&mut self, _device_id: &str) -> Option<ControllerInputState> {
        None
    }
    fn start_virtual_output(&mut self, _t: VirtualTargetType, _h: Option<&str>) -> Result<()> {
        Ok(())
    }
    fn emit_output(&mut self, _f: &VirtualOutputFrame) -> Result<()> {
        Ok(())
    }
    fn stop_virtual_output(&mut self) {}
}
