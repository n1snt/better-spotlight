# Changelog

## 1.0.3

- Find apps without typing spaces in their names. For example, `photobooth` now finds Photo Booth.

## 1.0.2

- Reopen directly into an empty, focused search bar after dismissing a populated list. At 398 pt on an M1 Pro, median panel reopen time went from 7.73 to 7.00 ms and p95 from 14.20 to 11.40 ms.
- Reuse existing rows and icons when an edit produces the same results. Calculator answers and currency fetch dates still update when they change.

## 1.0.1

First packaged release. Better Spotlight launches apps (including Finder), evaluates arithmetic, and converts currencies to the macOS region’s currency. Use ⌘ Space to toggle the launcher and ⌘, for Settings. Appearance, search behavior, and excluded apps can be changed without restarting.

The universal DMG supports Apple silicon and Intel on macOS 12 and later. Liquid Glass requires macOS 26.
