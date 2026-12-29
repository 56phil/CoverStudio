# CoverStudio Help

CoverStudio edits a book cover from a project's `cover/cover.md`: the front art and
text, the spine, the back-cover copy, and the exports a printer or store expects.

## Open and save

- **⌘O** opens a cover file. Choose the book folder, its `cover` folder, or `cover.md`
  itself.
- **File ▸ Open Recent** lists the covers you have opened, newest first; a file that has
  been deleted is dropped from the list when it is opened, and *Clear Menu* empties it.
- **Load…** in the preview toolbar opens another file. **Reload** re-reads the file
  from disk and renders again, so regenerated art shows up even when `cover.md` did not
  change.
- **⌘S** saves. CoverStudio writes `cover.md` only when you save.
- Closing the window or quitting with unsaved edits asks first. Choosing Save there
  is the same save as ⌘S, and cancelling the save cancels the close.
- **⌘N** starts a new, empty cover.
- A file written by an older schema is upgraded the next time you save it, not when you
  open or check it.

## The window

The inspector tabs sit on the left; the live preview fills the right side with trim and
spine guides (**⌘G** toggles the guides). The status line under the preview shows the
binding, trim, units, and any error or warning count — hover a count to read the
messages.

Every edit reaches the preview as you type. Changes made in quick succession fold into
one undo step instead of one per letter; a pause ends the step, and Save, Export,
Reload and closing the window close it at once.

A render that fails shows its error instead of the cover. A failure after a successful
render keeps the last cover on screen with a banner saying it is stale.

### Text styles

Every text box — front title, subtitle, and author; blurb, quote, attribution, and bio;
spine title and author — has its own font and colour picker under its controls. A box
you never touch keeps the shared default it always used, so an old `cover.md` renders
exactly as it did.

Font fields take a PostScript or family name, such as `Arial` or `Apple-Chancery`, or
the path to an `.otf`/`.ttf` file — the file is registered for the run, so a project can
carry its own typefaces. A value that resolves to neither is substituted with a system
font, and `validate` warns, because the cover would change typeface.

### Setup

Binding, interior, paper, trim, page count, units, and the hardcover template.

- **Interior and paper.** Colour interiors print on white only; hardcovers have no
  groundwood. Changing the interior moves the paper to an option it offers.
- **Trim.** *Use Preset* picks a KDP size. Turn it off to type a custom width and height,
  spine, bleed, and safety margin; the custom fields start at the size you were using.
  Turn it back on to snap to the nearest preset.
- **Page count** is stored per binding, and the paperback spine is computed from it.
  *Read Page Count from PDF…* counts the typeset interior and sets it, so the spine
  matches the book that was built rather than a remembered number.
- **Hardcover template.** Exact values from your printer's cover calculator. When the
  fields are empty the KDP estimates are filled in so the cover can be previewed — verify
  them with the calculator before submitting. After the page count changes, *Recompute
  from Page Count* re-cuts all seven for the new count; it replaces the calculator's
  values, so ask before using it on a measured template.

### Front

The front art and the front-cover text.

- **Image.** Type a path, use *Choose…*, or drop a file on the well. A path inside the
  book is stored relative to it.
- **Fit.** *Auto* cover-fits unless the art's aspect is far from the panel's; *Cover*
  crops the overflow; *Stretch* fills exactly; *Fit* shows the whole image and letterboxes
  the rest in the spine colour.
- **Draw front text** off keeps precomposed art untouched.
- **Title, subtitle, author.** Text, scale, offsets, centring, font and colour, each
  stored per binding: nudging the hardcover title leaves the paperback's where it was.

### Back

Blurb, quote and attribution, author bio, and the author photo.

- Blurb, quote, attribution, and bio sizes are points at 300 px/in, stored per binding.
  `0` means the default.
- Each back-cover block has its own font and colour; the attribution follows the quote
  until you give it a style of its own.
- The photo is bottom-aligned to the barcode zone. Circle and square crops can be moved
  with the crop offsets; *Raw* draws the image at its own aspect.

### Spine

Spine text on or off, the spine colour, the band width, and the title and author offsets,
fonts, and colours.

- The band is fixed in inches, or a percentage of the front cover's width so it keeps its
  proportion across trims. The percentage wins when it is above zero.
- Spine copy is sized down to fit between its anchor and the other spine line. Copy that
  still does not fit is reported when the cover renders.

## Validation

Errors stop a render or export until they are fixed; warnings are advisory. `validate`
reports them headless — with `--bind pb|hc` to check the other binding's rules — and the
window shows the counts.

- **Errors**: missing front art, a colour that is not a hex value, a paper the interior
  does not offer, an incomplete hardcover template, a custom trim that is not positive, or
  fewer than 24 pages.
- **Warnings**: a font that does not resolve, a scale that is zero or negative, a font
  size under 6 pt, an empty blurb, an author photo that does not exist, an image too
  small for the size it prints at, or a spine width that disagrees with the page count.

Copy that had to be clipped is reported when the cover renders, not by `validate`,
because it depends on the drawn text: the status line shows a clipped count, and
`render` prints the detail on stderr and under `clipped` in `--json`.

## Export

**⌘E** opens Export Cover: formats, base name, an optional binding prefix, the Kindle
cover, and a destination that defaults to the project's `cover` folder.

The export renders the cover once and runs in the background; the Export button is
disabled until it finishes. Files are named `<name>.pdf`, `<name>.png`, `<name>.jpg`, and
`kindle-<name>.jpg` — with the binding prefix, `pb-cover.pdf`, `hc-cover.pdf`,
`kindle-cover.jpg`.

## Keyboard shortcuts

- **⌘O** — open a cover file
- **⌘N** — new from template
- **⌘S** — save
- **⌘E** — export cover
- **⌘G** — show or hide guides
- **⌘[** / **⌘]** — previous / next inspector tab
- **⌘1 … ⌘4** — Setup, Back, Spine, Front
- **⌘?** — this help

## Files CoverStudio writes

- `cover.md`, when you save.
- The export files you choose.
- `<base>-fitted.png` beside the front art: a cache of the art fitted to the panel. It is
  rewritten only when the panel, the fit mode, or the source changes, and it is safe to
  delete. It is worth gitignoring.

## Command line

The same binary runs headless: `render`, `validate`, and `inspect` subcommands print or
write the cover without opening a window. **Help ▸ Command-Line Usage** shows the full
text; `CoverStudio help` prints it in a terminal.

## Compatibility

Cover files written by other tools load. Keys this version does not know are preserved
when you save but are not interpreted, and `validate` does not flag them — so a project
can carry extra metadata without breaking.

Layout is stored per binding and anchored where each project was approved. The renderer
only intervenes when text would cross a trim line: an oversized front title is pushed
inside the trim, and spine copy is sized to fit.
