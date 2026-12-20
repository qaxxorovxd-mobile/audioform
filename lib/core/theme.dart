import 'dart:io' show Platform;

import 'package:cupertino_ui/cupertino_ui.dart';

/// Audioform palette: iOS system blue & red on a warm cream canvas, with a
/// warm near-black dark mode. Values are getters so the whole UI follows
/// [AppColors.dark] (set by the app root from the user's appearance choice).
abstract final class AppColors {
  static bool dark = false;
  static Color _(int light, int darkV) => Color(dark ? darkV : light);

  static Color get blue => _(0xFF007AFF, 0xFF0A84FF);
  static Color get red => _(0xFFFF3B30, 0xFFFF453A);
  static Color get green => _(0xFF34C759, 0xFF30D158);
  static Color get orange => _(0xFFFF9500, 0xFFFF9F0A);
  static Color get purple => _(0xFF8A4DFF, 0xFF9E6BFF);
  static Color get blueSoft => _(0xFFE7F0FF, 0xFF0E2440);
  static Color get redSoft => _(0xFFFFECEA, 0xFF3A1714);

  /// Brand gradient taken from the app icon.
  static const brandA = Color(0xFF1E9BFF);
  static const brandB = Color(0xFF3D5AFE);
  static const brandC = Color(0xFF8B4DFF);
  static const brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [brandA, brandB, brandC],
  );

  /// Cream ("qaymoq") canvas / warm black in dark mode.
  static Color get cream => _(0xFFF8F4EC, 0xFF0E0D0B);
  static Color get creamDeep => _(0xFFEFE9DD, 0xFF2A2824);
  static Color get card => _(0xFFFFFFFF, 0xFF1C1B18);
  static Color get cardPressed => _(0xFFECE7DE, 0xFF2B2925);
  static Color get bar => _(0xE6F8F4EC, 0xE60E0D0B);
  static Color get glass => _(0xD9FFFFFF, 0xD91C1B18);
  static Color get separator => _(0x1F3C3C43, 0x2EEBEBF5);
  static Color get hairline => _(0xFFEAE3D6, 0xFF2C2A26);

  static Color get label => _(0xFF1C1C1E, 0xFFF4F1EB);
  static Color get secondary => _(0xFF8A8580, 0xFF9C968D);
  static Color get tertiary => _(0xFFBDB7AE, 0xFF5F5B55);
  static Color get fill => _(0x14787880, 0x2E8E8E93);
  static Color get fillStrong => _(0x24787880, 0x478E8E93);
  static Color get white => const Color(0xFFFFFFFF);
}

abstract final class AppText {
  static String? get family => Platform.isIOS ? null : 'Inter';

  static TextStyle _s(double size, FontWeight w, double spacing,
          {Color? color, double? height}) =>
      TextStyle(
        fontFamily: family,
        fontSize: size,
        fontWeight: w,
        letterSpacing: spacing,
        color: color ?? AppColors.label,
        height: height,
        decoration: TextDecoration.none,
      );

  static TextStyle get largeTitle => _s(34, FontWeight.w700, -0.9, height: 1.12);
  static TextStyle get title1 => _s(28, FontWeight.w700, -0.7, height: 1.15);
  static TextStyle get title2 => _s(22, FontWeight.w700, -0.5, height: 1.2);
  static TextStyle get title3 => _s(20, FontWeight.w600, -0.4, height: 1.25);
  static TextStyle get headline => _s(17, FontWeight.w600, -0.41, height: 1.3);
  static TextStyle get body => _s(17, FontWeight.w400, -0.41, height: 1.35);
  static TextStyle get callout => _s(16, FontWeight.w400, -0.32, height: 1.35);
  static TextStyle get subhead => _s(15, FontWeight.w400, -0.24, height: 1.35);
  static TextStyle get footnote =>
      _s(13, FontWeight.w400, -0.08, color: AppColors.secondary, height: 1.35);
  static TextStyle get caption =>
      _s(12, FontWeight.w500, 0, color: AppColors.secondary, height: 1.3);
  static TextStyle get caption2 =>
      _s(11, FontWeight.w600, 0.06, color: AppColors.secondary, height: 1.2);

  static const tabular = [FontFeature.tabularFigures()];
}

CupertinoThemeData buildTheme() {
  final dark = AppColors.dark;
  final base = TextStyle(
    fontFamily: AppText.family,
    color: AppColors.label,
    fontSize: 17,
    letterSpacing: -0.41,
  );
  return CupertinoThemeData(
    brightness: dark ? Brightness.dark : Brightness.light,
    primaryColor: AppColors.blue,
    scaffoldBackgroundColor: AppColors.cream,
    barBackgroundColor: AppColors.bar,
    textTheme: CupertinoTextThemeData(
      primaryColor: AppColors.blue,
      textStyle: base,
      actionTextStyle: base.copyWith(color: AppColors.blue),
      navTitleTextStyle: base.copyWith(fontWeight: FontWeight.w600),
      navLargeTitleTextStyle: AppText.largeTitle,
      navActionTextStyle: base.copyWith(color: AppColors.blue),
      tabLabelTextStyle: base.copyWith(fontSize: 10, fontWeight: FontWeight.w500),
      pickerTextStyle: base.copyWith(fontSize: 21),
      dateTimePickerTextStyle: base.copyWith(fontSize: 21),
    ),
  );
}

/// Cards are flat (iOS grouped style); kept as a hook for subtle depth.
List<BoxShadow> get cardShadow => AppColors.dark
    ? const []
    : const [BoxShadow(color: Color(0x082B2116), blurRadius: 10, offset: Offset(0, 2))];

/// iOS 18 spring curves.
abstract final class AppMotion {
  static const spring = Cubic(0.2, 0.9, 0.25, 1.0);
  static const snappy = Cubic(0.3, 1.25, 0.4, 1.0);
  static const fast = Duration(milliseconds: 220);
  static const medium = Duration(milliseconds: 380);
  static const slow = Duration(milliseconds: 560);
}

String formatDuration(Duration d, {bool hundredths = false}) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  final base = h > 0 ? '$h:$m:$s' : '$m:$s';
  if (!hundredths) return base;
  final cs = (d.inMilliseconds.remainder(1000) ~/ 10).toString().padLeft(2, '0');
  return '$base.$cs';
}

String formatBytes(num bytes) {
  if (bytes >= 1e9) return '${(bytes / 1e9).toStringAsFixed(2)} GB';
  if (bytes >= 1e6) return '${(bytes / 1e6).toStringAsFixed(0)} MB';
  if (bytes >= 1e3) return '${(bytes / 1e3).toStringAsFixed(0)} KB';
  return '$bytes B';
}
