import 'package:material_ui/material_ui.dart';
import '../../core/widgets/theme_toggle_button.dart';

/// Centered column for the sign-in screens. Scrolls when large text or the
/// keyboard leaves too little height.
class AuthScaffold extends StatelessWidget {
  final List<Widget> children;

  const AuthScaffold({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            Center(
              child: SingleChildScrollView(
                // Keeps the content clear of the toggle when it scrolls.
                padding: const EdgeInsets.fromLTRB(24, 56, 24, 24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child:
                      Column(mainAxisSize: MainAxisSize.min, children: children),
                ),
              ),
            ),
            const Positioned(top: 8, right: 8, child: ThemeToggleButton()),
          ],
        ),
      ),
    );
  }
}
