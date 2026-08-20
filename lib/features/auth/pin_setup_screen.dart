import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:password_vault/features/vault/widgets/pin_dots_indicator.dart';
import '../../core/crypto/sodium_provider.dart';
import '../../core/crypto/secure_cache_service.dart';
import '../../core/theme/app_theme.dart';
import '../vault/services/unlock_service.dart';

class PinSetupScreen extends ConsumerStatefulWidget {
  const PinSetupScreen({super.key});

  @override
  ConsumerState<PinSetupScreen> createState() => _PinSetupScreenState();
}

class _PinSetupScreenState extends ConsumerState<PinSetupScreen> {
  final _pinController = TextEditingController();
  final _confirmController = TextEditingController();
  final _pinFocus = FocusNode();
  final _confirmFocus = FocusNode();
  bool _confirming = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pinFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    _pinController.dispose();
    _confirmController.dispose();
    _pinFocus.dispose();
    _confirmFocus.dispose();
    super.dispose();
  }

  Future<void> _handleSetPin() async {
    final pin = _pinController.text;
    if (pin.length != 4 || int.tryParse(pin) == null) {
      setState(() => _error = 'PIN must be exactly 4 digits.');
      return;
    }
    if (pin != _confirmController.text) {
      setState(() {
        _error = 'PINs do not match.';
        _confirming = false;
        _confirmController.clear();
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _confirmFocus.requestFocus();
      });
      return;
    }

    final sodium = await ref.read(sodiumProvider.future);
    await SecureCacheService().setPin(pin, sodium);

    if (!mounted) return;
    final result =
        ModalRoute.of(context)!.settings.arguments as UnlockResult;
    Navigator.of(context).pushReplacementNamed('/vault', arguments: result);
  }

  void _onPinChanged(String value) {
    setState(() => _error = null);
    if (value.length == 4 && !_confirming) {
      setState(() => _confirming = true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _confirmFocus.requestFocus();
      });
    }
  }

  void _onConfirmChanged(String value) {
    setState(() => _error = null);
    if (value.length == 4) {
      _handleSetPin();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Loom', style: AppTheme.logoStyle(context)),
                const SizedBox(height: 8),
                Text(
                  _confirming ? 'Confirm PIN' : 'Set a 4-Digit PIN',
                  style: const TextStyle(fontSize: 16),
                ),
                const SizedBox(height: 32),
                GestureDetector(
                  onTap: () => (_confirming ? _confirmFocus : _pinFocus)
                      .requestFocus(),
                  child: ValueListenableBuilder(
                    valueListenable:
                        _confirming ? _confirmController : _pinController,
                    builder: (context, value, _) {
                      return PinDotsIndicator(
                        length: 4,
                        filledCount: value.text.length,
                      );
                    },
                  ),
                ),
                Offstage(
                  offstage: true,
                  child: TextField(
                    controller: _pinController,
                    focusNode: _pinFocus,
                    keyboardType: TextInputType.number,
                    maxLength: 4,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    onChanged: _onPinChanged,
                  ),
                ),
                Offstage(
                  offstage: true,
                  child: TextField(
                    controller: _confirmController,
                    focusNode: _confirmFocus,
                    keyboardType: TextInputType.number,
                    maxLength: 4,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    onChanged: _onConfirmChanged,
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  Text(_error!, style: const TextStyle(color: Colors.red)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}