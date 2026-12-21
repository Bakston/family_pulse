import 'package:firebase_database/firebase_database.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_theme.dart';
import '../../features/widgets/family_calendar_widget.dart';
import 'child_qr_display_screen.dart';

class AddChildScreen extends StatefulWidget {
  const AddChildScreen({super.key});

  @override
  State<AddChildScreen> createState() => _AddChildScreenState();
}

class _AddChildScreenState extends State<AddChildScreen> {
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
    final DateTime? picked = await FamilyCalendarWidget.showPickerDialog(
      context: context,
      initialDate: _birthDate ?? DateTime(now.year - 10, 1, 1),
      firstDate: DateTime(2000),
      lastDate: now,
      title: 'Дата рождения ребёнка',
    );
    if (picked != null && mounted) {
      setState(() {
        _birthDate = picked;
      });
    }
  }

  /// Сохранение данных ребенка в БД и переход к генерации QR-кода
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

      final childrenRef = FirebaseDatabase.instance.ref('children').push();
      final childId = childrenRef.key!;

      final childData = {
        'childId': childId,
        'parentUid': parentUid,
        'name': _nameController.text.trim(),
        'familyRole': _selectedRole,
        'birthDate': _birthDate!.toIso8601String(),
        'isLinked': false,
        'createdAt': ServerValue.timestamp,
      };

      await childrenRef.set(childData);

      if (!mounted) return;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => ChildQrDisplayScreen(
            childId: childId,
            childName: _nameController.text.trim(),
          ),
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Ошибка при сохранении: $e')));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bgColor = isDark ? AppTheme.darkBackground : AppTheme.parentBackground;
    final surfaceColor =
        isDark ? AppTheme.darkSurface : AppTheme.parentSurface;
    final borderColor =
        isDark ? AppTheme.darkButtonBorder : AppTheme.lightButtonBorder;
    final textPrimary =
        isDark ? AppTheme.darkTextPrimary : AppTheme.parentTextPrimary;
    final textSecondary =
        isDark ? AppTheme.darkTextSecondary : AppTheme.parentTextSecondary;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: textPrimary),
        title: Text(
          'Добавление ребёнка',
          style: TextStyle(
            color: textPrimary,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Card(
          elevation: 0,
          color: surfaceColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(30),
            side: BorderSide(color: borderColor, width: 1),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Form(
              key: _formKey,
              child: ListView(
                shrinkWrap: true,
                children: [
                  Text(
                    'Заполните данные ребёнка для привязки устройства',
                    style: TextStyle(fontSize: 15, color: textSecondary),
                  ),
                  const SizedBox(height: 24),

                  TextFormField(
                    controller: _nameController,
                    decoration: InputDecoration(
                      labelText: 'Имя ребёнка',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(30),
                      ),
                      prefixIcon: const Icon(Icons.person),
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Введите имя ребёнка';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 20),

                  DropdownButtonFormField<String>(
                    initialValue: _selectedRole,
                    decoration: InputDecoration(
                      labelText: 'Роль в семье',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(30),
                      ),
                      prefixIcon: const Icon(Icons.family_restroom),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'Сын', child: Text('Сын')),
                      DropdownMenuItem(value: 'Дочь', child: Text('Дочь')),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _selectedRole = value);
                      }
                    },
                  ),
                  const SizedBox(height: 20),

                  InkWell(
                    onTap: () => _selectBirthDate(context),
                    borderRadius: BorderRadius.circular(30),
                    child: InputDecorator(
                      decoration: InputDecoration(
                        labelText: 'Дата рождения',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(30),
                        ),
                        prefixIcon: const Icon(Icons.calendar_today),
                      ),
                      child: Text(
                        _birthDate == null
                            ? 'Календарь'
                            : '${_birthDate!.day.toString().padLeft(2, '0')}.${_birthDate!.month.toString().padLeft(2, '0')}.${_birthDate!.year}',
                        style: TextStyle(
                          fontSize: 16,
                          color: _birthDate == null ? textSecondary : textPrimary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),

                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(60),
                      shape: const RoundedRectangleBorder(
                        borderRadius: AppTheme.pillRadius,
                      ),
                    ),
                    onPressed: _isLoading ? null : _submitChildForm,
                    child: _isLoading
                        ? SizedBox(
                            height: 24,
                            width: 24,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: theme.colorScheme.onPrimary,
                            ),
                          )
                        : const Text(
                            'ДОБАВИТЬ РЕБЁНКА',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}