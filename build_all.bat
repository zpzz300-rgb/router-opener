@echo off
set JAVA_HOME=C:\Program Files\Eclipse Adoptium\jdk-17.0.20.8-hotspot
set PATH=%JAVA_HOME%\bin;%PATH%
cd /d D:\RouterOpenerFlutter
echo === Building Standard Edition APK ===
call D:\flutter\bin\flutter.BAT build apk --release --flavor standard
if errorlevel 1 exit /b 1
echo === Building Traders Edition APK ===
call D:\flutter\bin\flutter.BAT build apk --release --flavor traders
if errorlevel 1 exit /b 1
echo === Both APKs Built Successfully! ===
