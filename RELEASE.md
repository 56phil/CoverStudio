# Release Checklist

CoverStudio is intended to ship as a macOS DMG attached to a GitHub Release.

## First-Time Apple Setup

1. Join the Apple Developer Program.
2. Create or install a `Developer ID Application` certificate.
3. Create a notarytool keychain profile:

```sh
xcrun notarytool store-credentials coverstudio-notary
```

Use your Apple ID, team ID, and an app-specific password when prompted.

## Versioning

The version is declared once, in `Sources/CoverStudio/CLI.swift`:

```swift
let coverStudioVersion = "0.2.0"
```

`scripts/version.sh` reads that line, and `build-app.sh`, `package-release.sh` and
`release-notes.sh` all call it. So `CoverStudio --version`, the bundle's
`CFBundleShortVersionString`, the DMG filename and the release notes header all come
from the same string.

Bump that line to cut a release. Editing a version inside a built `.app` changes
nothing that ships, and a second copy of the number is how the CLI once drifted to
0.1.0 while the bundle moved on.

## Build A Local Test DMG

```sh
./scripts/package-release.sh
```

This creates:

```text
dist/CoverStudio-<version>.dmg
dist/CoverStudio-<version>-notes.md
```

The notes carry the unsigned notice and the commit changelog; see Publish On GitHub.
Unsigned DMGs are useful for your own testing, but they are not ideal for public
users — the generated notes already point at `UNSIGNED_INSTALL.md`.

## Build A Signed And Notarized DMG

```sh
SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" \
NOTARY_PROFILE="coverstudio-notary" \
./scripts/package-release.sh
```

The script:

1. Builds `CoverStudio.app`, ad-hoc signed.
2. Re-signs the app with `SIGN_IDENTITY` when it is set.
3. Creates a drag-to-Applications DMG.
4. Signs the DMG.
5. Notarizes and staples the DMG when `NOTARY_PROFILE` is set.

## Publish On GitHub

The packaging step writes the release notes next to the DMG, so nothing in them is
hand-edited:

```sh
gh release create <version> dist/CoverStudio-<version>.dmg \
    --target main \
    --notes-file dist/CoverStudio-<version>-notes.md
```

`scripts/release-notes.sh` builds them from two things:

- **The signing that happened.** `SIGN_IDENTITY` and `NOTARY_PROFILE` decide the
  Install paragraph — signed and notarized, signed only, or unsigned with the
  first-launch steps from `UNSIGNED_INSTALL.md`. A re-cut is generated, not edited.
- **The commits since the previous tag**, grouped into features, fixes,
  documentation and internal work.

A signed re-cut of an existing release is therefore two commands plus an upload:

```sh
SIGN_IDENTITY="Developer ID Application: … (TEAMID)" \
NOTARY_PROFILE="coverstudio-notary" ./scripts/package-release.sh
gh release upload <version> dist/CoverStudio-<version>.dmg --clobber
gh release edit <version> --prerelease=false \
    --notes-file dist/CoverStudio-<version>-notes.md
```

Say in the release that users download the DMG from Releases, not the source ZIP.
