import 'dart:io';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:qr/qr.dart';

class QrCodeBox extends StatelessWidget {
  final String data;
  final double size;

  const QrCodeBox({super.key, required this.data, this.size = 200});

  @override
  Widget build(BuildContext context) {
    final qrCode = QrCode.fromData(
      data: data,
      errorCorrectLevel: QrErrorCorrectLevel.M,
    );
    final qrImage = QrImage(qrCode);

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: CustomPaint(
        size: Size(size, size),
        painter: _QrPainter(qrImage),
      ),
    );
  }
}

class _QrPainter extends CustomPainter {
  final QrImage qrImage;
  _QrPainter(this.qrImage);

  @override
  void paint(Canvas canvas, Size size) {
    final count = qrImage.moduleCount;
    final cell = size.width / count;
    final paint = Paint()..color = Colors.black;
    for (int r = 0; r < count; r++) {
      for (int c = 0; c < count; c++) {
        if (qrImage.isDark(r, c)) {
          canvas.drawRect(
            Rect.fromLTWH(c * cell, r * cell, cell + 0.3, cell + 0.3),
            paint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _QrPainter oldDelegate) => false;
}

class QrScannerPage extends StatefulWidget {
  final String title;
  const QrScannerPage({super.key, this.title = 'مسح باركود الواي فاي / الراوتر'});

  @override
  State<QrScannerPage> createState() => _QrScannerPageState();
}

class _QrScannerPageState extends State<QrScannerPage> {
  bool _hasPermission = false;
  bool _checked = false;
  bool _handled = false;

  @override
  void initState() {
    super.initState();
    _ensurePerm();
  }

  Future<void> _ensurePerm() async {
    if (Platform.isWindows) {
      if (mounted) setState(() { _hasPermission = false; _checked = true; });
      return;
    }
    final status = await Permission.camera.request();
    if (mounted) {
      setState(() {
        _hasPermission = status.isGranted;
        _checked = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.title),
          backgroundColor: const Color(0xFF1565C0),
          foregroundColor: Colors.white,
        ),
        body: !_checked
            ? const Center(child: CircularProgressIndicator())
            : !_hasPermission
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.camera_alt_outlined, size: 64, color: Colors.grey),
                          const SizedBox(height: 12),
                          const Text(
                            'يرجى السماح بصلاحية الكاميرا لمسح باركود الواي فاي أو استيكر الراوتر.',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          ElevatedButton(
                            onPressed: _ensurePerm,
                            child: const Text('منح الصلاحية'),
                          ),
                        ],
                      ),
                    ),
                  )
                : Stack(
                    children: [
                      MobileScanner(
                        onDetect: (capture) {
                          if (_handled) return;
                          for (final barcode in capture.barcodes) {
                            final raw = barcode.rawValue;
                            if (raw != null && raw.trim().isNotEmpty) {
                              _handled = true;
                              Navigator.of(context).pop(raw.trim());
                              return;
                            }
                          }
                        },
                      ),
                      Align(
                        alignment: Alignment.bottomCenter,
                        child: Container(
                          width: double.infinity,
                          color: Colors.black54,
                          padding: const EdgeInsets.all(14),
                          child: const Text(
                            'وجّه الكاميرا نحو باركود الواي فاي (QR) أو باركود الراوتر لقراءته فوراً',
                            style: TextStyle(color: Colors.white, fontSize: 13),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }
}
