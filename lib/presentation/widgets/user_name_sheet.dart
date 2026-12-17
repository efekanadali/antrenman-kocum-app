// lib/presentation/widgets/user_name_sheet.dart

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:calisthenics_app/presentation/providers/user_name_provider.dart';
import 'package:calisthenics_app/presentation/theme/app_theme.dart';
import 'package:calisthenics_app/presentation/widgets/ui/ui.dart';

/// Profil'den adı düzenleme penceresini açar. Kaydedilen ad
/// [userNameProvider] üzerinden `SharedPreferences`'a yazılır.
Future<void> showUserNameEditDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const UserNameEditDialog(),
  );
}

/// Ad düzenleme penceresi: tek metin alanı, Kaydet ve Temizle.
class UserNameEditDialog extends ConsumerStatefulWidget {
  const UserNameEditDialog({super.key});

  @override
  ConsumerState<UserNameEditDialog> createState() => _UserNameEditDialogState();
}

class _UserNameEditDialogState extends ConsumerState<UserNameEditDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    final stored = ref.read(userNameProvider);
    final initial = stored ?? ref.read(linkedAccountNameProvider) ?? '';
    _controller = TextEditingController(text: initial.trim());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save(String? value) async {
    await ref.read(userNameProvider.notifier).setName(value);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.control),
      borderSide: BorderSide(color: AppColors.hairline),
    );
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(AppSpace.xl),
      child: Container(
        padding: const EdgeInsets.all(AppSpace.xl),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: AppColors.hairline),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Adın', style: AppText.cardTitle),
            const SizedBox(height: 4),
            Text(
              'Ana Sayfa ve Koç Asistanı sana bu adla hitap eder. Boş '
              'bırakırsan "$kFallbackUserName" kullanılır.',
              style: AppText.bodyMuted,
            ),
            const SizedBox(height: AppSpace.lg),
            TextField(
              key: const ValueKey('profile-name-field'),
              controller: _controller,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              inputFormatters: [
                LengthLimitingTextInputFormatter(kMaxUserNameLength),
              ],
              onSubmitted: _save,
              style: AppText.body,
              decoration: InputDecoration(
                hintText: 'Örn. Efekan',
                hintStyle: AppText.bodyMuted,
                filled: true,
                fillColor: AppColors.background,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                border: border,
                enabledBorder: border,
                focusedBorder: border.copyWith(
                  borderSide: BorderSide(color: AppColors.textHigh),
                ),
              ),
            ),
            const SizedBox(height: AppSpace.lg),
            Row(
              children: [
                Expanded(
                  child: GhostButton(
                    key: const ValueKey('profile-name-clear'),
                    label: 'Temizle',
                    expand: true,
                    onPressed: () => _save(null),
                  ),
                ),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: PrimaryButton(
                    key: const ValueKey('profile-name-save'),
                    label: 'Kaydet',
                    onPressed: () => _save(_controller.text),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
