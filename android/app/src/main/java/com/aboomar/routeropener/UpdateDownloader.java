package com.aboomar.routeropener;

import android.app.Activity;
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

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;

public class UpdateDownloader {

    public interface ProgressListener {
        void onProgress(int percent, String status, String filePath);
        void onError(String error);
    }

    private final Context context;
    private final Handler mainHandler = new Handler(Looper.getMainLooper());

    public UpdateDownloader(Context context) {
        this.context = context.getApplicationContext();
    }

    public String httpGet(String urlStr) throws IOException {
        HttpURLConnection conn = openWithRedirects(urlStr, 6);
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

    public void downloadApk(String downloadUrl, String fileName, ProgressListener listener) {
        Thread t = new Thread(() -> {
            File updatesDir = new File(context.getFilesDir(), "updates");
            if (!updatesDir.exists()) updatesDir.mkdirs();

            String safeName = fileName.replaceAll("[^a-zA-Z0-9._-]", "_");
            if (!safeName.endsWith(".apk")) safeName += ".apk";
            File target = new File(updatesDir, safeName);

            if (target.exists() && target.length() > 500_000) {
                mainHandler.post(() -> listener.onProgress(100, "ready", target.getAbsolutePath()));
                return;
            }

            File tmp = new File(updatesDir, safeName + ".tmp");
            try {
                File[] existing = updatesDir.listFiles();
                if (existing != null) {
                    for (File f : existing) {
                        if (f.getName().endsWith(".apk") && !f.getName().equals(safeName)) {
                            f.delete();
                        }
                    }
                }

                HttpURLConnection conn = openWithRedirects(downloadUrl, 8);
                int code = conn.getResponseCode();
                if (code != HttpURLConnection.HTTP_OK) {
                    throw new IOException("HTTP " + code);
                }
                long total = conn.getContentLengthLong();
                try (InputStream is = conn.getInputStream();
                     FileOutputStream fos = new FileOutputStream(tmp)) {
                    byte[] buf = new byte[32768];
                    long done = 0;
                    int lastPct = -1;
                    int n;
                    while ((n = is.read(buf)) != -1) {
                        fos.write(buf, 0, n);
                        done += n;
                        if (total > 0) {
                            int pct = (int) ((done * 100L) / total);
                            if (pct != lastPct) {
                                lastPct = pct;
                                final int fp = pct;
                                mainHandler.post(() -> listener.onProgress(fp, "downloading", ""));
                            }
                        }
                    }
                    fos.flush();
                }

                if (target.exists()) target.delete();
                if (!tmp.renameTo(target)) {
                    throw new IOException("Failed to finalize APK file");
                }
                mainHandler.post(() -> listener.onProgress(100, "ready", target.getAbsolutePath()));
            } catch (Exception e) {
                if (tmp.exists()) tmp.delete();
                String msg = e.getMessage() != null ? e.getMessage() : "Download failed";
                mainHandler.post(() -> listener.onError(msg));
            }
        }, "ApkDownloader");
        t.setDaemon(true);
        t.start();
    }

    public static boolean installApk(Activity activity, String filePath) {
        File apkFile = new File(filePath);
        if (!apkFile.exists()) return false;

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && !activity.getPackageManager().canRequestPackageInstalls()) {
            Intent permIntent = new Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                    Uri.parse("package:" + activity.getPackageName()));
            activity.startActivity(permIntent);
            return false;
        }

        Uri apkUri = ApkFileProvider.getUriForApk(activity, apkFile);
        Intent intent = new Intent(Intent.ACTION_VIEW);
        intent.setDataAndType(apkUri, "application/vnd.android.package-archive");
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
        intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
        activity.startActivity(intent);
        return true;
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

    private HttpURLConnection openWithRedirects(String urlStr, int maxRedirects) throws IOException {
        String current = urlStr;
        for (int i = 0; i < maxRedirects; i++) {
            URL url = new URL(current);
            Network net = findInternetNetwork();
            HttpURLConnection conn = (net != null)
                    ? (HttpURLConnection) net.openConnection(url)
                    : (HttpURLConnection) url.openConnection();
            conn.setConnectTimeout(10000);
            conn.setReadTimeout(20000);
            conn.setRequestProperty("User-Agent", "RouterOpener-Flutter/2.0");
            conn.setInstanceFollowRedirects(false);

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
}
