# README pictures

`capture.mjs` makes the pictures in `assets/screenshots/` from real runs of the
command-line tool and the desktop app. Use it when their text or design changes.

```sh
pnpm --filter @gamecarry/cli build:dependencies
pnpm --filter @gamecarry/cli build
pnpm --filter @gamecarry/desktop build:dependencies
pnpm --filter @gamecarry/desktop build
node tools/screenshots/capture.mjs
```

The first four commands build the two programs. The last command needs macOS or
Linux. It opens windows on the screen for one or two minutes and replaces the
pictures.

| File                          | Content                                       |
| ----------------------------- | --------------------------------------------- |
| `cli-backup-*.gif`            | Four steps with the command-line tool.        |
| `desktop-check-*.gif`         | The full window: library, two checks, result. |
| `desktop-check-damaged-*.png` | The check of the changed copy.                |
| `desktop-library-*.png`       | The library with the two results.             |

Each file has a `light` and a `dark` version. The root `README.md` shows the one
that fits the reader.

## What the script does

1. `sample.mjs` makes an invented world in the empty folder
   `/tmp/gamecarry-demo`. No file in it comes from a game. The script stops if
   the folder exists, and deletes the folder at the end.
2. It runs each command in the folder, with the built command `gamecarry` of
   `apps/cli/dist/bin`. It keeps the output. A wrong exit code stops the script.
3. It makes a copy of the backup with one changed byte.
4. `terminal.mjs` draws the commands and the output in an empty Electron window.
5. The script starts the real desktop app and checks the same two files with its
   buttons. As in the smoke test, it replaces only the system file picker.
6. It takes each picture with `capturePage()` of Electron. A picture shows the
   content of one window and nothing else on the screen.

## What is not as on your screen

**The terminal.** The commands and all lines of the output are the real text.
The script adds the row of steps at the top, the colors, the typing, the pauses,
and one line that starts with `#`. It breaks long lines at the edge. The tool
shows the current step on a real terminal. That text is not in the picture.

**The desktop app.**

- The window has its smallest width, so that the text is large.
- The app runs with reduced motion.
- A check of the sample takes about a second. In the GIF, each step stays for
  0.45 seconds at least and 3 seconds at most.
- The window does not show a file name or a path. The script stops if it does.

**Both GIFs** have 255 colors, so a soft color change can show bands.

## Check the result

Look at each picture before you commit it. Each file must stay below 1 MB. If a
text on the screen changed, update the captions and the alt texts in the root
`README.md`, and then its line in `CHECKSUMS.sha256`.
