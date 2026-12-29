# CoverStudio

CoverStudio is a macOS app for designing and tuning full-wrap book covers.

It is built for authors and small publishers who need more control than a
template-only tool gives them: exact print dimensions, front/spine/back layout
controls, Markdown project files, and export-ready cover images.

The first target workflow is Amazon KDP paperback and hardcover cover creation,
especially projects that already keep cover metadata in `cover/cover.md`.

## Current Status

CoverStudio is early software. It can already:

- Load and save cover metadata from YAML and Markdown frontmatter.
- Preview a full wraparound cover with guides.
- Configure paperback and hardcover geometry.
- Use KDP-style trim, spine, hinge, wrap, bleed, and safe-area values.
- Place front-cover art, title, subtitle, and author text.
- Preserve precomposed front art with `front_text: false`.
- Tune spine text, spine color, and color extension, in inches or as a percentage of the cover width so the band scales across trims.
- Place back-cover blurb, quote, author bio, and author photo.
- Set the back-cover blurb, quote, attribution, and bio font sizes, per binding (paperback and hardcover independently).
- Give each text box its own font and colour, using an installed font or a font file kept beside the project.
- Take the page count from the typeset interior PDF, from the Setup tab or the command line.
- Ask before closing a window or quitting with unsaved edits.
- Reopen a book from File ▸ Open Recent, since a shelf of books is the normal case.
- Update the preview as you type, with one undo step per burst of edits instead of one per letter.
- Check a cover before rendering: required art, hex colours, font names, the paper the interior offers, and the spine against the page count.
- Report copy that had to be clipped, on the back cover and on the spine.
- Export the full wraparound cover as PDF or PNG, the front cover as JPEG, and the ebook cover at 1600 × 2400.
- Write exports to the project's `cover` folder, creating it when absent; the export sheet can redirect a single run elsewhere, and the work runs in the background.
- Show the guide in the app with **⌘?**, and the full command-line usage from the Help menu.
- Run headless: `render`, `validate`, and `inspect` subcommands for scripts and CI.

The app is being developed against real book projects, so compatibility with
existing cover metadata matters as much as the native UI.

## Requirements

- macOS 14 or newer
- Xcode command line tools
- Swift 5.10 or newer

## Help

In the app, **⌘?** opens the guide — Help ▸ CoverStudio Help — and Help ▸
Command-Line Usage shows the same usage text the terminal prints. The guide ships
inside the app, so it works offline. From a terminal, `CoverStudio help` prints the
usage and `CoverStudio --version` the version.

## Headless Use

CoverStudio is a GUI app when launched with no arguments, and a command-line
tool when given a subcommand. The same binary does both, and both render
through the same code path, so a headless run produces the cover the window
would have shown.

This is for scripts, hooks, and CI: regenerate a cover after the page count
changes, or gate a commit on whether the cover still validates.

```sh
swift build -c release
BIN=.build/release/CoverStudio

# Render the full wraparound cover and a front-cover crop.
$BIN render ~/Developer/LaTeX/AllMyBooks/pic \
     --out-pdf build/pic-cover.pdf \
     --out-png build/pic-cover.png \
     --out-front build/pic-front.jpg

# Render the ebook cover: the front panel at 1600 × 2400, the one frame the
# whole corpus uses, padded to it with the spine colour rather than cropped.
$BIN render ~/Developer/LaTeX/AllMyBooks/pic --out-kindle cover/kindle-pic.jpg

# Check the cover without rendering anything.
$BIN validate ~/Developer/LaTeX/AllMyBooks/pic

# Take the page count from the typeset interior instead of transcribing it, so the
# spine matches the book that was actually built. Works on all three commands.
$BIN render ~/Developer/LaTeX/AllMyBooks/pic \
     --pages-from build/pb/pic.pdf --out-pdf build/pic-cover.pdf

# Read the computed layout (spine, wrap size, pixel dimensions).
$BIN inspect ~/Developer/LaTeX/AllMyBooks/pic
```

A project directory is enough: the tool finds `cover/cover.md` inside it. The
`cover` folder itself, the file, and `--cover <path>` all work too.

### Commands

