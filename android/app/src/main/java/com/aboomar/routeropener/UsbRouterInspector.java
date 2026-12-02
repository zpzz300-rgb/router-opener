package com.aboomar.routeropener;

import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.hardware.usb.UsbConstants;
import android.hardware.usb.UsbDevice;
import android.hardware.usb.UsbDeviceConnection;
import android.hardware.usb.UsbEndpoint;
import android.hardware.usb.UsbInterface;
import android.hardware.usb.UsbManager;
import android.os.Build;

import org.bouncycastle.tls.CertificateRequest;
import org.bouncycastle.tls.CipherSuite;
import org.bouncycastle.tls.DefaultTlsClient;
import org.bouncycastle.tls.ProtocolVersion;
import org.bouncycastle.tls.TlsAuthentication;
import org.bouncycastle.tls.TlsClientProtocol;
import org.bouncycastle.tls.TlsCredentials;
import org.bouncycastle.tls.TlsServerCertificate;
import org.bouncycastle.tls.crypto.impl.bc.BcTlsCrypto;

import javax.net.SocketFactory;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.InetSocketAddress;
import java.net.Socket;
import java.nio.charset.StandardCharsets;
import java.security.SecureRandom;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

public class UsbRouterInspector {

    public static final String ACTION_USB_PERMISSION = "com.aboomar.routeropener.USB_PERMISSION";

    public static List<Map<String, Object>> listUsbDevices(Context context) {
        List<Map<String, Object>> out = new ArrayList<>();
        UsbManager um = (UsbManager) context.getSystemService(Context.USB_SERVICE);
        if (um == null) return out;

        for (UsbDevice dev : um.getDeviceList().values()) {
            Map<String, Object> m = new HashMap<>();
            int vid = dev.getVendorId();
            int pid = dev.getProductId();
            m.put("deviceName", dev.getDeviceName());
            m.put("vendorId", String.format("0x%04X", vid));
            m.put("productId", String.format("0x%04X", pid));
            m.put("manufacturer", safeStr(dev.getManufacturerName()));
            m.put("product", safeStr(dev.getProductName()));
            m.put("hasPermission", um.hasPermission(dev));
            m.put("vendorGuess", guessUsbVendor(vid));

            boolean hasSerial = false;
            boolean hasEthernet = false;
            for (int i = 0; i < dev.getInterfaceCount(); i++) {
                UsbInterface iface = dev.getInterface(i);
                int cls = iface.getInterfaceClass();
                if (cls == UsbConstants.USB_CLASS_COMM || cls == UsbConstants.USB_CLASS_CDC_DATA || cls == UsbConstants.USB_CLASS_VENDOR_SPEC) {
                    hasSerial = true;
                }
                if (cls == 0xE0 || cls == UsbConstants.USB_CLASS_COMM) {
                    hasEthernet = true;
                }
            }
            m.put("hasSerial", hasSerial);
            m.put("hasEthernet", hasEthernet);
            out.add(m);
        }
        return out;
    }

    public static boolean requestUsbPermission(Context context, String deviceName) {
        UsbManager um = (UsbManager) context.getSystemService(Context.USB_SERVICE);
        if (um == null) return false;
        UsbDevice target = um.getDeviceList().get(deviceName);
        if (target == null) return false;
        if (um.hasPermission(target)) return true;
        int flags = Build.VERSION.SDK_INT >= Build.VERSION_CODES.S ? PendingIntent.FLAG_MUTABLE : 0;
        PendingIntent pi = PendingIntent.getBroadcast(context, 0, new Intent(ACTION_USB_PERMISSION), flags);
        um.requestPermission(target, pi);
        return false;
    }

