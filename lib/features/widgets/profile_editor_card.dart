import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/services/app_log_service.dart';
import 'family_calendar_widget.dart';
import 'soft_surface.dart';
import 'user_avatar_widget.dart';

class ProfileEditorCard extends StatefulWidget {
  final String name;
  final String role;
  final String birthDate;
  final String login;
  final String password;
  final String pin;
  final String avatarHash;

  /// Показывать ли поле ПИН-кода (если false / отсутствует в БД — скрывается)
  final bool showPinField;
  final bool showBiometricToggle;
  final bool biometricValue;
  final ValueChanged<bool>? onBiometricChanged;

  final List<String> availableRoles;
  final String defaultDisplayName;
  final String loginSubtitleHint;

  final IconData fallbackAvatarIcon;
  final Color accentColor;
  final String roleMode;
  final String gender;
  final DateTime initialBirthDate;
  final DateTime firstBirthDate;
  final DateTime lastBirthDate;

  final bool isSaving;
  final ValueChanged<String> onNameChanged;
  final ValueChanged<String> onRoleChanged;
  final ValueChanged<String> onBirthDateChanged;
  final ValueChanged<String> onLoginChanged;
  final ValueChanged<String> onPasswordChanged;
  final ValueChanged<String>? onPinChanged;
  final ValueChanged<String> onAvatarChanged;
  final VoidCallback onSave;
  final VoidCallback onClose;
  final VoidCallback? onDelete;

  const ProfileEditorCard({
    super.key,
    required this.name,
    required this.role,
    required this.birthDate,
    required this.login,
    required this.password,
    this.pin = '',
    required this.avatarHash,
    this.showPinField = false,
    this.showBiometricToggle = false,
    this.biometricValue = false,
    this.onBiometricChanged,
    required this.availableRoles,
    required this.defaultDisplayName,
    this.loginSubtitleHint = 'Логин не задан',
    required this.fallbackAvatarIcon,
    required this.accentColor,
    this.roleMode = 'parent',
    this.gender = 'boy',
    required this.initialBirthDate,
    required this.firstBirthDate,
    required this.lastBirthDate,
    required this.isSaving,
    required this.onNameChanged,
    required this.onRoleChanged,
    required this.onBirthDateChanged,
    required this.onLoginChanged,
    required this.onPasswordChanged,
    this.onPinChanged,
    required this.onAvatarChanged,
    required this.onSave,
    required this.onClose,
    this.onDelete,
  });

  @override
  State<ProfileEditorCard> createState() => _ProfileEditorCardState();
}

class _ProfileEditorCardState extends State<ProfileEditorCard> {
  final ImagePicker _picker = ImagePicker();

