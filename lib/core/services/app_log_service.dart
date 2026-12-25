import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/widgets/system_logs_sheet.dart';

class AppLogEntry {
  final DateTime timestamp;
  final String tag;
  final String message;
  final bool isError;

  AppLogEntry({
    required this.timestamp,
    required this.tag,
    required this.message,
    this.isError = false,
  });

  String get formattedTime {
    final h = timestamp.hour.toString().padLeft(2, '0');
    final m = timestamp.minute.toString().padLeft(2, '0');
    final s = timestamp.second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }
}

class AppLogService {
  AppLogService._();

  static final List<AppLogEntry> _entries = [];
  static final ValueNotifier<List<AppLogEntry>> entriesNotifier =
      ValueNotifier<List<AppLogEntry>>(const []);
  static const int _maxEntries = 150;

  static List<AppLogEntry> get entries => entriesNotifier.value;

  static void info(String tag, String message) {
    _add(tag, message, isError: false);
  }

  static void error(String tag, Object err, [StackTrace? stack]) {
    _add(tag, err.toString(), isError: true);
  }

  static void _add(String tag, String message, {required bool isError}) {
    _entries.insert(
      0,
      AppLogEntry(
        timestamp: DateTime.now(),
        tag: tag,
        message: message,
        isError: isError,
      ),
    );
    if (_entries.length > _maxEntries) {
      _entries.removeRange(_maxEntries, _entries.length);
    }
    entriesNotifier.value = List<AppLogEntry>.unmodifiable(_entries);
    debugPrint('[$tag] $message');
  }

  static void clear() {
    _entries.clear();
    entriesNotifier.value = const [];
  }

  static String exportAsText() {
    if (_entries.isEmpty) return 'Логи пусты';
    return _entries
        .map((e) => '[${e.formattedTime}] [${e.tag}] ${e.message}')
        .join('\n');
  }

  /// Единая точка входа в шторку логов (использует Soft UI)
  static Future<void> showLogsBottomSheet(BuildContext context) {
    return SystemLogsSheet.show(
      context,
      entriesNotifier: entriesNotifier,
      onClear: clear,
      onCopyAll: () async {
        await Clipboard.setData(ClipboardData(text: exportAsText()));
      },
    );
  }
}