    public static String sendAtCommand(Context context, String deviceName, String atCommand) {
        UsbManager um = (UsbManager) context.getSystemService(Context.USB_SERVICE);
        if (um == null) return "USB غير متاح على الجهاز";
        UsbDevice target = um.getDeviceList().get(deviceName);
        if (target == null) return "الجهاز غير موصول حالياً";
        if (!um.hasPermission(target)) {
            requestUsbPermission(context, deviceName);
            return "تم طلب صلاحية USB — اضغط موافق ثم أعد المحاولة";
        }

        UsbDeviceConnection conn = um.openDevice(target);
        if (conn == null) return "تعذر فتح اتصال USB بالجهاز";

        try {
            for (int i = 0; i < target.getInterfaceCount(); i++) {
                UsbInterface iface = target.getInterface(i);
                UsbEndpoint epIn = null;
                UsbEndpoint epOut = null;
                for (int e = 0; e < iface.getEndpointCount(); e++) {
                    UsbEndpoint ep = iface.getEndpoint(e);
                    if (ep.getType() == UsbConstants.USB_ENDPOINT_XFER_BULK) {
                        if (ep.getDirection() == UsbConstants.USB_DIR_IN) epIn = ep;
                        else epOut = ep;
                    }
                }
                if (epIn != null && epOut != null) {
                    if (conn.claimInterface(iface, true)) {
                        try {
                            String cmd = atCommand.trim() + "\r\n";
                            byte[] outBytes = cmd.getBytes(StandardCharsets.US_ASCII);
                            int sent = conn.bulkTransfer(epOut, outBytes, outBytes.length, 2000);
                            if (sent > 0) {
                                byte[] buf = new byte[1024];
                                int read = conn.bulkTransfer(epIn, buf, buf.length, 2500);
                                if (read > 0) {
                                    return new String(buf, 0, read, StandardCharsets.UTF_8).trim();
                                }
                            }
                        } finally {
                            conn.releaseInterface(iface);
                        }
                    }
                }
            }
            return "الجهاز يعمل بوضع شبكة RNDIS/Ethernet (بدون منفذ AT مباشر) — افتح لوحة الراوتر على 192.168.8.1 أو 192.168.1.1";
        } finally {
            conn.close();
        }
    }

