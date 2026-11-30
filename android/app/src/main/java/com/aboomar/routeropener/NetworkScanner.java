package com.aboomar.routeropener;

import javax.net.SocketFactory;
import java.io.BufferedReader;
import java.io.FileReader;
import java.io.InputStreamReader;
import java.net.InetAddress;
import java.net.InetSocketAddress;
import java.net.Socket;
import java.util.ArrayList;
import java.util.Collections;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.TimeUnit;

public class NetworkScanner {

    public static List<Map<String, Object>> scanSubnet(String gatewayIp, String selfIp, SocketFactory wifiSocketFactory) {
        String prefix = "192.168.1.";
        if (gatewayIp != null && gatewayIp.contains(".")) {
            int lastDot = gatewayIp.lastIndexOf('.');
            if (lastDot > 0) {
                prefix = gatewayIp.substring(0, lastDot + 1);
            }
        }

        final Map<String, String> arpMap = readArpAndNeigh();
        final List<Map<String, Object>> results = Collections.synchronizedList(new ArrayList<>());
        ExecutorService pool = Executors.newFixedThreadPool(48);
        CountDownLatch latch = new CountDownLatch(254);

        final String finalPrefix = prefix;
        final int[] probePorts = {80, 443, 445, 53, 62078, 8008, 5555};

        for (int i = 1; i <= 254; i++) {
            final String ip = finalPrefix + i;
            pool.execute(() -> {
                try {
                    long start = System.currentTimeMillis();
                    boolean alive = false;
                    boolean isSelf = ip.equals(selfIp);
                    boolean isGateway = ip.equals(gatewayIp);

                    if (isSelf || isGateway) {
                        alive = true;
                    } else {
                        try {
                            InetAddress addr = InetAddress.getByName(ip);
                            if (addr.isReachable(280)) {
                                alive = true;
                            }
                        } catch (Exception ignored) {
                        }
                        if (!alive) {
                            for (int p : probePorts) {
                                try (Socket s = (wifiSocketFactory != null) ? wifiSocketFactory.createSocket() : new Socket()) {
                                    s.connect(new InetSocketAddress(ip, p), 140);
                                    alive = true;
                                    break;
                                } catch (Exception ignored) {
                                }
                            }
                        }
                    }

                    if (!alive && arpMap.containsKey(ip)) {
                        alive = true;
                    }

                    if (alive) {
                        long latency = Math.max(1, System.currentTimeMillis() - start);
                        String hostname = "";
                        try {
                            InetAddress addr = InetAddress.getByName(ip);
                            String host = addr.getHostName();
                            if (host != null && !host.equals(ip)) {
                                hostname = host;
                            }
                        } catch (Exception ignored) {
                        }

                        Map<String, Object> dev = new HashMap<>();
                        dev.put("ip", ip);
                        dev.put("mac", arpMap.getOrDefault(ip, ""));
                        dev.put("hostname", hostname);
                        dev.put("latencyMs", latency);
                        dev.put("isGateway", isGateway);
                        dev.put("isSelf", isSelf);
                        results.add(dev);
                    }
                } finally {
                    latch.countDown();
                }
            });
        }

        try {
            latch.await(12, TimeUnit.SECONDS);
        } catch (InterruptedException ignored) {
        }
        pool.shutdownNow();

        // Refresh ARP map once more after sweep
        Map<String, String> postArp = readArpAndNeigh();
        for (Map<String, Object> dev : results) {
            String ip = (String) dev.get("ip");
            String mac = (String) dev.get("mac");
            if ((mac == null || mac.isEmpty()) && postArp.containsKey(ip)) {
                dev.put("mac", postArp.get(ip));
            }
        }

        results.sort((a, b) -> {
            int lastA = lastOctet((String) a.get("ip"));
            int lastB = lastOctet((String) b.get("ip"));
            return Integer.compare(lastA, lastB);
        });
        return results;
    }

    private static int lastOctet(String ip) {
        try {
            return Integer.parseInt(ip.substring(ip.lastIndexOf('.') + 1));
        } catch (Exception e) {
            return 999;
        }
    }

    private static Map<String, String> readArpAndNeigh() {
        Map<String, String> map = new HashMap<>();
        try (BufferedReader br = new BufferedReader(new FileReader("/proc/net/arp"))) {
            String line;
            br.readLine();
            while ((line = br.readLine()) != null) {
                String[] parts = line.trim().split("\\s+");
                if (parts.length >= 4 && !parts[3].equals("00:00:00:00:00:00")) {
                    map.put(parts[0], parts[3].toUpperCase());
                }
            }
        } catch (Exception ignored) {
        }
        try {
            Process proc = Runtime.getRuntime().exec(new String[]{"ip", "neigh"});
            try (BufferedReader br = new BufferedReader(new InputStreamReader(proc.getInputStream()))) {
                String line;
                while ((line = br.readLine()) != null) {
                    String[] parts = line.trim().split("\\s+");
                    if (parts.length >= 5 && "lladdr".equals(parts[3])) {
                        map.putIfAbsent(parts[0], parts[4].toUpperCase());
                    }
                }
            }
            proc.destroy();
        } catch (Exception ignored) {
        }
        return map;
    }
}
