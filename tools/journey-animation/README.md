# Journey animation

This tool makes the animation of one world that travels from an Android tablet
to a Windows PC and to a Mac. The pictures are in `assets/journey/`.

It is a simulation. The game is invented, and a label in the picture says so at
all times. Nobody recorded a real game or a real device.

## Make the pictures

```sh
node tools/journey-animation/build.mjs          # write the four pictures
node tools/journey-animation/build.mjs --check  # only compare them
node tools/journey-animation/check.mjs          # check labels, size, and content
```

The same data always gives the same bytes. `build.mjs` needs only Node.
`check.mjs` needs the installed workspace and the browser of the desktop tests.

| File                      | Content                               |
| ------------------------- | ------------------------------------- |
| `journey-light.svg`       | The animation, for a light page.      |
| `journey-dark.svg`        | The animation, for a dark page.       |
| `journey-still-light.svg` | The summary without motion, for light |
| `journey-still-dark.svg`  | The summary without motion, for dark  |

## Two separate parts

- `run.json` is the data: the devices, the links between them, and the steps in
  their order. Each step has an `actor` (`game`, `app`, or `person`), a
  `backing` (`ran` or `planned`), and a `result`. It has no colour, no caption,
  and no time. Another program can write this file.
- `draw.mjs` is the drawing: the pretend game, the devices, the captions, and
  the timing. `motion.mjs` has the general helpers for SVG and motion.

The drawing takes the status label of a step from the data. Thus a planned step
always shows "PLANNED, NOT BUILT YET". The drawing has one scene for each step
name. It stops with an error if the steps or their order are different.

## What you can use again

| Part                                           | For another story                                                              |
| ---------------------------------------------- | ------------------------------------------------------------------------------ |
| `motion.mjs`                                   | Yes: motion, words, and blocks. It knows nothing about the story.              |
| `outline-words.mjs`, `build.mjs`, `frames.mjs` | Yes, after a change of the paths, the font, and the names of the files.        |
| `check.mjs`                                    | Mostly. It expects this data, and captions with the class `caption`.           |
| `draw.mjs`                                     | No. The art, the captions, and the timing are made by hand for this one story. |
| `record-run.mjs`, `run.json`                   | The form of the data, yes. The steps, no.                                      |

A new story needs a new drawing. [The brief](recipe/BRIEF.md) explains how to
make one, [the checklist](recipe/CHECKLIST.md) how to review it, and
[the decisions](recipe/DECISIONS.md) what did not work. Only one result exists,
so nobody has proved yet that the recipe repeats it.

## What comes from a run, and what is drawn

`record-run.mjs` does the story once with the built command-line program and the
mock game of the [device journey test](../../docs/DEVICE_JOURNEY.md). Three
folders on one computer stand for the devices.

From the run:

- the order of the steps, the device names, and the name of the world;
- the number of saves: six pieces of the lighthouse, four of the windmill;
- the part of the file that arrives when the transfer stops (58%);
- the answers "The file is not a good backup.", "The backup is good.", and
  "Every byte matches the list in the file.", and the number of files. The
  drawing removes the name of the command and the capital letters.

Planned, so it has no result in the data:

- **Export on the tablet.** In the run, the `backup` command makes the file.
- **Import into the game.** In the run, the `extract` command writes the files
  to a new folder, and the mock game opens them there.

Only drawn:

- the pretend game, its world, the devices, the finger, and the pointer;
- the GameCarry windows. Today, the command-line program does these steps, and
  its text is not in a window. The desktop app can check a file;
- the captions, "Checking every byte", "Only 58% of the file arrived.", "58%
  arrived", "58% arrived", and all times. The real check of this small file
  takes less than a second.

The game does not run on the Mac in the picture, because the
[capability matrix](../../docs/minecraft/BEDROCK_CAPABILITY_MATRIX.md) expects
no Minecraft: Bedrock Edition there.

## Change the story

1. After a change of the program or the journey, build the command-line program
   as [the journey page](../../docs/DEVICE_JOURNEY.md#run-it) says. Then run
   `node tools/journey-animation/record-run.mjs`.
2. After a change of any words, run
   `node tools/journey-animation/outline-words.mjs`. It writes `words.json`. It
   needs `rsvg-convert` and the font Nunito Sans, as the
   [brand files](../../assets/brand/README.md#font) do.
3. Run `build.mjs`.
4. Look at the frames. This command needs the installed workspace and the
   browser of the desktop tests:
   `node tools/journey-animation/frames.mjs <folder> dark`. Add seconds, for
   example `7.4 13`, to get these frames in full size and one sheet of them.

The words are outlines, not live text. So they have the same size and place on
each computer, and the font is not in this repository.

## Why SVG and not GIF

An SVG is sharp on each screen, is much smaller than a GIF, and has smooth
motion and all colours. It also stops for a person who asks the system for
reduced motion: the file then shows its summary. A GIF cannot do that. The
motion is plain CSS inside the file, without a script, because GitHub does not
run a script in a picture.
