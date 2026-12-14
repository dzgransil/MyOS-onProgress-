use std::collections::BTreeMap;
use std::fs;
use std::os::unix::fs::symlink;
use std::path::PathBuf;

use crate::audit;
use crate::json::{self, JsonValue};
use crate::schema::ValidatedSettings;

pub struct SysPaths {
    pub etc_hostname: PathBuf,
    pub etc_timezone: PathBuf,
    pub etc_localtime: PathBuf,
    pub zoneinfo_dir: PathBuf,
    pub power_profile_file: PathBuf,
    pub audit_log: PathBuf,
    pub set_kernel_hostname: bool,
}

impl SysPaths {
    pub fn live() -> Self {
        Self {
            etc_hostname: PathBuf::from("/etc/hostname"),
            etc_timezone: PathBuf::from("/etc/timezone"),
            etc_localtime: PathBuf::from("/etc/localtime"),
            zoneinfo_dir: PathBuf::from("/usr/share/zoneinfo"),
            power_profile_file: PathBuf::from("/run/myos/power-profile"),
            audit_log: PathBuf::from("/var/log/myos-sysd-audit.jsonl"),
            set_kernel_hostname: true,
        }
    }
}

extern "C" {
    fn myos_c_sethostname(name: *const u8, len: usize) -> i32;
}

pub fn read_hostname(paths: &SysPaths) -> String {
    fs::read_to_string(&paths.etc_hostname)
        .ok()
        .map(|s| s.trim().to_string())
        .filter(|s| !s.is_empty())
        .unwrap_or_else(|| "myos".to_string())
}

pub fn read_timezone(paths: &SysPaths) -> String {
    if let Ok(s) = fs::read_to_string(&paths.etc_timezone) {
        let t = s.trim();
        if !t.is_empty() {
            return if t == "Etc/UTC" { "UTC".to_string() } else { t.to_string() };
        }
    }
    if let Ok(target) = fs::read_link(&paths.etc_localtime) {
        if let Ok(rel) = target.strip_prefix(&paths.zoneinfo_dir) {
            let r = rel.to_string_lossy();
            return if r == "Etc/UTC" { "UTC".to_string() } else { r.to_string() };
        }
    }
    "UTC".to_string()
}

pub fn read_power_profile(paths: &SysPaths) -> String {
    fs::read_to_string(&paths.power_profile_file)
        .ok()
        .map(|s| s.trim().to_string())
        .filter(|s| matches!(s.as_str(), "balanced" | "performance" | "power-saver"))
        .unwrap_or_else(|| "balanced".to_string())
}

fn read_net_interfaces() -> JsonValue {
    let mut items = Vec::new();
    if let Ok(entries) = fs::read_dir("/sys/class/net") {
        let mut names: Vec<String> = entries
            .flatten()
            .map(|e| e.file_name().to_string_lossy().to_string())
            .filter(|n| n != "lo")
            .collect();
        names.sort();
        for name in names {
            let state = fs::read_to_string(format!("/sys/class/net/{name}/operstate"))
                .map(|s| s.trim().to_string())
                .unwrap_or_else(|_| "unknown".to_string());
            let mut m = BTreeMap::new();
            m.insert("name".to_string(), JsonValue::Str(name));
            m.insert("state".to_string(), JsonValue::Str(state));
            items.push(JsonValue::Object(m));
        }
    }
    JsonValue::Array(items)
}

fn read_os_pretty_name() -> String {
    if let Ok(raw) = fs::read_to_string("/etc/os-release") {
        for line in raw.lines() {
            if let Some(rest) = line.strip_prefix("PRETTY_NAME=") {
                return rest.trim_matches('"').to_string();
            }
        }
    }
    "MyOS 0.1.0".to_string()
}

pub fn build_state_json(paths: &SysPaths) -> String {
    let mut root = BTreeMap::new();
    root.insert("os_name".to_string(), JsonValue::Str(read_os_pretty_name()));
    root.insert("hostname".to_string(), JsonValue::Str(read_hostname(paths)));
    root.insert("timezone".to_string(), JsonValue::Str(read_timezone(paths)));
    root.insert("power_profile".to_string(), JsonValue::Str(read_power_profile(paths)));
    root.insert("net_interfaces".to_string(), read_net_interfaces());
    root.insert(
        "audit_tail".to_string(),
        JsonValue::Array(audit::read_audit_tail(&paths.audit_log, 15)),
    );
    json::stringify(&JsonValue::Object(root))
}

