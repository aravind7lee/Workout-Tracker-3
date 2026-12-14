import 'package:flutter/material.dart';

import '../models/app_models.dart';
import '../theme/app_theme.dart';

/// Every photo in the app. The files are cropped and compressed for phones and
/// ship inside the app, so they never wait for a network. The two colours are
/// the average of the upper and lower half: they fill the frame until the
/// picture is decoded.
enum GrindPhoto {
  floor(0xFF5B5B5B, 0xFF3B3B3B, Alignment(0.20, 0.00)),
  dumbbells(0xFF5E5E5E, 0xFF3A3A3A, Alignment(0.10, 0.20)),
  ember(0xFF3C4B4A, 0xFF444842, Alignment(0.00, -0.10)),
  redGym(0xFF1C1011, 0xFF4C2C2A, Alignment(-0.10, 0.20)),
  redMachines(0xFF362626, 0xFF59424A, Alignment(0.40, 0.20)),
  treadmills(0xFF515151, 0xFF4A4A4A, Alignment(0.00, 0.20)),
  press(0xFF242320, 0xFF252320, Alignment(0.10, 0.00)),
  pulldown(0xFF39485C, 0xFF2E4051, Alignment(0.20, -0.20)),
  pullup(0xFF4F4844, 0xFF262523, Alignment(0.00, -0.30)),
  overhead(0xFF242424, 0xFF151515, Alignment(0.24, -0.20)),
  curl(0xFF49413C, 0xFF463E3B, Alignment(-0.10, -0.30)),
  dumbbellCurl(0xFF2C2D2A, 0xFF383834, Alignment(0.00, -0.30)),
  pushdown(0xFF1F2A2E, 0xFF1B272B, Alignment(0.20, -0.30)),
  deadlift(0xFF3F5251, 0xFF243B3C, Alignment(0.00, 0.00)),
  trx(0xFF776762, 0xFF3A322D, Alignment(-0.10, -0.20)),
  row(0xFF312B2A, 0xFF2F2F2F, Alignment(0.10, -0.20)),
  power(0xFF2A2827, 0xFF2D2B2A, Alignment(-0.10, -0.60)),
  grip(0xFF605A59, 0xFF343234, Alignment(0.30, 0.00)),
  shadowLift(0xFF020101, 0xFF080707, Alignment(0.00, 0.00)),
  plates(0xFF15181E, 0xFF0A0C11, Alignment(0.44, -0.20)),
  chalk(0xFF42413F, 0xFF3D3D3E, Alignment(0.10, -0.75)),
  cablePull(0xFF5F5855, 0xFF463C39, Alignment(0.40, -0.20)),
  preacher(0xFF775A45, 0xFF5D4E46, Alignment(0.20, -0.10)),
  mirror(0xFF49423E, 0xFF322E2D, Alignment(0.20, -0.20)),
  recover(0xFF5A473F, 0xFF2A2725, Alignment(0.00, -0.96)),
  stretch(0xFF5B6168, 0xFF4A5966, Alignment(0.00, -0.20)),
  bench(0xFF151414, 0xFF151414, Alignment(0.60, -0.10)),
  silhouette(0xFF151515, 0xFF131313, Alignment(0.00, -0.30)),
  bowl(0xFFCEBFAE, 0xFFB9A994, Alignment(0.56, 0.00)),
  breakfast(0xFFD1B085, 0xFFBB906B, Alignment(0.30, 0.00)),
  lunch(0xFFCAA17B, 0xFFA37E4F, Alignment(0.20, 0.00)),
  dinner(0xFF79634A, 0xFF76644B, Alignment(0.00, 0.00)),
  snack(0xFF5A524D, 0xFF47403C, Alignment(0.00, 0.00)),
  protein(0xFFB39985, 0xFF90705C, Alignment(0.00, 0.00)),
  carbs(0xFF8D7361, 0xFF8A683F, Alignment(0.00, 0.00)),
  arnold1(0xFFB7A89E, 0xFF776256, Alignment(0.00, -0.60)),
  arnold2(0xFF262524, 0xFF5A5855, Alignment(0.00, -0.60)),
  arnold3(0xFFD0D0D0, 0xFF9E9E9E, Alignment(0.00, -0.60)),
  ronnie1(0xFF5A4D48, 0xFF58504D, Alignment(0.00, -0.60)),
  ronnie2(0xFF676567, 0xFF585658, Alignment(-0.20, -0.40)),
  ronnie3(0xFF6A6A6A, 0xFF626261, Alignment(0.00, -0.60)),
  mike1(0xFF63625D, 0xFF50473F, Alignment(0.20, -0.60)),
  mike2(0xFF4A4A4A, 0xFF575757, Alignment(0.00, -0.60)),
  mike3(0xFF40302D, 0xFF362321, Alignment(0.20, -0.50)),
  jay1(0xFF373737, 0xFF313131, Alignment(0.00, -0.70)),
  jay2(0xFF4C587F, 0xFF515370, Alignment(0.20, -0.60)),
  jay3(0xFF606060, 0xFF383838, Alignment(0.00, -0.60)),
  chris1(0xFF68655E, 0xFF4C453D, Alignment(0.00, -0.40)),
  chris2(0xFF353334, 0xFF383636, Alignment(0.00, -0.70)),
  chris3(0xFF1E1E1E, 0xFF111111, Alignment(0.00, -0.60)),
  david1(0xFF58554B, 0xFF656055, Alignment(-0.10, -0.60)),
  david2(0xFF5C5E59, 0xFF24211E, Alignment(0.00, -0.60)),
  david3(0xFF8E8986, 0xFF605956, Alignment(0.00, -0.60)),
  jeff1(0xFF4C3D3F, 0xFF4D302B, Alignment(-0.50, -0.50)),
  jeff2(0xFF8C7568, 0xFF564945, Alignment(0.00, -0.60)),
  jeff3(0xFF322F33, 0xFF434148, Alignment(0.10, -0.60)),
  sam1(0xFF717971, 0xFF6F6C60, Alignment(0.10, -0.50)),
  sam2(0xFF413C37, 0xFF353531, Alignment(0.00, -0.60)),
  sam3(0xFF8A746A, 0xFF534842, Alignment(-0.10, -0.40));

