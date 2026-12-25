import 'dart:async';

import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/app_theme.dart';
import '../../core/services/app_log_service.dart';
import '../../features/widgets/soft_surface.dart';

class ChildQrDisplayScreen extends StatefulWidget {
  final String childId;
  final String childName;

  const ChildQrDisplayScreen({
    super.key,
    required this.childId,
    required this.childName,
  });

  @override
  State<ChildQrDisplayScreen> createState() => _ChildQrDisplayScreenState();
}

class _ChildQrDisplayScreenState extends State<ChildQrDisplayScreen> {
  bool _successDialogShown = false;

  Future<void> _copyChildId() async {
    await Clipboard.setData(ClipboardData(text: widget.childId));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('ID ребёнка скопирован')),
    );
  }

  void _showSuccessDialog() {
    if (_successDialogShown || !mounted) return;
    _successDialogShown = true;

    final soft = AppTheme.softOf(context);
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: soft.background,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(
              Icons.check_circle_rounded,
              color: AppTheme.successColor,
            ),
            const SizedBox(width: 8),
            Text('Успешно!', style: TextStyle(color: soft.textPrimary)),
          ],
        ),
        content: Text(
          'Устройство ребёнка (${widget.childName}) успешно привязано к семье.',
          style: TextStyle(color: soft.textSecondary),
        ),
        actions: [
          FilledButton(
            onPressed: () {
              Navigator.pop(dialogContext); // закрыть диалог
              Navigator.pop(context); // закрыть экран QR
            },
            child: const Text('ОК'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context);

    return Scaffold(
      backgroundColor: soft.background,
      appBar: AppBar(
        centerTitle: true,
        elevation: 0,
        backgroundColor: soft.background,
        iconTheme: IconThemeData(color: soft.textPrimary),
        title: Text(
          'ПРИВЯЗКА: ${widget.childName.toUpperCase()}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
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
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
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
                      Icons.qr_code_scanner_rounded,
                      color: soft.accent,
                      size: 24,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Отсканируйте этот QR-код с помощью устройства ребёнка.',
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

              // Карточка с QR-кодом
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
                      data: widget.childId,
                      version: QrVersions.auto,
                      size: 224,
                      gapless: false,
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

              // ID ребёнка с быстрым копированием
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
                        widget.childId,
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
                      onPressed: () => unawaited(_copyChildId()),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Индикатор ожидания привязки в реальном времени
              StreamBuilder<DatabaseEvent>(
                stream: FirebaseDatabase.instance
                    .ref('children/${widget.childId}/isLinked')
                    .onValue,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    AppLogService.error(
                      'CHILD_QR_LINK',
                      snapshot.error!,
                      snapshot.stackTrace,
                    );
                  }

                  if (snapshot.hasData &&
                      snapshot.data!.snapshot.value == true) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      _showSuccessDialog();
                    });
                  }

                  return SoftInsetBox(
                    radius: 18,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: soft.accent,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Flexible(
                          child: Text(
                            'Ожидание привязки устройства...',
                            style: TextStyle(
                              color: soft.textPrimary,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 22),

              SoftButton(
                filled: true,
                radius: 18,
                onPressed: () => unawaited(_copyChildId()),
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
    );
  }
}