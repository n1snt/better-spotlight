use std::{env, path::PathBuf, process::Command};

fn main() {
    assert_eq!(env::var("CARGO_CFG_TARGET_OS").unwrap(), "macos");
    println!("cargo:rerun-if-changed=native");
    println!("cargo:rerun-if-env-changed=MACOSX_DEPLOYMENT_TARGET");
    let out = PathBuf::from(env::var_os("OUT_DIR").unwrap());
    let arch = match env::var("CARGO_CFG_TARGET_ARCH").unwrap().as_str() {
        "aarch64" => "arm64",
        "x86_64" => "x86_64",
        arch => panic!("unsupported macOS architecture: {arch}"),
    };
    for module in [
        "Application",
        "HotKey",
        "LauncherSettings",
        "SettingsWindow",
        "SettingsPage",
        "PointField",
        "ExcludedAppsView",
        "Panel",
        "CurrencyAmount",
        "RateTable",
        "CurrencyRates",
        "SearchSurface",
        "ResultsList",
        "ResultCell",
    ] {
        let object = out.join(format!("{module}.o"));
        let status = Command::new("xcrun")
            .args([
                "--sdk",
                "macosx",
                "clang",
                "-arch",
                arch,
                "-fobjc-arc",
                "-Wall",
                "-Wextra",
                "-Werror",
                "-Os",
                "-c",
            ])
            .arg(format!("native/{module}.m"))
            .arg("-o")
            .arg(&object)
            .status()
            .expect("Xcode Command Line Tools are required");
        assert!(status.success(), "failed to compile {module}");
        println!("cargo:rustc-link-arg={}", object.display());
    }
    for framework in ["AppKit", "Carbon"] {
        println!("cargo:rustc-link-lib=framework={framework}");
    }
    // Rust links with -nodefaultlibs; Objective-C availability checks need Clang's runtime.
    let runtime = Command::new("xcrun")
        .args([
            "--sdk",
            "macosx",
            "clang",
            "-print-file-name=libclang_rt.osx.a",
        ])
        .output()
        .expect("could not locate the macOS Clang runtime");
    assert!(runtime.status.success(), "Clang runtime lookup failed");
    println!(
        "cargo:rustc-link-arg={}",
        str::from_utf8(&runtime.stdout).unwrap().trim()
    );
}