| Command | Purpose |
| --- | --- |
| `render` | Write the wraparound cover as PDF and/or PNG, and/or the front crop, and/or the ebook cover. |
| `validate` | Report validation errors and warnings. Renders nothing. |
| `inspect` | Print the computed geometry. Renders nothing. |
| `version`, `help` | Print the version or the full usage text. |

### Render options

| Option | Meaning |
| --- | --- |
| `--out-pdf <path>` | Full wraparound cover as PDF, at exact physical size. |
| `--out-png <path>` | Full wraparound cover as PNG. |
| `--out-front <path>` | Front-cover crop only. |
| `--out-kindle <path>` | Ebook cover: the front panel fitted to 1600 × 2400, padded with the spine colour. |
| `--front-format <fmt>` | `jpg` (default) or `png` for `--out-front` and `--out-kindle`. |
| `--front-quality <q>` | JPEG quality, 0.0–1.0 (default `0.95`), for `--out-front` and `--out-kindle`. |
| `--dpi <n>` | DPI recorded in PNG/JPEG output (default `300`). |
| `--bind <pb\|hc>` | Override the binding for this run only (all commands). |
| `--pages-from <pdf>` | Take the page count from the interior PDF, for the spine (all commands). |
| `--recompute-template` | Re-cut the hardcover template from the page count, overwriting the printer's values (all commands). |
| `--guides` | Draw trim and spine guides into the output. |
| `--no-fit` | Skip the `<base>-fitted.png` cache beside the front art; it is only rewritten when the panel, fit mode, or source changes. |
| `--force` | Render even when validation reports errors. |
| `--json` | Machine-readable output on stdout. |

### Exit codes

| Code | Meaning |
| --- | --- |
| 0 | Success. |
| 1 | Usage error. |
| 2 | The cover has validation errors. |
| 3 | Rendering or I/O failed. |

`validate` accepts `--strict` to treat warnings as failures as well.

```sh
# Fail a build when the cover is broken or the copy is empty.
$BIN validate ./my-book --strict || exit 1
```

### Strictness

The CLI rejects what it does not understand instead of ignoring it. An unknown
option (`--stict` for `--strict`), a value option with nothing after it, and a
value that is really the next option are all usage errors. `--help` and
`--version` also work after a subcommand, so `render --help` prints the usage
instead of complaining about a missing cover.

`--json` holds on every path a script can take. A refused render prints a
`{"ok": false, "issues": …}` document on stdout and exits 2, and
`validate --strict --json` reports `"ok": false` when warnings failed the run, so
`ok` and the exit code never disagree. `validate` and `inspect` write nothing at
all: they render nothing and do not touch the project file.

### What `validate` checks

Errors stop a render unless `--force` is passed; warnings are reported and can
gate a build with `--strict`. `validate` takes `--bind pb` or `--bind hc` to check
the other binding's rules — the paper a hardcover does not offer, the template it
needs — without editing the file.

Errors:

- The front cover image path is missing, or the file it names does not exist.
- `color_title`, `color_body`, a per-box `*_color`, or `spine_color` is not a hex colour (`auto` is allowed for the spine).
- `paper_type` is not one the interior and binding offer — colour interiors print on white only, and hardcovers have no groundwood.
- A hardcover is missing part of its template, a custom trim is not positive, or the page count is under 24.

Warnings:

- A configured font — the shared `font_title`, `font_bold`, `font_regular`, or `font_italic`, or a per-box `*_font` — does not resolve through `NSFont(name:)`. The renderer would substitute a system font, and the cover would change typeface.
- A scale is zero or negative, a font size is under 6pt, the blurb is empty, or the author photo path does not exist.
- The front art or the author photo is too small for the size it prints at — below 250 DPI, with the pixel size it needs shown in the message.
- The spine width disagrees with the page count by more than 0.02in — the mistake that prints a wrap which does not fit the book.

