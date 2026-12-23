import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/core/theme/aura_type.dart';
import 'package:aurafit/widgets/aura_icon.dart';
import 'package:flutter/material.dart';

/// The app's one theme: white, with round blue keys and pale ice cards.
///
/// Every font is bundled, so the app looks the same on every phone. Every
/// text style here comes from [AuraType], never a bare TextStyle, or it would
/// fall back to the phone's font.
///
/// Titles are in Josh's wide letters, or in [tall] ones once Jeet is here.
ThemeData buildAuraTheme({bool tall = false}) {
  const w500 = FontWeight.w500;
  const w600 = FontWeight.w600;
  const w700 = FontWeight.w700;
  const ink = AuraColors.ink;

  TextStyle title(double size, Color color, {double height = 1.18}) =>
      AuraType.title(size, tall: tall, color: color, height: height);

  final textTheme = TextTheme(
    displayLarge: AuraType.tall(96, color: AuraColors.volt),
    displayMedium: AuraType.tall(72, color: AuraColors.volt),
    displaySmall: AuraType.tall(54, color: ink),
    // A page's title, then a card's or a sheet's heading.
    headlineLarge: title(31, AuraColors.volt, height: 1.08),
    headlineMedium: title(26, ink),
    headlineSmall: title(22, ink),
    titleLarge: title(18, ink),
    titleMedium: AuraType.body(16, weight: w600, height: 1.3, color: ink),
    titleSmall: AuraType.body(14.5, weight: w600, height: 1.3, color: ink),
    bodyLarge: AuraType.body(16, color: ink),
    bodyMedium: AuraType.body(14, height: 1.32, color: ink),
    bodySmall: AuraType.body(13, height: 1.3, color: ink),
    labelLarge: AuraType.body(14.5, weight: w600, height: 1.25, color: ink),
    labelMedium: AuraType.body(12.5, weight: w500, height: 1.2, color: ink),
    labelSmall: AuraType.body(12, height: 1.2, color: ink),
  );

  const scheme = ColorScheme.light(
    primary: AuraColors.volt,
    onPrimary: AuraColors.white,
    primaryContainer: AuraColors.ice,
    onPrimaryContainer: ink,
    secondary: AuraColors.volt,
    onSecondary: AuraColors.white,
    secondaryContainer: AuraColors.ice,
    onSecondaryContainer: ink,
    surface: AuraColors.white,
    onSurface: ink,
    onSurfaceVariant: AuraColors.soft,
    surfaceContainerLowest: AuraColors.white,
    surfaceContainerLow: AuraColors.ice,
    surfaceContainer: AuraColors.ice,
    surfaceContainerHigh: AuraColors.ice,
    surfaceContainerHighest: AuraColors.mist,
    outline: AuraColors.hint,
    outlineVariant: AuraColors.mist,
    error: AuraColors.amber,
    onError: AuraColors.white,
    inverseSurface: ink,
    onInverseSurface: AuraColors.white,
    inversePrimary: AuraColors.onInk,
    surfaceTint: Colors.transparent,
  );

  final buttonText = AuraType.body(17, weight: w700, height: 1.25);
  InputBorder outline(Color? color) => RoundFieldBorder(
    borderSide: color == null
        ? BorderSide.none
        : BorderSide(color: color, width: 2.5),
  );
  Color picked(Set<WidgetState> states, Color yes, Color no) =>
      states.contains(WidgetState.selected) ? yes : no;

  return ThemeData(
    useMaterial3: true,
    fontFamily: AuraType.bodyFamily,
    colorScheme: scheme,
    textTheme: textTheme,
    scaffoldBackgroundColor: AuraColors.white,
    splashColor: const Color(0x140628FD),
    highlightColor: Colors.transparent,
    splashFactory: InkSparkle.splashFactory,
    iconTheme: const IconThemeData(color: AuraColors.volt, size: 24),
    appBarTheme: AppBarTheme(
      backgroundColor: AuraColors.white,
      foregroundColor: AuraColors.volt,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleSpacing: 0,
      titleTextStyle: title(21.5, AuraColors.volt),
      iconTheme: const IconThemeData(color: AuraColors.volt),
    ),
    actionIconTheme: ActionIconThemeData(
      backButtonIconBuilder: (_) => const AuraIcon(AuraIcons.back),
      closeButtonIconBuilder: (_) => const AuraIcon(AuraIcons.close),
    ),
    // Every screen slides and fades in the same modern way.
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {TargetPlatform.android: FadeForwardsPageTransitionsBuilder()},
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AuraColors.volt,
        foregroundColor: AuraColors.white,
        minimumSize: const Size.fromHeight(56),
        padding: const EdgeInsets.symmetric(horizontal: 24),
        shape: const StadiumBorder(),
        elevation: 0,
        textStyle: buttonText,
        disabledBackgroundColor: AuraColors.mist,
        disabledForegroundColor: AuraColors.hint,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AuraColors.volt,
        minimumSize: const Size(48, 48),
        shape: const StadiumBorder(),
        textStyle: AuraType.body(16, weight: w600, height: 1.25),
      ),
    ),
    // The second choice: a pale pill.
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: ink,
        backgroundColor: AuraColors.ice,
        minimumSize: const Size.fromHeight(56),
        padding: const EdgeInsets.symmetric(horizontal: 24),
        side: BorderSide.none,
        shape: const StadiumBorder(),
        textStyle: buttonText,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(foregroundColor: AuraColors.volt),
    ),
    // Pale until you're in it, then white with a blue edge.
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: WidgetStateColor.resolveWith(
        (states) => states.contains(WidgetState.focused)
            ? AuraColors.white
            : AuraColors.ice,
      ),
      border: outline(null),
      enabledBorder: outline(null),
      focusedBorder: outline(AuraColors.volt),
      errorBorder: outline(AuraColors.amber),
      focusedErrorBorder: outline(AuraColors.amber),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
      constraints: const BoxConstraints(minHeight: 58),
      labelStyle: AuraType.body(16, color: AuraColors.soft),
      floatingLabelStyle: AuraType.body(
        16,
        weight: w600,
        color: AuraColors.volt,
      ),
      hintStyle: AuraType.body(16, color: AuraColors.hint),
      helperStyle: AuraType.body(14, height: 1.3, color: AuraColors.soft),
      errorStyle: AuraType.body(
        14,
        height: 1.3,
        weight: w500,
        color: AuraColors.amber,
      ),
      errorMaxLines: 3,
      suffixStyle: AuraType.body(16, color: AuraColors.soft),
      prefixIconColor: AuraColors.volt,
      suffixIconColor: AuraColors.volt,
    ),
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: AuraColors.volt,
      selectionColor: Color(0x330628FD),
      selectionHandleColor: AuraColors.volt,
    ),
    cardTheme: const CardThemeData(
      color: AuraColors.ice,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(28)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AuraColors.white,
      barrierColor: AuraColors.veil,
      elevation: 24,
      shadowColor: const Color(0x660628FD),
      insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
      shape: const RoundedRectangleBorder(
        side: BorderSide(color: AuraColors.ice, width: 1.5),
        borderRadius: BorderRadius.all(Radius.circular(32)),
      ),
      titleTextStyle: title(20, ink),
      contentTextStyle: AuraType.body(16, color: AuraColors.soft),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AuraColors.white,
      modalBackgroundColor: AuraColors.white,
      modalBarrierColor: AuraColors.veil,
      elevation: 24,
      modalElevation: 24,
      shadowColor: Color(0x660628FD),
      dragHandleColor: AuraColors.mist,
      dragHandleSize: Size(44, 5),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(36)),
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateColor.resolveWith(
        (states) => picked(states, AuraColors.volt, Colors.transparent),
      ),
      checkColor: const WidgetStatePropertyAll(AuraColors.white),
      side: const BorderSide(color: AuraColors.hint, width: 2),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(6)),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: const WidgetStatePropertyAll(AuraColors.white),
      trackColor: WidgetStateColor.resolveWith(
        (states) => picked(states, AuraColors.volt, const Color(0xFF9AA5D6)),
      ),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      thumbIcon: const WidgetStatePropertyAll(Icon(null)),
    ),
    dividerTheme: const DividerThemeData(
      color: AuraColors.ice,
      thickness: 1,
      space: 1,
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        backgroundColor: AuraColors.ice,
        foregroundColor: AuraColors.soft,
        selectedBackgroundColor: AuraColors.volt,
        selectedForegroundColor: AuraColors.white,
        side: BorderSide.none,
        minimumSize: const Size(0, 48),
        textStyle: AuraType.body(14.5, weight: w600, height: 1.25),
      ),
    ),
    chipTheme: ChipThemeData(
      color: WidgetStateColor.resolveWith(
        (states) => picked(states, AuraColors.volt, AuraColors.ice),
      ),
      side: BorderSide.none,
      shape: const StadiumBorder(),
      showCheckmark: false,
      elevation: 0,
      pressElevation: 0,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 13),
      labelPadding: const EdgeInsets.symmetric(horizontal: 6),
      labelStyle: AuraType.body(14.5, weight: w600, height: 1.25).copyWith(
        color: WidgetStateColor.resolveWith(
          (states) => picked(states, AuraColors.white, ink),
        ),
      ),
    ),
    listTileTheme: ListTileThemeData(
      titleTextStyle: AuraType.body(16, weight: w600, height: 1.3, color: ink),
      subtitleTextStyle: AuraType.body(14, height: 1.3, color: AuraColors.soft),
      iconColor: AuraColors.volt,
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AuraColors.volt,
      linearTrackColor: AuraColors.mist,
      circularTrackColor: Colors.transparent,
    ),
    tooltipTheme: TooltipThemeData(
      textStyle: AuraType.body(13, height: 1.3, color: AuraColors.white),
      decoration: const BoxDecoration(
        color: ink,
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
    ),
    // The one dark thing: what was just done, and Undo.
    snackBarTheme: SnackBarThemeData(
      backgroundColor: ink,
      contentTextStyle: AuraType.body(
        16,
        weight: w600,
        height: 1.3,
        color: AuraColors.white,
      ),
      actionTextColor: AuraColors.onInk,
      elevation: 8,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(24)),
      ),
      behavior: SnackBarBehavior.floating,
      insetPadding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
    ),
  );
}

