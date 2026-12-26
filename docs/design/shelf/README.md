# The Shelf design

This is the selected design for the desktop app, the mobile app, and the web
page. The desktop app, run from source, uses it for the library, the game page,
and the check of a backup file. It shows only the functions that work, so it has
fewer screens than the mockup. The mobile app and the web page do not use this
design yet.

![The game library on the desktop](library.png)

## Why

The current screens look like a web page, not like an application. The first
thing on the screen must be the person's games.

## What was selected

- **The shelf.** The application opens on game covers. A person goes from the
  shelf to one game, and then to one backup. Open [`shelf.html`](shelf.html) in
  a browser to use the mockup.
- **The file list from the second mockup.** For a damaged backup, "Show files"
  names the file that failed, with the recorded and the found fingerprint. See
  [`file-list.html`](file-list.html).
- **"Check a backup file" is always visible.** It is the action that works
  today.

![The file list for a damaged backup](file-list.png)

The mockups are references, not source code. The games in them, except Minecraft
Bedrock, are invented. The product status words in
[the UI foundation](../GAMECARRY_UI_FOUNDATION.md#product-status-language) stay
the same.

## Tokens

| Role                         | Light                    | Dark                  | Use                                         |
| ---------------------------- | ------------------------ | --------------------- | ------------------------------------------- |
| `bg`                         | `#e9ecf8`                | `#10142b`             | Window background, rail, title bar          |
| `surface`                    | `#ffffff`                | `#191f3d`             | Cards, panels, bottom navigation            |
| `raised`                     | `#f3f5fc`                | `#232a4f`             | Selected row, neutral chip, code block      |
| `border`                     | `#cfd5ea`                | `#353e6b`             | Dividers, unread mosaic squares             |
| `borderStrong`               | `#6f79a5`                | `#6c77ae`             | Control outlines, dashed preview outline    |
| `text`                       | `#141936`                | `#f1f3ff`             | Primary text                                |
| `textMuted`                  | `#4a5278`                | `#b1b8dc`             | Secondary text                              |
| `accent`                     | `#3a44c0`                | `#a9b4ff`             | Primary button, selection outline, progress |
| `onAccent`                   | `#ffffff`                | `#10142b`             | Text on accent                              |
| `proof` / `proofSurface`     | `#136845` / `#dcf3e7`    | `#6fdaa5` / `#153a33` | A named check passed                        |
| `pending` / `pendingSurface` | `#7d4a00` / `#fbeacd`    | `#f5bd6b` / `#40301a` | A healthy step still waits                  |
| `danger` / `dangerSurface`   | `#ad2218` / `#fde3df`    | `#ff9a8f` / `#4a1f24` | A failed or unsafe result                   |
| `focus`                      | `#141936`                | `#ffe27a`             | 3 px focus ring, 2 px offset                |
| `scrim`                      | `rgba(20,25,54,.45)`     | `rgba(6,8,22,.72)`    | Label on a cover                            |
| `radius` sm / md / lg / pill | 8 / 14 / 22 / 999        | same                  |                                             |
| `space` 1 to 7               | 4, 8, 12, 16, 24, 32, 48 | same                  |                                             |

The typed source of these colors is
[`ShelfTheme.hx`](../../../packages/design-tokens/src-hx/gamecarry/design/ShelfTheme.hx).
Its test checks each pair of colors for contrast. The first dark `borderStrong`,
`#6570a6`, had a contrast of 2.92 to 1 on `raised`. A control outline needs 3 to
1, so the value is now `#6c77ae`. The mockup files still show the first value.

## Components and variants

- Button: primary, outline, quiet; with icon; with Preview tag; disabled.
- Chip (status): neutral, proof, pending, danger, preview (dashed).
- Cover: portrait 3:4, landscape 4:3 (resume card), muted (no plugin), empty
  slot (dashed), add tile.
- Game tile: default, hover/focus lift with accent ring, preview, no plugin.
- Resume card (last game with status chips).
- Navigation rail item: default, current, preview.
- Title bar with Windows window controls and the "Local only" note.
- Backup row (listbox option): default, selected; status chip per state.
- Custody line: horizontal (desktop) and vertical (mobile); step states done,
  waiting, failed, not reached.
- File mosaic: square states not read, reading, matches, does not match (the
  failed square also carries a cross, so it does not depend on colour).
- Stage list (3 stages): not reached, current, done, failed. Progress bar.
- Verdict block: not checked, checking, verified, not valid.
- Callout (danger), key/value list, empty state, no-plugin page, preview
  placeholder page.
- Mobile: top app bar (root, child with back), bottom navigation bar with pill
  indicator, extended floating action button, note card.

## What each platform does differently

- Desktop (Electron, Windows first): custom title bar, 84 px icon rail, page
  drill-down Library > Game > Check with a back button and Escape; arrow keys
  move along the shelf and through the backup list.
- Mobile (React Native, Android first): bottom navigation with three
  destinations, two-column cover grid, a top app bar with a back arrow on child
  screens, one extended floating action for the handoff. The shelf shows the
  backups that were opened or received on the phone, and says that Android does
  not let the app see installed games.
- Web landing: headline and plain description on the left, the desktop library
  bleeding off the right edge, an honest "no download yet" line. It is a
  separate entry and uses only tokens, the mark and the cover drawings.

## Rules for the implementation

- Show only functions that work. A preview must have a visible label, and a
  released build should not contain previews that fill space.
- The covers are original drawings. Do not use artwork of a game publisher.
- Progress for each file needs new events from the verifier. Until then, show
  the three stages that the application reports.
- A backup can contain thousands of files. Group the squares, and draw only the
  visible rows of the list.
- A screen reader announces a stage, not each file.

## Not checked yet

Real Windows fonts, a real Android device, a screen reader, forced colors, and
long translated text.
