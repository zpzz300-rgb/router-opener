package com.aboomar.routeropener;

import android.annotation.SuppressLint;
import android.app.Activity;
import android.app.AlertDialog;
import android.content.ClipData;
import android.content.ClipboardManager;
import android.content.Context;
import android.content.Intent;
import android.graphics.Bitmap;
import android.graphics.Color;
import android.graphics.drawable.GradientDrawable;
import android.net.ConnectivityManager;
import android.net.LinkProperties;
import android.net.Network;
import android.net.NetworkCapabilities;
import android.net.RouteInfo;
import android.net.Uri;
import android.os.Bundle;
import android.text.InputType;
import android.util.TypedValue;
import android.view.Gravity;
import android.view.View;
import android.view.inputmethod.EditorInfo;
import android.view.inputmethod.InputMethodManager;
import android.webkit.JsPromptResult;
import android.webkit.JsResult;
import android.webkit.WebChromeClient;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.widget.Button;
import android.widget.EditText;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.ProgressBar;
import android.widget.TextView;
import android.widget.Toast;

import com.google.zxing.BarcodeFormat;
import com.google.zxing.EncodeHintType;
import com.google.zxing.MultiFormatWriter;
import com.google.zxing.common.BitMatrix;

import java.io.File;
import java.net.Inet4Address;
import java.net.InetAddress;
import java.util.EnumMap;
import java.util.Map;

public class MainActivity extends Activity {

    private LegacyRouterProxy proxy;
    private UpdateManager updateManager;
    private WebView webView;
    private EditText ipInput;
    private ProgressBar progressBar;
    private TextView statusText;
    private TextView versionLabel;
    private View updateRedDot;
    private Button btnUpdateNow;
    private int proxyPort = 0;
    private boolean autoInstallTriggered = false;

