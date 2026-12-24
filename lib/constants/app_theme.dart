import 'package:flutter/material.dart';

import 'app_colors.dart';

class AppTheme {
  const AppTheme._();

  static const fontFamily = 'IBMPlexSansKR';

  /// 점수처럼 크게 보여 줄 숫자
  static const numberFamily = 'Nunito';

  static ThemeData get light {
    const scheme = ColorScheme.light(
      primary: AppColors.primary,
      primaryContainer: AppColors.lavender,
      onPrimaryContainer: AppColors.deepPurple,
      secondary: AppColors.pink,
      secondaryContainer: AppColors.blush,
      onSecondaryContainer: AppColors.ink,
      onSurface: AppColors.ink,
      onSurfaceVariant: AppColors.sub,
      outline: Color(0xFF93809F),
      outlineVariant: AppColors.line,
      error: AppColors.error,
    );
    const text = TextTheme(
      headlineSmall: TextStyle(
        fontSize: 23,
        height: 1.42,
        fontWeight: FontWeight.w700,
      ),
      titleLarge: TextStyle(fontSize: 25, fontWeight: FontWeight.w700),
      titleMedium: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
      titleSmall: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      bodyLarge: TextStyle(fontSize: 16, height: 1.5),
      bodyMedium: TextStyle(fontSize: 15, height: 1.5),
      bodySmall: TextStyle(fontSize: 14.5, height: 1.5),
      labelLarge: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      labelMedium: TextStyle(fontSize: 12, height: 1.4),
    );
    final ink = text.apply(
      fontFamily: fontFamily,
      bodyColor: AppColors.ink,
      displayColor: AppColors.ink,
    );
    const pill = StadiumBorder();
    const buttonText = TextStyle(
      fontFamily: fontFamily,
      fontSize: 16,
      fontWeight: FontWeight.w700,
    );
    OutlineInputBorder field(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: BorderSide(color: color, width: 1.5),
    );

    return ThemeData(
      useMaterial3: true,
      fontFamily: fontFamily,
      colorScheme: scheme,
      textTheme: ink.copyWith(
        // 목록의 부제와 안내처럼 한 단계 낮은 글
        bodySmall: ink.bodySmall?.copyWith(color: AppColors.sub),
      ),
      scaffoldBackgroundColor: AppColors.lavender,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.lavender,
        foregroundColor: AppColors.ink,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: AppColors.ink,
        ),
      ),
      actionIconTheme: ActionIconThemeData(
        backButtonIconBuilder:
            (_) => const Icon(Icons.arrow_back_ios_new_rounded, size: 22),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 54),
          shape: pill,
          textStyle: buttonText,
        ).copyWith(
          backgroundBuilder:
              (_, states, child) =>
                  states.contains(WidgetState.disabled)
                      ? child ?? const SizedBox.shrink()
                      : DecoratedBox(
                        // 버튼 모양이 배경까지 잘라 주지는 않는다
                        decoration: const ShapeDecoration(
                          gradient: AppColors.button,
                          shape: StadiumBorder(),
                        ),
                        child: child,
                      ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          foregroundColor: AppColors.deepPurple,
          textStyle: buttonText.copyWith(fontSize: 15),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        hintStyle: const TextStyle(color: Color(0xFF85739A)),
        prefixIconColor: const Color(0xFF8B76A3),
        border: field(Colors.transparent),
        enabledBorder: field(Colors.transparent),
        focusedBorder: field(AppColors.primary),
        errorBorder: field(AppColors.error),
        focusedErrorBorder: field(AppColors.error),
        errorMaxLines: 3,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 14,
        ),
      ),
      chipTheme: ChipThemeData(
        color: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected)
                  ? AppColors.primary
                  : Colors.white,
        ),
        side: BorderSide.none,
        shape: const StadiumBorder(),
        showCheckmark: false,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        indicatorColor: Colors.transparent,
        elevation: 0,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontFamily: fontFamily,
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
            color: selected ? AppColors.primary : AppColors.sub,
          );
        }),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.line,
        thickness: 1,
        space: 1,
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.ink,
      ),
    );
  }

  /// 연보라 바탕 위의 흰 버튼처럼 한 단계 낮은 동작.
  static ButtonStyle quietButton(
    Color background, {
    Color foreground = AppColors.deepPurple,
  }) => FilledButton.styleFrom(
    backgroundColor: background,
    foregroundColor: foreground,
  ).copyWith(
    // 기본 버튼의 그라데이션을 덮는다
    backgroundBuilder: (_, _, child) => child ?? const SizedBox.shrink(),
  );
}
