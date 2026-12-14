use std::env;
use std::path::PathBuf;
use std::process::Command;

fn main() {
    println!("cargo:rerun-if-changed=c/sdbus_shim.c");
    if env::var("CARGO_CFG_TARGET_OS").as_deref() != Ok("linux") {
        return;
    }

    let out_dir = PathBuf::from(env::var("OUT_DIR").expect("OUT_DIR set"));
    let obj_path = out_dir.join("sdbus_shim.o");
    let lib_path = out_dir.join("libsdbus_shim.a");

    let cc = env::var("CC").unwrap_or_else(|_| "gcc".to_string());
    let status = Command::new(&cc)
        .args(["-O2", "-Wall", "-Wextra", "-Werror", "-fPIC", "-c", "c/sdbus_shim.c", "-o"])
        .arg(&obj_path)
        .status()
        .expect("failed to invoke C compiler for c/sdbus_shim.c");
    assert!(status.success(), "gcc failed compiling c/sdbus_shim.c");

    let ar_status = Command::new("ar")
        .args(["rcs"])
        .arg(&lib_path)
        .arg(&obj_path)
        .status()
        .expect("failed to invoke ar");
    assert!(ar_status.success(), "ar failed creating libsdbus_shim.a");

    println!("cargo:rustc-link-search=native={}", out_dir.display());
    println!("cargo:rustc-link-lib=static=sdbus_shim");
    println!("cargo:rustc-link-lib=dylib=systemd");
}
