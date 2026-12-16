import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../models/app_models.dart';
import '../services/barcode_food_lookup.dart';
import '../services/grind_haptics.dart';
import '../theme/app_theme.dart';

/// Full-screen camera scanner with a framed scan window, moving laser,
/// torch, zoom, tap to focus, photo scanning and typed barcodes.
///
/// Pops with a [FoodCatalogItem] for a found product, `true` to enter the
/// food by hand, or the raw QR text when [scanPlan] is set.
class FoodBarcodeScanner extends StatefulWidget {
  const FoodBarcodeScanner({super.key, this.scanPlan = false});

  final bool scanPlan;

  @override
  State<FoodBarcodeScanner> createState() => _FoodBarcodeScannerState();
}

class _FoodBarcodeScannerState extends State<FoodBarcodeScanner>
    with SingleTickerProviderStateMixin {
  late final _scanner = MobileScannerController(
    formats: widget.scanPlan
        ? const [BarcodeFormat.qrCode]
        : const [
            BarcodeFormat.ean8,
            BarcodeFormat.ean13,
            BarcodeFormat.upcA,
            BarcodeFormat.upcE,
            BarcodeFormat.itf,
            BarcodeFormat.code128,
            BarcodeFormat.dataMatrix,
            BarcodeFormat.qrCode,
          ],
    autoZoom: true,
  );
  late final _laser = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1800));

  bool _busy = false;
  bool _locked = false;
  bool _zoomed = false;
  String? _code;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (GrindLayout.reduceMotion(context)) {
      _laser.stop();
    } else if (!_laser.isAnimating) {
      _laser.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _laser.dispose();
    unawaited(_scanner.dispose());
    super.dispose();
  }

  /// Food packs can carry a GS1 QR/DataMatrix with the GTIN after "(01)" or
  /// "01"; plain EAN/UPC codes are used as they are.
  static String? _gtinFrom(String raw) {
    final text = raw.trim();
    if (BarcodeFoodLookup.checksumOk(text)) return text;
    final ai = RegExp(r'(?:\(01\)|^01|/01/)(\d{14})').firstMatch(text);
    final gtin = ai?.group(1);
    return gtin != null && BarcodeFoodLookup.checksumOk(gtin) ? gtin : null;
  }

  void _detect(BarcodeCapture capture) {
    if (_busy || _locked || _error != null) return;
    final values =
        capture.barcodes.map((item) => item.rawValue).whereType<String>();
    if (widget.scanPlan) {
      final code = values.firstOrNull;
      if (code == null) return;
      _locked = true;
      unawaited(GrindHaptics.medium());
      Navigator.pop(context, code);
      return;
    }
    final code = values.map(_gtinFrom).whereType<String>().firstOrNull;
    if (code != null) unawaited(_lookup(code));
  }

  Future<void> _lookup(String code) async {
    if (_busy) return;
    unawaited(GrindHaptics.medium());
    setState(() {
      _busy = true;
      _locked = true;
      _code = code;
      _error = null;
    });
    unawaited(_scanner.stop().catchError((Object _) {}));
    try {
      final food = await BarcodeFoodLookup.find(code);
      if (mounted) Navigator.pop(context, food);
    } on BarcodeLookupFailure catch (failure) {
      if (!mounted) return;
      unawaited(GrindHaptics.heavy());
      setState(() {
        _busy = false;
        _error = switch (failure) {
          BarcodeLookupFailure.unknown =>
            'This product isn’t in Open Food Facts yet.',
          BarcodeLookupFailure.incomplete =>
            'Found it, but the label data is missing calories or macros.',
          BarcodeLookupFailure.unavailable =>
            'Couldn’t reach Open Food Facts. Check your connection.',
        };
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Lookup failed. Try again or enter the label by hand.';
      });
    }
  }

  void _scanAgain() {
    setState(() {
      _error = null;
      _code = null;
      _locked = false;
    });
    unawaited(_scanner.start().catchError((Object _) {}));
  }

  Future<void> _fromPhoto() async {
    final XFile? photo;
    try {
      photo = await ImagePicker().pickImage(source: ImageSource.gallery);
    } catch (_) {
      _say('Couldn’t open your photos.');
      return;
    }
    if (photo == null || !mounted) return;
    try {
      final capture = await _scanner.analyzeImage(photo.path);
      final values =
          capture?.barcodes.map((item) => item.rawValue).whereType<String>();
      if (!mounted) return;
      if (widget.scanPlan) {
        final code = values?.firstOrNull;
        if (code != null) return Navigator.pop(context, code);
      } else if (values?.map(_gtinFrom).whereType<String>().firstOrNull
          case final code?) {
        return await _lookup(code);
      }
      _say('No barcode found in that photo.');
    } catch (_) {
      _say('No barcode found in that photo.');
    }
  }

  Future<void> _typeCode() async {
    final ctrl = TextEditingController(text: _code ?? '');
    String? problem;
    final code = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) {
          void submit() {
            final text = ctrl.text.trim();
            if (!BarcodeFoodLookup.checksumOk(text)) {
              update(() => problem = 'Check the digits under the barcode.');
              return;
            }
            Navigator.pop(context, text);
          }

          return AlertDialog(
            title: const Text('Type the barcode'),
            content: TextField(
              controller: ctrl,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(14),
              ],
              decoration: InputDecoration(
                hintText: '8 to 14 digits',
                errorText: problem,
                prefixIcon: const Icon(Icons.pin_outlined),
              ),
              onSubmitted: (_) => submit(),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel')),
              FilledButton(onPressed: submit, child: const Text('Look up')),
            ],
          );
        },
      ),
    );
    ctrl.dispose();
    if (code != null && mounted) await _lookup(code);
  }

  void _say(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Rect _window(Size size) {
    final width = (size.width * .78).clamp(220.0, 420.0);
    final height = widget.scanPlan ? width : width * .62;
    return Rect.fromCenter(
        center: Offset(size.width / 2, size.height * .42),
        width: width,
        height: height);
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.scanPlan ? 'Scan plan' : 'Scan a food barcode';
    return Theme(
      data: AppTheme.darkTheme,
      child: Scaffold(
        backgroundColor: Colors.black,
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          title: Text(title),
          systemOverlayStyle: SystemUiOverlayStyle.light,
        ),
        body: LayoutBuilder(builder: (context, constraints) {
          final size = constraints.biggest;
          final window = _window(size);
          return Stack(
            fit: StackFit.expand,
            children: [
              MobileScanner(
                controller: _scanner,
                onDetect: _detect,
                tapToFocus: true,
                scanWindow: window,
                errorBuilder: (_, error) => _CameraProblem(
                  message: error.errorCode ==
                          MobileScannerErrorCode.permissionDenied
                      ? 'Camera access is off. Allow it in system settings, or scan from a photo.'
                      : 'Camera unavailable. Scan from a photo or type the barcode.',
                ),
              ),
              IgnorePointer(
                child: AnimatedBuilder(
                  animation: _laser,
                  builder: (context, _) => CustomPaint(
                    painter: _FramePainter(
                      window: window,
                      laser: _busy || _error != null ? null : _laser.value,
                      found: _busy,
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 24,
                right: 24,
                top: window.top - 56,
                child: _Hint(
                  text: _busy
                      ? 'Got it · looking up ${_code ?? ''}'
                      : widget.scanPlan
                          ? 'Fit the QR code inside the frame'
                          : 'Line up the barcode inside the frame',
                  busy: _busy,
                ),
              ),
              if (_error case final error?)
                Positioned(
                  left: 20,
                  right: 20,
                  top: window.bottom + 16,
                  child: _NotFound(
                    message: error,
                    code: _code,
                    onAgain: _scanAgain,
                    onType: _typeCode,
                  ),
                ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            ValueListenableBuilder<MobileScannerState>(
                              valueListenable: _scanner,
                              builder: (context, state, _) {
                                final on = state.torchState == TorchState.on;
                                return _Tool(
                                  icon: on
                                      ? Icons.flashlight_on_rounded
                                      : Icons.flashlight_off_rounded,
                                  label: on ? 'Light on' : 'Light',
                                  active: on,
                                  onTap: state.torchState ==
                                              TorchState.unavailable ||
                                          _busy
                                      ? null
                                      : () {
                                          GrindHaptics.selection();
                                          _scanner.toggleTorch();
                                        },
                                );
                              },
                            ),
                            _Tool(
                              icon: Icons.zoom_in_rounded,
                              label: _zoomed ? '2×' : '1×',
                              active: _zoomed,
                              onTap: _busy
                                  ? null
                                  : () {
                                      GrindHaptics.selection();
                                      setState(() => _zoomed = !_zoomed);
                                      _scanner
                                          .setZoomScale(_zoomed ? .35 : 0)
                                          .catchError((Object _) {});
                                    },
                            ),
                            _Tool(
                              icon: Icons.photo_library_outlined,
                              label: 'Photo',
                              onTap: _busy ? null : _fromPhoto,
                            ),
                            if (!widget.scanPlan)
                              _Tool(
                                icon: Icons.dialpad_rounded,
                                label: 'Type code',
                                onTap: _busy ? null : _typeCode,
                              ),
                          ],
                        ),
                        if (!widget.scanPlan) ...[
                          const SizedBox(height: 14),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              onPressed: _busy
                                  ? null
                                  : () => Navigator.pop(context, true),
                              icon: const Icon(Icons.edit_note_rounded),
                              label: const Text('Enter the label manually'),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        }),
      ),
    );
  }
}

class _FramePainter extends CustomPainter {
  _FramePainter(
      {required this.window, required this.laser, required this.found});

  final Rect window;
  final double? laser;
  final bool found;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = RRect.fromRectAndRadius(window, const Radius.circular(22));
    canvas.drawPath(
      Path.combine(PathOperation.difference,
          Path()..addRect(Offset.zero & size), Path()..addRRect(frame)),
      Paint()..color = Colors.black.withValues(alpha: .58),
    );
    final accent = found ? const Color(0xFF65B99E) : GrindColors.redBright;
    canvas.drawRRect(
        frame,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = Colors.white.withValues(alpha: .28));
    final corner = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..color = accent;
    const arm = 30.0;
    const r = 22.0;
    for (final (x, y, sx, sy) in [
      (window.left, window.top, 1.0, 1.0),
      (window.right, window.top, -1.0, 1.0),
      (window.left, window.bottom, 1.0, -1.0),
      (window.right, window.bottom, -1.0, -1.0),
    ]) {
      canvas.drawPath(
        Path()
          ..moveTo(x, y + sy * (r + arm))
          ..lineTo(x, y + sy * r)
          ..arcToPoint(Offset(x + sx * r, y),
              radius: const Radius.circular(r), clockwise: sx * sy > 0)
          ..lineTo(x + sx * (r + arm), y),
        corner,
      );
    }
    if (laser case final t?) {
      final y = window.top + 14 + (window.height - 28) * t;
      final line =
          Rect.fromLTRB(window.left + 18, y - 1.5, window.right - 18, y + 1.5);
      canvas.drawRect(
        line.inflate(10),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              accent.withValues(alpha: 0),
              accent.withValues(alpha: .22),
              accent.withValues(alpha: 0),
            ],
          ).createShader(line.inflate(10)),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(line, const Radius.circular(2)),
        Paint()
          ..shader = LinearGradient(colors: [
            accent.withValues(alpha: 0),
            accent,
            accent.withValues(alpha: 0),
          ]).createShader(line),
      );
    }
  }

  @override
  bool shouldRepaint(_FramePainter old) =>
      old.window != window || old.laser != laser || old.found != found;
}

class _Hint extends StatelessWidget {
  const _Hint({required this.text, required this.busy});

  final String text;
  final bool busy;

  @override
  Widget build(BuildContext context) => Center(
        child: Semantics(
          liveRegion: true,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: .62),
              borderRadius: BorderRadius.circular(GrindRadii.pill),
              border: Border.all(color: Colors.white.withValues(alpha: .14)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (busy)
                  const SizedBox.square(
                    dimension: 14,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                else
                  const Icon(Icons.center_focus_strong_rounded,
                      size: 16, color: Colors.white),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class _Tool extends StatelessWidget {
  const _Tool(
      {required this.icon,
      required this.label,
      required this.onTap,
      this.active = false});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool active;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        child: Opacity(
          opacity: onTap == null ? .4 : 1,
          child: InkWell(
            onTap: onTap,
            customBorder: const StadiumBorder(),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: active
                          ? Colors.white
                          : Colors.black.withValues(alpha: .55),
                      border: Border.all(
                          color: Colors.white.withValues(alpha: .22)),
                    ),
                    child: Icon(icon,
                        color: active ? Colors.black : Colors.white, size: 24),
                  ),
                  const SizedBox(height: 6),
                  ExcludeSemantics(
                    child: Text(label,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

class _NotFound extends StatelessWidget {
  const _NotFound(
      {required this.message,
      required this.code,
      required this.onAgain,
      required this.onType});

  final String message;
  final String? code;
  final VoidCallback onAgain;
  final VoidCallback onType;

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: GrindColors.darkCardElevated.withValues(alpha: .96),
            borderRadius: BorderRadius.circular(GrindRadii.panel),
            border: Border.all(color: Colors.white.withValues(alpha: .1)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(children: [
                const Icon(Icons.search_off_rounded,
                    color: GrindColors.redBright),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(message,
                      style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 14)),
                ),
              ]),
              if (code case final code?) ...[
                const SizedBox(height: 6),
                Text('Barcode $code',
                    style: const TextStyle(
                        color: GrindColors.darkMuted,
                        fontFeatures: [FontFeature.tabularFigures()])),
              ],
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: [
                OutlinedButton.icon(
                  onPressed: onAgain,
                  icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
                  label: const Text('Scan again'),
                ),
                OutlinedButton.icon(
                  onPressed: onType,
                  icon: const Icon(Icons.dialpad_rounded, size: 18),
                  label: const Text('Type code'),
                ),
              ]),
            ],
          ),
        ),
      );
}

class _CameraProblem extends StatelessWidget {
  const _CameraProblem({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: Colors.black,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.no_photography_outlined,
                    size: 40, color: Colors.white70),
                const SizedBox(height: 12),
                Text(message,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70)),
              ],
            ),
          ),
        ),
      );
}
