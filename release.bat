@echo off
setlocal
if "%~1"=="" (
    echo Usage: release.bat v2.0.1
    exit /b 1
)
set TAG=%~1
call D:\RouterOpenerFlutter\build_all.bat
if errorlevel 1 exit /b 1

copy /Y build\app\outputs\flutter-apk\app-standard-release.apk RouterOpener-%TAG%.apk
copy /Y build\app\outputs\flutter-apk\app-traders-release.apk RouterOpener-Traders-%TAG%.apk
copy /Y build\app\outputs\flutter-apk\app-standard-release.apk "C:\Users\zpzz3\OneDrive\Desktop\مدير_الراوتر.apk"
copy /Y build\app\outputs\flutter-apk\app-traders-release.apk "C:\Users\zpzz3\OneDrive\Desktop\مدير_الراوتر_نسخة_التجار.apk"

git add -A
git commit -m "Release %TAG%"
git push origin main
gh release create %TAG% RouterOpener-%TAG%.apk RouterOpener-Traders-%TAG%.apk --title "مدير الراوتر %TAG%" --notes "تحديث جديد %TAG%"
del RouterOpener-%TAG%.apk RouterOpener-Traders-%TAG%.apk
echo Released %TAG%!
