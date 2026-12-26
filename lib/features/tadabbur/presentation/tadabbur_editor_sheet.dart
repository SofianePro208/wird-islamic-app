import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../quran/domain/quran_entities.dart';
import '../domain/tadabbur_entities.dart';
import 'tadabbur_providers.dart';

/// Opens a Bottom Sheet to create or edit a personal Tadabbur reflection note.
Future<void> showTadabburEditorSheet(
  BuildContext context, {
  required AyahEntry ayah,
  TadabburNote? existing,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => _TadabburEditorSheet(ayah: ayah, existing: existing),
  );
}

class _TadabburEditorSheet extends ConsumerStatefulWidget {
  const _TadabburEditorSheet({required this.ayah, this.existing});

  final AyahEntry ayah;
  final TadabburNote? existing;

  @override
  ConsumerState<_TadabburEditorSheet> createState() =>
      _TadabburEditorSheetState();
}

class _TadabburEditorSheetState extends ConsumerState<_TadabburEditorSheet> {
  late final TextEditingController _contentController;
  late final TextEditingController _customTagController;
  late final Set<String> _selectedTags;

  @override
  void initState() {
    super.initState();
    _contentController = TextEditingController(
      text: widget.existing?.content ?? '',
    );
    _customTagController = TextEditingController();
    _selectedTags = <String>{...?widget.existing?.tags};
  }

  @override
  void dispose() {
    _contentController.dispose();
    _customTagController.dispose();
    super.dispose();
  }

  void _addCustomTag() {
    final tag = _customTagController.text.trim();
    if (tag.isEmpty) return;
    setState(() {
      _selectedTags.add(tag);
      _customTagController.clear();
    });
  }

  Future<void> _save() async {
    final text = _contentController.text.trim();
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('يرجى كتابة ملاحظتك أو تدبرك أولاً.')),
      );
      return;
    }
    await ref
        .read(tadabburNotesProvider.notifier)
        .addOrUpdate(
          id: widget.existing?.id,
          riwayah: widget.ayah.riwayah,
          surahId: widget.ayah.surahId,
          surahNameAr: widget.ayah.surahNameAr,
          ayahNumber: widget.ayah.ayahNumber,
          pageNumber: widget.ayah.pageNumber,
          content: text,
          tags: _selectedTags.toList(growable: false),
        );
    if (!mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('تم حفظ ملاحظة التدبر.')));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ayah = widget.ayah;
    final allTags = <String>{
      ...TadabburNote.presetTags,
      ..._selectedTags,
    }.toList(growable: false);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        4,
        16,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.existing == null ? 'إضافة ملاحظة وتدبر' : 'تعديل التدبر',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 6),
            Text(
              'سورة ${ayah.surahNameAr} • آية ${ayah.ayahNumber} • صفحة ${ayah.pageNumber}',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            Text(
              ayah.textUthmani,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: ayah.riwayah == QuranRiwayah.warsh
                    ? AppConstants.warshFontFamily
                    : AppConstants.quranFontFamily,
                fontSize: 19,
                height: 1.9,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _contentController,
              maxLines: 4,
              minLines: 3,
              decoration: const InputDecoration(
                labelText: 'اكتب تدبرك أو الفائدة المستخلصة...',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            Text('الوسوم', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final tag in allTags)
                  FilterChip(
                    label: Text(tag),
                    selected: _selectedTags.contains(tag),
                    onSelected: (selected) => setState(() {
                      if (selected) {
                        _selectedTags.add(tag);
                      } else {
                        _selectedTags.remove(tag);
                      }
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _customTagController,
                    decoration: const InputDecoration(
                      labelText: 'وسم مخصص',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onSubmitted: (_) => _addCustomTag(),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: _addCustomTag,
                  child: const Text('إضافة'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.save_outlined),
              label: const Text('حفظ التدبر'),
            ),
          ],
        ),
      ),
    );
  }
}