    @SuppressLint("SetJavaScriptEnabled")
    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);

        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackgroundColor(Color.parseColor("#F5F7FA"));
        root.setFitsSystemWindows(true);

        // Top Bar
        LinearLayout topBar = new LinearLayout(this);
        topBar.setOrientation(LinearLayout.HORIZONTAL);
        topBar.setGravity(Gravity.CENTER_VERTICAL);
        topBar.setBackgroundColor(Color.parseColor("#1565C0"));
        topBar.setPadding(dp(8), dp(8), dp(8), dp(8));

        Button btnBack = makeBarButton("◀", "#1E88E5");
        Button btnRefresh = makeBarButton("↻", "#1E88E5");
        Button btnQr = makeBarButton("QR", "#6A1B9A");

        ipInput = new EditText(this);
        ipInput.setSingleLine(true);
        ipInput.setTextColor(Color.parseColor("#111111"));
        ipInput.setTextSize(TypedValue.COMPLEX_UNIT_SP, 15);
        ipInput.setPadding(dp(10), dp(6), dp(10), dp(6));
        ipInput.setInputType(InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_VARIATION_URI);
        ipInput.setImeOptions(EditorInfo.IME_ACTION_GO);
        GradientDrawable inputBg = new GradientDrawable();
        inputBg.setColor(Color.WHITE);
        inputBg.setCornerRadius(dp(8));
        ipInput.setBackground(inputBg);

        LinearLayout.LayoutParams ipParams = new LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f);
        ipParams.setMargins(dp(5), 0, dp(5), 0);
        ipInput.setLayoutParams(ipParams);

        Button btnGo = makeBarButton("فتح", "#2E7D32");

        topBar.addView(btnBack);
        topBar.addView(ipInput);
        topBar.addView(btnGo);
        topBar.addView(btnRefresh);
        topBar.addView(btnQr);

        // Version & Update Strip
        LinearLayout updateBar = new LinearLayout(this);
        updateBar.setOrientation(LinearLayout.HORIZONTAL);
        updateBar.setGravity(Gravity.CENTER_VERTICAL);
        updateBar.setBackgroundColor(Color.parseColor("#0D47A1"));
        updateBar.setPadding(dp(10), dp(5), dp(10), dp(5));

        versionLabel = new TextView(this);
        versionLabel.setTextColor(Color.parseColor("#E3F2FD"));
        versionLabel.setTextSize(TypedValue.COMPLEX_UNIT_SP, 12);
        versionLabel.setText("إصدار: v" + BuildConfig.VERSION_NAME + "  •  تحديث #" + BuildConfig.VERSION_CODE);
        LinearLayout.LayoutParams verParams = new LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f);
        versionLabel.setLayoutParams(verParams);

        // Red circle indicator for available update
        updateRedDot = new View(this);
        GradientDrawable dotBg = new GradientDrawable();
        dotBg.setShape(GradientDrawable.OVAL);
        dotBg.setColor(Color.parseColor("#FF1744"));
        dotBg.setStroke(dp(2), Color.WHITE);
        updateRedDot.setBackground(dotBg);
        LinearLayout.LayoutParams dotParams = new LinearLayout.LayoutParams(dp(13), dp(13));
        dotParams.setMargins(dp(6), 0, dp(6), 0);
        updateRedDot.setLayoutParams(dotParams);
        updateRedDot.setVisibility(View.GONE);

        btnUpdateNow = makeBarButton("فحص التحديثات", "#1976D2");
        btnUpdateNow.setTextSize(TypedValue.COMPLEX_UNIT_SP, 12);
        btnUpdateNow.setPadding(dp(10), dp(4), dp(10), dp(4));

        updateBar.addView(versionLabel);
        updateBar.addView(updateRedDot);
        updateBar.addView(btnUpdateNow);

        // Status strip
        statusText = new TextView(this);
        statusText.setTextSize(TypedValue.COMPLEX_UNIT_SP, 11);
        statusText.setTextColor(Color.parseColor("#37474F"));
        statusText.setBackgroundColor(Color.parseColor("#E3F2FD"));
        statusText.setPadding(dp(12), dp(3), dp(12), dp(3));
        statusText.setText("جاري تجهيز الاتصال المباشر بالراوتر...");

        // Progress bar
        progressBar = new ProgressBar(this, null, android.R.attr.progressBarStyleHorizontal);
        progressBar.setMax(100);
        progressBar.setLayoutParams(new LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, dp(4)));
        progressBar.setVisibility(View.GONE);

        // WebView
        webView = new WebView(this);
        webView.setLayoutParams(new LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, 0, 1f));
        WebSettings ws = webView.getSettings();
        ws.setJavaScriptEnabled(true);
        ws.setDomStorageEnabled(true);
        ws.setSupportZoom(true);
        ws.setBuiltInZoomControls(true);
        ws.setDisplayZoomControls(false);
        ws.setLoadWithOverviewMode(true);
        ws.setUseWideViewPort(true);
        ws.setMixedContentMode(WebSettings.MIXED_CONTENT_ALWAYS_ALLOW);

        webView.setWebViewClient(new WebViewClient() {
            @Override
            public void onPageFinished(WebView view, String url) {
                super.onPageFinished(view, url);
                progressBar.setVisibility(View.GONE);
                String title = view.getTitle();
                if (title != null && !title.trim().isEmpty() && !title.startsWith("127.0.0.1")) {
                    statusText.setText("متصل بالراوتر: " + proxy.getTargetHost() + " (" + title + ")");
                } else {
                    statusText.setText("متصل بالراوتر: " + proxy.getTargetHost());
                }
            }
        });

        webView.setWebChromeClient(new WebChromeClient() {
            @Override
            public void onProgressChanged(WebView view, int newProgress) {
                if (newProgress < 100) {
                    progressBar.setVisibility(View.VISIBLE);
                    progressBar.setProgress(newProgress);
                } else {
                    progressBar.setVisibility(View.GONE);
                }
            }

            @Override
            public boolean onJsAlert(WebView view, String url, String message, JsResult result) {
                new AlertDialog.Builder(MainActivity.this)
                        .setTitle("تنبيه من الراوتر")
                        .setMessage(message)
                        .setPositiveButton("حسناً", (d, w) -> result.confirm())
                        .setOnCancelListener(d -> result.cancel())
                        .show();
                return true;
            }

            @Override
            public boolean onJsConfirm(WebView view, String url, String message, JsResult result) {
                new AlertDialog.Builder(MainActivity.this)
                        .setTitle("تأكيد")
                        .setMessage(message)
                        .setPositiveButton("نعم", (d, w) -> result.confirm())
                        .setNegativeButton("إلغاء", (d, w) -> result.cancel())
                        .setOnCancelListener(d -> result.cancel())
                        .show();
                return true;
            }

            @Override
            public boolean onJsPrompt(WebView view, String url, String message, String defaultValue, JsPromptResult result) {
                final EditText input = new EditText(MainActivity.this);
                input.setText(defaultValue);
                new AlertDialog.Builder(MainActivity.this)
                        .setTitle("إدخال")
                        .setMessage(message)
                        .setView(input)
                        .setPositiveButton("موافق", (d, w) -> result.confirm(input.getText().toString()))
                        .setNegativeButton("إلغاء", (d, w) -> result.cancel())
                        .setOnCancelListener(d -> result.cancel())
                        .show();
                return true;
            }
        });

        root.addView(topBar);
        root.addView(updateBar);
        root.addView(statusText);
        root.addView(progressBar);
        root.addView(webView);
        setContentView(root);

        btnBack.setOnClickListener(v -> {
            if (webView.canGoBack()) webView.goBack();
        });
        btnRefresh.setOnClickListener(v -> openRouter());
        btnGo.setOnClickListener(v -> openRouter());
        btnQr.setOnClickListener(v -> showUpdateQrDialog());
        ipInput.setOnEditorActionListener((v, actionId, event) -> {
            openRouter();
            return true;
        });

        updateManager = new UpdateManager(this);
        btnUpdateNow.setOnClickListener(v -> handleUpdateButtonClick());

        setupProxyAndStart();
        checkUpdates(true);
    }

    private void handleUpdateButtonClick() {
        File ready = updateManager.getReadyApkFile();
        if (ready != null) {
            UpdateManager.installApk(this, ready);
            return;
        }
        if (updateManager.isDownloading()) {
            Toast.makeText(this, "جاري تحميل التحديث في الخلفية...", Toast.LENGTH_SHORT).show();
            return;
        }
        checkUpdates(true);
    }

    private void checkUpdates(boolean autoInstallWhenReady) {
        updateManager.checkAndDownloadInBackground(autoInstallWhenReady, new UpdateManager.Callback() {
            @Override
            public void onChecking() {
                if (updateManager.getReadyApkFile() == null) {
                    btnUpdateNow.setText("جاري الفحص...");
                }
            }

            @Override
            public void onUpToDate() {
                updateRedDot.setVisibility(View.GONE);
                setButtonColor(btnUpdateNow, "#1976D2");
                btnUpdateNow.setText("محدّث ✓");
            }

            @Override
            public void onUpdateAvailable(UpdateManager.UpdateInfo info) {
                updateRedDot.setVisibility(View.VISIBLE);
                setButtonColor(btnUpdateNow, "#D32F2F");
                btnUpdateNow.setText("تحديث الآن (v" + info.versionName + ")");
                versionLabel.setText("الحالي: v" + BuildConfig.VERSION_NAME + " ← متاح: v" + info.versionName);
            }

            @Override
            public void onDownloadProgress(UpdateManager.UpdateInfo info, int percent) {
                updateRedDot.setVisibility(View.VISIBLE);
                setButtonColor(btnUpdateNow, "#E65100");
                btnUpdateNow.setText("تحميل " + percent + "%...");
            }

            @Override
            public void onUpdateReady(UpdateManager.UpdateInfo info, File apkFile, boolean autoTrigger) {
                updateRedDot.setVisibility(View.VISIBLE);
                setButtonColor(btnUpdateNow, "#2E7D32");
                btnUpdateNow.setText("تثبيت الآن (v" + info.versionName + ")");
                Toast.makeText(MainActivity.this, "تم تحميل التحديث v" + info.versionName + " وجاهز للتثبيت!", Toast.LENGTH_SHORT).show();
                if (autoTrigger && !autoInstallTriggered) {
                    autoInstallTriggered = true;
                    UpdateManager.installApk(MainActivity.this, apkFile);
                }
            }

            @Override
            public void onError(String message) {
                if (updateManager.getLatestInfo() == null) {
                    setButtonColor(btnUpdateNow, "#1976D2");
                    btnUpdateNow.setText("فحص التحديثات");
                }
            }
        });
    }

    private void showUpdateQrDialog() {
        UpdateManager.UpdateInfo info = updateManager.getLatestInfo();
        String url = (info != null && info.downloadUrl != null && !info.downloadUrl.isEmpty())
                ? info.downloadUrl
                : UpdateManager.RELEASES_PAGE_URL;

        LinearLayout box = new LinearLayout(this);
        box.setOrientation(LinearLayout.VERTICAL);
        box.setGravity(Gravity.CENTER_HORIZONTAL);
        box.setPadding(dp(18), dp(14), dp(18), dp(10));

        TextView tvVer = new TextView(this);
        tvVer.setText("رقم الإصدار الحالي: v" + BuildConfig.VERSION_NAME + " (تحديث #" + BuildConfig.VERSION_CODE + ")");
        tvVer.setTextSize(TypedValue.COMPLEX_UNIT_SP, 14);
        tvVer.setTextColor(Color.parseColor("#0D47A1"));
        tvVer.setGravity(Gravity.CENTER);
        box.addView(tvVer);

        Bitmap qrBmp = createQrBitmap(url, dp(210));
        if (qrBmp != null) {
            ImageView iv = new ImageView(this);
            iv.setImageBitmap(qrBmp);
            LinearLayout.LayoutParams imgLp = new LinearLayout.LayoutParams(dp(210), dp(210));
            imgLp.setMargins(0, dp(12), 0, dp(12));
            iv.setLayoutParams(imgLp);
            box.addView(iv);
        }

        TextView tvLink = new TextView(this);
        tvLink.setText(url);
        tvLink.setTextSize(TypedValue.COMPLEX_UNIT_SP, 11);
        tvLink.setTextColor(Color.parseColor("#37474F"));
        tvLink.setGravity(Gravity.CENTER);
        tvLink.setTextIsSelectable(true);
        box.addView(tvLink);

        new AlertDialog.Builder(this)
                .setTitle("رابط وباركود التحديث (GitHub)")
                .setView(box)
                .setPositiveButton("نسخ الرابط", (d, w) -> {
                    ClipboardManager cm = (ClipboardManager) getSystemService(Context.CLIPBOARD_SERVICE);
                    if (cm != null) {
                        cm.setPrimaryClip(ClipData.newPlainText("RouterOpener Update URL", url));
                        Toast.makeText(this, "تم نسخ رابط التحديث!", Toast.LENGTH_SHORT).show();
                    }
                })
                .setNeutralButton("فتح GitHub", (d, w) -> {
                    startActivity(new Intent(Intent.ACTION_VIEW, Uri.parse(UpdateManager.RELEASES_PAGE_URL)));
                })
                .setNegativeButton("إغلاق", null)
                .show();
    }

    private Bitmap createQrBitmap(String text, int sizePx) {
        try {
            Map<EncodeHintType, Object> hints = new EnumMap<>(EncodeHintType.class);
            hints.put(EncodeHintType.MARGIN, 1);
            BitMatrix matrix = new MultiFormatWriter().encode(text, BarcodeFormat.QR_CODE, sizePx, sizePx, hints);
            Bitmap bmp = Bitmap.createBitmap(sizePx, sizePx, Bitmap.Config.RGB_565);
            for (int x = 0; x < sizePx; x++) {
                for (int y = 0; y < sizePx; y++) {
                    bmp.setPixel(x, y, matrix.get(x, y) ? Color.BLACK : Color.WHITE);
                }
            }
            return bmp;
        } catch (Exception e) {
            return null;
        }
    }

    private void setupProxyAndStart() {
        String detectedGateway = "192.168.1.1";
        proxy = new LegacyRouterProxy();
        try {
            ConnectivityManager cm = (ConnectivityManager) getSystemService(Context.CONNECTIVITY_SERVICE);
            if (cm != null) {
                for (Network net : cm.getAllNetworks()) {
                    NetworkCapabilities caps = cm.getNetworkCapabilities(net);
                    if (caps != null && caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI)) {
                        proxy.setNetworkSocketFactory(net.getSocketFactory());
                        LinkProperties lp = cm.getLinkProperties(net);
                        if (lp != null) {
                            for (RouteInfo route : lp.getRoutes()) {
                                InetAddress gw = route.getGateway();
                                if (route.isDefaultRoute() && gw instanceof Inet4Address && !gw.isAnyLocalAddress()) {
                                    detectedGateway = gw.getHostAddress();
                                    break;
                                }
                            }
                        }
                        break;
                    }
                }
            }
        } catch (Exception ignored) {
        }

        ipInput.setText(detectedGateway);
        try {
            proxyPort = proxy.start();
            openRouter();
        } catch (Exception e) {
            Toast.makeText(this, "خطأ في تشغيل الاتصال: " + e.getMessage(), Toast.LENGTH_LONG).show();
        }
    }

    private void openRouter() {
        hideKeyboard();
        if (proxy == null || proxyPort == 0) return;
        String ip = ipInput.getText().toString().trim();
        if (ip.isEmpty()) ip = "192.168.1.1";
        ipInput.setText(ip);
        proxy.setTargetHost(ip);
        statusText.setText("جاري فتح الراوتر " + proxy.getTargetHost() + " ...");
        progressBar.setVisibility(View.VISIBLE);
        webView.loadUrl("http://127.0.0.1:" + proxyPort + "/");
    }

    private void hideKeyboard() {
        InputMethodManager imm = (InputMethodManager) getSystemService(Context.INPUT_METHOD_SERVICE);
        if (imm != null && getCurrentFocus() != null) {
            imm.hideSoftInputFromWindow(getCurrentFocus().getWindowToken(), 0);
        }
    }

    private void setButtonColor(Button b, String hexColor) {
        GradientDrawable gd = new GradientDrawable();
        gd.setColor(Color.parseColor(hexColor));
        gd.setCornerRadius(dp(8));
        b.setBackground(gd);
    }

    private Button makeBarButton(String text, String bgColor) {
        Button b = new Button(this);
        b.setText(text);
        b.setTextColor(Color.WHITE);
        b.setTextSize(TypedValue.COMPLEX_UNIT_SP, 13);
        b.setAllCaps(false);
        setButtonColor(b, bgColor);
        b.setPadding(dp(10), dp(6), dp(10), dp(6));
        b.setMinWidth(0);
        b.setMinimumWidth(0);
        b.setMinHeight(0);
        b.setMinimumHeight(0);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(LinearLayout.LayoutParams.WRAP_CONTENT, LinearLayout.LayoutParams.WRAP_CONTENT);
        lp.setMargins(dp(3), 0, dp(3), 0);
        b.setLayoutParams(lp);
        return b;
    }

    private int dp(int val) {
        return Math.round(TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, val, getResources().getDisplayMetrics()));
    }

    @Override
    public void onBackPressed() {
        if (webView != null && webView.canGoBack()) {
            webView.goBack();
        } else {
            super.onBackPressed();
        }
    }

    @Override
    protected void onDestroy() {
        super.onDestroy();
        if (proxy != null) {
            proxy.stop();
        }
    }
}
