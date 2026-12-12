import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../theme/app_theme.dart';

class LoomLogo extends StatelessWidget {
  /// Must match the native splash, which draws the logo 144dp wide.
  static const splashSize = 144.0;
  static const image = AssetImage('assets/icon/splash_logo.png');

  final double size;

  const LoomLogo({super.key, this.size = 112});

  @override
  Widget build(BuildContext context) => Image(
        image: image,
        width: size,
        filterQuality: FilterQuality.medium,
        semanticLabel: 'Loom logo',
      );
}

/// The launch look: the logo at the exact center of a black screen, the same
/// place the native splash draws it, with any controls underneath. Stays black
/// in light mode because the native splash can't know the app's theme.
class LogoScreen extends StatelessWidget {
  final List<Widget> children;

  /// Shown in the top right corner.
  final Widget? action;

  const LogoScreen({super.key, this.children = const [], this.action});

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Theme(
        data: AppTheme.dark,
        child: Scaffold(
          body: LayoutBuilder(
            builder: (context, constraints) => Stack(
              children: [
                const Center(child: LoomLogo(size: LoomLogo.splashSize)),
                Positioned(
                  top: constraints.maxHeight / 2 + LoomLogo.splashSize / 2 + 16,
                  left: 24,
                  right: 24,
                  bottom: 0,
                  child: SafeArea(
                    top: false,
                    child: SingleChildScrollView(
                      child: Column(children: children),
                    ),
                  ),
                ),
                if (action != null)
                  Positioned(
                    top: 0,
                    right: 0,
                    child: SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: action,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
