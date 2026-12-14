use std::collections::BTreeMap;
use std::fs::{self, OpenOptions};
use std::io::Write;
use std::path::Path;
use std::time::{SystemTime, UNIX_EPOCH};

use crate::json::{self, JsonValue};

pub fn utc_iso8601_now() -> String {
    let secs = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|d| d.as_secs() as i64)
        .unwrap_or(0);
    // Howard Hinnant civil_from_days algorithm (exact UTC calendar without libc/chrono deps)
    let days = secs.div_euclid(86_400);
    let rem = secs.rem_euclid(86_400);
    let z = days + 719_468;
    let era = if z >= 0 { z } else { z - 146_096 } / 146_097;
    let doe = z - era * 146_097;
    let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146_096) / 365;
    let y = yoe + era * 400;
    let doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
    let mp = (5 * doy + 2) / 153;
    let d = doy - (153 * mp + 2) / 5 + 1;
    let m = mp + if mp < 10 { 3 } else { -9 };
    let y = y + if m <= 2 { 1 } else { 0 };
    let h = rem / 3600;
    let min = (rem % 3600) / 60;
    let s = rem % 60;
    format!("{y:04}-{m:02}-{d:02}T{h:02}:{min:02}:{s:02}Z")
}

pub fn append_audit_event(
    log_path: &Path,
    sender: &str,
    uid: u64,
    action: &str,
    verdict: &str,
    detail: &str,
) -> std::io::Result<()> {
    if let Some(parent) = log_path.parent() {
        fs::create_dir_all(parent)?;
    }
    let mut obj = BTreeMap::new();
    obj.insert("ts".to_string(), JsonValue::Str(utc_iso8601_now()));
    obj.insert("sender".to_string(), JsonValue::Str(sender.to_string()));
    obj.insert("uid".to_string(), JsonValue::Number(uid as f64));
    obj.insert("action".to_string(), JsonValue::Str(action.to_string()));
    obj.insert("verdict".to_string(), JsonValue::Str(verdict.to_string()));
    obj.insert("detail".to_string(), JsonValue::Str(detail.to_string()));
    let line = json::stringify(&JsonValue::Object(obj)) + "\n";

    let mut f = OpenOptions::new().create(true).append(true).open(log_path)?;
    f.write_all(line.as_bytes())
}

pub fn read_audit_tail(log_path: &Path, limit: usize) -> Vec<JsonValue> {
    let raw = match fs::read_to_string(log_path) {
        Ok(s) => s,
        Err(_) => return Vec::new(),
    };
    let lines: Vec<&str> = raw.lines().filter(|l| !l.trim().is_empty()).collect();
    let start = lines.len().saturating_sub(limit);
    lines[start..]
        .iter()
        .filter_map(|line| json::parse(line).ok())
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn writes_and_tails_audit_jsonl() {
        let p = std::env::temp_dir().join(format!("myos-audit-test-{}.jsonl", std::process::id()));
        let _ = fs::remove_file(&p);
        append_audit_event(&p, ":1.42", 1000, "ApplySettings", "allowed", "hostname=myos-lab").unwrap();
        append_audit_event(&p, ":1.43", 65534, "ApplySettings", "denied", "polkit denied").unwrap();
        let tail = read_audit_tail(&p, 10);
        assert_eq!(tail.len(), 2);
        let _ = fs::remove_file(&p);
    }
}
