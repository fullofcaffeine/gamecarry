# The device journey test

This test follows one world from a first PC to a second PC. It answers one
question: does a world survive the complete way, and does GameCarry refuse the
moments when it cannot?

It is a simulation. It uses a **mock game**, not Minecraft, and **folders**, not
devices. A green result does not show that Minecraft accepts a file.

## Run it

Install the tools of the [development guide](DEVELOPMENT.md) first. Then build
the program once:

```sh
pnpm install --frozen-lockfile
pnpm --filter @gamecarry/cli build:dependencies
pnpm --filter @gamecarry/cli build
```

Now you can run journeys. After a change in the program, build it again.

```sh
pnpm --filter @gamecarry/cli journey --seed 7               # one, with its steps
pnpm --filter @gamecarry/cli journey --seeds 200            # seeds 1 to 200
pnpm --filter @gamecarry/cli journey --seeds 200 --from 500 # seeds 500 to 699
```

`pnpm --filter @gamecarry/cli test` runs a small fixed set of seeds with the
other tests of the command-line tool. The hosted macOS and Windows jobs run the
same command.

## The story

| Place          | What happens                                                             | What must be true                                                       |
| -------------- | ------------------------------------------------------------------------ | ----------------------------------------------------------------------- |
| First PC       | The game has a `world.lock` file. It is silent, and then it saves often. | Each backup is refused.                                                 |
| First PC       | The game has no lock file, and it saves during the backup.               | The backup is refused, and no file stays.                               |
| First PC       | The game saves at any other point of the backup.                         | No backup, or exactly the save before or after. Never a mixture.        |
| First PC       | The game closes.                                                         | `backup` and `verify` succeed. The world did not change.                |
| Transfer place | Only the first part of the file arrives.                                 | `verify` and `extract` refuse it, and there is no new folder.           |
| Second PC      | The complete file arrives and is extracted.                              | Every byte is equal to the closed world. The mock game opens the world. |

The test covers both kinds of open game because we do not know if the real game
writes `world.lock`.

The files are in `apps/cli/test`:

- `journey/journey.mjs` has the story and the command. It starts the built
  command `gamecarry` as a process. The steps with a save during a backup start
  the program file with Node, because they load `faults.cjs` first.
- `journey/mock-game.mjs` is the mock game. It runs as its own process, and its
  check of a world uses no GameCarry code.
- `journey/world-shape.mjs` compares the file names of the mock with a real
  world.
- `device-journey.test.mjs` runs the fixed seeds and tests the mock itself.

`caf/simulation/` describes the places, the programs, and the links of this
world in CML. The description does not run the test, and the test does not need
it. A check compares the names and the order of the places in both.

## What a seed repeats

A seed is a number. It decides the names, the content, the number of saves, the
points of the saves, and how much of the file arrives. The same seed gives the
same list of steps. If a journey fails, the message shows its seed and the
command that repeats it.

The save during a backup does not depend on luck. The program stops just before
it opens one exact file, the game saves, and then the program continues. A small
file that Node loads before the program (`faults.cjs`) does this. The program
itself is not changed.

These things are **not** repeatable:

- The times and the random numbers in a backup file. So its size can differ by
  some bytes, and a cut in percent can be at another byte.
- The moments at which the locked game saves again and again. The lock makes the
  result certain, and the list of steps does not depend on the moments.
- The order in which the operating system runs the processes at other points.

A fault that needs one of these can disappear when you repeat the seed.

## What a result means

Each result names what was behind it: the mock game, the real file system of
this computer, and the host system. It does not show:

- that Minecraft can open a world, or that it saves in the way of the mock;
- how a real transfer service, network, or disk fails: the cut is a short file;
- another system than the host: a run on a Mac says nothing about Windows;
- a game that does not allow other programs to read its files.

**Known limit.** If a game is open, has no lock file, and writes nothing during
the backup, its folder looks closed. GameCarry then makes a backup, also if the
game is in the middle of a save. The backup has the warning that GameCarry did
not check if Minecraft was closed. One test shows this case and demands the
warning or a refusal.

## The missing record of a real world

The file names of the mock come from public documentation. Nobody has compared
them with a real world. So one test is always skipped with the text
`NO RECORD YET`. This is not a pass.

A person with a real world can close this gap. Use a **copy** of a closed world:

```sh
node apps/cli/test/journey/world-shape.mjs "<folder of the copy>"
```

The command only reads names. It writes `#` for each number and `(other)` for
each name that it does not know, and it leaves out packs. Look at the text, fill
in the game version, and store it as
`apps/cli/test/journey/real-world-shape.json`. The test then compares the names,
and a difference makes it red. Correct the mock in that case, not the record.
