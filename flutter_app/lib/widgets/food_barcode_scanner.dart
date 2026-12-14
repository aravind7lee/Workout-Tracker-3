import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../services/barcode_food_lookup.dart';
import 'grindx_widgets.dart';

class FoodBarcodeScanner extends StatefulWidget {
  const FoodBarcodeScanner({super.key, this.scanPlan = false});

  final bool scanPlan;

  @override
  State<FoodBarcodeScanner> createState() => _FoodBarcodeScannerState();
}

class _FoodBarcodeScannerState extends State<FoodBarcodeScanner> {
  late final _scanner = MobileScannerController(
    formats: widget.scanPlan
        ? [BarcodeFormat.qrCode]
        : [
            BarcodeFormat.ean8,
            BarcodeFormat.ean13,
            BarcodeFormat.upcA,
            BarcodeFormat.upcE,
            BarcodeFormat.itf,
            BarcodeFormat.code128
          ],
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  bool _loading = false;
  String? _requestError;

  Future<void> _detect(BarcodeCapture capture) async {
    if (_loading || _requestError != null) return;
    if (widget.scanPlan) {
      final code = capture.barcodes
          .map((item) => item.rawValue)
          .whereType<String>()
          .firstOrNull;
      if (code != null) {
        _loading = true;
        Navigator.pop(context, code);
      }
      return;
    }
    final code = capture.barcodes
        .map((barcode) => barcode.rawValue)
        .whereType<String>()
        .where(BarcodeFoodLookup.validCode)
        .firstOrNull;
    if (code == null) return;
    setState(() => _loading = true);
    try {
      await _scanner.stop().timeout(const Duration(seconds: 3));
      final food = await BarcodeFoodLookup.find(code);
      if (mounted) Navigator.pop(context, food);
    } on BarcodeLookupFailure catch (failure) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _requestError = switch (failure) {
          BarcodeLookupFailure.unknown =>
            'That barcode wasn’t found in Open Food Facts.',
          BarcodeLookupFailure.incomplete =>
            'This product is missing calories or macros.',
          BarcodeLookupFailure.unavailable =>
            'Couldn’t reach Open Food Facts. Check your connection.',
        };
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _requestError =
              'Scan unavailable. Enter the nutrition values manually.';
        });
      }
    }
  }

  @override
  void dispose() {
    unawaited(_scanner.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            title: Text(widget.scanPlan ? 'Scan plan' : 'Scan a food barcode')),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: _loading
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(20),
                          child: GrindSkeletonState(
                            label: 'Looking up nutrition…',
                            layout: GrindSkeletonLayout.barcodeLookup,
                          ),
                        ),
                      )
                    : _requestError != null
                        ? Center(
                            child: Padding(
                                padding: const EdgeInsets.all(20),
                                child: Text(_requestError!)))
                        : MobileScanner(
                            controller: _scanner,
                            onDetect: _detect,
                            errorBuilder: (_, error) => Center(
                                child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Text(error.errorCode ==
                                      MobileScannerErrorCode.permissionDenied
                                  ? 'Camera access is off. Allow camera access in system settings.'
                                  : 'Camera unavailable. Try again or use another device.'),
                            )),
                          ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    if (_requestError != null)
                      OutlinedButton(
                        onPressed: () {
                          setState(() => _requestError = null);
                          unawaited(_scanner.start().catchError((Object _) {}));
                        },
                        child: const Text('Scan again'),
                      ),
                    if (!widget.scanPlan)
                      FilledButton(
                          onPressed: () => Navigator.pop(context, true),
                          child: const Text('Enter manually')),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}
