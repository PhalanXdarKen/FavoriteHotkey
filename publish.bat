@echo off
title Favorite Hotkey - publish to GitHub
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0publish.ps1" %*
echo.
pause