  Future<void> _pickAvatar(ImageSource source) async {
    try {
      final XFile? image = await _picker.pickImage(
        source: source,
        maxWidth: 200,
        maxHeight: 200,
        imageQuality: 70,
      );

      if (image == null) return;

      final bytes = await image.readAsBytes();
      widget.onAvatarChanged(base64Encode(bytes));
    } catch (e, st) {
      AppLogService.error('AVATAR_PICK', 'Не удалось выбрать фото: $e', st);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось выбрать изображение: $e')),
      );
    }
  }

  void _showAvatarOptions() {
    final soft = AppTheme.softOf(
      context,
      role: widget.roleMode,
      gender: widget.gender,
    );

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: soft.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Фото профиля',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: soft.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              SoftSurface(
                radius: 20,
                padding: const EdgeInsets.symmetric(vertical: 4),
                role: widget.roleMode,
                gender: widget.gender,
                child: Column(
                  children: [
                    ListTile(
                      dense: true,
                      leading: Icon(Icons.photo_library_rounded, color: soft.accent),
                      title: Text(
                        'Выбрать из галереи',
                        style: TextStyle(color: soft.textPrimary),
                      ),
                      onTap: () {
                        Navigator.pop(sheetContext);
                        unawaited(_pickAvatar(ImageSource.gallery));
                      },
                    ),
                    ListTile(
                      dense: true,
                      leading: Icon(Icons.camera_alt_rounded, color: soft.accent),
                      title: Text(
                        'Сделать фото',
                        style: TextStyle(color: soft.textPrimary),
                      ),
                      onTap: () {
                        Navigator.pop(sheetContext);
                        unawaited(_pickAvatar(ImageSource.camera));
                      },
                    ),
                    if (widget.avatarHash.isNotEmpty)
                      ListTile(
                        dense: true,
                        leading: const Icon(
                          Icons.delete_outline_rounded,
                          color: AppTheme.errorColor,
                        ),
                        title: const Text(
                          'Удалить фото',
                          style: TextStyle(color: AppTheme.errorColor),
                        ),
                        onTap: () {
                          Navigator.pop(sheetContext);
                          widget.onAvatarChanged('');
                        },
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _editTextField({
    required String title,
    required String currentValue,
    required ValueChanged<String> onApply,
    bool isPin = false,
    bool obscure = false,
  }) {
    final soft = AppTheme.softOf(
      context,
      role: widget.roleMode,
      gender: widget.gender,
    );
    final controller = TextEditingController(text: currentValue);

    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: soft.background,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          title,
          style: TextStyle(fontSize: 18, color: soft.textPrimary),
        ),
        content: SoftInsetBox(
          radius: 14,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          role: widget.roleMode,
          gender: widget.gender,
          child: TextField(
            controller: controller,
            autofocus: true,
            obscureText: obscure,
            keyboardType: isPin ? TextInputType.number : TextInputType.text,
            inputFormatters: isPin
                ? [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(4),
                  ]
                : null,
            style: TextStyle(color: soft.textPrimary),
            decoration: InputDecoration(
              border: InputBorder.none,
              hintText: isPin ? '4 цифры (например, 1234)' : 'Введите значение',
              hintStyle: TextStyle(color: soft.textSecondary),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('Отмена', style: TextStyle(color: soft.textSecondary)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: widget.accentColor),
            onPressed: () {
              final val = controller.text.trim();
              if (isPin && val.isNotEmpty && val.length != 4) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('ПИН-код должен состоять из 4 цифр'),
                  ),
                );
                return;
              }
              onApply(val);
              Navigator.pop(dialogContext);
            },
            child: const Text('Готово'),
          ),
        ],
      ),
    ).whenComplete(controller.dispose);
  }

  void _editRole() {
    final soft = AppTheme.softOf(
      context,
      role: widget.roleMode,
      gender: widget.gender,
    );

    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: soft.background,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Роль в семье',
          style: TextStyle(fontSize: 18, color: soft.textPrimary),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: widget.availableRoles.map((roleOption) {
            final selected = widget.role == roleOption;
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SoftSurface(
                radius: 14,
                activeAccent: selected,
                role: widget.roleMode,
                gender: widget.gender,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                onTap: () {
                  widget.onRoleChanged(roleOption);
                  Navigator.pop(dialogContext);
                },
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        roleOption,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: selected ? soft.onAccent : soft.textPrimary,
                        ),
                      ),
                    ),
                    if (selected)
                      Icon(Icons.check_rounded, color: soft.onAccent, size: 18),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Future<void> _editBirthDate() async {
    DateTime resolvedInitial = widget.initialBirthDate;
    final parts = widget.birthDate.split('.');
    if (parts.length == 3) {
      final d = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      final y = int.tryParse(parts[2]);
      if (d != null && m != null && y != null) {
        resolvedInitial = DateTime(y, m, d);
      }
    }

    final picked = await FamilyCalendarWidget.showPickerDialog(
      context: context,
      initialDate: resolvedInitial,
      firstDate: widget.firstBirthDate,
      lastDate: widget.lastBirthDate,
      title: 'Дата рождения',
    );
    if (picked != null && mounted) {
      final d = picked.day.toString().padLeft(2, '0');
      final m = picked.month.toString().padLeft(2, '0');
      widget.onBirthDateChanged('$d.$m.${picked.year}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(
      context,
      role: widget.roleMode,
      gender: widget.gender,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SoftSurface(
          radius: 24,
          padding: const EdgeInsets.all(16),
          role: widget.roleMode,
          gender: widget.gender,
          child: Row(
            children: [
              GestureDetector(
                onTap: _showAvatarOptions,
                child: Stack(
                  alignment: Alignment.bottomRight,
                  children: [
                    UserAvatarWidget(
                      avatarBase64: widget.avatarHash,
                      radius: 36,
                      fallbackIcon: widget.fallbackAvatarIcon,
                      fallbackBackgroundColor: soft.panelSurface,
                      fallbackIconColor: soft.accent,
                      borderWidth: 2,
                      borderColor: soft.accent.withValues(alpha: 0.45),
                      role: widget.roleMode,
                      gender: widget.gender,
                    ),
                    Container(
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        color: soft.accent,
                        shape: BoxShape.circle,
                        border: Border.all(color: soft.surface, width: 2),
                      ),
                      child: Icon(
                        Icons.camera_alt_rounded,
                        size: 13,
                        color: soft.onAccent,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.name.isNotEmpty
                          ? widget.name
                          : widget.defaultDisplayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: soft.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      widget.role,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: soft.accent,
                      ),
                    ),
                    if (widget.birthDate.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        widget.birthDate,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: soft.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (widget.onDelete != null)
                SoftSurface(
                  radius: 14,
                  padding: EdgeInsets.zero,
                  role: widget.roleMode,
                  gender: widget.gender,
                  borderColor: AppTheme.errorColor.withValues(alpha: 0.45),
                  onTap: widget.isSaving ? null : widget.onDelete,
                  child: const SizedBox(
                    width: 38,
                    height: 38,
                    child: Icon(
                      Icons.delete_outline_rounded,
                      color: AppTheme.errorColor,
                      size: 20,
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SoftSurface(
          radius: 24,
          padding: const EdgeInsets.symmetric(vertical: 6),
          role: widget.roleMode,
          gender: widget.gender,
          child: Column(
            children: [
              _buildCompactRow(
                soft: soft,
                icon: Icons.person_outline_rounded,
                title: 'Имя',
                value: widget.name.isNotEmpty ? widget.name : 'Не указано',
                onTap: () => _editTextField(
                  title: 'Изменить имя',
                  currentValue: widget.name,
                  onApply: widget.onNameChanged,
                ),
              ),
              _divider(soft),
              _buildCompactRow(
                soft: soft,
                icon: Icons.family_restroom_rounded,
                title: 'Роль в семье',
                value: widget.role,
                onTap: _editRole,
              ),
              _divider(soft),
              _buildCompactRow(
                soft: soft,
                icon: Icons.cake_outlined,
                title: 'Дата рождения',
                value: widget.birthDate.isNotEmpty
                    ? widget.birthDate
                    : 'Не указана',
                onTap: () => unawaited(_editBirthDate()),
              ),
              _divider(soft),
              _buildCompactRow(
                soft: soft,
                icon: Icons.alternate_email_rounded,
                title: 'Логин',
                value: widget.login.isNotEmpty
                    ? widget.login
                    : widget.loginSubtitleHint,
                highlightEmpty: widget.login.isEmpty,
                onTap: () => _editTextField(
                  title: 'Задать логин',
                  currentValue: widget.login,
                  onApply: widget.onLoginChanged,
                ),
              ),
              _divider(soft),
              _buildCompactRow(
                soft: soft,
                icon: Icons.lock_outline_rounded,
                title: 'Пароль',
                value: widget.password.isNotEmpty
                    ? '•' * widget.password.length
                    : 'Нажмите, чтобы задать',
                highlightEmpty: widget.password.isEmpty,
                onTap: () => _editTextField(
                  title: 'Задать пароль',
                  currentValue: widget.password,
                  obscure: true,
                  onApply: widget.onPasswordChanged,
                ),
              ),
              if (widget.showPinField) ...[
                _divider(soft),
                _buildCompactRow(
                  soft: soft,
                  icon: Icons.pin_outlined,
                  title: 'ПИН-код (4 цифры)',
                  value: widget.pin.isNotEmpty
                      ? '•••• (установлен)'
                      : 'Для быстрого входа',
                  highlightEmpty: widget.pin.isEmpty,
                  onTap: () => _editTextField(
                    title: 'Быстрый ПИН-код',
                    currentValue: widget.pin,
                    isPin: true,
                    onApply: (v) => widget.onPinChanged?.call(v),
                  ),
                ),
              ],
              if (widget.showBiometricToggle &&
                  widget.onBiometricChanged != null) ...[
                _divider(soft),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.fingerprint_rounded,
                        color: soft.accent,
                        size: 22,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Вход по отпечатку / Face ID',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: soft.textPrimary,
                              ),
                            ),
                            Text(
                              'Быстрая разблокировка родительской панели',
                              style: TextStyle(
                                fontSize: 12,
                                color: soft.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch.adaptive(
                        value: widget.biometricValue,
                        activeTrackColor: soft.accent,
                        onChanged:
                            widget.isSaving ? null : widget.onBiometricChanged,
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 18),
        SoftButton(
          filled: true,
          radius: 18,
          role: widget.roleMode,
          gender: widget.gender,
          onPressed: widget.isSaving ? null : widget.onSave,
          child: Center(
            child: widget.isSaving
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: soft.onAccent,
                    ),
                  )
                : const Text('Сохранить'),
          ),
        ),
        const SizedBox(height: 10),
        SoftButton(
          radius: 18,
          role: widget.roleMode,
          gender: widget.gender,
          onPressed: widget.isSaving ? null : widget.onClose,
          child: const Center(child: Text('Закрыть')),
        ),
      ],
    );
  }

  Widget _divider(SoftThemeExtension soft) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Divider(
        height: 1,
        color: soft.shadowDark.withValues(alpha: soft.isDark ? 0.45 : 0.22),
      ),
    );
  }

  Widget _buildCompactRow({
    required SoftThemeExtension soft,
    required IconData icon,
    required String title,
    required String value,
    required VoidCallback onTap,
    bool highlightEmpty = false,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        child: Row(
          children: [
            Icon(icon, size: 20, color: soft.accent),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: soft.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: highlightEmpty
                          ? AppTheme.warningColor
                          : soft.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: soft.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}