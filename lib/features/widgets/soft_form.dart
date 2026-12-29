import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import 'soft_action_button.dart';
import 'soft_surface.dart';

// Общие элементы шторок и форм: заголовок, поле ввода, выбор, переключатель.

/// Единый вид всех шторок.
Future<T?> showSoftSheet<T>(BuildContext context, Widget child) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: AppTheme.softOf(context).background,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) => Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: child,
      ),
    ),
  );
}

/// Шторка подтверждения. Возвращает true, если действие подтверждено.
Future<bool> confirmSoftSheet(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool danger = false,
}) async {
  final result = await showSoftSheet<bool>(
    context,
    Builder(
      builder: (sheetContext) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SoftSheetTitle(title, subtitle: message),
          SoftActionButton(
            variant: danger
                ? SoftActionButtonVariant.secondary
                : SoftActionButtonVariant.primary,
            onPressed: () => Navigator.pop(sheetContext, true),
            child: Text(
              confirmLabel,
              style: danger
                  ? const TextStyle(color: AppTheme.errorColor)
                  : null,
            ),
          ),
          const SizedBox(height: 10),
          SoftActionButton(
            onPressed: () => Navigator.pop(sheetContext, false),
            child: const Text('Отмена'),
          ),
        ],
      ),
    ),
  );
  return result == true;
}

class SoftSheetTitle extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;

  const SoftSheetTitle(this.title, {super.key, this.subtitle, this.trailing});

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: soft.textPrimary,
                  ),
                ),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      subtitle!,
                      style: TextStyle(
                        fontSize: 12,
                        color: soft.textSecondary,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class SoftLabel extends StatelessWidget {
  final String text;

  const SoftLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context);
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 8),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: soft.textPrimary,
        ),
      ),
    );
  }
}

/// Поле ввода приложения.
class SoftField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final String? suffix;
  final IconData? icon;
  final bool autofocus;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;

  const SoftField({
    super.key,
    required this.controller,
    required this.hint,
    this.suffix,
    this.icon,
    this.autofocus = false,
    this.keyboardType,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context);
    return SoftInsetBox(
      radius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: TextField(
        controller: controller,
        autofocus: autofocus,
        keyboardType: keyboardType,
        onChanged: onChanged,
        style: TextStyle(color: soft.textPrimary),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(color: soft.textSecondary),
          suffixText: suffix,
          icon: icon == null ? null : Icon(icon, color: soft.textSecondary),
          border: InputBorder.none,
        ),
      ),
    );
  }
}

/// Кнопка-вариант: выбранная заливается акцентом.
class SoftChoice extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final double horizontal;

  const SoftChoice({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.horizontal = 14,
  });

  @override
  Widget build(BuildContext context) {
    return SoftButton(
      filled: selected,
      onPressed: onTap,
      padding: EdgeInsets.symmetric(horizontal: horizontal, vertical: 10),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 12),
      ),
    );
  }
}

class SoftSwitchRow extends StatelessWidget {
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const SoftSwitchRow({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context);
    return SoftSurface(
      padding: const EdgeInsets.fromLTRB(16, 8, 10, 8),
      radius: 16,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: soft.textPrimary,
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: TextStyle(fontSize: 12, color: soft.textSecondary),
                  ),
              ],
            ),
          ),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}
