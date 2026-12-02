@echo off
set JAVA_HOME=C:\Program Files\Eclipse Adoptium\jdk-17.0.20.8-hotspot
set PATH=%JAVA_HOME%\bin;%PATH%
cd /d D:\RouterOpenerFlutter\android
call gradlew.bat --stop
cd /d D:\RouterOpenerFlutter
echo === Building Compact ARM64 Standard Edition APK ===
call D:\flutter\bin\flutter.BAT build apk --release --flavor standard --target-platform android-arm64
if errorlevel 1 exit /b 1
cd /d D:\RouterOpenerFlutter\android
call gradlew.bat --stop
cd /d D:\RouterOpenerFlutter
echo === Building Compact ARM64 Traders Edition APK ===
call D:\flutter\bin\flutter.BAT build apk --release --flavor traders --target-platform android-arm64
if errorlevel 1 exit /b 1
echo === Both Compact v3.0.0 APKs Built Successfully! ===
