import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Responsive layout breakpoints for Android, iOS, Web, and macOS.
enum ScreenSizeClass { compact, medium, expanded }

class PlatformLayout {
  PlatformLayout._();

  static ScreenSizeClass of(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    if (width >= 1100) return ScreenSizeClass.expanded;
    if (width >= 780) return ScreenSizeClass.medium;
    return ScreenSizeClass.compact;
  }

  static bool isWide(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= 780;

  static bool get isDesktopOrWeb =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.macOS ||
      defaultTargetPlatform == TargetPlatform.windows ||
      defaultTargetPlatform == TargetPlatform.linux;
}

