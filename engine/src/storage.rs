use crate::model::RemapProfile;
use crate::presets::default_presets;
use anyhow::{Context, Result};
use directories::ProjectDirs;
use std::fs;
use std::path::{Path, PathBuf};

/// Manages persistent JSON profiles in the OS user configuration directory.
pub struct ProfileStore {
    profiles_dir: PathBuf,
}

impl ProfileStore {
    pub fn open_default() -> Result<Self> {
        let base = ProjectDirs::from("org", "openwasd", "OpenWASD")
            .map(|d| d.config_dir().to_path_buf())
            .unwrap_or_else(|| PathBuf::from(".openwasd"));
        Self::open_dir(base.join("profiles"))
    }

    pub fn open_dir(profiles_dir: PathBuf) -> Result<Self> {
        fs::create_dir_all(&profiles_dir)
            .with_context(|| format!("failed to create profiles dir {:?}", profiles_dir))?;
        let store = Self { profiles_dir };
        store.ensure_defaults_seeded()?;
        Ok(store)
    }

    pub fn dir(&self) -> &Path {
        &self.profiles_dir
    }

    fn ensure_defaults_seeded(&self) -> Result<()> {
        let existing = self.list()?;
        if existing.is_empty() {
            for preset in default_presets() {
                self.save(&preset)?;
            }
        } else if !existing.iter().any(|p| p.id == "preset-xbox360") {
            if let Some(xbox) = default_presets().into_iter().find(|p| p.id == "preset-xbox360") {
                self.save(&xbox)?;
            }
        }
        Ok(())
    }

    pub fn list(&self) -> Result<Vec<RemapProfile>> {
        let mut profiles = Vec::new();
        for entry in fs::read_dir(&self.profiles_dir)? {
            let entry = entry?;
            let path = entry.path();
            if path.extension().and_then(|e| e.to_str()) == Some("json") {
                if let Ok(raw) = fs::read_to_string(&path) {
                    if let Ok(profile) = serde_json::from_str::<RemapProfile>(&raw) {
                        profiles.push(profile);
                    }
                }
            }
        }
        profiles.sort_by(|a, b| {
            let rank = |id: &str| match id {
                "preset-xbox360" => 0,
                "preset-universal-ds4" => 1,
                "preset-steam-kb-mouse" => 2,
                _ => 3,
            };
            rank(&a.id).cmp(&rank(&b.id)).then_with(|| a.name.cmp(&b.name))
        });
        Ok(profiles)
    }

    pub fn save(&self, profile: &RemapProfile) -> Result<()> {
        let safe_id: String = profile
            .id
            .chars()
            .map(|c| {
                if c.is_ascii_alphanumeric() || c == '-' || c == '_' {
                    c
                } else {
                    '_'
                }
            })
            .collect();
        let path = self.profiles_dir.join(format!("{safe_id}.json"));
        let json = serde_json::to_string_pretty(profile)?;
        fs::write(&path, json).with_context(|| format!("failed to save profile {:?}", path))?;
        Ok(())
    }

    pub fn delete(&self, profile_id: &str) -> Result<bool> {
        let safe_id: String = profile_id
            .chars()
            .map(|c| {
                if c.is_ascii_alphanumeric() || c == '-' || c == '_' {
                    c
                } else {
                    '_'
                }
            })
            .collect();
        let path = self.profiles_dir.join(format!("{safe_id}.json"));
        if path.exists() {
            fs::remove_file(path)?;
            Ok(true)
        } else {
            Ok(false)
        }
    }
}
