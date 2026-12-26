@echo off
rem The command "gamecarry" for Windows. The file "gamecarry" is the same for
rem macOS and Linux. The build copies both next to the program, gamecarry.cjs.
rem
rem This file only finds the program and starts it. It has no product logic. It
rem gives all arguments to the program without a change, and the program owns
rem the output and the exit code. The exit code 69 is the only one from this
rem file. It means that the program could not start.
rem
rem Keep this file in ASCII and without the characters ( ) in a message.
rem Delayed expansion is off, so that a ! in a path stays a !.
setlocal DisableDelayedExpansion

if not exist "%~dp0gamecarry.cjs" (
  echo gamecarry: the file gamecarry.cjs is not in the folder of this command. Keep all files of the GameCarry folder together. 1>&2
  exit /b 69
)

rem "node --version" prints a text such as v22.22.0.
for /f "delims=v." %%m in ('node --version 2^>nul') do if %%m GEQ 22 goto start

echo gamecarry: this command needs Node.js 22 or later, and this computer has no Node.js or an older one. Install Node.js 22 from https://nodejs.org, open a new terminal, and run the command again. 1>&2
exit /b 69

:start
rem This must stay the last line. Its exit code is then the exit code of the
rem command. After Ctrl+C, Windows can ask "Terminate batch job (Y/N)?". Both
rem answers give the same result, because no line follows.
node "%~dp0gamecarry.cjs" %*
