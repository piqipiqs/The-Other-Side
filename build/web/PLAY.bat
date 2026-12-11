@echo off
setlocal
cd /d "%~dp0"
echo Starting local server for THE OTHER SIDE...
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Start-Server.ps1"
if errorlevel 1 (
  echo.
  echo Server gagal start. Tekan tombol apa saja untuk menutup.
  pause >nul
)
