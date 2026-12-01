// Compile the production Catalog implementation directly, but scan only the
// two public app roots shared with the Spotlight query.
include!("../src/catalog.rs");

use std::{hint::black_box, time::Instant};

const ROOTS: [&str; 2] = ["/Applications", "/System/Applications"];

fn json_string(value: &str) -> String {
    let mut out = String::from("\"");
    for c in value.chars() {
        match c {
            '"' => out.push_str("\\\""),
            '\\' => out.push_str("\\\\"),
            '\n' => out.push_str("\\n"),
            '\r' => out.push_str("\\r"),
            '\t' => out.push_str("\\t"),
            c if c.is_control() => out.push_str(&format!("\\u{:04x}", c as u32)),
            c => out.push(c),
        }
    }
    out.push('"');
    out
}

fn main() {
    let mut args = std::env::args().skip(1);
    let warmups: usize = args
        .next()
        .expect("warm-up count")
        .parse()
        .expect("integer");
    let trials: usize = args.next().expect("trial count").parse().expect("integer");
    let queries: Vec<_> = args.collect();
    assert!(warmups > 0 && trials > 0 && !queries.is_empty());

    let mut catalog = Catalog::default();
    for root in ROOTS {
        catalog.scan(std::path::Path::new(root));
    }

    for query in &queries {
        for _ in 0..warmups {
            black_box(catalog.matches(black_box(query)));
        }
        for trial in 0..trials {
            let start = Instant::now();
            let matches = black_box(catalog.matches(black_box(query)));
            let elapsed_ns = start.elapsed().as_nanos();
            let mut paths: Vec<_> = matches
                .iter()
                .filter_map(|app| app.path.to_str().ok())
                .filter(|path| {
                    ROOTS
                        .iter()
                        .any(|root| path.starts_with(&format!("{root}/")))
                })
                .map(str::to_owned)
                .collect();
            paths.sort();
            let paths_json = paths
                .iter()
                .map(|path| json_string(path))
                .collect::<Vec<_>>()
                .join(",");
            println!(
                "{{\"query\":{},\"trial\":{},\"elapsed_ns\":{},\"paths\":[{}]}}",
                json_string(query),
                trial,
                elapsed_ns,
                paths_json
            );
        }
    }
}
