# Try a backup on a Windows PC

This page is for a person who wants to test the GameCarry command-line tool with
a copy of a Minecraft: Bedrock Edition world. You need no programming knowledge.
The test takes about 30 minutes.

The tool can make a backup file of one world folder, check that file, and give
the files back in a new folder. It can also make a file that you can import in
Minecraft yourself.

The tool **cannot** put a world back into Minecraft. It is an early version. The
automated tests use made-up worlds only. So do not use this backup as your only
copy of a world.

## What you need

- A Windows PC with [Node.js](https://nodejs.org) 22 or later.
- The folder with the command `gamecarry`. There is no download yet. A developer
  builds it from this repository and gives you the folder `bin` with its four
  files. The [CLI page](../apps/cli/README.md#get-the-command) has the commands
  for the developer.
- Free space for four copies of the world, on a disk with the format NTFS. The
  internal disk of a Windows PC normally has this format. Many USB sticks do
  not.

The tool uses no network and no account. It sends nothing.

## 1. Prepare a folder

Open **Windows PowerShell** from the Start menu. Copy each block below into the
window and press Enter. Keep the same window open until the end.

```powershell
$test = "$HOME\GameCarry test"
New-Item -ItemType Directory "$test", "$test\copy", "$test\backups", "$test\returned"
```

Put the folder `bin` into the new folder `GameCarry test`. The next line tells
this window where the command is. It changes nothing on your PC, and a new
window does not know the command. Then check the tool:

```powershell
$env:Path = "$test\bin;$env:Path"
gamecarry doctor
```

If the answer says that the command needs Node.js, install Node.js and open a
new window. In the new window, run the line that starts with `$test` and the
line that starts with `$env:Path` again. If PowerShell does not know
`gamecarry`, look for the file `gamecarry.cmd` in `GameCarry test\bin`. If
`doctor` says `degraded` only because of the Node version, you can continue.

## 2. Copy the world

**Never use the original world for this test.** Close Minecraft first, and wait
until it has saved the world.

Microsoft describes this place for the worlds of the current Windows version
(1.21.120 and later):

```text
%APPDATA%\Minecraft Bedrock\users\<user id>\games\com.mojang\minecraftWorlds
```

Older versions used this place:

```text
%LOCALAPPDATA%\Packages\Microsoft.MinecraftUWP_8wekyb3d8bbwe\LocalState\games\com.mojang\minecraftWorlds
```

We did not check these places on a real PC. The sources are in the
[capability matrix](minecraft/BEDROCK_CAPABILITY_MATRIX.md). If you find your
worlds in another place, please report it.

This command lists the worlds in both places. It only reads:

```powershell
Get-ChildItem "$env:APPDATA\Minecraft Bedrock\users\*\games\com.mojang\minecraftWorlds\*\levelname.txt",
  "$env:LOCALAPPDATA\Packages\Microsoft.MinecraftUWP_8wekyb3d8bbwe\LocalState\games\com.mojang\minecraftWorlds\*\levelname.txt" -ErrorAction SilentlyContinue |
  ForEach-Object { "$(Get-Content -LiteralPath $_.FullName -Encoding UTF8)  ->  $($_.DirectoryName)" }
```

Each line shows the name of a world and its folder. Put the folder of one world
between the quotation marks, and copy it:

```powershell
$original = "PUT THE FOLDER OF THE WORLD HERE"
Copy-Item -LiteralPath $original -Destination "$test\copy\world" -Recurse
```

From here on, you use only the copy.

## 3. Make the backup

```powershell
gamecarry backup "$test\copy\world" --to "$test\backups" --name "world.gpb"
$LASTEXITCODE
```

The last line shows the exit code. `0` means that the backup is complete and
that the tool read every byte again.

## 4. Look into the file and check it

```powershell
gamecarry inspect "$test\backups\world.gpb"
gamecarry verify "$test\backups\world.gpb"
$LASTEXITCODE
```

`inspect` only shows the list in the file. `verify` reads every byte.

## 5. Get the files back

```powershell
gamecarry extract "$test\backups\world.gpb" --to "$test\returned" --name "world"
$LASTEXITCODE
```

## 6. Compare the result with the copy

```powershell
function Get-Files($folder) {
  $root = (Get-Item -LiteralPath $folder).FullName
  Get-ChildItem -LiteralPath $root -Recurse -File -Force | ForEach-Object {
    [pscustomobject]@{ Path = $_.FullName.Substring($root.Length); Hash = (Get-FileHash -LiteralPath $_.FullName).Hash }
  }
}
$before = @(Get-Files "$test\copy\world")
$after = @(Get-Files "$test\returned\world")
"$($before.Count) files before, $($after.Count) files after"
Compare-Object $before $after -Property Path, Hash
```

The two numbers must be the same and not zero, and no list must follow them. A
line with `<=` is a file only in the copy. A line with `=>` is a file only in
the result. A changed file has one line of each kind.

## 7. Make a file for Minecraft

This step makes a `.mcworld` file from the backup:

```powershell
gamecarry mcworld "$test\backups\world.gpb" --to "$test\returned"
$LASTEXITCODE
```

This file is for the import in Minecraft. GameCarry did not import it, and
cannot see whether Minecraft accepts it. **Nobody has opened such a file in a
real Minecraft yet.** So try it with a world that does not matter:

1. In Minecraft, create a new world with the name `GameCarry throwaway`. Play in
   it for a minute, and close Minecraft.
2. Do the steps 2, 3, and 7 of this page with that world, and use new names such
   as `throwaway.gpb`.
3. Open the `.mcworld` file with a double click. Minecraft should start and show
   a message about the import.
4. Look for a second world with the same name, and open it.

Microsoft
[describes the import](https://learn.microsoft.com/en-us/minecraft/creator/documents/createaworldtemplate?view=minecraft-bedrock-stable):
Minecraft adds the world to your list of worlds. As far as we know, this makes a
new world, and the world with the same name stays. We have not tested this. Keep
the backup of a world that matters before you import a file of it.

You can also copy the `.mcworld` file to another device and open it there. The
Minecraft on that device must not be older than the one that saved the world.

## 8. Three facts that nobody has measured yet

We have not seen the tool work with a real installation. These answers help us
most.

**A. Does the tool accept a copied real world?** You know this after step 3. If
it refuses the world, the message lists the files that stop it, with names
relative to the world. If the list is long, this command shows all of it:

```powershell
gamecarry backup "$test\copy\world" --to "$test\backups" --name "again.gpb" --json
```

**B. What does the tool say while Minecraft has the world open?** Use a new
world for this, never a world that matters:

1. In Minecraft, create a new world with the name `GameCarry throwaway`. Play in
   it for a minute, and leave the world **open**.
2. Run the command of step 2 that lists the worlds. Put the folder of the new
   world between the quotation marks below.
3. Run the backup of the open world. The tool only reads the world folder.
4. Close Minecraft, wait a minute, and run the last two lines again with the
   name `closed.gpb`.

```powershell
$throwaway = "PUT THE FOLDER OF THE THROWAWAY WORLD HERE"
gamecarry backup "$throwaway" --to "$test\backups" --name "open.gpb"
$LASTEXITCODE
```

Do not use `open.gpb` as a backup, also if the tool made it. Report it, because
the tool should not accept an open world.

**C. Does the world folder contain `world.lock` or `db\LOCK`?** Run this for the
open throwaway world, and again after you close Minecraft:

```powershell
"world.lock", "db\LOCK" | ForEach-Object { "$_ : $(Test-Path -LiteralPath (Join-Path $throwaway $_))" }
```

You can see the same in the output of the tool. `backup` names `world.lock` when
it refuses the world. `inspect` lists `db/LOCK` if the backup contains it.

## A world from an Android phone

**Nobody has tried this way with GameCarry.** GameCarry cannot read the worlds
on a phone. You can copy a world folder to the PC with a USB cable only if
Minecraft created the world with the storage setting **External**. The help page
of Minecraft
[gives the folder and the steps](https://help.minecraft.net/hc/en-us/articles/26883028637965-Save-a-Backup-of-Minecraft-Bedrock-Edition-Worlds-on-Android).

1. Close Minecraft on the phone.
2. Follow the help page, and **copy** the folder of one world to
   `GameCarry test\copy` on the PC. Do not move it, and do not change a file on
   the phone.
3. Give the copy the name `phone`. Then use it as the world folder:

```powershell
gamecarry backup "$test\copy\phone" --to "$test\backups" --name "phone.gpb"
```

If the world has the storage setting **Application**, this way does not work.
Leave the setting as it is.

## What is normal

- Next to `world.gpb` there are files with names that start with
  `verification-`. Each one is the receipt of one check. A receipt is small, and
  you can keep it.
- The files in the new folder have new dates. The content is the same.
- An empty folder is not in the backup. The tool lists it below
  `Not in the backup`.
- A large world takes several minutes. The tool shows the current step and its
  time.
- Ctrl+C stops the work. The tool then removes its unfinished file and says so
  if something is still there. A second Ctrl+C stops at once and can leave a
  file whose name starts with `.gamecarry-`.
- After Ctrl+C, Windows can ask `Terminate batch job (Y/N)?`. Type `Y` or `N`
  and press Enter. The result is the same.
- The tool refuses a world with a `world.lock` file, because the game may be
  running. Close Minecraft, and make a new copy. If the copy has the file again,
  please report that. You can then delete `world.lock` from the copy, never from
  the original.
- The tool refuses a file that it does not know or that can hold private data.
  The message names the file.

## Two details about paths

- Put quotation marks around a path with spaces.
- Do not write a backslash before the last quotation mark. Write `"D:\Backups"`
  and not `"D:\Backups\"`. Windows PowerShell changes the second form. The tool
  repairs it at the end of a command and refuses it at another place.

## What to report

Please report what happened, also when everything was good:

- the Windows version and the output of `node --version`;
- the Minecraft version, and which of the two places had the world;
- the complete output and the exit code of each step;
- the output of the comparison;
- what Minecraft did with the `.mcworld` file of step 7, and the text of its
  message;
- the answers A, B, and C of step 8, with the world open and with it closed;
- for a refusal, the line `Code:` and the name of the file in the message.

The tool shows file names and sizes, and never the content of a file. But a path
can contain your user name, and a file name can contain the name of a pack.
Remove them if you do not want to share them. Do not send the world or the
backup file.

When you finish, you can delete the folder `GameCarry test`. Your original world
is not in it.
