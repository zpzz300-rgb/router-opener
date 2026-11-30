package com.aboomar.routeropener;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.Context;
import android.content.Intent;
import android.net.ConnectivityManager;
import android.net.Network;
import android.net.NetworkCapabilities;
import android.net.Uri;
import android.os.Build;
import android.os.Handler;
import android.os.Looper;
import android.provider.Settings;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;

public class UpdateManager {

    public static final String GITHUB_REPO = "zpzz300-rgb/router-opener";
    public static final String REPO_URL = "https://github.com/" + GITHUB_REPO;
    public static final String RELEASES_PAGE_URL = REPO_URL + "/releases/latest";
    private static final String API_LATEST_URL = "https://api.github.com/repos/" + GITHUB_REPO + "/releases/latest";
    private static final String VERSION_JSON_URL = "https://raw.githubusercontent.com/" + GITHUB_REPO + "/main/version.json";

    public static class UpdateInfo {
        public final String versionName;
        public final int updateNumber;
        public final String downloadUrl;
        public final String releaseUrl;
        public final String notes;

        public UpdateInfo(String versionName, int updateNumber, String downloadUrl, String releaseUrl, String notes) {
            this.versionName = versionName;
            this.updateNumber = updateNumber;
            this.downloadUrl = downloadUrl;
            this.releaseUrl = releaseUrl;
            this.notes = notes;
        }
    }

    public interface Callback {
        void onChecking();
        void onUpToDate();
        void onUpdateAvailable(UpdateInfo info);
        void onDownloadProgress(UpdateInfo info, int percent);
        void onUpdateReady(UpdateInfo info, File apkFile, boolean autoTrigger);
        void onError(String message);
    }

    private final Context context;
    private final Handler mainHandler = new Handler(Looper.getMainLooper());
    private volatile boolean isDownloading = false;
    private volatile File readyApkFile = null;
    private volatile UpdateInfo latestInfo = null;

    public UpdateManager(Context context) {
        this.context = context.getApplicationContext();
    }

    public UpdateInfo getLatestInfo() {
        return latestInfo;
    }

    public File getReadyApkFile() {
        return (readyApkFile != null && readyApkFile.exists() && readyApkFile.length() > 100_000) ? readyApkFile : null;
    }

    public boolean isDownloading() {
        return isDownloading;
    }

    public void checkAndDownloadInBackground(final boolean autoTriggerInstall, final Callback cb) {
        mainHandler.post(cb::onChecking);
        Thread t = new Thread(() -> {
            try {
                UpdateInfo remote = fetchLatestReleaseInfo();
                if (remote == null || remote.downloadUrl == null || remote.downloadUrl.isEmpty()) {
                    mainHandler.post(cb::onUpToDate);
                    return;
                }

                if (!isNewer(remote)) {
                    mainHandler.post(cb::onUpToDate);
                    return;
                }

                latestInfo = remote;
                mainHandler.post(() -> cb.onUpdateAvailable(remote));

                File updatesDir = new File(context.getFilesDir(), "updates");
                if (!updatesDir.exists()) updatesDir.mkdirs();

                String safeVer = remote.versionName.replaceAll("[^a-zA-Z0-9._-]", "_");
                File targetApk = new File(updatesDir, "RouterOpener-" + safeVer + ".apk");

                if (targetApk.exists() && targetApk.length() > 500_000) {
                    readyApkFile = targetApk;
                    mainHandler.post(() -> cb.onUpdateReady(remote, targetApk, autoTriggerInstall));
                    return;
                }

                downloadApk(remote, targetApk, cb, autoTriggerInstall);
            } catch (Exception e) {
                mainHandler.post(() -> cb.onError(e.getMessage() != null ? e.getMessage() : "تعذر فحص التحديثات"));
            }
        }, "UpdateCheckThread");
        t.setDaemon(true);
        t.start();
    }