/// A field's round edge, with the label inside it, not on the line.
class RoundFieldBorder extends InputBorder {
  const RoundFieldBorder({super.borderSide = BorderSide.none});

  static const _radius = BorderRadius.all(Radius.circular(24));

  @override
  bool get isOutline => false;

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(borderSide.width);

  @override
  RoundFieldBorder copyWith({BorderSide? borderSide}) =>
      RoundFieldBorder(borderSide: borderSide ?? this.borderSide);

  @override
  RoundFieldBorder scale(double t) =>
      RoundFieldBorder(borderSide: borderSide.scale(t));

  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) => a is RoundFieldBorder
      ? RoundFieldBorder(
          borderSide: BorderSide.lerp(a.borderSide, borderSide, t),
        )
      : super.lerpFrom(a, t);

  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) => b is RoundFieldBorder
      ? RoundFieldBorder(
          borderSide: BorderSide.lerp(borderSide, b.borderSide, t),
        )
      : super.lerpTo(b, t);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      Path()..addRRect(_radius.toRRect(rect).deflate(borderSide.width));

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) =>
      Path()..addRRect(_radius.toRRect(rect));

  @override
  void paintInterior(
    Canvas canvas,
    Rect rect,
    Paint paint, {
    TextDirection? textDirection,
  }) => canvas.drawRRect(_radius.toRRect(rect), paint);

  @override
  bool get preferPaintInterior => true;

  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    double? gapStart,
    double gapExtent = 0,
    double gapPercentage = 0,
    TextDirection? textDirection,
  }) {
    if (borderSide.style == BorderStyle.none || borderSide.width == 0) return;
    canvas.drawRRect(
      _radius.toRRect(rect).deflate(borderSide.width / 2),
      borderSide.toPaint(),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is RoundFieldBorder && other.borderSide == borderSide;

  @override
  int get hashCode => borderSide.hashCode;
}
