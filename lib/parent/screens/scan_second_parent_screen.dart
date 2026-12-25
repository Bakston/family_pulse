import 'package:firebase_database/firebase_database.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_theme.dart';
import '../../core/services/app_log_service.dart';
import '../../features/widgets/soft_surface.dart';

class ScanSecondParentScreen extends StatefulWidget {
  const ScanSecondParentScreen({super.key});

  @override
  State<ScanSecondParentScreen> createState() => _ScanSecondParentScreenState();
}

class _ScanSecondParentScreenState extends State<ScanSecondParentScreen> {
  final MobileScannerController _scannerController = MobileScannerController();
  bool _isProcessing = false;
  bool _torchEnabled = false;
  String? _statusMessage;
  bool _isErrorStatus = false;

  @override
  void dispose() {
    _scannerController.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_isProcessing) return;
    final List<Barcode> barcodes = capture.barcodes;
    if (barcodes.isEmpty) return;

    final String? scannedParentUid = barcodes.first.rawValue?.trim();
    if (scannedParentUid == null || scannedParentUid.isEmpty) return;

    setState(() {
      _isProcessing = true;
      _isErrorStatus = false;
      _statusMessage = 'Привязка профиля...';
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      final myUid = prefs.getString('user_uid');

      if (myUid == null || myUid.isEmpty) {
        throw Exception('Ваш профиль не найден');
      }

      if (myUid == scannedParentUid) {
        throw Exception('Нельзя привязать свой собственный QR-код');
      }

      final db = FirebaseDatabase.instance.ref('users');
      // Двусторонняя привязка родителей друг к другу
      await db.child('$myUid/linkedParent').set(scannedParentUid);
      await db.child('$scannedParentUid/linkedParent').set(myUid);

      AppLogService.info(
        'PARENT_LINK',
        'Привязан второй родитель: $scannedParentUid',
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Второй член семьи успешно подключён!')),
      );
      Navigator.pop(context);
    } catch (e, s) {
      AppLogService.error('PARENT_LINK', e, s);
      if (!mounted) return;
      setState(() {
        _isProcessing = false;
        _isErrorStatus = true;
        _statusMessage = 'Ошибка привязки: $e';
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ошибка привязки: $e')),
      );
    }
  }

  Future<void> _toggleTorch() async {
    try {
      await _scannerController.toggleTorch();
      if (!mounted) return;
      setState(() => _torchEnabled = !_torchEnabled);
    } catch (_) {}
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
        title: Text(
          'СКАНИРОВАНИЕ QR-КОДА',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.7,
            color: soft.textPrimary,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: SoftSurface(
              radius: 14,
              padding: EdgeInsets.zero,
              activeAccent: _torchEnabled,
              onTap: _toggleTorch,
              child: SizedBox(
                width: 40,
                height: 40,
                child: Icon(
                  _torchEnabled
                      ? Icons.flash_on_rounded
                      : Icons.flash_off_rounded,
                  size: 20,
                  color: _torchEnabled ? soft.onAccent : soft.textPrimary,
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SoftSurface(
                radius: 18,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.qr_code_scanner_rounded,
                      color: soft.accent,
                      size: 22,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Наведите камеру на QR-код второго родителя для двусторонней привязки.',
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.35,
                          color: soft.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: SoftSurface(
                  radius: 26,
                  padding: const EdgeInsets.all(10),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        MobileScanner(
                          controller: _scannerController,
                          onDetect: _onDetect,
                        ),
                        IgnorePointer(
                          child: Center(
                            child: Container(
                              width: 228,
                              height: 228,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(
                                  color: _isErrorStatus
                                      ? AppTheme.errorColor
                                      : soft.accent,
                                  width: 2.4,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: soft.accentGlow
                                        .withValues(alpha: 0.25),
                                    blurRadius: 16,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        if (_isProcessing)
                          Container(
                            color: soft.background.withValues(alpha: 0.72),
                            child: Center(
                              child: SoftSurface(
                                radius: 20,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 16,
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      color: soft.accent,
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      _statusMessage ?? 'Обработка...',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: soft.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              if (_statusMessage != null && !_isProcessing) ...[
                const SizedBox(height: 14),
                SoftInsetBox(
                  radius: 16,
                  showInsetShadow: false,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  child: Text(
                    _statusMessage!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: _isErrorStatus
                          ? AppTheme.errorColor
                          : soft.textPrimary,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              SoftButton(
                onPressed: () => Navigator.pop(context),
                child: const Center(child: Text('Отмена')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}