Clipping is reported when the cover renders, not by `validate`: it depends on the
drawn text. See [Truncation is reported](#truncation-is-reported).

### What the tool will not do

It reads the project and writes the files you name. The one exception is a
`<base>-fitted.png` cache beside the front art, rewritten only when the panel,
the fit mode, or the source changes (`--no-fit` skips it). It never saves
`cover.md`, so running it cannot rewrite your project behind your back. That
matters because CoverStudio's editor holds the whole document in memory and a
save from a stale copy can silently drop blurb, bio, and other fields. Loading
is read-only as well: a file written by an older schema is upgraded the next
time you save it in the window, not when you open or validate it.

Two notes on rendering headless:

- `--force` exists because a cover can be deliberately incomplete. Without it,
  a validation error stops the render so a missing front image fails loudly
  instead of producing a plausible-looking cover.
- Invalid option values are rejected rather than ignored. `--dpi abc` is an
  error, not a silent fall back to 300, because a wrongly-implied resolution
  is invisible in the output.

Running the binary from inside an unsigned `CoverStudio.app` prints one
`sandbox_extension_issue_file_to_process` line to stderr during `render`. It is
cosmetic: exit status and stdout are unaffected, and the plain binary
(`.build/release/CoverStudio`) is silent.

## Text Styles

Each text box has its own font and colour. The pickers sit under the box's text and
layout controls in the Front, Back, and Spine tabs. A box that was never touched stores
nothing and keeps the shared default it always used:

| Box | Keys | Falls back to |
| --- | --- | --- |
| Front title | `front_title_font`, `front_title_color` | `font_title` (Arial Black), `color_title` |
| Front subtitle | `front_subtitle_font`, `front_subtitle_color` | Arial, `color_title` |
| Front author | `front_author_font`, `front_author_color` | `font_bold`, `color_title` |
| Blurb | `blurb_font`, `blurb_color` | Arial, `color_body` |
| Quote | `quote_font`, `quote_color` | Arial, `color_body` |
| Attribution | `quote_attribution_font`, `quote_attribution_color` | Arial, `color_body` |
| Author bio | `author_bio_font`, `author_bio_color` | Arial, `color_body` |
| Spine title | `spine_title_font`, `spine_title_color` | `font_bold`, `color_body` |
| Spine author | `spine_author_font`, `spine_author_color` | `font_regular`, `color_body` |

Empty and absent keys both mean "inherit", so old cover files render unchanged and a
save writes only the boxes that actually have an override.

## Back-Cover Font Sizes

The blurb, quote, attribution, and author-bio sizes are adjustable, separately for
paperback and hardcover. The controls are in the Back tab, under each block.

Each size is stored as `0` when unset, which means "use the default":

| Field | Default |
| --- | --- |
| `blurb_font_size_points` / `hc_blurb_font_size_points` | 43 |
| `quote_font_size_points` / `hc_quote_font_size_points` | 38 |
| `quote_attribution_font_size_points` / `hc_quote_attribution_font_size_points` | 30 |
| `author_bio_font_size_points` / `hc_author_bio_font_size_points` | 32 |

Sizes are in points at the render DPI (300), so 1pt here is 1px on the cover.
The defaults are the sizes the renderer previously hardcoded, so a `cover.md`
that predates these fields renders exactly as it did — the addition is a no-op
until you set something.

The paperback and hardcover fields are independent. Setting the paperback blurb
to 40pt leaves the hardcover at its default until you set that one too.

### Truncation is reported

The back-cover text blocks stop at a computed height and draw silently, so copy
that is too long is **cut, not reported** — a paragraph simply does not appear.
That was survivable with fixed sizes. Now that the size is a control, the
renderer reports what it had to clip:

```sh
$ CoverStudio render ./my-book --out-png out.png
out.png
warning: blurb is clipped — needs 8338px, 2057px available (over by 6281px).
Reduce its font size or shorten it.
```

`--json` carries the same under a `clipped` array, so a script can gate on it:

```sh
CoverStudio render ./my-book --out-png out.png --json | jq -e '.clipped | length == 0'
```

The check never fires on copy that fits, so the warning stays meaningful. Note
it detects a block whose *height* overflows; it cannot detect a blurb pushed
under the author photo by an offset, which is a positioning problem rather than
a size one.

## Text Placement

The front title, subtitle, and author sit at layout constants plus per-field
offsets, and the offsets are stored per binding: nudging the hardcover title
leaves the paperback's where it was. The back-cover blocks and the spine work the
same way.

Each line is anchored from the bottom of its line box, which is how the covers in
the corpus were composed, so an existing project keeps the placement it was
approved with. The renderer only intervenes when type would cross a trim line: a
title too tall for the space above the trim is pushed down instead of being cut,
and spine copy is sized down to fit between its anchor and the other spine line.
Copy that still does not fit is reported, in the window and through `clipped`.

## Build And Run

From the repository root:

```sh
swift build
swift run CoverStudio
```

To build a release app bundle:

```sh
./build-app.sh
```

The script creates:

```text
.build/release/CoverStudio.app
```

To package a downloadable DMG for a GitHub Release:

```sh
./scripts/package-release.sh
```

The version comes from `coverStudioVersion` in `Sources/CoverStudio/CLI.swift` — the
same string `CoverStudio --version` prints — so the DMG name, the bundle, and the
binary cannot disagree. Bump that one line to cut a release; `scripts/version.sh`
is what reads it.

For public distribution, sign and notarize the DMG with a Developer ID
certificate. See `RELEASE.md` for the release checklist.

Unsigned early-test builds can still be shared with trusted testers. See
`UNSIGNED_INSTALL.md` for the first-launch steps macOS may require.

## Tests

```sh
swift test
```

The suite is plain XCTest and runs in a few seconds. It covers the geometry, the
validation rules, the CLI contracts, and the renderer at the pixel level,
including whole-cover golden images in `Tests/CoverStudioTests/Goldens`. After an
intentional visual change, regenerate those and review the diff:

```sh
COVERSTUDIO_WRITE_GOLDENS=1 swift test --filter RendererGoldenTests
```

The goldens are drawn in Arial and Arial Black, so they assume a stock macOS font
set; the comparison allows for a different antialiasing stack but fails a layout
shift of a tenth of an inch. `.github/workflows/ci.yml` runs `swift build` and
`swift test` on every push to `main` and every pull request.

`AUDIT.md` records the review that produced the current behavior, finding by
finding, with the test that pins each one.

## Project Layout

A typical book project can look like this:

```text
MyBook/
  cover/
    cover.md
    assets/
      base.png
```

Cover control files are Markdown documents that begin with YAML frontmatter:

```yaml
---
schema_version: 2
binding_type: hc
trim_size: 6x9
front_cover_image: cover/assets/base.png
front_text: false
spine_text: true
---
```

Relative asset paths may be written relative to the book root, such as
`cover/assets/base.png`, or relative to the cover metadata file.

The font fields take a PostScript or family name, such as `Arial` or
`Apple-Chancery`. A path to a `.otf` or `.ttf` works too: the file is registered
with CoreText for the run, so a project can keep its typefaces beside the cover
instead of depending on what is installed for the current user.

### Spine colour band across trims

`spine_color_extension_inches` widens the spine colour onto the front cover by a
fixed amount, so the same value is a different proportion on a 5×8 paperback and a
6×9 hardcover. Set `spine_color_extension_percent` instead to make the band scale
with the cover — it is a percentage of the front cover's width, and it wins over the
inch value whenever it is above zero:

```yaml
spine_color: "#6C1715"
spine_color_extension_percent: 8.07   # 0.404 in on a 5×8 face, 0.500 in on a 6.197 in face
spine_color_extension_inches: 0.5     # ignored while the percentage is set
```

`inspect --bind pb` and `inspect --bind hc` report the front width each run uses, so
the conversion for an existing cover is `percent = 100 × inches ÷ front_width`.

### The ebook cover frame

`--out-kindle` writes the image a store page shows, and it is always the same
size: 1600 × 2400 px, 3:2. KDP publishes a *range* (1.33–2.2 tall per wide), so
without a fixed frame every title picks its own shape and a shelf of them reads
as a mistake. 3:2 is exact for a 6 × 9 trim.

The frame is filled by fitting the front panel inside it and padding the
remainder with the resolved spine colour — the flat band the design already
prints beside the front. A 5 × 8 panel is 0.625 wide against the frame's 0.667,
so the band widens; a panel wider than 3:2 gets a band top and bottom. Nothing
is cropped out of the panel, which would cut titles that run close to the edge.

The export is the artwork at the panel's native 300 px/in, resampled once into
the frame; `--dpi` only tags the file. In the GUI the same output is the
"JPG Kindle cover" toggle in Export Cover, written as `kindle-<name>.jpg` — the
binding prefix's slot, so a folder of exports reads `pb-cover.pdf`,
`hc-cover.pdf`, `kindle-cover.jpg` rather than one file carrying a suffix.

## Repository

The public repository is:

https://github.com/56phil/CoverStudio

## License

CoverStudio is available under the MIT License.
