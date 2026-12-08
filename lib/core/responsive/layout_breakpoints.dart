import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Viewport breakpoints for NeighborHub.
///
/// Website chrome is used only on **Flutter Web** at tablet/desktop widths.
/// Native Android/iOS always keep the existing mobile application UI.
abstract final class LayoutBreakpoints {
  static const double mobileMax = 767;
  static const double tabletMin = 768;
  static const double desktopMin = 1024;
  static const double wideMin = 1440;

  /// Full top-nav chrome. Narrower web widths use the same site with a menu.
  static const double websiteChromeMin = 900;

  static double widthOf(BuildContext context) =>
      MediaQuery.sizeOf(context).width;

  static bool isMobile(BuildContext context) =>
      widthOf(context) <= mobileMax;

  static bool isTablet(BuildContext context) {
    final w = widthOf(context);
    return w >= tabletMin && w < desktopMin;
  }

  static bool isDesktop(BuildContext context) =>
      widthOf(context) >= desktopMin;

  /// Flutter Web always uses the website shell. It reflows with the viewport.
  /// Native Android/iOS stay on the mobile app shell.
  static bool useWebsiteLayout(BuildContext context) => kIsWeb;

  /// Max width for primary website content columns.
  static double contentMaxWidth(BuildContext context) {
    final w = widthOf(context);
    if (w >= wideMin) return 1200;
    if (w >= desktopMin) return 1080;
    if (w >= tabletMin) return 920;
    return w;
  }

  /// Side inset that shrinks on narrow phones and grows on desktop.
  static double pagePadding(double width) {
    if (width >= desktopMin) return 24;
    if (width >= 600) return 20;
    if (width >= 360) return 16;
    return 12;
  }

  /// 1 column on phones, 2 on tablets, [wideColumns] on desktop.
  static int gridColumns(
    double width, {
    int wideColumns = 3,
    double twoColumnMin = 640,
  }) {
    if (width >= desktopMin) return wideColumns;
    if (width >= twoColumnMin) return 2;
    return 1;
  }
}
