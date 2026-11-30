use crate::{calculator, catalog::Catalog};
use std::ffi::{CStr, CString, c_char, c_void};
use std::ptr;

#[unsafe(no_mangle)]
extern "C" fn catalog_load() -> *mut Catalog {
    Box::into_raw(Box::new(Catalog::installed()))
}

#[unsafe(no_mangle)]
unsafe extern "C" fn catalog_free(catalog: *mut Catalog) {
    if !catalog.is_null() {
        // The main thread relinquishes its only reference when replacing the catalog.
        drop(unsafe { Box::from_raw(catalog) });
    }
}

type ShowResult = extern "C" fn(*mut c_void, *const c_char, *const c_char);

#[unsafe(no_mangle)]
unsafe extern "C" fn catalog_configure(
    catalog: *mut Catalog,
    context: *mut c_void,
    excluded: extern "C" fn(*mut c_void, *const c_char) -> bool,
) {
    if let Some(catalog) = unsafe { catalog.as_mut() } {
        catalog.configure(|path| excluded(context, path.as_ptr()));
    }
}

#[unsafe(no_mangle)]
unsafe extern "C" fn launcher_query(
    catalog: *const Catalog,
    input: *const c_char,
    calculator: bool,
    context: *mut c_void,
    show: ShowResult,
) {
    // AppKit supplies a live UTF-8 string and copies callback values before returning.
    let Ok(query) = unsafe { CStr::from_ptr(input) }.to_str() else {
        return;
    };
    if calculator && let Some(answer) = calculator::evaluate(query) {
        let answer = CString::new(answer).expect("formatted number contains no NUL");
        show(context, answer.as_ptr(), ptr::null());
    } else if let Some(apps) = unsafe { catalog.as_ref() } {
        for app in apps.matches(query) {
            show(context, ptr::null(), app.path.as_ptr());
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    extern "C" fn collect(context: *mut c_void, answer: *const c_char, _: *const c_char) {
        let output = unsafe { &mut *context.cast::<Option<String>>() };
        *output = Some(unsafe { CStr::from_ptr(answer) }.to_str().unwrap().into());
    }

    #[test]
    fn calculator_switch_controls_the_query_callback() {
        for (enabled, expected) in [(false, None), (true, Some("4"))] {
            let mut output: Option<String> = None;
            unsafe {
                launcher_query(
                    ptr::null(),
                    c"2+2".as_ptr(),
                    enabled,
                    (&raw mut output).cast(),
                    collect,
                );
            }
            assert_eq!(output.as_deref(), expected);
        }
    }
}
