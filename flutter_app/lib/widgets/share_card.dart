import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../theme/app_theme.dart';
import 'glass.dart';
import 'grind_glass_button.dart';

class GrindShareCard extends StatelessWidget {
  const GrindShareCard({
    super.key,
    required this.heading,
    required this.value,
    required this.caption,
  });

  final String heading;
  final String value;
  final String caption;

  _ShareCardPainter get _painter => _ShareCardPainter(heading, value, caption);

  Future<void> share(BuildContext context) async {
    final box = context.findRenderObject();
    final origin = box is RenderBox && box.hasSize
        ? box.localToGlobal(Offset.zero) & box.size
        : null;
    try {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder)..scale(2);
      _painter.paint(canvas, const Size(540, 540));
      final picture = recorder.endRecording();
      final image = await picture.toImage(1080, 1080);
      picture.dispose();
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (data == null) throw StateError('Share image encoding failed');
      if (!context.mounted) return;
      await Share.shareXFiles(
        [XFile.fromData(data.buffer.asUint8List(), mimeType: 'image/png')],
        fileNameOverrides: ['grindx-training.png'],
        sharePositionOrigin: origin,
      );
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          GrindMessage(
              content: const Text('The share sheet could not be opened.')),
        );
      }
    }
  }

  Future<void> showPreview(BuildContext context) async {
    await showGlassSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 340),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ClipRRect(
                      borderRadius: BorderRadius.circular(14), child: this),
                  const SizedBox(height: 12),
                  Builder(
                      builder: (buttonContext) => GlassButton(
                            onPressed: () => share(buttonContext),
                            icon: const Icon(Icons.ios_share_rounded),
                            label: const Text('Share image'),
                          )),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Semantics(
        image: true,
        label: '$heading. $value. $caption.',
        child: AspectRatio(
          aspectRatio: 1,
          child: CustomPaint(painter: _painter),
        ),
      );
}

class _ShareCardPainter extends CustomPainter {
  const _ShareCardPainter(this.heading, this.value, this.caption);

  final String heading;
  final String value;
  final String caption;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 540, size.height / 540);
    const area = Rect.fromLTWH(0, 0, 540, 540);
    canvas.drawRect(area, Paint()..color = GrindColors.darkBg);
    canvas.drawRect(
        const Rect.fromLTWH(0, 0, 540, 7), Paint()..color = GrindColors.red);
    for (var index = 0; index < 3; index++) {
      canvas.drawCircle(
          Offset(475, 450),
          55 + index * 29,
          Paint()
            ..color = const Color(0x299E8E85)
            ..style = PaintingStyle.stroke);
    }
    void text(String content, double y, double size, Color color, int lines) {
      final painter = TextPainter(
        text: TextSpan(
            text: content,
            style: TextStyle(
              fontFamily: 'Inter',
              fontWeight: FontWeight.w800,
              fontSize: size,
              color: color,
              height: 1.1,
            )),
        textDirection: TextDirection.ltr,
        maxLines: lines,
        ellipsis: '…',
      )..layout(maxWidth: 452);
      painter.paint(canvas, Offset(44, y));
      painter.dispose();
    }

    text('GRIND-X', 49, 31, Colors.white, 1);
    text(heading.toUpperCase(), 145, 17, const Color(0xFFFF8779), 1);
    text(value, 185, 47, Colors.white, 3);
    text(caption, 390, 23, GrindColors.darkMuted, 3);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ShareCardPainter oldDelegate) =>
      heading != oldDelegate.heading ||
      value != oldDelegate.value ||
      caption != oldDelegate.caption;
}
