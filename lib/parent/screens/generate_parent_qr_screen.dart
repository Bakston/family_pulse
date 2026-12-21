import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_theme.dart';

class GenerateParentQrScreen extends StatefulWidget {
  const GenerateParentQrScreen({super.key});

  @override
  State<GenerateParentQrScreen> createState() => _GenerateParentQrScreenState();
}

class _GenerateParentQrScreenState extends State<GenerateParentQrScreen> {
  String? _currentUid;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadUid();
  }

  Future<void> _loadUid() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _currentUid = prefs.getString('user_uid');
      _isLoading = false;
    });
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

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: textPrimary),
        title: Text(
          'Пригласить второго родителя',
          style: TextStyle(color: textPrimary, fontWeight: FontWeight.bold),
        ),
      ),
      body: Center(
        child: _isLoading
            ? CircularProgressIndicator(color: textPrimary)
            : (_currentUid == null || _currentUid!.isEmpty)
                ? Text(
                    'Ошибка: ID профиля не найден',
                    style: TextStyle(color: textPrimary, fontSize: 16),
                  )
                : Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'Отсканируйте этот QR-код на телефоне второго родителя',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: textPrimary,
                          ),
                        ),
                        const SizedBox(height: 24),
                        Card(
                          elevation: 0,
                          color: surfaceColor,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                            side: BorderSide(color: borderColor, width: 1),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(20.0),
                            child: QrImageView(
                              data: _currentUid!,
                              version: QrVersions.auto,
                              size: 240.0,
                              backgroundColor: Colors.white,
                              eyeStyle: const QrEyeStyle(
                                eyeShape: QrEyeShape.square,
                                color: Colors.black,
                              ),
                              dataModuleStyle: const QrDataModuleStyle(
                                dataModuleShape: QrDataModuleShape.square,
                                color: Colors.black,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
      ),
    );
  }
}