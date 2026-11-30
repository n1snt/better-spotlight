# Checks and releases

Better Spotlight follows the [Better Stats release pipeline](https://github.com/n1snt/better-stats/blob/main/docs/releases.md). [GitHub Actions](../.github/workflows/checks.yml) publishes the same disk image it verifies, not a workstation build.

1. **Source:** resolve one commit. Compare `VERSION`, Cargo package metadata and both bundle versions in `resources/Info.plist`. A release tag must match that version.
2. **Test and build:** in parallel, run `make test` and compile both Rust targets and their native AppKit code. Combine the binaries with `lipo`, then ad-hoc sign the universal app. Transfer the bundle in a ZIP so the executable bit and signature survive.
3. **Package:** build the drag-to-Applications DMG with pinned, hash-checked packaging tools. Mount it read-only and verify the Applications link, Finder layout, signature, versions, and minimum macOS version in both slices.
4. **Publish:** only version tags and explicit tag-recovery runs reach this job. Check that the tag still resolves to the tested SHA. Verify the package SHA-256 before upload and against GitHub’s asset digest before publishing the draft. Only this job has `contents: write`.

The [first hosted packaging check](https://github.com/n1snt/better-spotlight/actions/runs/46530934405) built both architectures, passed the Rust and native UI tests, and verified the mounted 1.0.1 installer without publishing from `main`.

`main` pushes and pull requests run checks through packaging but never publish a release. `rust-toolchain.toml` selects Rust; macOS jobs use Xcode 27.2. The binaries target macOS 12.0 on Intel and Apple silicon. Ad-hoc signing verifies bundle integrity; this is not a Developer ID signature or Apple notarization.

## Cut a version

Update `VERSION`, `Cargo.toml`, `Cargo.lock`, `resources/Info.plist`, and `CHANGELOG.md` in the same release preparation. Run `make test`, `make app`, and `scripts/check-version vMAJOR.MINOR.PATCH`. Obtain release authorization and push the reviewed commit to `main`. Confirm neither tag spelling nor a release already exists. Create an annotated `vMAJOR.MINOR.PATCH` tag at that SHA and push only that tag.

Watch the tag run with `gh run watch RUN_ID --exit-status`. A workflow artifact or draft is not a release. Confirm the release is public, the tag points at the intended commit, and the DMG downloaded by `gh release download` matches the SHA-256 returned by the release API.

## Retry or reproduce

For transient failures use `gh run rerun RUN_ID --failed`. For a workflow fix, use `gh workflow run checks.yml --ref main -f tag=vMAJOR.MINOR.PATCH`: the app and tests still come from the immutable tag. Do not move the tag or replace a published DMG. If app source must change after tagging, use another version.

To exercise packaging locally, install `aarch64-apple-darwin` and `x86_64-apple-darwin` with `rustup target add`, then run `make dmg`. Output goes to `target/releases/`. This is a local packaging check; separately built disk images need not be byte-identical. To get the actual release artifact, use the [Releases page](https://github.com/n1snt/better-spotlight/releases).
