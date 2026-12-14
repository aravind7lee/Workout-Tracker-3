import 'package:flutter/material.dart';

abstract final class GrindMotion {
  static const press = Duration(milliseconds: 110);
  static const open = Duration(milliseconds: 280);
  static const close = Duration(milliseconds: 240);
  static const curve = Curves.easeOutCubic;
  static const pressedScale = .98;

  static Duration duration(BuildContext context, Duration duration) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;
}