    private UpdateInfo fetchLatestReleaseInfo() throws Exception {
        try {
            String jsonStr = httpGetString(API_LATEST_URL);
            JSONObject obj = new JSONObject(jsonStr);
            String tag = obj.optString("tag_name", "").trim();
            String body = obj.optString("body", "");
            String htmlUrl = obj.optString("html_url", RELEASES_PAGE_URL);

            String apkUrl = "";
            JSONArray assets = obj.optJSONArray("assets");
            if (assets != null) {
                for (int i = 0; i < assets.length(); i++) {
                    JSONObject asset = assets.getJSONObject(i);
                    String name = asset.optString("name", "").toLowerCase();
                    if (name.endsWith(".apk")) {
                        apkUrl = asset.optString("browser_download_url", "");
                        break;
                    }
                }
            }

            if (!tag.isEmpty() && !apkUrl.isEmpty()) {
                String cleanVer = tag.startsWith("v") || tag.startsWith("V") ? tag.substring(1) : tag;
                int updateNum = parseUpdateNumber(cleanVer, body);
                return new UpdateInfo(cleanVer, updateNum, apkUrl, htmlUrl, body);
            }
        } catch (Exception ignored) {
            // Fall through to raw version.json fallback
        }

        String rawJson = httpGetString(VERSION_JSON_URL);
        JSONObject vObj = new JSONObject(rawJson);
        String verName = vObj.optString("versionName", "1.0.0");
        int verCode = vObj.optInt("versionCode", 1);
        String apkUrl = vObj.optString("apkUrl", "");
        String relUrl = vObj.optString("releaseUrl", RELEASES_PAGE_URL);
        String notes = vObj.optString("notes", "");
        return new UpdateInfo(verName, verCode, apkUrl, relUrl, notes);
    }

    private int parseUpdateNumber(String cleanVer, String body) {
        try {
            for (String line : body.split("\n")) {
                String l = line.trim().toLowerCase();
                if (l.startsWith("build:") || l.startsWith("update:") || l.startsWith("versioncode:")) {
                    String num = l.replaceAll("[^0-9]", "");
                    if (!num.isEmpty()) return Integer.parseInt(num);
                }
            }
        } catch (Exception ignored) {
        }
        return versionToInt(cleanVer);
    }

    private boolean isNewer(UpdateInfo remote) {
        int currentCode = BuildConfig.VERSION_CODE;
        String currentName = BuildConfig.VERSION_NAME;
        int remoteSemver = versionToInt(remote.versionName);
        int localSemver = versionToInt(currentName);
        if (remoteSemver > localSemver) return true;
        if (remoteSemver == localSemver && remote.updateNumber > currentCode) return true;
        return false;
    }

    private int versionToInt(String ver) {
        try {
            String clean = ver.replaceAll("[^0-9.]", "");
            String[] parts = clean.split("\\.");
            int major = parts.length > 0 && !parts[0].isEmpty() ? Integer.parseInt(parts[0]) : 0;
            int minor = parts.length > 1 && !parts[1].isEmpty() ? Integer.parseInt(parts[1]) : 0;
            int patch = parts.length > 2 && !parts[2].isEmpty() ? Integer.parseInt(parts[2]) : 0;
            return major * 10000 + minor * 100 + patch;
        } catch (Exception e) {
            return 0;
        }
    }

    private void downloadApk(UpdateInfo info, File targetApk, Callback cb, boolean autoTriggerInstall) throws IOException {
        if (isDownloading) return;
        isDownloading = true;
        File tempFile = new File(targetApk.getParentFile(), targetApk.getName() + ".tmp");
        try {
            // Delete older cached APKs to save space
            File[] oldFiles = targetApk.getParentFile().listFiles();
            if (oldFiles != null) {
                for (File f : oldFiles) {
                    if (f.getName().endsWith(".apk") && !f.getName().equals(targetApk.getName())) {
                        f.delete();
                    }
                }
            }

            HttpURLConnection conn = openWithRedirects(info.downloadUrl, 8);
            int code = conn.getResponseCode();
            if (code != HttpURLConnection.HTTP_OK) {
                throw new IOException("HTTP " + code);
            }

            long total = conn.getContentLengthLong();
            try (InputStream is = conn.getInputStream();
                 FileOutputStream fos = new FileOutputStream(tempFile)) {
                byte[] buf = new byte[16384];
                long downloaded = 0;
                int lastPct = -1;
                int n;
                while ((n = is.read(buf)) != -1) {
                    fos.write(buf, 0, n);
                    downloaded += n;
                    if (total > 0) {
                        int pct = (int) ((downloaded * 100L) / total);
                        if (pct != lastPct) {
                            lastPct = pct;
                            final int fp = pct;
                            mainHandler.post(() -> cb.onDownloadProgress(info, fp));
                        }
                    }
                }
                fos.flush();
            }

            if (targetApk.exists()) targetApk.delete();
            if (!tempFile.renameTo(targetApk)) {
                throw new IOException("فشل حفظ ملف التحديث");
            }
            readyApkFile = targetApk;
            mainHandler.post(() -> cb.onUpdateReady(info, targetApk, autoTriggerInstall));
        } finally {
            isDownloading = false;
            if (tempFile.exists()) tempFile.delete();
        }
    }