    public static Map<String, Object> inspectRouterDeep(String host, SocketFactory sf) {
        Map<String, Object> info = new HashMap<>();
        info.put("host", host);
        info.put("reachable", false);
        info.put("protocol", "");
        info.put("server", "");
        info.put("title", "");
        info.put("brand", "غير محدد");
        info.put("model", "");
        info.put("hardwareVersion", "");
        info.put("softwareVersion", "");
        info.put("webUiVersion", "");
        info.put("imei", "");
        info.put("mac", "");
        info.put("operator", "");
        info.put("simStatus", "");
        info.put("simLockStatus", "");
        info.put("signalInfo", "");
        info.put("updateStatus", "");

        String rootBody = "";
        boolean useHttps = false;

        HttpSimpleResp r80 = simpleRequest(host, false, "GET", "/", sf);
        if (r80 != null && r80.status > 0) {
            if (r80.status >= 300 && r80.status < 400 && r80.location.toLowerCase(Locale.US).startsWith("https://")) {
                useHttps = true;
            } else {
                info.put("reachable", true);
                info.put("protocol", "HTTP (80)");
                info.put("server", r80.server);
                rootBody = r80.body;
            }
        } else {
            useHttps = true;
        }

        if (useHttps) {
            HttpSimpleResp r443 = simpleRequest(host, true, "GET", "/", sf);
            if (r443 != null && r443.status > 0) {
                info.put("reachable", true);
                info.put("protocol", "HTTPS (TLS 1.0/1.1/1.2)");
                info.put("server", r443.server);
                rootBody = r443.body;
            }
        }

        if (Boolean.TRUE.equals(info.get("reachable"))) {
            String title = extractTagRegex(rootBody, "<title>(.*?)</title>");
            info.put("title", title);
            String combined = (String.valueOf(info.get("server")) + " " + title + " " + rootBody).toLowerCase(Locale.US);
            if (combined.contains("zte") || combined.contains("zxhn")) {
                info.put("brand", "ZTE / WE / TE Data");
                if (title.contains("ZXHN")) info.put("model", title);
            } else if (combined.contains("huawei") || combined.contains("hilink") || combined.contains("cpe")) {
                info.put("brand", "Huawei (4G/5G/Router)");
            } else if (combined.contains("tp-link")) {
                info.put("brand", "TP-Link");
            } else if (combined.contains("tenda")) {
                info.put("brand", "Tenda");
            } else if (combined.contains("d-link")) {
                info.put("brand", "D-Link");
            }

            // Probe Huawei HiLink XML endpoints (widely used in STC/Mobily/Zain 4G/5G Huawei routers)
            HttpSimpleResp hwInfo = simpleRequest(host, useHttps, "GET", "/api/device/information", sf);
            if (hwInfo != null && hwInfo.status == 200 && hwInfo.body.contains("<DeviceName>")) {
                info.put("brand", "Huawei HiLink 4G/5G");
                info.put("model", extractXml(hwInfo.body, "DeviceName"));
                info.put("hardwareVersion", extractXml(hwInfo.body, "HardwareVersion"));
                info.put("softwareVersion", extractXml(hwInfo.body, "SoftwareVersion"));
                info.put("webUiVersion", extractXml(hwInfo.body, "WebUIVersion"));
                info.put("imei", extractXml(hwInfo.body, "Imei"));
                info.put("mac", extractXml(hwInfo.body, "MacAddress1"));
            }

            HttpSimpleResp hwStatus = simpleRequest(host, useHttps, "GET", "/api/monitoring/status", sf);
            if (hwStatus != null && hwStatus.status == 200 && hwStatus.body.contains("<SimStatus>")) {
                String simSt = extractXml(hwStatus.body, "SimStatus");
                String simLock = extractXml(hwStatus.body, "simlockStatus");
                info.put("simStatus", mapSimStatus(simSt));
                info.put("simLockStatus", "1".equals(simLock) ? "مشفر (SIM Locked)" : ("0".equals(simLock) ? "مفتوح (Unlocked)" : simLock));
            }

            HttpSimpleResp hwPlmn = simpleRequest(host, useHttps, "GET", "/api/net/current-plmn", sf);
            if (hwPlmn != null && hwPlmn.status == 200 && hwPlmn.body.contains("<FullName>")) {
                String op = extractXml(hwPlmn.body, "FullName");
                String num = extractXml(hwPlmn.body, "Numeric");
                info.put("operator", op + (num.isEmpty() ? "" : " (" + num + ")"));
            }

            HttpSimpleResp hwSig = simpleRequest(host, useHttps, "GET", "/api/device/signal", sf);
            if (hwSig != null && hwSig.status == 200 && (hwSig.body.contains("<rsrp>") || hwSig.body.contains("<rssi>"))) {
                String rsrp = extractXml(hwSig.body, "rsrp");
                String sinr = extractXml(hwSig.body, "sinr");
                String rssi = extractXml(hwSig.body, "rssi");
                info.put("signalInfo", "RSRP: " + rsrp + " | SINR: " + sinr + " | RSSI: " + rssi);
            }

            HttpSimpleResp hwUpd = simpleRequest(host, useHttps, "GET", "/api/online-update/status", sf);
            if (hwUpd != null && hwUpd.status == 200 && hwUpd.body.contains("<CurrentComponentStatus>")) {
                String st = extractXml(hwUpd.body, "CurrentComponentStatus");
                info.put("updateStatus", "10".equals(st) ? "محدث (لا يوجد تحديث)" : ("تحديث متاح أو جاري (كود " + st + ")"));
            }
        }
        return info;
    }

    private static String mapSimStatus(String code) {
        if ("1".equals(code)) return "الشريحة مقروءة وجاهزة";
        if ("0".equals(code)) return "لا توجد شريحة";
        if ("255".equals(code)) return "خطأ أو مقفولة برقم PIN";
        return code;
    }

    private static String guessUsbVendor(int vid) {
        switch (vid) {
            case 0x12D1: return "Huawei (راوتر/مودم هواوي)";
            case 0x19D2: return "ZTE (راوتر/مودم زاد تي إي)";
            case 0x2357: return "TP-Link";
            case 0x0BDA: return "Realtek USB Ethernet";
            case 0x0B95: return "ASIX USB Ethernet";
            case 0x05C6: return "Qualcomm 4G/5G Modem";
            case 0x0E8D: return "MediaTek 4G/5G";
            default: return "جهاز USB (" + String.format("0x%04X", vid) + ")";
        }
    }

    private static String safeStr(String s) {
        return s == null ? "" : s.trim();
    }

    private static String extractXml(String xml, String tag) {
        return extractTagRegex(xml, "<" + tag + ">(.*?)</" + tag + ">");
    }

