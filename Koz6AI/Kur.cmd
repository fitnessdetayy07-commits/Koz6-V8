@echo off
setlocal
cd /d "%~dp0"
set "KOZPY=py -3.11"
py -3.11 -V >nul 2>&1
if errorlevel 1 set "KOZPY=py -3.12"
%KOZPY% -V >nul 2>&1
if errorlevel 1 (
 echo Python 3.11 veya 3.12 x64 ve Python Launcher gerekiyor.
 pause
 exit /b 1
)
%KOZPY% kur.py
if errorlevel 1 echo Kurulum tamamlanamadi. Yukaridaki hata mesajini kontrol edin.
pause
