@echo off
setlocal
if "%~1"=="" (
    echo Usage: release.bat v1.0.1
    exit /b 1
)
set TAG=%~1
set JAVA_HOME=C:\Program Files\Eclipse Adoptium\jdk-17.0.20.8-hotspot
set PATH=%JAVA_HOME%\bin;%PATH%
cd /d D:\RouterOpenerApp
call gradlew.bat assembleRelease --no-daemon
if errorlevel 1 exit /b 1

copy /Y app\build\outputs\apk\release\app-release.apk RouterOpener-%TAG%.apk
copy /Y app\build\outputs\apk\release\app-release.apk "C:\Users\zpzz3\OneDrive\Desktop\مدير_الراوتر.apk"
git add -A
git commit -m "Release %TAG%"
git push origin main
gh release create %TAG% RouterOpener-%TAG%.apk --title "Router Opener %TAG%" --notes "تحديث جديد %TAG%"
del RouterOpener-%TAG%.apk
echo Done releasing %TAG%!
