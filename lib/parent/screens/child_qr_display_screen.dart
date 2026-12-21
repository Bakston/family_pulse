import 'package:firebase_database/firebase_database.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/app_theme.dart';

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
          'Привязка: ${widget.childName}',
          style: TextStyle(color: textPrimary, fontWeight: FontWeight.bold),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Отсканируйте этот QR-код с помощью устройства ребёнка',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, color: textPrimary),
            ),
            const SizedBox(height: 32),

            // Карточка с QR-кодом
            Center(
              child: Card(
                elevation: 0,
                color: surfaceColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: BorderSide(color: borderColor, width: 1),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: QrImageView(
                    data: widget.childId,
                    version: QrVersions.auto,
                    size: 240.0,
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
            const SizedBox(height: 40),

            // Индикатор ожидания привязки в реальном времени
            StreamBuilder<DatabaseEvent>(
              stream: FirebaseDatabase.instance
                  .ref('children/${widget.childId}/isLinked')
                  .onValue,
              builder: (context, snapshot) {
                if (snapshot.hasData && snapshot.data!.snapshot.value == true) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) {
                      _showSuccessDialog();
                    }
                  });
                }

                return Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Ожидание привязки устройства...',
                      style: TextStyle(color: textPrimary, fontSize: 15),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 40),

            // Кнопка возврата назад
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                foregroundColor: textPrimary,
                side: BorderSide(color: borderColor, width: 1.2),
                shape: const RoundedRectangleBorder(
                  borderRadius: AppTheme.pillRadius,
                ),
              ),
              onPressed: () => Navigator.pop(context),
              child: const Text(
                'Назад на панель',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Показываем диалог успешной привязки
  void _showSuccessDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Успешно!'),
        content: Text(
          'Устройство ребёнка (${widget.childName}) успешно привязано к семье.',
        ),
        actions: [
          FilledButton(
            onPressed: () {
              Navigator.pop(context); // закрыть диалог
              Navigator.pop(context); // закрыть экран QR
            },
            child: const Text('ОК'),
          ),
        ],
      ),
    );
  }
}