use std::path::Path;

use crate::json::{self, JsonValue};

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ValidatedSettings {
    pub hostname: Option<String>,
    pub timezone: Option<String>,
    pub power_profile: Option<String>,
}

pub fn validate_hostname(h: &str) -> Result<(), String> {
    if h.is_empty() || h.len() > 63 {
        return Err("hostname must be 1..63 characters".to_string());
    }
    let bytes = h.as_bytes();
    if !bytes[0].is_ascii_lowercase() && !bytes[0].is_ascii_digit() {
        return Err("hostname must start with lowercase alphanumeric".to_string());
    }
    if !bytes[bytes.len() - 1].is_ascii_lowercase() && !bytes[bytes.len() - 1].is_ascii_digit() {
        return Err("hostname must end with lowercase alphanumeric".to_string());
    }
    for &b in bytes {
        if !(b.is_ascii_lowercase() || b.is_ascii_digit() || b == b'-') {
            return Err(format!("invalid character '{}' in hostname", b as char));
        }
    }
    Ok(())
}

pub fn validate_timezone(tz: &str, zoneinfo_dir: &Path) -> Result<(), String> {
    if tz.len() < 3 || tz.len() > 64 {
        return Err("timezone length must be 3..64".to_string());
    }
    if tz == "UTC" {
        if !zoneinfo_dir.join("UTC").is_file() {
            return Err("timezone UTC not found under zoneinfo".to_string());
        }
        return Ok(());
    }
    let parts: Vec<&str> = tz.split('/').collect();
    if parts.len() < 2 || parts.len() > 3 {
        return Err("timezone must be 'UTC' or 'Area/Location'".to_string());
    }
    for (idx, part) in parts.iter().enumerate() {
        if part.is_empty() || *part == "." || *part == ".." {
            return Err("invalid timezone component".to_string());
        }
        let valid_chars = part.bytes().all(|b| {
            if idx == 0 {
                b.is_ascii_alphabetic() || b == b'_'
            } else {
                b.is_ascii_alphanumeric() || b == b'_' || b == b'+' || b == b'-'
            }
        });
        if !valid_chars {
            return Err(format!("invalid characters in timezone {tz:?}"));
        }
    }
    if !zoneinfo_dir.join(tz).is_file() {
        return Err(format!("unknown timezone {tz:?}"));
    }
    Ok(())
}

pub fn validate_power_profile(p: &str) -> Result<(), String> {
    match p {
        "balanced" | "performance" | "power-saver" => Ok(()),
        _ => Err(format!("invalid power_profile {p:?}")),
    }
}

pub fn validate_request(req_json: &str, zoneinfo_dir: &Path) -> Result<ValidatedSettings, String> {
    if req_json.len() > 4096 {
        return Err("request exceeds 4096 bytes".to_string());
    }
    let val = json::parse(req_json)?;
    let obj = match val {
        JsonValue::Object(m) => m,
        _ => return Err("request root must be a JSON object".to_string()),
    };
    if obj.is_empty() {
        return Err("request must contain at least one setting property".to_string());
    }

    let mut out = ValidatedSettings {
        hostname: None,
        timezone: None,
        power_profile: None,
    };

    for (k, v) in obj {
        let s = match v {
            JsonValue::Str(s) => s,
            _ => return Err(format!("property {k:?} must be a string")),
        };
        match k.as_str() {
            "hostname" => {
                validate_hostname(&s)?;
                out.hostname = Some(s);
            }
            "timezone" => {
                validate_timezone(&s, zoneinfo_dir)?;
                out.timezone = Some(s);
            }
            "power_profile" => {
                validate_power_profile(&s)?;
                out.power_profile = Some(s);
            }
            other => return Err(format!("unexpected property {other:?} (additionalProperties=false)")),
        }
    }
    Ok(out)
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::fs;

    fn fake_zoneinfo() -> std::path::PathBuf {
        let dir = std::env::temp_dir().join(format!("myos-tz-test-{}", std::process::id()));
        let _ = fs::remove_dir_all(&dir);
        fs::create_dir_all(dir.join("Asia")).unwrap();
        fs::write(dir.join("UTC"), b"TZif2").unwrap();
        fs::write(dir.join("Asia/Kolkata"), b"TZif2").unwrap();
        dir
    }

    #[test]
    fn accepts_valid_payload_and_rejects_injection_or_unknown_fields() {
        let zi = fake_zoneinfo();
        let ok = validate_request(
            r#"{"hostname":"myos-box","timezone":"Asia/Kolkata","power_profile":"performance"}"#,
            &zi,
        )
        .unwrap();
        assert_eq!(ok.hostname.as_deref(), Some("myos-box"));
        assert_eq!(ok.timezone.as_deref(), Some("Asia/Kolkata"));
        assert_eq!(ok.power_profile.as_deref(), Some("performance"));

        assert!(validate_request(r#"{}"#, &zi).is_err());
        assert!(validate_request(r#"{"extra":"no"}"#, &zi).is_err());
        assert!(validate_request(r#"{"hostname":"bad host;rm"}"#, &zi).is_err());
        assert!(validate_request(r#"{"hostname":"-leading"}"#, &zi).is_err());
        assert!(validate_request(r#"{"timezone":"../../etc/passwd"}"#, &zi).is_err());
        assert!(validate_request(r#"{"power_profile":"turbo"}"#, &zi).is_err());
        assert!(validate_request(r#"{"hostname":123}"#, &zi).is_err());
        let _ = fs::remove_dir_all(&zi);
    }
}
