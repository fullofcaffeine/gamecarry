# Brief: a short product story as an animation

Give this brief to an agent or a person who knows nothing about the first use.
Fill in the words in `<angle brackets>`. The [reference](reference.jpg) shows an
accepted result. Use it for the level of quality, and do not copy its story.

## Task

Make a silent, looping animation of 20 to 30 seconds for `<page>`. It shows how
`<person>` uses `<product>` to get from `<start>` to `<end>`. Also make one
still picture that tells the story without motion.

## Facts first

1. List the steps. For each step, find proof in the repository: a test, a
   command, or a document. Mark the step as `ran` or `planned`.
2. Run the real steps with made-up data. Store the devices, the order, and the
   answers in a small JSON file. A planned step has no result.
3. The drawing reads this file. It takes the status label and the result words
   from it, and it stops if a step is unknown.
4. If a fact is missing, change the story. Do not draw a guess.

## Rules for the story

- **One object that a person knows again at once.** It keeps its shape at each
  stop. A change to it must be easy to see.
- **One moment that shows the main value.** Give it the most time. For a tool
  that protects something, this is often the moment when it refuses.
- **Few words.** One caption of at most 45 letters for each step. One idea for
  each caption.
- **Honest labels in the picture.** A permanent label says that it is a
  simulation. Each step has a label: planned, works today, or done by the
  person. In each frame, the label belongs to the caption.
- **The end shows the complete way**, with the labels, and holds for about 2
  seconds. The same view is the still picture.

## Rules for the look

- Original art only. No logo, font, texture, or character of a publisher or a
  platform. Plain device shapes and names in text are fine.
- Use the colors of the product, in a light and a dark version. The art inside a
  screen can keep its own colors.
- Design for 800 pixels. Captions have about 28 pixels, labels 13 or more.
- Text appears at once and does not fade over other text. A result stays for 1.2
  seconds or more. Nothing covers a word that the viewer must read.

## Rules for the files

- The same input gives the same bytes. No new dependency.
- Prefer SVG with CSS motion, without a script or a link to another file. Text
  is outlines. Each file stays below `<limit, for example 1.5 MB>`.
- With reduced motion, the viewer sees the still picture.

## Work in rounds

Make a complete rough version early. Look at two frames for each second and
write down each fault. Correct them, and look again. Do two rounds or more. Then
ask a reviewer who did not make it. Use the [checklist](CHECKLIST.md).

## What you must be able to do

You must run commands, look at images, and run a browser that can stop an
animation at one second.

- **You cannot look at images:** make the files and run the program checks. Then
  give the frame sheets to a person or an agent who can look. Do not say that
  the look is good.
- **You cannot run a browser:** make the still picture with an SVG converter,
  and report that nobody has checked the motion.

## Report

- the files, sizes, and length, and how to make them again;
- which steps ran, which are planned, and what is only drawn;
- the checks with their exit codes, and the browsers that you used;
- the text for the page: picture, caption, and alternative text;
- what still looks weak, and what you did not check.
