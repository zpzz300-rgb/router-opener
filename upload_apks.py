import json
import os
import subprocess

token = subprocess.check_output(["gh", "auth", "token"], text=True).strip()

# Delete any existing draft/release v2.0.0
subprocess.run(["gh", "release", "delete", "v2.0.0", "--repo", "zpzz300-rgb/router-opener", "-y"], check=False)

# Create release v2.0.0 cleanly via REST API
payload = json.dumps({
    "tag_name": "v2.0.0",
    "target_commitish": "main",
    "name": "مدير الراوتر Flutter v2.0.0 (تحديث #2 - قياسية + تجار)",
    "body": "Build: 2\nالإصدار الكامل بتقنية Flutter: فتح الراوترات القديمة والحديثة (TLS 1.0/1.1/1.2)، فحص المتصلين والحظر، قياس وتحديد السرعة، خزنة كلمات السر والباركود، التحديث التلقائي بالدائرة الحمراء، ونسخة التجار + 50 ميزة وتطوير.",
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
print("Created Release ID:", rel_id)

files = [
    ("RouterOpener-v2.0.0.apk", r"D:\RouterOpenerFlutter\build\app\outputs\flutter-apk\app-standard-release.apk"),
    ("RouterOpener-Traders-v2.0.0.apk", r"D:\RouterOpenerFlutter\build\app\outputs\flutter-apk\app-traders-release.apk"),
]

for name, path in files:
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
