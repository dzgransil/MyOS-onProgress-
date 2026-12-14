mod audit;
mod json;
mod schema;
mod sys;

use std::collections::BTreeMap;
use std::ffi::{CStr, CString};
use std::os::raw::{c_char, c_int, c_void};

use json::JsonValue;
use sys::SysPaths;

const ACTION_MANAGE: &str = "org.myos.System1.manage";

extern "C" {
    fn myos_c_run_daemon() -> c_int;
    fn myos_c_polkit_check(
        bus: *mut c_void,
        sender: *const c_char,
        action_id: *const c_char,
        out_authorized: *mut c_int,
        err_buf: *mut c_char,
        err_cap: usize,
    ) -> c_int;
}

unsafe fn set_c_out(slot: *mut *mut c_char, text: &str) {
    if slot.is_null() {
        return;
    }
    let clean: String = text.chars().filter(|&c| c != '\0').collect();
    if let Ok(cstr) = CString::new(clean) {
        *slot = cstr.into_raw();
    }
}

#[no_mangle]
pub unsafe extern "C" fn myos_rust_free_str(ptr: *mut c_char) {
    if !ptr.is_null() {
        drop(CString::from_raw(ptr));
    }
}

#[no_mangle]
pub unsafe extern "C" fn myos_rust_get_state(
    _sender: *const c_char,
    _uid: u64,
    out_json: *mut *mut c_char,
    _out_err_name: *mut *mut c_char,
    _out_err_msg: *mut *mut c_char,
) -> c_int {
    let paths = SysPaths::live();
    let payload = sys::build_state_json(&paths);
    set_c_out(out_json, &payload);
    0
}

#[no_mangle]
pub unsafe extern "C" fn myos_rust_apply_settings(
    bus: *mut c_void,
    sender: *const c_char,
    uid: u64,
    req_json: *const c_char,
    out_json: *mut *mut c_char,
    out_err_name: *mut *mut c_char,
    out_err_msg: *mut *mut c_char,
) -> c_int {
    let sender_str = if sender.is_null() {
        ""
    } else {
        CStr::from_ptr(sender).to_str().unwrap_or("")
    };
    let req_str = if req_json.is_null() {
        ""
    } else {
        CStr::from_ptr(req_json).to_str().unwrap_or("")
    };

    let paths = SysPaths::live();
    let validated = match schema::validate_request(req_str, &paths.zoneinfo_dir) {
        Ok(v) => v,
        Err(reason) => {
            let _ = audit::append_audit_event(
                &paths.audit_log,
                sender_str,
                uid,
                "ApplySettings",
                "rejected-schema",
                &reason,
            );
            set_c_out(out_err_name, "org.myos.System1.Error.InvalidSchema");
            set_c_out(out_err_msg, &reason);
            return -1;
        }
    };

    let mut authorized: c_int = 0;
    let mut err_buf = [0 as c_char; 256];
    let action_c = CString::new(ACTION_MANAGE).expect("static action id");
    let pk_rc = myos_c_polkit_check(
        bus,
        sender,
        action_c.as_ptr(),
        &mut authorized,
        err_buf.as_mut_ptr(),
        err_buf.len(),
    );
    let pk_msg = CStr::from_ptr(err_buf.as_ptr()).to_str().unwrap_or("polkit failure");
    if pk_rc < 0 || authorized == 0 {
        let _ = audit::append_audit_event(
            &paths.audit_log,
            sender_str,
            uid,
            "ApplySettings",
            "denied-polkit",
            pk_msg,
        );
        set_c_out(out_err_name, "org.myos.System1.Error.AccessDenied");
        set_c_out(out_err_msg, pk_msg);
        return -1;
    }

    match sys::apply_validated(&validated, &paths) {
        Ok(changed) => {
            let summary = changed.join(", ");
            let _ = audit::append_audit_event(
                &paths.audit_log,
                sender_str,
                uid,
                "ApplySettings",
                "allowed",
                &summary,
            );
            let mut resp = BTreeMap::new();
            resp.insert("status".to_string(), JsonValue::Str("applied".to_string()));
            resp.insert(
                "applied".to_string(),
                JsonValue::Array(changed.into_iter().map(JsonValue::Str).collect()),
            );
            resp.insert("hostname".to_string(), JsonValue::Str(sys::read_hostname(&paths)));
            resp.insert("timezone".to_string(), JsonValue::Str(sys::read_timezone(&paths)));
            resp.insert(
                "power_profile".to_string(),
                JsonValue::Str(sys::read_power_profile(&paths)),
            );
            set_c_out(out_json, &json::stringify(&JsonValue::Object(resp)));
            0
        }
        Err(reason) => {
            let _ = audit::append_audit_event(
                &paths.audit_log,
                sender_str,
                uid,
                "ApplySettings",
                "failed-apply",
                &reason,
            );
            set_c_out(out_err_name, "org.myos.System1.Error.ApplyFailed");
            set_c_out(out_err_msg, &reason);
            -1
        }
    }
}

fn main() {
    let rc = unsafe { myos_c_run_daemon() };
    if rc < 0 {
        std::process::exit(1);
    }
}
