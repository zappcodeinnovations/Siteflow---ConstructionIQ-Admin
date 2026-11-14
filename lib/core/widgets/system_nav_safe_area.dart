import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Keeps every screen, dialog and bottom sheet above the phone's own
/// navigation buttons / gesture bar.
///
/// Android 15+ (the SDK level this Flutter version targets) draws apps
/// edge-to-edge, so content used to run underneath the system navigation
/// bar (e.g. the last option of the "Add Pin" sheet was hidden behind the
/// back / home buttons). Used once in MaterialApp.builder, this shrinks
/// the whole app by the bottom system inset and paints that strip in
/// [color], with nav-bar icons that stay readable on it. While the
/// keyboard is open the inset is 0, so nothing changes there.
class SystemNavSafeArea extends StatelessWidget {
  const SystemNavSafeArea({super.key, required this.child, required this.color});

  final Widget child;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final lightStrip = ThemeData.estimateBrightnessForColor(color) == Brightness.light;
    return Column(
      children: [
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeBottom: true,
            child: child,
          ),
        ),
        if (bottomInset > 0)
          AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle(
              systemNavigationBarColor: color,
              systemNavigationBarDividerColor: Colors.transparent,
              systemNavigationBarIconBrightness:
                  lightStrip ? Brightness.dark : Brightness.light,
              systemNavigationBarContrastEnforced: false,
            ),
            child: ColoredBox(
              color: color,
              child: SizedBox(height: bottomInset, width: double.infinity),
            ),
          ),
      ],
    );
  }
}
