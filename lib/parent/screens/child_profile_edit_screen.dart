import 'dart:async';
import 'dart:convert';

import '../../features/widgets/family_calendar_widget.dart';

import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_theme.dart';
import '../../core/services/app_log_service.dart';
import '../../features/widgets/soft_surface.dart';

class ChildProfileEditScreen extends StatefulWidget {
  final String childId;

  const ChildProfileEditScreen({super.key, required this.childId});

  @override
  State<ChildProfileEditScreen> createState() => _ChildProfileEditScreenState();
}

class _ChildProfileEditScreenState extends State<ChildProfileEditScreen> {
  static const List<String> _availableRoles = ['Сын', 'Дочь'];

  String _name = '';
  String _role = 'Сын';
  String _birthDate = '';
  String _login = '';
  String _password = '';
  String _pin = '';
  String _avatarHash = '';
  bool _hasPinInDb = false;
  bool _obscurePassword = true;
  bool _obscurePin = true;

  String _parentUid = '';
  String _parentPassword = '';

  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadChildData());
  }

  Future<void> _loadChildData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final currentParentUid = prefs.getString('user_uid') ?? '';

      final snapshot = await FirebaseDatabase.instance
          .ref('children/${widget.childId}')
          .get();

      if (snapshot.exists && snapshot.value != null) {
        final data = Map<dynamic, dynamic>.from(snapshot.value as Map);
        final ownerParentUid = currentParentUid.isNotEmpty
            ? currentParentUid
            : (data['parentUid']?.toString() ?? '');

        String parentPwd = '';
        if (ownerParentUid.isNotEmpty) {
          final parentSnap = await FirebaseDatabase.instance
              .ref('users/$ownerParentUid/password')
              .get();
          if (parentSnap.exists && parentSnap.value != null) {
            parentPwd = parentSnap.value.toString();
          }
        }

        final rawRole = data['familyRole']?.toString() ?? 'Сын';
        final hasPin =
            data.containsKey('pin') &&
            data['pin'] != null &&
            data['pin'].toString().isNotEmpty;

        if (!mounted) return;
        setState(() {
          _name = data['name']?.toString() ?? '';
          _role = _availableRoles.contains(rawRole) ? rawRole : 'Сын';
          _birthDate = data['birthDate']?.toString() ?? '';
          _login = data['login']?.toString() ?? '';
          _password = data['password']?.toString() ?? '';
          _avatarHash = data['avatarHash']?.toString() ?? '';
          _hasPinInDb = hasPin;
          _pin = hasPin ? data['pin'].toString() : '';
          _parentUid = ownerParentUid;
          _parentPassword = parentPwd;
          _isLoading = false;
        });
        return;
      }
    } catch (e, st) {
      AppLogService.error(
        'CHILD_PROFILE_LOAD',
        'Ошибка загрузки профиля ребёнка: $e',
        st,
      );
    }

    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _saveChildProfile() async {
    if (_name.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Имя ребёнка не может быть пустым')),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      final updateMap = <String, dynamic>{
        'name': _name.trim(),
        'familyRole': _role,
        'birthDate': _birthDate,
        'login': _login.trim(),
        'password': _password.trim(),
        'avatarHash': _avatarHash,
      };
      if (_hasPinInDb) {
        updateMap['pin'] = _pin.trim();
      }

      await FirebaseDatabase.instance
          .ref('children/${widget.childId}')
          .update(updateMap);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Профиль ребёнка успешно обновлён')),
      );
      Navigator.pop(context);
    } catch (e, st) {
      AppLogService.error(
        'CHILD_PROFILE_SAVE',
        'Ошибка сохранения профиля ребёнка: $e',
        st,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Ошибка сохранения: $e')));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  /// Диалог удаления профиля ребёнка с подтверждением по паролю родителя
  void _confirmDeleteChild() {
    final confirmController = TextEditingController();
    final bool hasParentPassword =
        _parentUid.isNotEmpty && _parentPassword.isNotEmpty;
    final soft = AppTheme.softOf(context);

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: soft.background,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: AppTheme.errorColor),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Удаление профиля ребёнка',
                style: TextStyle(color: soft.textPrimary),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              hasParentPassword
                  ? 'Профиль «$_name» и вся история привязки будут удалены из семьи. Для подтверждения введите пароль родителя:'
                  : 'Профиль «$_name» и вся история привязки будут удалены из семьи. Для подтверждения введите слово УДАЛИТЬ:',
              style: TextStyle(color: soft.textSecondary),
            ),
            const SizedBox(height: 14),
            SoftInsetBox(
              radius: 14,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: TextField(
                controller: confirmController,
                autofocus: true,
                obscureText: hasParentPassword,
                style: TextStyle(color: soft.textPrimary),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  labelText: hasParentPassword
                      ? 'Пароль родителя'
                      : 'Введите УДАЛИТЬ',
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('Отмена', style: TextStyle(color: soft.textSecondary)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.errorColor,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              final entered = confirmController.text.trim();
              if (hasParentPassword) {
                if (entered != _parentPassword) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Неверный пароль родителя!')),
                  );
                  return;
                }
              } else if (entered.toUpperCase() != 'УДАЛИТЬ') {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Введите слово УДАЛИТЬ для подтверждения'),
                  ),
                );
                return;
              }

              Navigator.pop(dialogContext);
              await _performDeleteChild();
            },
            child: const Text('Удалить навсегда'),
          ),
        ],
      ),
    ).whenComplete(confirmController.dispose);
  }

  Future<void> _performDeleteChild() async {
    setState(() => _isSaving = true);
    try {
      await FirebaseDatabase.instance
          .ref('children/${widget.childId}')
          .remove();

      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Профиль ребёнка удалён')));
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (e, st) {
      AppLogService.error(
        'CHILD_PROFILE_DELETE',
        'Ошибка удаления профиля ребёнка: $e',
        st,
      );
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Ошибка при удалении: $e')));
    }
  }

  Future<void> _pickBirthDate() async {
    final now = DateTime.now();
    final initial =
        _parseBirthDate(_birthDate) ?? DateTime(now.year - 10, 1, 1);
    final picked = await FamilyCalendarWidget.showPickerDialog(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: now,
      title: 'Дата рождения ребёнка',
    );
    if (picked == null || !mounted) return;
    final dd = picked.day.toString().padLeft(2, '0');
    final mm = picked.month.toString().padLeft(2, '0');
    setState(() => _birthDate = '$dd.$mm.${picked.year}');
  }

  DateTime? _parseBirthDate(String raw) {
    final parts = raw.trim().split('.');
    if (parts.length != 3) return null;
    final d = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final y = int.tryParse(parts[2]);
    if (d == null || m == null || y == null) return null;
    return DateTime(y, m, d);
  }

  Future<void> _editTextDialog({
    required String title,
    required String initialValue,
    required ValueChanged<String> onApply,
    TextInputType keyboardType = TextInputType.text,
    List<TextInputFormatter>? inputFormatters,
    bool obscureText = false,
  }) async {
    final soft = AppTheme.softOf(context);
    final controller = TextEditingController(text: initialValue);
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: soft.background,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(title, style: TextStyle(color: soft.textPrimary)),
        content: SoftInsetBox(
          radius: 14,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: TextField(
            controller: controller,
            autofocus: true,
            keyboardType: keyboardType,
            inputFormatters: inputFormatters,
            obscureText: obscureText,
            style: TextStyle(color: soft.textPrimary),
            decoration: const InputDecoration(border: InputBorder.none),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('Отмена', style: TextStyle(color: soft.textSecondary)),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            child: const Text('Применить'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result != null && mounted) {
      onApply(result);
    }
  }

  Future<void> _editAvatarDialog() async {
    final soft = AppTheme.softOf(context);
    final controller = TextEditingController(text: _avatarHash);
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: soft.background,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Аватар (base64)',
          style: TextStyle(color: soft.textPrimary),
        ),
        content: SoftInsetBox(
          radius: 14,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: TextField(
            controller: controller,
            maxLines: 4,
            style: TextStyle(color: soft.textPrimary, fontSize: 12),
            decoration: const InputDecoration(
              border: InputBorder.none,
              hintText: 'Вставьте base64 или оставьте пустым',
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, ''),
            child: Text(
              'Сбросить',
              style: TextStyle(color: soft.textSecondary),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('Отмена', style: TextStyle(color: soft.textSecondary)),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('Сохранить'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result != null && mounted) {
      setState(() => _avatarHash = result);
    }
  }

  Uint8List? _decodeAvatarBytes(String raw) {
    if (raw.trim().isEmpty) return null;
    try {
      final cleaned = raw.contains(',') ? raw.split(',').last : raw;
      return base64Decode(cleaned.trim());
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final gender = AppTheme.resolveGenderFromRole(_role);
    final soft = AppTheme.softOf(context, role: 'child', gender: gender);
    final avatarBytes = _decodeAvatarBytes(_avatarHash);
    final displayName = _name.trim().isEmpty ? 'Ребёнок' : _name.trim();
    final displayBirthDate = _birthDate.trim().isEmpty
        ? 'Не указана'
        : _birthDate.trim();

    return Scaffold(
      backgroundColor: soft.background,
      body: SafeArea(
        child: _isLoading
            ? Center(child: CircularProgressIndicator(color: soft.accent))
            : Column(
                children: [
                  _TopProfileBar(
                    title: 'Профиль ребёнка',
                    role: 'child',
                    gender: gender,
                    onDelete: _isSaving ? null : _confirmDeleteChild,
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _IdentityPanel(
                            name: displayName,
                            role: _role,
                            birthDate: displayBirthDate,
                            avatarBytes: avatarBytes,
                            gender: gender,
                            onAvatarTap: _editAvatarDialog,
                          ),
                          const SizedBox(height: 16),
                          _SettingsPanel(
                            name: _name,
                            role: _role,
                            gender: gender,
                            availableRoles: _availableRoles,
                            birthDate: _birthDate,
                            login: _login,
                            password: _password,
                            obscurePassword: _obscurePassword,
                            showPinField: _hasPinInDb,
                            pin: _pin,
                            obscurePin: _obscurePin,
                            onNameTap: () => _editTextDialog(
                              title: 'Имя',
                              initialValue: _name,
                              onApply: (v) => setState(() => _name = v),
                            ),
                            onRoleChanged: (role) =>
                                setState(() => _role = role),
                            onBirthDateTap: _pickBirthDate,
                            onLoginTap: () => _editTextDialog(
                              title: 'Логин',
                              initialValue: _login,
                              keyboardType: TextInputType.emailAddress,
                              onApply: (v) => setState(() => _login = v),
                            ),
                            onPasswordTap: () => _editTextDialog(
                              title: 'Пароль',
                              initialValue: _password,
                              obscureText: _obscurePassword,
                              onApply: (v) => setState(() => _password = v),
                            ),
                            onToggleObscurePassword: () => setState(
                              () => _obscurePassword = !_obscurePassword,
                            ),
                            onPinTap: () => _editTextDialog(
                              title: 'ПИН-код (4 цифры)',
                              initialValue: _pin,
                              keyboardType: TextInputType.number,
                              obscureText: _obscurePin,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(4),
                              ],
                              onApply: (v) => setState(() => _pin = v),
                            ),
                            onToggleObscurePin: () =>
                                setState(() => _obscurePin = !_obscurePin),
                          ),
                          const SizedBox(height: 18),
                          SoftButton(
                            filled: true,
                            radius: 18,
                            role: 'child',
                            gender: gender,
                            onPressed: _isSaving ? null : _saveChildProfile,
                            child: Center(
                              child: _isSaving
                                  ? SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                        color: soft.onAccent,
                                      ),
                                    )
                                  : const Text('Сохранить изменения'),
                            ),
                          ),
                          const SizedBox(height: 10),
                          SoftButton(
                            radius: 18,
                            role: 'child',
                            gender: gender,
                            onPressed: _isSaving
                                ? null
                                : () => Navigator.pop(context),
                            child: const Center(child: Text('Закрыть')),
                          ),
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

class _TopProfileBar extends StatelessWidget {
  final String title;
  final String role;
  final String gender;
  final VoidCallback? onDelete;

  const _TopProfileBar({
    required this.title,
    required this.role,
    required this.gender,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context, role: role, gender: gender);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: SizedBox(
        height: 58,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Text(
              title,
              style: TextStyle(
                color: soft.textPrimary,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
            Align(
              alignment: Alignment.bottomRight,
              child: SoftSurface(
                radius: 14,
                padding: EdgeInsets.zero,
                role: role,
                gender: gender,
                borderColor: AppTheme.errorColor.withValues(alpha: 0.45),
                onTap: onDelete,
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
            ),
          ],
        ),
      ),
    );
  }
}

class _IdentityPanel extends StatelessWidget {
  final String name;
  final String role;
  final String birthDate;
  final Uint8List? avatarBytes;
  final String gender;
  final VoidCallback onAvatarTap;

  const _IdentityPanel({
    required this.name,
    required this.role,
    required this.birthDate,
    required this.avatarBytes,
    required this.gender,
    required this.onAvatarTap,
  });

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context, role: 'child', gender: gender);

    return SoftSurface(
      radius: 24,
      padding: const EdgeInsets.all(16),
      role: 'child',
      gender: gender,
      child: Row(
        children: [
          GestureDetector(
            onTap: onAvatarTap,
            child: Stack(
              children: [
                SoftAvatarRing(
                  size: 76,
                  online: true,
                  role: 'child',
                  gender: gender,
                  child: avatarBytes != null
                      ? Image.memory(avatarBytes!, fit: BoxFit.cover)
                      : Icon(
                          Icons.child_care_rounded,
                          size: 38,
                          color: soft.accent,
                        ),
                ),
                Positioned(
                  right: 0,
                  top: 0,
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: soft.accent,
                    ),
                    child: Icon(
                      Icons.edit_rounded,
                      size: 13,
                      color: soft.onAccent,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: soft.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(
                      Icons.family_restroom_rounded,
                      size: 15,
                      color: soft.accent,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      role,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: soft.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(
                      Icons.cake_outlined,
                      size: 15,
                      color: soft.textSecondary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      birthDate,
                      style: TextStyle(fontSize: 13, color: soft.textSecondary),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsPanel extends StatelessWidget {
  final String name;
  final String role;
  final String gender;
  final List<String> availableRoles;
  final String birthDate;
  final String login;
  final String password;
  final bool obscurePassword;
  final bool showPinField;
  final String pin;
  final bool obscurePin;
  final VoidCallback onNameTap;
  final ValueChanged<String> onRoleChanged;
  final VoidCallback onBirthDateTap;
  final VoidCallback onLoginTap;
  final VoidCallback onPasswordTap;
  final VoidCallback onToggleObscurePassword;
  final VoidCallback onPinTap;
  final VoidCallback onToggleObscurePin;

  const _SettingsPanel({
    required this.name,
    required this.role,
    required this.gender,
    required this.availableRoles,
    required this.birthDate,
    required this.login,
    required this.password,
    required this.obscurePassword,
    required this.showPinField,
    required this.pin,
    required this.obscurePin,
    required this.onNameTap,
    required this.onRoleChanged,
    required this.onBirthDateTap,
    required this.onLoginTap,
    required this.onPasswordTap,
    required this.onToggleObscurePassword,
    required this.onPinTap,
    required this.onToggleObscurePin,
  });

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context, role: 'child', gender: gender);
    final maskedPassword = password.isEmpty
        ? 'Не задан'
        : (obscurePassword ? '•' * password.length.clamp(4, 12) : password);
    final maskedPin = pin.isEmpty
        ? 'Не задан'
        : (obscurePin ? '•' * pin.length : pin);

    return SoftSurface(
      radius: 24,
      padding: const EdgeInsets.symmetric(vertical: 6),
      role: 'child',
      gender: gender,
      child: Column(
        children: [
          _SettingRow(
            icon: Icons.badge_outlined,
            label: 'Имя',
            value: name.trim().isEmpty ? 'Указать' : name.trim(),
            role: 'child',
            gender: gender,
            onTap: onNameTap,
          ),
          _Divider(soft: soft),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                Icon(Icons.wc_rounded, size: 20, color: soft.accent),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Роль',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: soft.textPrimary,
                    ),
                  ),
                ),
                Row(
                  children: availableRoles.map((item) {
                    final selected = item == role;
                    return Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: SoftSurface(
                        radius: 12,
                        activeAccent: selected,
                        role: 'child',
                        gender: gender,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        onTap: () => onRoleChanged(item),
                        child: Text(
                          item,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: selected ? soft.onAccent : soft.textPrimary,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          _Divider(soft: soft),
          _SettingRow(
            icon: Icons.calendar_today_rounded,
            label: 'Дата рождения',
            value: birthDate.trim().isEmpty ? 'Выбрать' : birthDate.trim(),
            role: 'child',
            gender: gender,
            onTap: onBirthDateTap,
          ),
          _Divider(soft: soft),
          _SettingRow(
            icon: Icons.alternate_email_rounded,
            label: 'Логин',
            value: login.trim().isEmpty ? 'Не задан' : login.trim(),
            role: 'child',
            gender: gender,
            onTap: onLoginTap,
          ),
          _Divider(soft: soft),
          _SettingRow(
            icon: Icons.lock_outline_rounded,
            label: 'Пароль',
            value: maskedPassword,
            role: 'child',
            gender: gender,
            onTap: onPasswordTap,
            trailing: password.isEmpty
                ? null
                : IconButton(
                    icon: Icon(
                      obscurePassword
                          ? Icons.visibility_rounded
                          : Icons.visibility_off_rounded,
                      size: 19,
                      color: soft.textSecondary,
                    ),
                    onPressed: onToggleObscurePassword,
                  ),
          ),
          if (showPinField) ...[
            _Divider(soft: soft),
            _SettingRow(
              icon: Icons.pin_rounded,
              label: 'ПИН-код (4 цифры)',
              value: maskedPin,
              role: 'child',
              gender: gender,
              onTap: onPinTap,
              trailing: pin.isEmpty
                  ? null
                  : IconButton(
                      icon: Icon(
                        obscurePin
                            ? Icons.visibility_rounded
                            : Icons.visibility_off_rounded,
                        size: 19,
                        color: soft.textSecondary,
                      ),
                      onPressed: onToggleObscurePin,
                    ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SettingRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String role;
  final String gender;
  final VoidCallback onTap;
  final Widget? trailing;

  const _SettingRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.role,
    required this.gender,
    required this.onTap,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context, role: role, gender: gender);

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Icon(icon, size: 20, color: soft.accent),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: soft.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: soft.textSecondary),
                  ),
                ],
              ),
            ),
            ?trailing,
            Icon(
              Icons.chevron_right_rounded,
              color: soft.textSecondary,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  final SoftThemeExtension soft;

  const _Divider({required this.soft});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Divider(
        height: 1,
        color: soft.shadowDark.withValues(alpha: soft.isDark ? 0.45 : 0.22),
      ),
    );
  }
}
