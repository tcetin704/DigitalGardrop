@echo off
setlocal
if not defined DG_MAC (
  echo Windows uzerinden iOS Simulator icin Mac gerekir.
  echo Mac'te proje ~/DigitalGardrop-Hafta7 altinda hazir olmalidir.
  echo Ornek: set DG_MAC=kullanici@mac-adi.local
  pause
  exit /b 2
)
ssh.exe -t -- "%DG_MAC%" "cd ~/DigitalGardrop-Hafta7/mobile && /bin/bash ./iOS-Baslat.command"
if errorlevel 1 (
  echo Mac baglantisi veya uygulama baslatma basarisiz.
  pause
  exit /b 1
)
