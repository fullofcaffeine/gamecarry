# README pictures

`capture.mjs` takes the pictures in `assets/screenshots/` from the real desktop
app. Use it when the desktop screen changes.

```sh
pnpm --filter @gamecarry/desktop build:dependencies
pnpm --filter @gamecarry/desktop build
pnpm --filter @gamecarry/desktop build:worker-fixture
node tools/screenshots/capture.mjs
```

The first three commands build the app and the sample bundle writer. The last
command opens the app window for about 20 seconds and replaces the pictures.

## What the script does

1. It writes one sample bundle with the bundle writer of the project. This is
   the fixture of the desktop smoke test: one 16 MiB file of zero bytes and one
   small file. The script names the bundle `harbor-town.gpb`.
2. It makes a copy with one changed byte, `sky-farm-damaged.gpb`.
3. It starts the app without a selected backup. As in the smoke test, it
   replaces only the system file picker, which returns the two sample files.
4. It makes the window as tall as 1280 x 900 if the screen permits.
5. It uses the buttons of the app: choose, verify, choose another, verify.
6. It takes each picture with `capturePage()` of Electron. A picture shows the
   content of the app window and nothing else on the screen.

The script writes three files:

| File                         | Content                                 |
| ---------------------------- | --------------------------------------- |
| `desktop-verify.gif`         | The full window during the two checks.  |
| `desktop-check-verified.png` | The "Backup check" card, intact sample. |
| `desktop-check-damaged.png`  | The "Backup check" card, damaged copy.  |

The two bundle names are invented. The app does not show a file name or a path,
so the names are not in the pictures. The script stops if the window shows one.

## What the script changes in a picture

- It makes each picture smaller. A still shows only the card, with a margin.
- The GIF has 255 colours, so a soft colour change can show bands.
- In the GIF, a screen that does not change stays for 2.2 seconds at most.
- A check of the sample takes less than a second. In the GIF, each step stays
  for 0.35 seconds at least. Thus the GIF is slower than the app.

The script draws nothing and changes no text. `gif.mjs` is a small GIF writer,
so no other tool is necessary.

## Check the result

Look at each picture before you commit it. Each file must stay below 1 MB. If a
text on the screen changed, update the captions and the alt texts in the root
`README.md`, and then its line in `CHECKSUMS.sha256`.
