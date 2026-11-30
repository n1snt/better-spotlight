mod bridge;
mod calculator;
mod catalog;

unsafe extern "C" {
    fn run_application();
}

fn main() {
    // AppKit owns the event loop for the lifetime of the process.
    unsafe { run_application() }
}
