import 'dart:async';

import 'package:firebase_database/firebase_database.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_theme.dart';
import '../../core/services/app_log_service.dart';
import '../../features/widgets/family_calendar_widget.dart';
import '../../features/widgets/soft_surface.dart';
import 'child_qr_display_screen.dart';

class AddChildScreen extends StatefulWidget {
  const AddChildScreen({super.key});

  @override
  State<AddChildScreen> createState() => _AddChildScreenState();
}

class _AddChildScreenState extends State<AddChildScreen> {
  static const List<String> _roles = ['Сын', 'Дочь'];

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();

  String _selectedRole = 'Сын';
  DateTime? _birthDate;
  bool _isLoading = false;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  /// Выбор даты рождения
  Future<void> _selectBirthDate(BuildContext context) async {
    final now = DateTime.now();
    final picked = await FamilyCalendarWidget.showPickerDialog(
      context: context,
      initialDate: _birthDate ?? DateTime(now.year - 10, 1, 1),
      firstDate: DateTime(2000),
      lastDate: now,
      title: 'Дата рождения ребёнка',
    );
    if (picked != null && mounted) {
      setState(() => _birthDate = picked);
    }
  }

  /// Сохранение данных ребёнка в БД и переход к генерации QR-кода
  Future<void> _submitChildForm() async {
    if (!_formKey.currentState!.validate()) return;
    if (_birthDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Пожалуйста, выберите дату рождения ребёнка'),
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      final parentUid = prefs.getString('user_uid');

      if (parentUid == null || parentUid.isEmpty) {
        throw Exception('Не найден UID родителя в локальной сессии');
      }

      final cleanName = _nameController.text.trim();
      final childrenRef = FirebaseDatabase.instance.ref('children').push();
      final childId = childrenRef.key!;

      final childData = {
        'childId': childId,
        'parentUid': parentUid,
        'name': cleanName,
        'familyRole': _selectedRole,
        'birthDate': _birthDate!.toIso8601String(),
        'isLinked': false,
        'createdAt': ServerValue.timestamp,
      };

      await childrenRef.set(childData);

      if (!mounted) return;

      await Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => ChildQrDisplayScreen(
            childId: childId,
            childName: cleanName,
          ),
        ),
      );
    } catch (e, st) {
      AppLogService.error('ADD_CHILD', 'Ошибка при сохранении ребёнка: $e', st);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ошибка при сохранении: $e')),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _formatBirthDate(DateTime date) {
    final dd = date.day.toString().padLeft(2, '0');
    final mm = date.month.toString().padLeft(2, '0');
    return '$dd.$mm.${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final gender = AppTheme.resolveGenderFromRole(_selectedRole);
    final soft = AppTheme.softOf(context, role: 'child', gender: gender);

    return Scaffold(
      backgroundColor: soft.background,
      appBar: AppBar(
        centerTitle: true,
        elevation: 0,
        backgroundColor: soft.background,
        iconTheme: IconThemeData(color: soft.textPrimary),
        title: Text(
          'ДОБАВЛЕНИЕ РЕБЁНКА',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.7,
            color: soft.textPrimary,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SoftSurface(
                  radius: 20,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.child_care_rounded,
                        color: soft.accent,
                        size: 24,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Заполните данные ребёнка для привязки устройства.',
                          style: TextStyle(
                            fontSize: 13.5,
                            height: 1.35,
                            color: soft.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SoftSurface(
                  radius: 24,
                  padding: const EdgeInsets.all(18),
                  role: 'child',
                  gender: gender,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Имя ребёнка',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: soft.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SoftInsetBox(
                        radius: 16,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: TextFormField(
                          controller: _nameController,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: soft.textPrimary,
                          ),
                          decoration: InputDecoration(
                            border: InputBorder.none,
                            hintText: 'Введите имя',
                            hintStyle: TextStyle(color: soft.textSecondary),
                            prefixIcon: Icon(
                              Icons.person_outline_rounded,
                              color: soft.accent,
                            ),
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Введите имя ребёнка';
                            }
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        'Роль в семье',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: soft.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: _roles.map((role) {
                          final selected = role == _selectedRole;
                          return Expanded(
                            child: Padding(
                              padding: EdgeInsets.only(
                                right: role == _roles.first ? 8 : 0,
                                left: role == _roles.last ? 8 : 0,
                              ),
                              child: SoftSurface(
                                radius: 16,
                                activeAccent: selected,
                                role: 'child',
                                gender: gender,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                onTap: () =>
                                    setState(() => _selectedRole = role),
                                child: Center(
                                  child: Text(
                                    role,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: selected
                                          ? soft.onAccent
                                          : soft.textPrimary,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        'Дата рождения',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: soft.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SoftInsetBox(
                        radius: 16,
                        padding: EdgeInsets.zero,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => unawaited(_selectBirthDate(context)),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 14,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.calendar_today_rounded,
                                  color: soft.accent,
                                  size: 20,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    _birthDate == null
                                        ? 'Выбрать в календаре'
                                        : _formatBirthDate(_birthDate!),
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      color: _birthDate == null
                                          ? soft.textSecondary
                                          : soft.textPrimary,
                                    ),
                                  ),
                                ),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  color: soft.textSecondary,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                SoftButton(
                  filled: true,
                  radius: 18,
                  role: 'child',
                  gender: gender,
                  onPressed: _isLoading ? null : () => unawaited(_submitChildForm()),
                  child: Center(
                    child: _isLoading
                        ? SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: soft.onAccent,
                            ),
                          )
                        : const Text('ДОБАВИТЬ РЕБЁНКА'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}