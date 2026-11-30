package com.aboomar.routeropener;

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
import java.net.InetAddress;
import java.net.InetSocketAddress;
import java.net.ServerSocket;
import java.net.Socket;
import java.nio.charset.StandardCharsets;
import java.security.SecureRandom;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

public class LegacyRouterProxy {

    private ServerSocket serverSocket;
    private volatile boolean running = false;
    private volatile String targetHost = "192.168.1.1";
    private volatile Boolean useHttpsCache = null;
    private volatile SocketFactory networkSocketFactory = null;
    private final ExecutorService executor = Executors.newCachedThreadPool(r -> {
        Thread t = new Thread(r, "RouterProxyWorker");
        t.setDaemon(true);
        return t;
    });
    private int localPort = 0;

    public synchronized int start() throws IOException {
        if (running && serverSocket != null && !serverSocket.isClosed()) {
            return localPort;
        }
        serverSocket = new ServerSocket(0, 50, InetAddress.getByName("127.0.0.1"));
        localPort = serverSocket.getLocalPort();
        running = true;

        Thread acceptThread = new Thread(() -> {
            while (running && serverSocket != null && !serverSocket.isClosed()) {
                try {
                    Socket client = serverSocket.accept();
                    executor.execute(() -> handleClient(client));
                } catch (IOException ignored) {
                    if (!running) break;
                }
            }
        }, "RouterProxyAccept");
        acceptThread.setDaemon(true);
        acceptThread.start();
        return localPort;
    }

    public synchronized void stop() {
        running = false;
        try {
            if (serverSocket != null) serverSocket.close();
        } catch (IOException ignored) {
        }
        executor.shutdownNow();
    }

    public void setTargetHost(String host) {
        if (host != null && !host.trim().isEmpty()) {
            String clean = host.trim()
                    .replace("https://", "")
                    .replace("http://", "");
            int slash = clean.indexOf('/');
            if (slash > 0) clean = clean.substring(0, slash);
            if (!clean.equals(this.targetHost)) {
                this.targetHost = clean;
                this.useHttpsCache = null;
            }
        }
    }

    public String getTargetHost() {
        return targetHost;
    }

    public int getLocalPort() {
        return localPort;
    }

    public void setNetworkSocketFactory(SocketFactory factory) {
        this.networkSocketFactory = factory;
    }

    private Socket createConnectedSocket(String host, int port, int timeoutMs) throws IOException {
        SocketFactory sf = this.networkSocketFactory;
        Socket s = (sf != null) ? sf.createSocket() : new Socket();
        s.connect(new InetSocketAddress(host, port), timeoutMs);
        return s;
    }