    private Network findInternetNetwork() {
        try {
            ConnectivityManager cm = (ConnectivityManager) context.getSystemService(Context.CONNECTIVITY_SERVICE);
            if (cm == null) return null;
            Network fallback = null;
            for (Network net : cm.getAllNetworks()) {
                NetworkCapabilities caps = cm.getNetworkCapabilities(net);
                if (caps != null && caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)) {
                    if (caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED)) {
                        return net;
                    }
                    fallback = net;
                }
            }
            return fallback;
        } catch (Exception e) {
            return null;
        }
    }

    private HttpURLConnection openConnectionOnInternet(String urlStr) throws IOException {
        URL url = new URL(urlStr);
        Network net = findInternetNetwork();
        HttpURLConnection conn = (net != null)
                ? (HttpURLConnection) net.openConnection(url)
                : (HttpURLConnection) url.openConnection();
        conn.setConnectTimeout(10000);
        conn.setReadTimeout(20000);
        conn.setRequestProperty("User-Agent", "RouterOpener-Android/" + BuildConfig.VERSION_NAME);
        conn.setInstanceFollowRedirects(false);
        return conn;
    }

    private HttpURLConnection openWithRedirects(String urlStr, int maxRedirects) throws IOException {
        String current = urlStr;
        for (int i = 0; i < maxRedirects; i++) {
            HttpURLConnection conn = openConnectionOnInternet(current);
            int code = conn.getResponseCode();
            if (code == HttpURLConnection.HTTP_MOVED_TEMP
                    || code == HttpURLConnection.HTTP_MOVED_PERM
                    || code == HttpURLConnection.HTTP_SEE_OTHER
                    || code == 307 || code == 308) {
                String loc = conn.getHeaderField("Location");
                conn.disconnect();
                if (loc == null || loc.isEmpty()) throw new IOException("Redirect without location");
                current = new URL(new URL(current), loc).toString();
                continue;
            }
            return conn;
        }
        throw new IOException("Too many redirects");
    }

    private String httpGetString(String urlStr) throws IOException {
        HttpURLConnection conn = openWithRedirects(urlStr, 5);
        try {
            int code = conn.getResponseCode();
            if (code != HttpURLConnection.HTTP_OK) {
                throw new IOException("HTTP " + code);
            }
            try (InputStream is = conn.getInputStream();
                 ByteArrayOutputStream baos = new ByteArrayOutputStream()) {
                byte[] buf = new byte[4096];
                int n;
                while ((n = is.read(buf)) != -1) {
                    baos.write(buf, 0, n);
                }
                return new String(baos.toByteArray(), StandardCharsets.UTF_8);
            }
        } finally {
            conn.disconnect();
        }
    }

    public static void installApk(Activity activity, File apkFile) {
        if (apkFile == null || !apkFile.exists()) return;

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && !activity.getPackageManager().canRequestPackageInstalls()) {
            new AlertDialog.Builder(activity)
                    .setTitle("تفعيل التثبيت المباشر")
                    .setMessage("لتثبيت التحديثات تلقائياً بضغطة واحدة، يرجى السماح لتطبيق مدير الراوتر بتثبيت التطبيقات.")
                    .setPositiveButton("فتح الإعداد", (d, w) -> {
                        Intent permIntent = new Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                Uri.parse("package:" + activity.getPackageName()));
                        activity.startActivity(permIntent);
                    })
                    .setNegativeButton("إلغاء", null)
                    .show();
            return;
        }

        Uri apkUri = ApkFileProvider.getUriForApk(apkFile);
        Intent intent = new Intent(Intent.ACTION_VIEW);
        intent.setDataAndType(apkUri, "application/vnd.android.package-archive");
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
        intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
        activity.startActivity(intent);
    }
}
