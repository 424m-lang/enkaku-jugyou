@echo off
rem kyoudou-kit: entry point for Windows PowerShell / Command Prompt.
rem Runs .kyoudou\bin\kyoudou with Git Bash (Git for Windows).
setlocal
set "KY_BASH="
if exist "%ProgramFiles%\Git\bin\bash.exe" set "KY_BASH=%ProgramFiles%\Git\bin\bash.exe"
if not defined KY_BASH if exist "%ProgramW6432%\Git\bin\bash.exe" set "KY_BASH=%ProgramW6432%\Git\bin\bash.exe"
if not defined KY_BASH if exist "%LocalAppData%\Programs\Git\bin\bash.exe" set "KY_BASH=%LocalAppData%\Programs\Git\bin\bash.exe"
if not defined KY_BASH if defined CLAUDE_CODE_GIT_BASH_PATH set "KY_BASH=%CLAUDE_CODE_GIT_BASH_PATH%"
if not defined KY_BASH goto :nobash

rem Tell kyoudou the console code page (e.g. 932), so it can convert its UTF-8 output.
set "KY_OUTPUT_CP="
for /f "tokens=2 delims=:" %%a in ('chcp') do set "KY_OUTPUT_CP=%%a"
if defined KY_OUTPUT_CP set "KY_OUTPUT_CP=%KY_OUTPUT_CP: =%"
if defined KY_OUTPUT_CP set "KY_OUTPUT_CP=%KY_OUTPUT_CP:.=%"

"%KY_BASH%" "%~dp0bin\kyoudou" %*
exit /b %ERRORLEVEL%

:nobash
echo [kyoudou] Git Bash was not found. Please install Git for Windows: https://git-scm.com/download/win 1>&2
exit /b 1
