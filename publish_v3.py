import base64
import json
import os
import shutil
import subprocess

repo_dir = r"D:\RouterOpenerFlutter"
os.chdir(repo_dir)

std_src = os.path.join(repo_dir, r"build\app\outputs\flutter-apk\app-standard-release.apk")
trd_src = os.path.join(repo_dir, r"build\app\outputs\flutter-apk\app-traders-release.apk")

shutil.copy2(std_src, r"C:\Users\zpzz3\OneDrive\Desktop\مدير_الراوتر.apk")
shutil.copy2(trd_src, r"C:\Users\zpzz3\OneDrive\Desktop\مدير_الراوتر_نسخة_التجار.apk")

subprocess.run(["git", "add", "-A"], check=True)
status = subprocess.check_output(["git", "status", "--porcelain"], text=True).strip()
if status:
    subprocess.run(["git", "commit", "-m", "v3.0.0: Light Modern UI, Smart Speed Scheduler & Analyzer, USB OTG & Saudi Routers, 100 Features, PC Companion"], check=True)

token = subprocess.check_output(["gh", "auth", "token"], text=True).strip()
auth_b64 = base64.b64encode(f"x-access-token:{token}".encode()).decode()

subprocess.run([
    "git",
    "-c", "credential.helper=",
    "-c", f"http.extraHeader=Authorization: Basic {auth_b64}",
    "push", "origin", "main"
], check=True)

subprocess.run(["gh", "release", "delete", "v3.0.0", "--repo", "zpzz300-rgb/router-opener", "-y"], check=False)

payload = json.dumps({
    "tag_name": "v3.0.0",
    "target_commitish": "main",
    "name": "مدير الراوتر Flutter v3.0.0 (تحديث #3 - واجهة فاتحة + OTG + منبه السرعة + التجار)",
    "body": "Build: 3\n• واجهة فاتحة حديثة بالكامل (بدون غوامق)\n• منبه وجدولة قياس السرعة + التحليل الذكي لسبب الضعف (ضغط المتصلين أم جودة الخط)\n• دعم كابل OTG وقراءة بيانات ونسخة رواتر السعودية والحديثة ونسخ التقرير\n• الـ 50 ميزة الأساسية مفعلة + 50 اقتراح تطوير إضافي (100 ميزة)\n• نسخة مخصصة للتجار والفنيين + تحديث برنامج الكمبيوتر",
    "draft": False,
    "prerelease": False
})
rel_json = subprocess.check_output([
    "curl.exe", "-fsSL", "-X", "POST",
    "-H", f"Authorization: Bearer {token}",
    "-H", "Accept: application/vnd.github+json",
    "-d", payload,
    "https://api.github.com/repos/zpzz300-rgb/router-opener/releases"
], text=True)
rel = json.loads(rel_json)
rel_id = rel["id"]
print("Created Release v3.0.0 ID:", rel_id)

for name, path in [("RouterOpener-v3.0.0.apk", std_src), ("RouterOpener-Traders-v3.0.0.apk", trd_src)]:
    print("Uploading", name, os.path.getsize(path), "bytes...")
    url = f"https://uploads.github.com/repos/zpzz300-rgb/router-opener/releases/{rel_id}/assets?name={name}"
    subprocess.run([
        "curl.exe", "-fSL", "--retry", "3",
        "-H", f"Authorization: Bearer {token}",
        "-H", "Content-Type: application/vnd.android.package-archive",
        "--data-binary", f"@{path}",
        url
    ], check=True)
    print("Uploaded", name)