    private void handleClient(Socket client) {
        try {
            client.setSoTimeout(20000);
            InputStream in = client.getInputStream();
            OutputStream out = client.getOutputStream();

            String requestLine = readLine(in);
            if (requestLine == null || requestLine.isEmpty()) {
                client.close();
                return;
            }

            String[] parts = requestLine.split(" ");
            if (parts.length < 2) {
                client.close();
                return;
            }
            String method = parts[0];
            String path = parts[1];
            if (path.startsWith("http://") || path.startsWith("https://")) {
                int idx = path.indexOf('/', path.indexOf("://") + 3);
                path = idx >= 0 ? path.substring(idx) : "/";
            }

            List<String[]> reqHeaders = new ArrayList<>();
            int contentLength = 0;
            String line;
            while ((line = readLine(in)) != null && !line.isEmpty()) {
                int colon = line.indexOf(':');
                if (colon > 0) {
                    String name = line.substring(0, colon).trim();
                    String val = line.substring(colon + 1).trim();
                    if (name.equalsIgnoreCase("Content-Length")) {
                        try {
                            contentLength = Integer.parseInt(val);
                        } catch (NumberFormatException ignored) {
                        }
                    }
                    reqHeaders.add(new String[]{name, val});
                }
            }

            byte[] reqBody = null;
            if (contentLength > 0) {
                reqBody = readExact(in, contentLength);
            }

            String host = this.targetHost;
            boolean useHttps;
            if (useHttpsCache != null) {
                useHttps = useHttpsCache;
            } else {
                useHttps = detectShouldUseHttps(host);
                useHttpsCache = useHttps;
            }

            UpstreamResponse resp;
            try {
                resp = forwardRequest(host, useHttps, method, path, reqHeaders, reqBody);
            } catch (IOException firstErr) {
                // Retry once toggling HTTP/HTTPS in case router switched or port was wrong
                useHttps = !useHttps;
                useHttpsCache = useHttps;
                resp = forwardRequest(host, useHttps, method, path, reqHeaders, reqBody);
            }

            // Follow internal HTTP->HTTPS redirect cleanly on first hit
            if (!useHttps && (resp.statusCode == 301 || resp.statusCode == 302 || resp.statusCode == 307 || resp.statusCode == 308)) {
                for (String[] h : resp.headers) {
                    if (h[0].equalsIgnoreCase("Location") && h[1].toLowerCase(Locale.US).startsWith("https://")) {
                        useHttpsCache = true;
                        resp = forwardRequest(host, true, method, path, reqHeaders, reqBody);
                        break;
                    }
                }
            }

            byte[] respBody = resp.body;
            String contentType = "";
            for (String[] h : resp.headers) {
                if (h[0].equalsIgnoreCase("Content-Type")) {
                    contentType = h[1].toLowerCase(Locale.US);
                    break;
                }
            }
            if (contentType.contains("text/html") || contentType.contains("javascript") || contentType.contains("text/css")) {
                String text = new String(respBody, StandardCharsets.ISO_8859_1);
                String localBase = "http://127.0.0.1:" + localPort;
                text = text.replace("https://" + host, localBase);
                text = text.replace("http://" + host, localBase);
                respBody = text.getBytes(StandardCharsets.ISO_8859_1);
            }

            StringBuilder outHeaders = new StringBuilder();
            outHeaders.append("HTTP/1.1 ").append(resp.statusCode).append(" ").append(resp.reasonPhrase).append("\r\n");
            for (String[] h : resp.headers) {
                String k = h[0];
                String v = h[1];
                if (k.equalsIgnoreCase("Transfer-Encoding")
                        || k.equalsIgnoreCase("Content-Length")
                        || k.equalsIgnoreCase("Connection")) {
                    continue;
                }
                if (k.equalsIgnoreCase("Location")) {
                    String localBase = "http://127.0.0.1:" + localPort;
                    v = v.replace("https://" + host, localBase);
                    v = v.replace("http://" + host, localBase);
                } else if (k.equalsIgnoreCase("Set-Cookie")) {
                    v = v.replaceAll("(?i);\\s*Secure\\b", "");
                    v = v.replaceAll("(?i);\\s*SameSite=[^;]+", "");
                }
                outHeaders.append(k).append(": ").append(v).append("\r\n");
            }
            outHeaders.append("Content-Length: ").append(respBody.length).append("\r\n");
            outHeaders.append("Connection: close\r\n\r\n");

            out.write(outHeaders.toString().getBytes(StandardCharsets.ISO_8859_1));
            if (!method.equalsIgnoreCase("HEAD") && respBody.length > 0) {
                out.write(respBody);
            }
            out.flush();
        } catch (Exception e) {
            try {
                String msg = "تعذر الاتصال بالراوتر (" + targetHost + "):\n" + e.getMessage()
                        + "\n\nتأكد إن الموبايل متصل بواي فاي الراوتر، وأن عنوان الراوتر صحيح.";
                byte[] bytes = msg.getBytes(StandardCharsets.UTF_8);
                String hdr = "HTTP/1.1 502 Bad Gateway\r\n"
                        + "Content-Type: text/plain; charset=utf-8\r\n"
                        + "Content-Length: " + bytes.length + "\r\n"
                        + "Connection: close\r\n\r\n";
                OutputStream out = client.getOutputStream();
                out.write(hdr.getBytes(StandardCharsets.ISO_8859_1));
                out.write(bytes);
                out.flush();
            } catch (IOException ignored) {
            }
        } finally {
            try {
                client.close();
            } catch (IOException ignored) {
            }
        }
    }

    private boolean detectShouldUseHttps(String host) {
        try (Socket s = createConnectedSocket(host, 80, 2500)) {
            s.setSoTimeout(3000);
            OutputStream os = s.getOutputStream();
            String req = "GET / HTTP/1.1\r\nHost: " + host + "\r\nConnection: close\r\n\r\n";
            os.write(req.getBytes(StandardCharsets.ISO_8859_1));
            os.flush();
            InputStream is = s.getInputStream();
            String status = readLine(is);
            if (status != null && (status.contains(" 301 ") || status.contains(" 302 ") || status.contains(" 307 "))) {
                String l;
                while ((l = readLine(is)) != null && !l.isEmpty()) {
                    if (l.toLowerCase(Locale.US).startsWith("location:") && l.toLowerCase(Locale.US).contains("https://")) {
                        return true;
                    }
                }
            }
            return false;
        } catch (IOException e) {
            return true;
        }
    }

