import base64
import json
import os
import shutil
import subprocess
import time
import urllib.request

repo_dir = r"D:\RouterOpenerFlutter"
os.chdir(repo_dir)

std_src = os.path.join(repo_dir, r"build\app\outputs\flutter-apk\app-standard-release.apk")
trd_src = os.path.join(repo_dir, r"build\app\outputs\flutter-apk\app-traders-release.apk")

std_rel = os.path.join(repo_dir, "RouterOpener-v2.0.0.apk")
trd_rel = os.path.join(repo_dir, "RouterOpener-Traders-v2.0.0.apk")

std_desk = r"C:\Users\zpzz3\OneDrive\Desktop\مدير_الراوتر.apk"
trd_desk = r"C:\Users\zpzz3\OneDrive\Desktop\مدير_الراوتر_نسخة_التجار.apk"

shutil.copy2(std_src, std_rel)
shutil.copy2(trd_src, trd_rel)
shutil.copy2(std_src, std_desk)
shutil.copy2(trd_src, trd_desk)

print("APKs copied. Sizes MB:",
      round(os.path.getsize(std_rel) / (1024 * 1024), 2),
      round(os.path.getsize(trd_rel) / (1024 * 1024), 2))

if not os.path.exists(os.path.join(repo_dir, ".git")):
    subprocess.run(["git", "init", "-b", "main"], check=True)
    subprocess.run(["git", "remote", "add", "origin", "https://github.com/zpzz300-rgb/router-opener.git"], check=True)

subprocess.run(["git", "config", "user.name", "aboomarsh01"], check=True)
subprocess.run(["git", "config", "user.email", "aboomarsh01@gmail.com"], check=True)
subprocess.run(["git", "add", "-A"], check=True)
subprocess.run(["git", "reset", "RouterOpener-v2.0.0.apk", "RouterOpener-Traders-v2.0.0.apk"], check=False)

status = subprocess.check_output(["git", "status", "--porcelain"], text=True).strip()
if status:
    subprocess.run(["git", "commit", "-m", "v2.0.0: Full Flutter Router Opener Pro (Standard & Traders Editions + GitHub Pages)"], check=True)

token = subprocess.check_output(["gh", "auth", "token"], text=True).strip()
auth_b64 = base64.b64encode(f"x-access-token:{token}".encode()).decode()

subprocess.run([
    "git",
    "-c", "credential.helper=",
    "-c", f"http.extraHeader=Authorization: Basic {auth_b64}",
    "push", "-f", "-u", "origin", "main"
], check=True)

# Delete v2.0.0 release if re-running, then create fresh release v2.0.0 with both APKs
subprocess.run(["gh", "release", "delete", "v2.0.0", "-y"], check=False)
subprocess.run([
    "gh", "release", "create", "v2.0.0",
    std_rel, trd_rel,
    "--title", "مدير الراوتر Flutter v2.0.0 (تحديث #2 - قياسية + تجار)",
    "--notes", "Build: 2\nالإصدار الكامل بتقنية Flutter: فتح الراوترات القديمة والحديثة (TLS 1.0/1.1/1.2)، فحص المتصلين والحظر، قياس وتحديد السرعة، خزنة كلمات السر والباركود، التحديث التلقائي بالدائرة الحمراء، ونسخة التجار + 50 ميزة وتطوير."
], check=True)

os.remove(std_rel)
os.remove(trd_rel)

# Enable GitHub Pages from main /docs
try:
    subprocess.run([
        "gh", "api", "--method", "POST",
        "/repos/zpzz300-rgb/router-opener/pages",
        "-f", "source[branch]=main",
        "-f", "source[path]=/docs"
    ], check=True)
    print("GitHub Pages enabled via POST!")
except subprocess.CalledProcessError:
    subprocess.run([
        "gh", "api", "--method", "PUT",
        "/repos/zpzz300-rgb/router-opener/pages",
        "-f", "source[branch]=main",
        "-f", "source[path]=/docs"
    ], check=False)
    print("GitHub Pages updated via PUT!")

# Verify releases/latest API
with urllib.request.urlopen("https://api.github.com/repos/zpzz300-rgb/router-opener/releases/latest", timeout=10) as r:
    data = json.loads(r.read().decode("utf-8"))
    print("API Latest Tag:", data.get("tag_name"))
    for a in data.get("assets", []):
        print("Asset:", a["name"], "->", a["browser_download_url"])
