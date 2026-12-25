import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_theme.dart';
import '../../core/services/app_log_service.dart';
import '../../features/widgets/soft_surface.dart';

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
    unawaited(_loadUid());
  }

  Future<void> _loadUid() async {
    final prefs = await SharedPreferences.getInstance();
    final uid = prefs.getString('user_uid')?.trim();
    if (!mounted) return;
    setState(() {
      _currentUid = (uid != null && uid.isNotEmpty) ? uid : null;
      _isLoading = false;
    });
    if (_currentUid == null) {
      AppLogService.error('PARENT_QR', 'ID профиля не найден в SharedPreferences');
    }
  }

  Future<void> _copyUid() async {
    final uid = _currentUid;
    if (uid == null || uid.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: uid));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('ID профиля скопирован')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context);
    final uid = _currentUid;

    return Scaffold(
      backgroundColor: soft.background,
      appBar: AppBar(
        centerTitle: true,
        elevation: 0,
        backgroundColor: soft.background,
        iconTheme: IconThemeData(color: soft.textPrimary),
        title: Text(
          'ПРИГЛАСИТЬ РОДИТЕЛЯ',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.7,
            color: soft.textPrimary,
          ),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: _isLoading
              ? CircularProgressIndicator(color: soft.accent)
              : uid == null
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: SoftSurface(
                        radius: 22,
                        borderColor: AppTheme.errorColor.withValues(alpha: 0.5),
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.error_outline_rounded,
                              color: AppTheme.errorColor,
                              size: 36,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'Ошибка: ID профиля не найден',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: soft.textPrimary,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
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
                                  Icons.qr_code_2_rounded,
                                  color: soft.accent,
                                  size: 24,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    'Отсканируйте этот QR-код на телефоне второго родителя для привязки.',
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
                          const SizedBox(height: 22),
                          Center(
                            child: SoftSurface(
                              radius: 28,
                              padding: const EdgeInsets.all(20),
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                child: QrImageView(
                                  data: uid,
                                  version: QrVersions.auto,
                                  size: 224,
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
                          ),
                          const SizedBox(height: 18),
                          SoftInsetBox(
                            radius: 16,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: SelectableText(
                                    uid,
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: soft.textSecondary,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Скопировать ID',
                                  icon: Icon(
                                    Icons.copy_rounded,
                                    size: 19,
                                    color: soft.accent,
                                  ),
                                  onPressed: () => unawaited(_copyUid()),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),
                          SoftButton(
                            filled: true,
                            radius: 18,
                            onPressed: () => unawaited(_copyUid()),
                            child: const Center(child: Text('Скопировать ID')),
                          ),
                          const SizedBox(height: 10),
                          SoftButton(
                            radius: 18,
                            onPressed: () => Navigator.pop(context),
                            child: const Center(child: Text('Закрыть')),
                          ),
                        ],
                      ),
                    ),
        ),
      ),
    );
  }
}