    private static String extractTagRegex(String text, String pattern) {
        if (text == null) return "";
        Matcher m = Pattern.compile(pattern, Pattern.CASE_INSENSITIVE | Pattern.DOTALL).matcher(text);
        return m.find() ? m.group(1).trim() : "";
    }

    private static class HttpSimpleResp {
        int status;
        String server = "";
        String location = "";
        String body = "";
    }

    private static HttpSimpleResp simpleRequest(String host, boolean useHttps, String method, String path, SocketFactory sf) {
        Socket raw = null;
        TlsClientProtocol tls = null;
        try {
            raw = (sf != null) ? sf.createSocket() : new Socket();
            raw.connect(new InetSocketAddress(host, useHttps ? 443 : 80), 3000);
            raw.setSoTimeout(4000);

            InputStream in;
            OutputStream out;
            if (useHttps) {
                tls = new TlsClientProtocol(raw.getInputStream(), raw.getOutputStream());
                DefaultTlsClient client = new DefaultTlsClient(new BcTlsCrypto(new SecureRandom())) {
                    @Override
                    protected ProtocolVersion[] getSupportedVersions() {
                        return new ProtocolVersion[]{ProtocolVersion.TLSv12, ProtocolVersion.TLSv11, ProtocolVersion.TLSv10};
                    }
                    @Override
                    protected int[] getSupportedCipherSuites() {
                        return new int[]{
                                CipherSuite.TLS_ECDHE_RSA_WITH_AES_256_GCM_SHA384,
                                CipherSuite.TLS_ECDHE_RSA_WITH_AES_128_GCM_SHA256,
                                CipherSuite.TLS_ECDHE_RSA_WITH_AES_256_CBC_SHA,
                                CipherSuite.TLS_ECDHE_RSA_WITH_AES_128_CBC_SHA,
                                CipherSuite.TLS_RSA_WITH_AES_256_CBC_SHA,
                                CipherSuite.TLS_RSA_WITH_AES_128_CBC_SHA,
                                CipherSuite.TLS_RSA_WITH_3DES_EDE_CBC_SHA
                        };
                    }
                    @Override
                    public void notifySecureRenegotiation(boolean secureRenegotiation) {}
                    @Override
                    public TlsAuthentication getAuthentication() {
                        return new TlsAuthentication() {
                            @Override public void notifyServerCertificate(TlsServerCertificate c) {}
                            @Override public TlsCredentials getClientCredentials(CertificateRequest r) { return null; }
                        };
                    }
                };
                tls.connect(client);
                in = tls.getInputStream();
                out = tls.getOutputStream();
            } else {
                in = raw.getInputStream();
                out = raw.getOutputStream();
            }

            String req = method + " " + path + " HTTP/1.1\r\nHost: " + host + "\r\nConnection: close\r\n\r\n";
            out.write(req.getBytes(StandardCharsets.ISO_8859_1));
            out.flush();

            ByteArrayOutputStream baos = new ByteArrayOutputStream();
            byte[] buf = new byte[4096];
            int n;
            while ((n = in.read(buf)) != -1 && baos.size() < 65536) {
                baos.write(buf, 0, n);
            }
            String full = new String(baos.toByteArray(), StandardCharsets.UTF_8);
            int hdrEnd = full.indexOf("\r\n\r\n");
            if (hdrEnd < 0) return null;
            String hdrPart = full.substring(0, hdrEnd);
            String bodyPart = full.substring(hdrEnd + 4);

            HttpSimpleResp r = new HttpSimpleResp();
            String[] lines = hdrPart.split("\r\n");
            if (lines.length > 0 && lines[0].contains(" ")) {
                String[] p = lines[0].split(" ");
                if (p.length >= 2) {
                    try { r.status = Integer.parseInt(p[1].trim()); } catch (Exception ignored) {}
                }
            }
            for (int i = 1; i < lines.length; i++) {
                String low = lines[i].toLowerCase(Locale.US);
                if (low.startsWith("server:")) r.server = lines[i].substring(7).trim();
                if (low.startsWith("location:")) r.location = lines[i].substring(9).trim();
            }
            r.body = bodyPart;
            return r;
        } catch (Exception e) {
            return null;
        } finally {
            if (tls != null) try { tls.close(); } catch (Exception ignored) {}
            if (raw != null) try { raw.close(); } catch (IOException ignored) {}
        }
    }
}
