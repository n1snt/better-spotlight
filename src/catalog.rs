use std::{
    env,
    ffi::CString,
    fs,
    os::unix::ffi::OsStrExt,
    path::{Path, PathBuf},
};

pub struct App {
    pub path: CString,
    key: String,
    search_key: String,
    excluded: bool,
}

#[derive(Default)]
pub struct Catalog(Vec<App>);

impl Catalog {
    pub fn installed() -> Self {
        let mut catalog = Self::default();
        if let Some(home) = env::var_os("HOME") {
            catalog.scan(&PathBuf::from(home).join("Applications"));
        }
        for root in [
            "/Applications",
            "/System/Applications",
            "/System/Library/CoreServices/Applications",
        ] {
            catalog.scan(Path::new(root));
        }
        let finder = Path::new("/System/Library/CoreServices/Finder.app");
        if finder.is_dir() {
            catalog.add(finder);
        }
        catalog
    }

    fn scan(&mut self, root: &Path) {
        let Ok(entries) = fs::read_dir(root) else {
            return;
        };
        for entry in entries.flatten() {
            let path = entry.path();
            if entry.file_name().as_bytes().starts_with(b".") {
                continue;
            }
            if path.extension().is_some_and(|ext| ext == "app") && path.is_dir() {
                self.add(&path);
            } else if entry.file_type().is_ok_and(|kind| kind.is_dir())
                && (path.extension().is_none()
                    || path.extension().is_some_and(|e| e == "localized"))
            {
                self.scan(&path);
            }
        }
    }

    fn add(&mut self, path: &Path) {
        let Some(name) = path.file_stem().and_then(|stem| stem.to_str()) else {
            return;
        };
        let key = name.to_lowercase();
        self.0.push(App {
            path: CString::new(path.as_os_str().as_bytes())
                .expect("filesystem path contains no NUL"),
            search_key: key.replace(' ', ""),
            key,
            excluded: false,
        });
    }

    pub fn configure(&mut self, mut excluded: impl FnMut(&std::ffi::CStr) -> bool) {
        for app in &mut self.0 {
            app.excluded = excluded(&app.path);
        }
    }

    pub fn matches(&self, query: &str) -> Vec<&App> {
        if query.is_empty() {
            let mut visible: Vec<_> = self.0.iter().filter(|app| !app.excluded).collect();
            visible.sort_unstable_by_key(|app| (&app.key, &app.path));
            return visible;
        }
        let query = query.trim().to_lowercase().replace(' ', "");
        if query.is_empty() {
            return Vec::new();
        }
        let mut matches: Vec<_> = self
            .0
            .iter()
            .filter(|app| !app.excluded)
            .filter_map(|app| {
                let offset = app.search_key.find(&query)?;
                let score = (offset, app.key.len(), &app.key, &app.path);
                Some((score, app))
            })
            .collect();
        matches.sort_unstable_by_key(|(score, _)| *score);
        matches.into_iter().map(|(_, app)| app).collect()
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn returns_all_substring_matches_in_rank_order() {
        let mut catalog = Catalog::default();
        for path in [
            "My Safari.app",
            "Safari Technology Preview.app",
            "Safari.app",
            "Terminal.app",
        ] {
            catalog.add(Path::new(path));
        }
        let names: Vec<_> = catalog
            .matches("  S ")
            .into_iter()
            .map(|app| app.path.to_str().unwrap())
            .collect();
        assert_eq!(
            names,
            [
                "Safari.app",
                "Safari Technology Preview.app",
                "My Safari.app"
            ]
        );
        assert!(catalog.matches("missing").is_empty());
        assert!(catalog.matches(" ").is_empty());
        catalog.configure(|path| path == c"Safari Technology Preview.app");
        let visible: Vec<_> = catalog
            .matches("")
            .iter()
            .map(|app| app.key.as_str())
            .collect();
        assert_eq!(visible, ["my safari", "safari", "terminal"]);
    }

    #[test]
    fn matches_across_spaces_in_app_names() {
        let mut catalog = Catalog::default();
        catalog.add(Path::new("Photo Booth.app"));
        for query in ["photob", "photobooth", "Photo Booth"] {
            assert_eq!(catalog.matches(query).len(), 1, "{query}");
        }
        assert!(catalog.matches("photoboth").is_empty());
    }

    #[test]
    fn finder_can_be_excluded_and_restored_without_rescanning() {
        let mut catalog = Catalog::installed();
        let finder = c"/System/Library/CoreServices/Finder.app";
        assert!(
            catalog
                .matches("finder")
                .iter()
                .any(|app| app.path.as_c_str() == finder)
        );
        catalog.configure(|path| path == finder);
        assert!(
            catalog
                .matches("find")
                .iter()
                .all(|app| app.path.as_c_str() != finder)
        );
        catalog.configure(|_| false);
        assert!(
            catalog
                .matches("Finder")
                .iter()
                .any(|app| app.path.as_c_str() == finder)
        );
    }

    #[test]
    #[ignore = "measures the installed app catalog on the current Mac"]
    fn benchmark_installed_apps() {
        use std::{hint::black_box, time::Instant};

        let start = Instant::now();
        let catalog = Catalog::installed();
        println!("{} apps indexed in {:?}", catalog.0.len(), start.elapsed());
        let mut samples = Vec::new();
        for query in ["sa", "term", "settings", "zzz"]
            .into_iter()
            .cycle()
            .take(10000)
        {
            let start = Instant::now();
            black_box(catalog.matches(black_box(query)));
            samples.push(start.elapsed());
        }
        samples.sort_unstable();
        println!("Cached lookup p95: {:?}", samples[9499]);
    }
}
