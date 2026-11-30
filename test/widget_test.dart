import 'package:flutter_test/flutter_test.dart';
import 'package:router_opener/models/router_models.dart';

void main() {
  test('50 upgrades list is complete and numbered 1..50', () {
    expect(kFiftyUpgrades.length, 50);
    expect(kFiftyUpgrades.first.number, 1);
    expect(kFiftyUpgrades.last.number, 50);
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