  const GrindPhoto(this._top, this._bottom, this.focus);

  final int _top, _bottom;

  /// The part that stays visible when the frame crops the photo.
  final Alignment focus;

  Color get top => Color(_top);
  Color get bottom => Color(_bottom);

  ImageProvider get thumb => AssetImage('assets/photos/s/$name.webp');

  /// One decoded size per screen density, so the cache is shared by screens.
  ImageProvider image(BuildContext context) => ResizeImage(
        AssetImage('assets/photos/$name.webp'),
        width: MediaQuery.devicePixelRatioOf(context) <= 1.5 ? 720 : 1280,
      );

  void warm(BuildContext context) =>
      precacheImage(image(context), context, onError: (_, __) {});

  /// The photo that fits the most trained muscle in [muscles].
  static GrindPhoto forMuscles(Iterable<String> muscles, {String? gender}) {
    final counts = <String, int>{};
    for (final muscle in muscles) {
      final name = muscle.toLowerCase();
      final group = switch (name) {
        _ when name.contains('chest') || name.contains('pec') => 'chest',
        _ when name.contains('shoulder') || name.contains('delt') => 'shoulder',
        _ when name.contains('tricep') => 'triceps',
        _
            when name.contains('arm') ||
                name.contains('bicep') ||
                name.contains('curl') =>
          'arms',
        _
            when name.contains('leg') ||
                name.contains('quad') ||
                name.contains('glute') ||
                name.contains('calves') ||
                name.contains('hamstring') =>
          'legs',
        _ when name.contains('back') || name.contains('lat') => 'back',
        _ when name.contains('abs') || name.contains('core') => 'core',
        _ when name.contains('cardio') => 'cardio',
        _ => '',
      };
      if (group.isNotEmpty) counts[group] = (counts[group] ?? 0) + 1;
    }
    final female = gender == 'female';
    if (counts.length >= 5) return female ? chalk : power;
    var best = '', most = 0;
    for (final entry in counts.entries) {
      if (entry.value > most) (best, most) = (entry.key, entry.value);
    }
    return switch (best) {
      'chest' => press,
      'shoulder' => female ? overhead : dumbbellCurl,
      'triceps' => pushdown,
      'arms' => female ? preacher : curl,
      'legs' => female ? plates : deadlift,
      'back' => female ? cablePull : pullup,
      'core' => trx,
      'cardio' => treadmills,
      _ => female ? chalk : power,
    };
  }

