# Design and performance

Rust owns the catalog, matching and arithmetic. Small Objective-C files call Apple's AppKit and Carbon frameworks directly; there are no third-party crates, embedded webviews or helper processes. The release bundle uses ad hoc signing for local use.

## Opening and searching

The launch process prepares one nonactivating `NSPanel` and registers a global hotkey. Pressing the shortcut shows or hides that same panel; holding the keys does not repeatedly toggle it. The field starts empty on each open. The system handles keyboard focus when the panel closes.

One background scan walks `/Applications`, `~/Applications`, `/System/Applications` and `/System/Library/CoreServices/Applications`. It finds app bundles in ordinary subfolders and stops at bundle boundaries. It does not follow directory symlinks into other trees. Matching uses the bundle filename without `.app`, ignoring case and spaces. The catalog stores a search key without spaces so `photobooth` finds Photo Booth as in Spotlight, without rebuilding keys while typing. Alphabetical sorting still uses names with spaces. All matching apps are returned: earlier substring matches win, then shorter names, then alphabetical order. Return opens the selected path through `NSWorkspace`.

The empty panel is a 60-point search bar. Results grow downward so the field does not move. Seven rows fit before scrolling, or fewer on a short screen. The native table reuses its row views. Only rows requested for display load icons, using the file's effective icon on a background queue with two workers. A bounded cache avoids repeating those lookups while typing. Calculator answers and empty states use one row; clearing the query removes it.

On macOS 26 and later, one regular `NSGlassEffectView` surrounds the field and results by default. The rows share the panel's material, and older systems retain the solid background. The empty field has a search icon and an accessibility label.

Finder lives outside the usual app folders. The scan checks `/System/Library/CoreServices/Finder.app` explicitly so it can include Finder without indexing unrelated system helpers. The Finder regression test checks that system bundle on the local Mac.

When a search has no matches, the panel returns to search-bar height. A secondary label sits beside the editable query, leaving the results list for actual results. The loading state remains distinct until the first catalog is ready.

## Settings

Finder and the launcher's ⌘, shortcut open a native Settings window in the same process. The Dock icon and application menu appear while Settings is open. Closing Settings leaves the hotkey running.

| Setting | Default | Behavior |
| --- | --- | --- |
| Search prompt | Empty | Optional text shown only in an empty field. |
| Panel width | 560 pt | 320–1,200 pt, limited by the active screen. |
| Result row height | 48 pt | 36–72 pt. The icon and text stay centered; the empty search bar keeps its height. |
| Corner radius | 15 pt | 0–30 pt, for either material. |
| Liquid Glass | On when supported | Turn off for a solid panel; requires macOS 26. |
| Calculator | On | Turning it off bypasses arithmetic evaluation and still searches app names. |
| Currency conversion | On | An amount plus a currency converts to the macOS region’s currency. A bare name, code or symbol stays on the search path. |
| Browsing | On | Press ↓ in an empty search to list non-excluded apps alphabetically. The first press selects the first app; subsequent arrow presses navigate. |
| Excluded apps | None | Check installed apps to hide them from every search. Uncheck and save to show them again. |

Exclusions identify a bundle path, so two apps with the same name can be managed separately. Hover over a checkbox for its path. Moving or renaming an app gives it a new path. Missing excluded apps remain in Settings so you can clear them. Saving or replacing the catalog marks matching entries in Rust; typing does not read preferences or resolve file paths to determine visibility.

Settings has three native tabs. Appearance accepts exact whole-point dimensions, with one-point steppers and visible ranges. Search groups the keyboard, calculator and currency options. Excluded Apps gives the searchable checklist the full page; resize the window to see more apps.

Switching tabs preserves the draft. Save validates all three dimensions before writing any changes; an invalid entry brings Appearance back into view for correction. Restore Defaults resets the draft across tabs, and Save confirms it. The launcher reads an in-memory settings object and never reads preferences on a keystroke.

The outer content layer clips the results and background to the same corner radius in both materials. After a height change, the panel lays out the list before refreshing its shadow. Row height and visible list height both use the table’s actual row height so scrolling and selection stay aligned.

Save leaves the Settings window open. Subsequent edits remain a separate draft until the next Save.

The main thread swaps in the completed catalog. After five minutes, the **next open** requests a refresh; typing continues against the existing catalog while it runs. Moving an app may leave a stale match until then. No timer runs to keep the catalog current.

Arithmetic uses finite `f64` values, rounds the display to 15 significant digits and rejects incomplete expressions and division by zero. The input limit is 1,024 bytes for arithmetic. The calculator fixtures use hand-calculated arithmetic; the synthetic Safari names in the ranking test specify the intended tie-break.

