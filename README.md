# Better Spotlight

A macOS launcher for apps, arithmetic and currency conversion. Press **⌘ Space** to show or dismiss it. The panel borrows keyboard focus without activating a separate Dock app.

## Build and run

Building requires Rust with `rustfmt` and `clippy` and Xcode Command Line Tools with the macOS 26 SDK or later. The app uses Liquid Glass on macOS 26+ and a solid panel on earlier supported releases.

```sh
make test
make app
open "target/Better Spotlight.app"
```

Before launching, free **⌘ Space** in **System Settings → Keyboard → Keyboard Shortcuts → Spotlight → Show Spotlight search**. If another launcher owns it, change that binding too. Better Spotlight does not modify system shortcuts.

- Type `s` to list every app whose name contains `s`. Use **↑ / ↓** and **Return**, or click a result, to open or focus it. The panel grows to seven visible rows and scrolls for more.
- Type `(18 + 7) * 4` to see `100`. The calculator supports decimals, parentheses and `+ - * /`.
- Type `£100`, `100 pounds` or `100 USD` for a dated conversion to your region’s currency (INR for India). A bare `£` or `USD` searches apps. Currency conversion and Calculator have independent toggles in **Settings → Search**. The first lookup needs internet; subsequent conversions share one cached table.
- Press **⌘ Space** again or **Esc** to dismiss. Press **⌘ Q** with the panel open to quit.
- Open **Better Spotlight.app** in Finder, or press **⌘,** with the launcher open, for Settings. In **Appearance**, type an exact panel width, result row height or corner radius, or adjust it one point at a time. **Save** applies edits across all tabs without restarting; closing the window discards unsaved edits.
- Under **Excluded apps**, check the apps to hide and click **Save**. Uncheck an app to bring it back. Finder is searchable by default.
- Press **↓** in the empty launcher to browse apps alphabetically. Turn this off under **Settings → Search**. Saving keeps Settings open.

The signed local build is self-contained. To start it at login, copy it to Applications and add it under Login Items in System Settings.

See [design and performance](docs/design.md) for the search scope, measurements and how to repeat them.