    private UpstreamResponse forwardRequest(
            String host,
            boolean useHttps,
            String method,
            String path,
            List<String[]> reqHeaders,
            byte[] reqBody
    ) throws IOException {
        Socket rawSocket = createConnectedSocket(host, useHttps ? 443 : 80, 6000);
        TlsClientProtocol tlsProtocol = null;
        try {
            rawSocket.setSoTimeout(15000);

            InputStream in;
            OutputStream out;

            if (useHttps) {
                tlsProtocol = new TlsClientProtocol(rawSocket.getInputStream(), rawSocket.getOutputStream());
                BcTlsCrypto crypto = new BcTlsCrypto(new SecureRandom());
                DefaultTlsClient tlsClient = new DefaultTlsClient(crypto) {
                    @Override
                    protected ProtocolVersion[] getSupportedVersions() {
                        return new ProtocolVersion[]{
                                ProtocolVersion.TLSv12,
                                ProtocolVersion.TLSv11,
                                ProtocolVersion.TLSv10
                        };
                    }

                    @Override
                    protected int[] getSupportedCipherSuites() {
                        return new int[]{
                                CipherSuite.TLS_ECDHE_RSA_WITH_AES_256_GCM_SHA384,
                                CipherSuite.TLS_ECDHE_RSA_WITH_AES_128_GCM_SHA256,
                                CipherSuite.TLS_ECDHE_RSA_WITH_AES_256_CBC_SHA384,
                                CipherSuite.TLS_ECDHE_RSA_WITH_AES_128_CBC_SHA256,
                                CipherSuite.TLS_ECDHE_RSA_WITH_AES_256_CBC_SHA,
                                CipherSuite.TLS_ECDHE_RSA_WITH_AES_128_CBC_SHA,
                                CipherSuite.TLS_RSA_WITH_AES_256_GCM_SHA384,
                                CipherSuite.TLS_RSA_WITH_AES_128_GCM_SHA256,
                                CipherSuite.TLS_RSA_WITH_AES_256_CBC_SHA256,
                                CipherSuite.TLS_RSA_WITH_AES_128_CBC_SHA256,
                                CipherSuite.TLS_RSA_WITH_AES_256_CBC_SHA,
                                CipherSuite.TLS_RSA_WITH_AES_128_CBC_SHA,
                                CipherSuite.TLS_RSA_WITH_3DES_EDE_CBC_SHA
                        };
                    }

                    @Override
                    public void notifySecureRenegotiation(boolean secureRenegotiation) {
                        // Allow legacy ZTE routers that do not send RFC 5746 renegotiation_info
                    }

                    @Override
                    public TlsAuthentication getAuthentication() {
                        return new TlsAuthentication() {
                            @Override
                            public void notifyServerCertificate(TlsServerCertificate serverCertificate) {
                                // Trust local router certificate
                            }

                            @Override
                            public TlsCredentials getClientCredentials(CertificateRequest certificateRequest) {
                                return null;
                            }
                        };
                    }
                };
                tlsProtocol.connect(tlsClient);
                in = tlsProtocol.getInputStream();
                out = tlsProtocol.getOutputStream();
            } else {
                in = rawSocket.getInputStream();
                out = rawSocket.getOutputStream();
            }

            String scheme = useHttps ? "https://" : "http://";
            String localBase = "http://127.0.0.1:" + localPort;
            StringBuilder sb = new StringBuilder();
            sb.append(method).append(" ").append(path).append(" HTTP/1.1\r\n");
            sb.append("Host: ").append(host).append("\r\n");
            for (String[] h : reqHeaders) {
                String k = h[0];
                String v = h[1];
                if (k.equalsIgnoreCase("Host")
                        || k.equalsIgnoreCase("Accept-Encoding")
                        || k.equalsIgnoreCase("Connection")
                        || k.equalsIgnoreCase("Keep-Alive")
                        || k.equalsIgnoreCase("Proxy-Connection")) {
                    continue;
                }
                if (k.equalsIgnoreCase("Referer")) {
                    v = v.replace(localBase, scheme + host);
                } else if (k.equalsIgnoreCase("Origin")) {
                    v = scheme + host;
                }
                sb.append(k).append(": ").append(v).append("\r\n");
            }
            sb.append("Connection: close\r\n\r\n");

            out.write(sb.toString().getBytes(StandardCharsets.ISO_8859_1));
            if (reqBody != null && reqBody.length > 0) {
                out.write(reqBody);
            }
            out.flush();

            String statusLine = readLine(in);
            if (statusLine == null) {
                throw new IOException("Empty response from router");
            }

            int statusCode = 200;
            String reasonPhrase = "OK";
            int sp1 = statusLine.indexOf(' ');
            if (sp1 > 0) {
                int sp2 = statusLine.indexOf(' ', sp1 + 1);
                if (sp2 > 0) {
                    statusCode = Integer.parseInt(statusLine.substring(sp1 + 1, sp2).trim());
                    reasonPhrase = statusLine.substring(sp2 + 1).trim();
                } else {
                    statusCode = Integer.parseInt(statusLine.substring(sp1 + 1).trim());
                    reasonPhrase = "";
                }
            }

            List<String[]> respHeaders = new ArrayList<>();
            int respContentLength = -1;
            boolean isChunked = false;
            String hline;
            while ((hline = readLine(in)) != null && !hline.isEmpty()) {
                int colon = hline.indexOf(':');
                if (colon > 0) {
                    String name = hline.substring(0, colon).trim();
                    String val = hline.substring(colon + 1).trim();
                    if (name.equalsIgnoreCase("Content-Length")) {
                        try {
                            respContentLength = Integer.parseInt(val);
                        } catch (NumberFormatException ignored) {
                        }
                    } else if (name.equalsIgnoreCase("Transfer-Encoding") && val.toLowerCase(Locale.US).contains("chunked")) {
                        isChunked = true;
                    }
                    respHeaders.add(new String[]{name, val});
                }
            }

            byte[] respBody;
            if (method.equalsIgnoreCase("HEAD") || statusCode == 204 || statusCode == 304) {
                respBody = new byte[0];
            } else if (isChunked) {
                respBody = readChunked(in);
            } else if (respContentLength >= 0) {
                respBody = readExact(in, respContentLength);
            } else {
                respBody = readAll(in);
            }

            return new UpstreamResponse(statusCode, reasonPhrase, respHeaders, respBody);
        } finally {
            if (tlsProtocol != null) {
                try {
                    tlsProtocol.close();
                } catch (Exception ignored) {
                }
            }
            try {
                rawSocket.close();
            } catch (IOException ignored) {
            }
        }
    }

