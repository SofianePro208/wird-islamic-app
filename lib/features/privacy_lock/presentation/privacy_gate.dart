import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/wird_theme.dart';
import '../domain/privacy_lock_entities.dart';
import 'privacy_lock_providers.dart';

/// Wraps any private section screen and prompts for Biometric / PIN unlock
/// whenever the section is locked.
class PrivacyGate extends ConsumerStatefulWidget {
  const PrivacyGate({super.key, required this.section, required this.child});

  final PrivacySection section;
  final Widget child;

  @override
  ConsumerState<PrivacyGate> createState() => _PrivacyGateState();
}

class _PrivacyGateState extends ConsumerState<PrivacyGate> {
  final TextEditingController _pinController = TextEditingController();
  String? _error;
  bool _bioAttempted = false;

  @override
  void dispose() {
    _pinController.dispose();
    super.dispose();
  }

  Future<void> _tryBiometric() async {
    final ok = await ref
        .read(privacyLockProvider.notifier)
        .unlockWithBiometric();
    if (!mounted) return;
    if (!ok) {
      setState(() => _error = 'تعذّر التحقق بالبصمة، يمكنك استخدام رمز PIN.');
    }
  }

  void _verifyPin() {
    final ok = ref
        .read(privacyLockProvider.notifier)
        .unlockWithPin(_pinController.text.trim());
    if (ok) {
      _pinController.clear();
      setState(() => _error = null);
    } else {
      setState(() => _error = 'رمز PIN غير صحيح. حاول مجدداً.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final lockState = ref.watch(privacyLockProvider);
    if (!lockState.isSectionBlocked(widget.section)) {
      return widget.child;
    }

    if (!_bioAttempted && lockState.config.biometricEnabled) {
      _bioAttempted = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(_tryBiometric());
        }
      });
    }

    final theme = Theme.of(context);
    final ext = context.wirdColors;

    return Scaffold(
      appBar: AppBar(title: Text(widget.section.labelAr)),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: ext.subtleBadgeSurface,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.lock_outline_rounded,
                    size: 40,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'قسم محمي بقفل الخصوصية',
                  style: theme.textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  'أدخل رمز PIN أو استخدم البصمة لفتح ${widget.section.labelAr}.',
                  style: theme.textTheme.bodyMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 260),
                  child: TextField(
                    controller: _pinController,
                    keyboardType: TextInputType.number,
                    obscureText: true,
                    maxLength: 6,
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.ltr,
                    decoration: const InputDecoration(
                      labelText: 'رمز PIN (4–6 أرقام)',
                      border: OutlineInputBorder(),
                    ),
                    onSubmitted: (_) => _verifyPin(),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    _error!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
                const SizedBox(height: 14),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: _verifyPin,
                      icon: const Icon(Icons.lock_open_rounded),
                      label: const Text('فتح بالرمز'),
                    ),
                    if (lockState.config.biometricEnabled)
                      OutlinedButton.icon(
                        onPressed: _tryBiometric,
                        icon: const Icon(Icons.fingerprint_rounded),
                        label: const Text('البصمة'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
