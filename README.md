# Better Spotlight

A macOS launcher for apps, arithmetic and currency conversion. Press **⌘ Space** to show or dismiss it. The panel borrows keyboard focus without activating a separate Dock app.

[Download for macOS](https://github.com/n1snt/better-spotlight/releases/latest) · Apple silicon and Intel · macOS 12 or later

[<img src="docs/screenshots/launcher-search.png" width="560" alt="Better Spotlight showing six matching apps for s, with Safari selected">](docs/screenshots/launcher-search.png)

## Install

Open the universal DMG and drag **Better Spotlight** into **Applications**. The release is ad-hoc signed, not notarized. The app uses Liquid Glass on macOS 26+ and a solid panel on earlier releases.

Before launching, free **⌘ Space** in **System Settings → Keyboard → Keyboard Shortcuts → Spotlight → Show Spotlight search**. If another launcher owns it, change that binding too. Better Spotlight does not modify system shortcuts.

## Use the launcher

- Type `s` to list every app whose name contains `s`. Use **↑ / ↓** and **Return**, or click a result, to open or focus it. The panel grows to seven visible rows and scrolls for more.
- Type `(18 + 7) * 4` to see `100`. The calculator supports decimals, parentheses and `+ - * /`.
- Type `£100`, `100 pounds` or `100 USD` for a dated conversion to your region’s currency (INR for India). A bare `£` or `USD` searches apps. Currency conversion and Calculator have independent toggles in **Settings → Search**. The first lookup needs internet; subsequent conversions share one cached table.
- Press **⌘ Space** again or **Esc** to dismiss. Press **⌘ Q** with the panel open to quit.
- Open **Better Spotlight.app** in Finder, or press **⌘,** with the launcher open, for Settings. In **Appearance**, type an exact panel width, result row height or corner radius, or adjust it one point at a time. **Save** applies edits across all tabs without restarting; closing the window discards unsaved edits.
- Under **Excluded apps**, check the apps to hide and click **Save**. Uncheck an app to bring it back. Finder is searchable by default.
- Press **↓** in the empty launcher to browse apps alphabetically. Turn this off under **Settings → Search**. Saving keeps Settings open.

To start it at login, add Better Spotlight under Login Items in System Settings.

| Calculator | Currency conversion |
| :---: | :---: |
| [<img src="docs/screenshots/launcher-calculator.png" width="380" alt="The calculator displays 4 for 2+2">](docs/screenshots/launcher-calculator.png) | [<img src="docs/screenshots/launcher-currency.png" width="380" alt="Sample GBP-to-INR conversion with a grey last-fetched date">](docs/screenshots/launcher-currency.png) |

| Appearance | Excluded apps |
| :---: | :---: |
| [<img src="docs/screenshots/settings-appearance.png" width="380" alt="Appearance settings with precise width, row height and radius controls">](docs/screenshots/settings-appearance.png) | [<img src="docs/screenshots/settings-excluded-apps.png" width="380" alt="Searchable checklist for hiding apps from the launcher">](docs/screenshots/settings-excluded-apps.png) |

The screenshots use sample app lists and offline fixture rates. To capture them from the native views on macOS, run `scripts/screenshots.sh`.

## Performance

On an M1 Pro, Better Spotlight’s cached matcher and Apple’s Spotlight index returned identical application paths for five searches over 100 measured trials. Per-term medians were **3.7–6.8 µs** for in-memory matching and **117–122 ms** for the public Spotlight metadata API to finish its initial gather. These are different operations; they do **not** measure either launcher’s shortcut-to-screen latency.

[Measurements and resource usage](docs/performance.md) · [Reproduce the comparison](docs/benchmark.md)

With no launcher window on screen, the CI-built **1.0.1 used 29.11 MiB** of main-process physical memory in three 30-second samples. Apple’s Spotlight UI process could not be measured separately on this Mac, so there is no comparative RAM or CPU claim.

## Build from source

Install `rustup` and Xcode Command Line Tools with the macOS 26 SDK or later. Then:

```sh
make test
make app
open "target/Better Spotlight.app"
```

[Design](docs/design.md) · [Checks and releases](docs/releases.md) · [Changelog](CHANGELOG.md)
