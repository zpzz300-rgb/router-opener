import 'package:flutter_test/flutter_test.dart';
import 'package:router_opener/models/router_models.dart';

void main() {
  test('100 upgrades list is complete and numbered 1..100', () {
    expect(kAllHundredUpgrades.length, 100);
    expect(kAllHundredUpgrades.first.number, 1);
    expect(kAllHundredUpgrades.last.number, 100);
  });

  test('SavedRouter generates valid Wi-Fi QR payload', () {
    final r = SavedRouter(
      id: '1',
      name: 'Test',
      ip: '192.168.1.1',
      wifiSsid: 'AbuOmar',
      wifiPass: 'Pass1234',
    );
    expect(r.toWifiQrPayload(), 'WIFI:T:WPA;S:AbuOmar;P:Pass1234;;');
  });
}
