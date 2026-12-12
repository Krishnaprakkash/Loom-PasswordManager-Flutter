import 'package:material_ui/material_ui.dart';

/// Progress indicator sized to sit inside a button.
class ButtonSpinner extends StatelessWidget {
  const ButtonSpinner({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox(
        width: 20,
        height: 20,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          semanticsLabel: 'Working',
        ),
      );
}