## Currency conversion

Currency input uses Foundation’s ISO currency list and locale data for localized names, currency symbols, number separators and the target currency. Common aliases include `pounds` (GBP), `$` (USD) and `¥` (JPY); use an ISO code for an unambiguous source. The result shows only the localized target amount because the input is already visible above it. The grey date on the right is the last successful fetch in local time (`dd/MM/yyyy`); the provider’s publication date still controls quote expiry. Recognition and quote coverage are separate: a recognized code missing from the rates table shows “Rate unavailable.”

Rates come from the [daily currency API](https://github.com/fawazahmed0/exchange-api). One fixed USD-base request to jsDelivr (with the provider’s Cloudflare mirror as fallback) covers every pair; neither the query text nor the amount is sent. Cross rates use target units per USD divided by source units per USD. Quotes are reference values, not bank prices.

The first recognized conversion reads `~/Library/Caches/local.better-spotlight/currency-rates.json` off the main thread. The cache records the publication date, last successful fetch and last failed fetch. A query after **24 hours** starts one asynchronous refresh and keeps displaying a usable cached result. At **7 days from the publication date** (midnight UTC) the old quote is no longer shown. A failed refresh backs off for **15 minutes**, including across restarts. No timer runs, and typing another query while fetching doesn’t start another request. A completion updates whichever query is currently visible.

## Measuring it

When an edit yields the same ordered app URLs, or the same message, symbol and fetch date, the table keeps its existing cells and icon requests. A new edit still selects the first match; a catalog refresh keeps the selected app when possible. Dismissing the panel clears its search state after the window is hidden. On reopen it sets the collapsed frame once, without querying or drawing the previous list.

`make bench` now uses a 398 pt panel and leaves a populated Safari result on dismissal. On the M1 Pro we ran the same probe against the old and new panel code in three pairs (before/after, after/before, before/after), 40 warm samples per run. Below are the medians of the three run medians and of the three run p95s, in milliseconds:

| Panel operation | Median before → after | p95 before → after |
| --- | ---: | ---: |
| Reopen after dismissing Safari | 7.73 → 7.00 | 14.20 → 11.40 |
| Expand to seven results | 17.28 → 16.80 | 21.74 → 20.45 |
| Edit `sa` → `saf` (same Safari row) | 7.26 → 7.45 | 10.83 → 10.07 |

The reopen median improved in each pair. Reusing an unchanged cell eliminates a reload, but did not produce a consistent wall-time improvement. These intervals include submitting the frame; dismissal, physical input and display scan-out are outside them. They are separate from the Accessibility comparison with Apple Spotlight.

Run `make bench` in a graphical login session. It measures a real catalog scan and 10,000 cached lookups, then briefly opens and hides the production panel on screen. The panel probe starts after the panel is constructed, stops after drawing and flushing the Core Animation transaction, and verifies the field editor. It does not register a shortcut or change system settings.

Original single-result baseline (two runs on Apple M1 Pro, macOS 27.2.1):

| Measurement | Result |
| --- | ---: |
| Scan of 108 apps | 1.82–8.45 ms |
| Cached lookup, p95 | 5.71–8.63 µs |
| First prepared panel open | 54.39–58.13 ms |
| Warm panel open, p95 of 40 | 14.32–14.45 ms |

With the scrollable results list on the same Mac, one run indexed 108 apps in 3.65 ms, ranked cached results in 4.71 µs p95, and opened the empty panel in 55.50 ms the first time and 11.83 ms p95 warm. The cached search benchmark measures ranking only, not row rendering or icon loading.

To compare materials, the panel probe now types `s` into the field, expands to seven fixture rows and flushes drawing before clearing the field. Two consecutive 40-sample runs per material on the same M1 Pro gave the following p95 times (milliseconds, first run / second run):

| Material | Warm open | Expand to seven rows |
| --- | ---: | ---: |
| Solid | 25.25 / 8.51 | 25.82 / 12.90 |
| Liquid Glass | 28.48 / 9.08 | 30.43 / 16.14 |

Both materials were slower in their first run. The probe includes UI submission, not time spent later in the display compositor or asynchronous icon completion.

Compare on the same Mac, screen, refresh rate and power mode. The primary user-facing target is **under 50 ms p95 from shortcut to a visible, ready-to-type field**. The panel probe excludes OS key delivery, physical display latency and process startup. To verify the full target, record physical shortcut presses and the screen with a high-frame-rate camera; report cold and warm opens separately. Binary size is not a memory measurement.
