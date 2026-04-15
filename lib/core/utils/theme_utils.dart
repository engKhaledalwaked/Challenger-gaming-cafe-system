import 'package:challenger/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

bool isGamingTheme(BuildContext context) {
  final gamingColors = Theme.of(context).extension<AppGamingColors>();
  return gamingColors?.isGamingTheme ?? false;
}