fn apply_cpufreq_best_effort(profile: &str) {
    let target_gov = match profile {
        "performance" => "performance",
        "power-saver" => "powersave",
        _ => "schedutil",
    };
    if let Ok(entries) = fs::read_dir("/sys/devices/system/cpu") {
        for entry in entries.flatten() {
            let name = entry.file_name().to_string_lossy().to_string();
            if !name.starts_with("cpu") || !name[3..].bytes().all(|b| b.is_ascii_digit()) {
                continue;
            }
            let avail_path = entry.path().join("cpufreq/scaling_available_governors");
            let gov_path = entry.path().join("cpufreq/scaling_governor");
            if let Ok(avail) = fs::read_to_string(avail_path) {
                if avail.split_whitespace().any(|g| g == target_gov) {
                    let _ = fs::write(gov_path, format!("{target_gov}\n"));
                }
            }
        }
    }
}

pub fn apply_validated(settings: &ValidatedSettings, paths: &SysPaths) -> Result<Vec<String>, String> {
    let mut applied = Vec::new();
    if let Some(ref h) = settings.hostname {
        if let Some(parent) = paths.etc_hostname.parent() {
            fs::create_dir_all(parent).map_err(|e| format!("hostname dir error: {e}"))?;
        }
        fs::write(&paths.etc_hostname, format!("{h}\n"))
            .map_err(|e| format!("failed writing hostname: {e}"))?;
        if paths.set_kernel_hostname {
            let rc = unsafe { myos_c_sethostname(h.as_ptr(), h.len()) };
            if rc < 0 {
                return Err(format!("sethostname failed errno {}", -rc));
            }
        }
        applied.push(format!("hostname={h}"));
    }

    if let Some(ref tz) = settings.timezone {
        let target = paths.zoneinfo_dir.join(tz);
        if let Some(parent) = paths.etc_localtime.parent() {
            fs::create_dir_all(parent).map_err(|e| format!("localtime dir error: {e}"))?;
        }
        let tmp_link = paths.etc_localtime.with_extension("tmp");
        let _ = fs::remove_file(&tmp_link);
        symlink(&target, &tmp_link).map_err(|e| format!("localtime symlink failed: {e}"))?;
        fs::rename(&tmp_link, &paths.etc_localtime)
            .map_err(|e| format!("localtime rename failed: {e}"))?;
        fs::write(&paths.etc_timezone, format!("{tz}\n"))
            .map_err(|e| format!("timezone write failed: {e}"))?;
        applied.push(format!("timezone={tz}"));
    }

    if let Some(ref p) = settings.power_profile {
        if let Some(parent) = paths.power_profile_file.parent() {
            fs::create_dir_all(parent).map_err(|e| format!("power dir error: {e}"))?;
        }
        fs::write(&paths.power_profile_file, format!("{p}\n"))
            .map_err(|e| format!("power_profile write failed: {e}"))?;
        if paths.set_kernel_hostname {
            apply_cpufreq_best_effort(p);
        }
        applied.push(format!("power_profile={p}"));
    }
    Ok(applied)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn applies_settings_under_temp_root() {
        let root = std::env::temp_dir().join(format!("myos-sys-test-{}", std::process::id()));
        let _ = fs::remove_dir_all(&root);
        let zi = root.join("zoneinfo");
        fs::create_dir_all(zi.join("Europe")).unwrap();
        fs::write(zi.join("Europe/London"), b"TZif2").unwrap();

        let paths = SysPaths {
            etc_hostname: root.join("etc/hostname"),
            etc_timezone: root.join("etc/timezone"),
            etc_localtime: root.join("etc/localtime"),
            zoneinfo_dir: zi,
            power_profile_file: root.join("run/myos/power-profile"),
            audit_log: root.join("var/log/audit.jsonl"),
            set_kernel_hostname: false,
        };
        let req = ValidatedSettings {
            hostname: Some("myos-work".to_string()),
            timezone: Some("Europe/London".to_string()),
            power_profile: Some("power-saver".to_string()),
        };
        let changed = apply_validated(&req, &paths).unwrap();
        assert_eq!(changed.len(), 3);
        assert_eq!(read_hostname(&paths), "myos-work");
        assert_eq!(read_timezone(&paths), "Europe/London");
        assert_eq!(read_power_profile(&paths), "power-saver");
        let _ = fs::remove_dir_all(&root);
    }
}
