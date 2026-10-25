import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:password_vault/features/vault/widgets/pin_dots_indicator.dart';
import '../../core/crypto/sodium_provider.dart';
import '../../core/crypto/secure_cache_service.dart';
import '../../core/theme/app_theme.dart';
import '../vault/services/unlock_service.dart';
import '../../core/theme/theme_provider.dart';

class PinUnlockScreen extends ConsumerStatefulWidget {
  const PinUnlockScreen({super.key});

  @override
  ConsumerState<PinUnlockScreen> createState() => _PinUnlockScreenState();
}

class _PinUnlockScreenState extends ConsumerState<PinUnlockScreen>
    with WidgetsBindingObserver {
  final _pinController = TextEditingController();
  final _focusNode = FocusNode();
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _showKeyboard());
    Future.delayed(const Duration(milliseconds: 350), () {
      if (mounted) _showKeyboard();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _showKeyboard();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pinController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _showKeyboard() {
    _focusNode.requestFocus();
    SystemChannels.textInput.invokeMethod('TextInput.show');
  }

  Future<void> _handleVerify() async {
    final sodium = await ref.read(sodiumProvider.future);
    final cache = SecureCacheService();
    final ok = await cache.verifyPin(_pinController.text, sodium);

    if (!mounted) return;

    if (ok) {
      final session = await cache.readCachedSession(sodium);
      if (session == null) {
        if (!mounted) return;
        Navigator.of(context).pushReplacementNamed('/login');
        return;
      }

      final result = UnlockResult(
        session.identityKeyPair,
        session.vaultKey,
        session.vaultId,
      );

      if (!mounted) return;
      Navigator.of(context).pushReplacementNamed('/vault', arguments: result);
      return;
    }

    final stillHasSession = await cache.hasCachedSession();
    if (!stillHasSession) {
      if (!mounted) return;
      Navigator.of(context).pushReplacementNamed('/login');
      return;
    }

    final remaining = await cache.remainingAttempts();
    setState(() {
      _error = 'Incorrect PIN. $remaining attempts left.';
      _pinController.clear();
    });
  }

  void _onChanged(String value) {
    setState(() => _error = null);
    if (value.length == 4) {
      _handleVerify();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            Positioned(
              top: 8,
              right: 8,
              child: Consumer(
                builder: (context, ref, _) {
                  final mode = ref.watch(themeModeProvider);
                  return IconButton(
                    icon: Icon(
                      mode == ThemeMode.dark
                          ? Icons.light_mode
                          : Icons.dark_mode,
                    ),
                    onPressed: () =>
                        ref.read(themeModeProvider.notifier).toggle(),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Loom', style: AppTheme.logoStyle(context)),
                    const SizedBox(height: 8),
                    const Text('Enter PIN', style: TextStyle(fontSize: 16)),
                    const SizedBox(height: 32),
                    GestureDetector(
                      onTap: _showKeyboard,
                      child: ValueListenableBuilder(
                        valueListenable: _pinController,
                        builder: (context, value, _) {
                          return PinDotsIndicator(
                            length: 4,
                            filledCount: value.text.length,
                          );
                        },
                      ),
                    ),
                    SizedBox(
                      width: 1,
                      height: 1,
                      child: Opacity(
                        opacity: 0,
                        child: TextField(
                          controller: _pinController,
                          focusNode: _focusNode,
                          autofocus: true,
                          keyboardType: TextInputType.number,
                          maxLength: 4,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          decoration: const InputDecoration(
                            counterText: '',
                            border: InputBorder.none,
                          ),
                          onChanged: _onChanged,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: _showKeyboard,
                      child: const Text('Tap to open keyboard'),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 16),
                      Text(_error!, style: const TextStyle(color: Colors.red)),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}