    private static String readLine(InputStream in) throws IOException {
        ByteArrayOutputStream baos = new ByteArrayOutputStream();
        int b;
        boolean any = false;
        while ((b = in.read()) != -1) {
            any = true;
            if (b == '\n') break;
            if (b != '\r') baos.write(b);
        }
        if (!any) return null;
        return new String(baos.toByteArray(), StandardCharsets.ISO_8859_1);
    }

    private static byte[] readExact(InputStream in, int length) throws IOException {
        byte[] buf = new byte[length];
        int offset = 0;
        while (offset < length) {
            int n = in.read(buf, offset, length - offset);
            if (n == -1) break;
            offset += n;
        }
        if (offset == length) return buf;
        byte[] trimmed = new byte[offset];
        System.arraycopy(buf, 0, trimmed, 0, offset);
        return trimmed;
    }

    private static byte[] readAll(InputStream in) throws IOException {
        ByteArrayOutputStream baos = new ByteArrayOutputStream();
        byte[] buf = new byte[4096];
        int n;
        while ((n = in.read(buf)) != -1) {
            baos.write(buf, 0, n);
        }
        return baos.toByteArray();
    }

    private static byte[] readChunked(InputStream in) throws IOException {
        ByteArrayOutputStream baos = new ByteArrayOutputStream();
        while (true) {
            String sizeLine = readLine(in);
            if (sizeLine == null) break;
            int semi = sizeLine.indexOf(';');
            if (semi >= 0) sizeLine = sizeLine.substring(0, semi);
            sizeLine = sizeLine.trim();
            if (sizeLine.isEmpty()) continue;
            int chunkSize = Integer.parseInt(sizeLine, 16);
            if (chunkSize == 0) {
                while (true) {
                    String trailer = readLine(in);
                    if (trailer == null || trailer.isEmpty()) break;
                }
                break;
            }
            byte[] chunk = readExact(in, chunkSize);
            baos.write(chunk);
            readLine(in); // trailing CRLF
        }
        return baos.toByteArray();
    }

    private static class UpstreamResponse {
        final int statusCode;
        final String reasonPhrase;
        final List<String[]> headers;
        final byte[] body;

        UpstreamResponse(int statusCode, String reasonPhrase, List<String[]> headers, byte[] body) {
            this.statusCode = statusCode;
            this.reasonPhrase = reasonPhrase;
            this.headers = headers;
            this.body = body;
        }
    }
}
