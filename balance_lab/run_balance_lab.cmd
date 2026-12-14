@echo off
setlocal
cd /d "%~dp0..\..\.."
powershell.exe -NoProfile -File "%~dp0run_balance_lab.ps1" -Mode SelfTest
if errorlevel 1 exit /b %errorlevel%
powershell.exe -NoProfile -File "%~dp0run_balance_lab.ps1" -Mode Run -Suite Representative -VerifyParallel -Propose
exit /b %errorlevel%