  static GrindPhoto forPlan(WorkoutPlanRecord plan, {String? gender}) =>
      forMuscles(
        [plan.name, for (final item in plan.exercises) item.muscle],
        gender: gender,
      );

  /// A steady photo for each training program in the catalog.
  static GrindPhoto forProgram(Object? id) {
    const photos = [power, pullup, plates, curl, cablePull, deadlift, row, trx];
    return photos[((id is int ? id : id.hashCode) - 1).abs() % photos.length];
  }

  static GrindPhoto forRoom(String id) => switch (id) {
        'prs' => ember,
        'nutrition' => bowl,
        'form-check' => grip,
        _ => redGym,
      };

  static GrindPhoto forMeal(String type) => switch (type.toLowerCase()) {
        final t when t.contains('breakfast') => breakfast,
        final t when t.contains('lunch') => lunch,
        final t when t.contains('dinner') => dinner,
        final t when t.contains('snack') => snack,
        final t when t.contains('pre') => carbs,
        final t when t.contains('post') => protein,
        _ => bowl,
      };

  static List<GrindPhoto> forLegend(String id) => switch (id) {
        'arnold' => const [arnold1, arnold2, arnold3],
        'ronnie' => const [ronnie1, ronnie2, ronnie3],
        'mike' => const [mike1, mike2, mike3],
        'jay' => const [jay1, jay2, jay3],
        'chris' => const [chris1, chris2, chris3],
        'david' => const [david1, david2, david3],
        'jeff' => const [jeff1, jeff2, jeff3],
        'sam' => const [sam1, sam2, sam3],
        _ => const [],
      };
}

/// A photo that fills its box. It is decorative, so screen readers skip it.
class GrindPhotoView extends StatelessWidget {
  const GrindPhotoView(
    this.photo, {
    super.key,
    this.small = false,
    this.parallax = false,
    this.alignment,
  });

  final GrindPhoto photo;

  /// Uses the small square file, for lists.
  final bool small;

  /// Drifts a little while the page scrolls. Only the layer moves; the
  /// picture is not drawn again.
  final bool parallax;
  final Alignment? alignment;

  @override
  Widget build(BuildContext context) {
    final image = Image(
      image: small ? photo.thumb : photo.image(context),
      fit: BoxFit.cover,
      alignment: alignment ?? (small ? Alignment.center : photo.focus),
      gaplessPlayback: true,
      filterQuality: FilterQuality.medium,
      excludeFromSemantics: true,
      errorBuilder: (_, __, ___) => const SizedBox.expand(),
      frameBuilder: (context, child, frame, immediate) =>
          immediate || MediaQuery.disableAnimationsOf(context)
              ? child
              : AnimatedOpacity(
                  opacity: frame == null ? 0 : 1,
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOut,
                  child: child,
                ),
    );
    final scroll = parallax && !MediaQuery.disableAnimationsOf(context)
        ? Scrollable.maybeOf(context, axis: Axis.vertical)
        : null;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [photo.top, photo.bottom],
        ),
      ),
      child: SizedBox.expand(
        child: scroll == null
            ? image
            : Flow(
                delegate: _Drift(scroll, context),
                children: [image],
              ),
      ),
    );
  }
}

