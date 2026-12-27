import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/wird_theme.dart';
import '../domain/privacy_lock_entities.dart';
import 'privacy_lock_providers.dart';

/// Settings screen for Biometric / SHA-256 salted PIN privacy lock covering
/// Worship Tracker, Qada Tracker, and Tadabbur Notes.
class PrivacyLockSettingsScreen extends ConsumerWidget {
  const PrivacyLockSettingsScreen({super.key});

  Future<String?> _promptNewPin(
    BuildContext context, {
    required String title,
  }) async {
    final pinCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    String? error;
    try {
      return await showDialog<String>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: Text(title),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: pinCtrl,
                    keyboardType: TextInputType.number,
                    obscureText: true,
                    maxLength: 6,
                    textDirection: TextDirection.ltr,
                    decoration: const InputDecoration(
                      labelText: 'أدخل رمز PIN (4–6 أرقام)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: confirmCtrl,
                    keyboardType: TextInputType.number,
                    obscureText: true,
                    maxLength: 6,
                    textDirection: TextDirection.ltr,
                    decoration: const InputDecoration(
                      labelText: 'تأكيد رمز PIN',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('إلغاء'),
              ),
              FilledButton(
                onPressed: () {
                  final p = pinCtrl.text.trim();
                  final c = confirmCtrl.text.trim();
                  if (!PinCrypto.isValidPin(p)) {
                    setDialogState(
                      () => error = 'يجب أن يتكوّن الرمز من 4 إلى 6 أرقام.',
                    );
                    return;
                  }
                  if (p != c) {
                    setDialogState(() => error = 'الرمزان غير متطابقين.');
                    return;
                  }
                  Navigator.of(dialogContext).pop(p);
                },
                child: const Text('حفظ'),
              ),
            ],
          ),
        ),
      );
    } finally {
      pinCtrl.dispose();
      confirmCtrl.dispose();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final state = ref.watch(privacyLockProvider);
    final notifier = ref.read(privacyLockProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('قفل الخصوصية للعبادات')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          Card(
            child: SwitchListTile(
              secondary: Icon(
                state.config.enabled
                    ? Icons.lock_rounded
                    : Icons.lock_open_rounded,
                color: theme.colorScheme.primary,
              ),
              title: Text(
                'تفعيل قفل الخصوصية',
                style: theme.textTheme.titleSmall,
              ),
              subtitle: const Text(
                'يُحفظ رمز PIN مشفّراً بـ SHA-256 + Salt ولا يُصدَّر في النسخ الاحتياطية أبداً.',
              ),
              value: state.config.enabled && state.hasPin,
              onChanged: (enabled) async {
                if (enabled) {
                  final pin = await _promptNewPin(
                    context,
                    title: 'تعيين رمز PIN الاحتياطي',
                  );
                  if (pin != null) {
                    await notifier.enableWithPin(pin);
                  }
                } else {
                  await notifier.disableLock();
                }
              },
            ),
          ),
          const SizedBox(height: 12),
          if (state.config.enabled && state.hasPin) ...[
            Card(
              child: Column(
                children: [
                  SwitchListTile(
                    title: const Text('استخدام البصمة / الوجه'),
                    subtitle: const Text('مع بقاء رمز PIN كبديل احتياطي آمن.'),
                    value: state.config.biometricEnabled,
                    onChanged: (v) => unawaited(
                      notifier.updateConfig(
                        state.config.copyWith(biometricEnabled: v),
                      ),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.pin_outlined),
                    title: const Text('تغيير رمز PIN'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () async {
                      final pin = await _promptNewPin(
                        context,
                        title: 'تغيير رمز PIN',
                      );
                      if (pin != null && context.mounted) {
                        await notifier.changePin(pin);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('تم تحديث رمز PIN بنجاح.'),
                            ),
                          );
                        }
                      }
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('الأقسام المحمية', style: theme.textTheme.titleSmall),
                    const SizedBox(height: 6),
                    for (final section in PrivacySection.values)
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(section.labelAr),
                        value: state.config.lockedSections.contains(section),
                        onChanged: (checked) {
                          final next = Set<PrivacySection>.from(
                            state.config.lockedSections,
                          );
                          if (checked == true) {
                            next.add(section);
                          } else {
                            next.remove(section);
                          }
                          unawaited(
                            notifier.updateConfig(
                              state.config.copyWith(lockedSections: next),
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'مهلة إعادة القفل التلقائي',
                      style: theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        for (final timeout in PrivacyLockTimeout.values)
                          ChoiceChip(
                            label: Text(timeout.labelAr),
                            selected: state.config.timeout == timeout,
                            onSelected: (_) => unawaited(
                              notifier.updateConfig(
                                state.config.copyWith(timeout: timeout),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ] else
            Card(
              color: ext.subtleBadgeSurface,
              child: const Padding(
                padding: EdgeInsets.all(14),
                child: Text(
                  'عند التفعيل، سيطلب التطبيق بصمتك أو رمز PIN قبل عرض متتبع العبادات أو متتبع القضاء أو دفتر التدبر لحماية خصوصيتك.',
                ),
              ),
            ),
        ],
      ),
    );
  }
}