class _Drift extends FlowDelegate {
  _Drift(this.scroll, this.item) : super(repaint: scroll.position);

  static const _extra = 1.16;
  final ScrollableState scroll;
  final BuildContext item;

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) =>
      BoxConstraints.tight(
          Size(constraints.maxWidth, constraints.maxHeight * _extra));

  @override
  void paintChildren(FlowPaintingContext context) {
    final room = context.size.height * (_extra - 1);
    var place = .5;
    final box = item.findRenderObject();
    final page = scroll.context.findRenderObject();
    if (box is RenderBox && page is RenderBox && box.hasSize && page.hasSize) {
      final y = box.localToGlobal(Offset.zero, ancestor: page).dy;
      final travel = page.size.height + box.size.height;
      place = ((y + box.size.height) / travel).clamp(0.0, 1.0);
    }
    context.paintChild(0,
        transform: Matrix4.translationValues(0, -room * (1 - place), 0));
  }

  @override
  bool shouldRepaint(_Drift old) => old.scroll != scroll || old.item != item;
}

/// Small rounded photo for list rows.
class GrindPhotoThumb extends StatelessWidget {
  const GrindPhotoThumb(this.photo, {super.key, this.size = 44, this.radius});

  final GrindPhoto photo;
  final double size;
  final double? radius;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius ?? GrindRadii.sm),
          child: GrindPhotoView(photo, small: true),
        ),
      );
}

/// Wide photo with a short headline, used at the top of a page or card.
class GrindPhotoBanner extends StatelessWidget {
  const GrindPhotoBanner({
    super.key,
    required this.photo,
    required this.title,
    this.subtitle,
    this.height = 136,
    this.trailing,
  });

  final GrindPhoto photo;
  final String title;
  final String? subtitle;
  final double height;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(GrindRadii.panel),
          child: Stack(
            children: [
              Positioned.fill(child: GrindPhotoView(photo, parallax: true)),
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x1F000000), Color(0xD9000000)],
                      stops: [.15, 1],
                    ),
                  ),
                ),
              ),
              ConstrainedBox(
                constraints: BoxConstraints(minHeight: height),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 12, 14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(title,
                                style: GrindText.pageTitle(context,
                                    color: Colors.white)),
                            if (subtitle case final text?) ...[
                              const SizedBox(height: 3),
                              Text(text,
                                  style: GrindText.caption(context,
                                      color: const Color(0xFFE6E1DE))),
                            ],
                          ],
                        ),
                      ),
                      if (trailing case final action?) action,
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
}

/// Sideways row of tall photos. Only the visible ones are built.
class GrindPhotoRail extends StatelessWidget {
  const GrindPhotoRail({super.key, required this.items});

  final List<({GrindPhoto photo, String label, VoidCallback onTap})> items;

  @override
  Widget build(BuildContext context) {
    final height = 148 + MediaQuery.textScalerOf(context).scale(14);
    return SizedBox(
      height: height,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final item = items[index];
          return AspectRatio(
            aspectRatio: .74,
            child: Semantics(
              button: true,
              label: item.label,
              child: ExcludeSemantics(
                child: Material(
                  clipBehavior: Clip.antiAlias,
                  color: item.photo.bottom,
                  borderRadius: BorderRadius.circular(GrindRadii.card),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      GrindPhotoView(item.photo, small: true),
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.center,
                            end: Alignment.bottomCenter,
                            colors: [Color(0x00000000), Color(0xCC000000)],
                          ),
                        ),
                      ),
                      Align(
                        alignment: AlignmentDirectional.bottomStart,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Text(item.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style:
                                  GrindText.body(context, color: Colors.white)
                                      .copyWith(fontWeight: FontWeight.w800)),
                        ),
                      ),
                      Material(
                        type: MaterialType.transparency,
                        child: InkWell(onTap: item.onTap),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
