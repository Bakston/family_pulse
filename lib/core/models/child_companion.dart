enum ZodiacElement {
  fire('fire', 'Огонь'),
  earth('earth', 'Земля'),
  air('air', 'Воздух'),
  water('water', 'Вода');

  final String id;
  final String title;

  const ZodiacElement(this.id, this.title);

  static ZodiacElement fromString(String? raw) {
    switch (raw?.trim().toLowerCase()) {
      case 'fire':
      case 'огонь':
        return ZodiacElement.fire;
      case 'earth':
      case 'земля':
        return ZodiacElement.earth;
      case 'air':
      case 'воздух':
        return ZodiacElement.air;
      case 'water':
      case 'вода':
        return ZodiacElement.water;
      default:
        return ZodiacElement.fire;
    }
  }
}

enum ZodiacSign {
  aries('aries', 'Овен', ZodiacElement.fire, 'Энергичный первооткрыватель'),
  taurus('taurus', 'Телец', ZodiacElement.earth, 'Настойчивый созидатель'),
  gemini('gemini', 'Близнецы', ZodiacElement.air, 'Любознательный исследователь'),
  cancer('cancer', 'Рак', ZodiacElement.water, 'Чуткий хранитель'),
  leo('leo', 'Лев', ZodiacElement.fire, 'Смелый лидер'),
  virgo('virgo', 'Дева', ZodiacElement.earth, 'Внимательный стратег'),
  libra('libra', 'Весы', ZodiacElement.air, 'Искатель гармонии'),
  scorpio('scorpio', 'Скорпион', ZodiacElement.water, 'Стойкий следопыт'),
  sagittarius('sagittarius', 'Стрелец', ZodiacElement.fire, 'Неутомимый путешественник'),
  capricorn('capricorn', 'Козерог', ZodiacElement.earth, 'Целеустремлённый вершитель'),
  aquarius('aquarius', 'Водолей', ZodiacElement.air, 'Изобретательный визионер'),
  pisces('pisces', 'Рыбы', ZodiacElement.water, 'Творческий мечтатель');

  final String id;
  final String title;
  final ZodiacElement element;
  final String traitHint;

  const ZodiacSign(this.id, this.title, this.element, this.traitHint);

  static ZodiacSign fromString(String? raw) {
    switch (raw?.trim().toLowerCase()) {
      case 'aries':
      case 'овен':
        return ZodiacSign.aries;
      case 'taurus':
      case 'телец':
        return ZodiacSign.taurus;
      case 'gemini':
      case 'близнецы':
        return ZodiacSign.gemini;
      case 'cancer':
      case 'рак':
        return ZodiacSign.cancer;
      case 'leo':
      case 'лев':
        return ZodiacSign.leo;
      case 'virgo':
      case 'дева':
        return ZodiacSign.virgo;
      case 'libra':
      case 'весы':
        return ZodiacSign.libra;
      case 'scorpio':
      case 'скорпион':
        return ZodiacSign.scorpio;
      case 'sagittarius':
      case 'стрелец':
        return ZodiacSign.sagittarius;
      case 'capricorn':
      case 'козерог':
        return ZodiacSign.capricorn;
      case 'aquarius':
      case 'водолей':
        return ZodiacSign.aquarius;
      case 'pisces':
      case 'рыбы':
        return ZodiacSign.pisces;
      default:
        return ZodiacSign.aries;
    }
  }

  /// Жёсткое определение знака зодиака по дате рождения (месяц и день).
  static ZodiacSign fromBirthDate(DateTime birthDate) {
    final month = birthDate.month;
    final day = birthDate.day;

    if ((month == 3 && day >= 21) || (month == 4 && day <= 19)) {
      return ZodiacSign.aries;
    }
    if ((month == 4 && day >= 20) || (month == 5 && day <= 20)) {
      return ZodiacSign.taurus;
    }
    if ((month == 5 && day >= 21) || (month == 6 && day <= 20)) {
      return ZodiacSign.gemini;
    }
    if ((month == 6 && day >= 21) || (month == 7 && day <= 22)) {
      return ZodiacSign.cancer;
    }
    if ((month == 7 && day >= 23) || (month == 8 && day <= 22)) {
      return ZodiacSign.leo;
    }
    if ((month == 8 && day >= 23) || (month == 9 && day <= 22)) {
      return ZodiacSign.virgo;
    }
    if ((month == 9 && day >= 23) || (month == 10 && day <= 22)) {
      return ZodiacSign.libra;
    }
    if ((month == 10 && day >= 23) || (month == 11 && day <= 21)) {
      return ZodiacSign.scorpio;
    }
    if ((month == 11 && day >= 22) || (month == 12 && day <= 21)) {
      return ZodiacSign.sagittarius;
    }
    if ((month == 12 && day >= 22) || (month == 1 && day <= 19)) {
      return ZodiacSign.capricorn;
    }
    if ((month == 1 && day >= 20) || (month == 2 && day <= 18)) {
      return ZodiacSign.aquarius;
    }
    return ZodiacSign.pisces;
  }

  /// Парсит дату рождения из RTDB (ISO `YYYY-MM-DD`, `DD.MM.YYYY`, timestamp в мс/сек или `DateTime`).
  static DateTime? parseBirthDate(dynamic raw) {
    if (raw == null) return null;
    if (raw is DateTime) return DateTime(raw.year, raw.month, raw.day);

    if (raw is int || raw is double) {
      final numVal = raw is int ? raw : (raw as double).toInt();
      if (numVal <= 0) return null;
      final ms = numVal < 100000000000 ? numVal * 1000 : numVal;
      final dt = DateTime.fromMillisecondsSinceEpoch(ms);
      return DateTime(dt.year, dt.month, dt.day);
    }

    final str = raw.toString().trim();
    if (str.isEmpty) return null;

    // Формат DD.MM.YYYY
    final dotParts = str.split('.');
    if (dotParts.length == 3) {
      final d = int.tryParse(dotParts[0]);
      final m = int.tryParse(dotParts[1]);
      final y = int.tryParse(dotParts[2]);
      if (y != null && m != null && d != null && _isValidDate(y, m, d)) {
        return DateTime(y, m, d);
      }
    }

    // Формат YYYY-MM-DD или ISO-строка
    final iso = DateTime.tryParse(str);
    if (iso != null) {
      return DateTime(iso.year, iso.month, iso.day);
    }

    return null;
  }

  static bool _isValidDate(int y, int m, int d) {
    if (m < 1 || m > 12 || d < 1 || d > 31) return false;
    final dt = DateTime(y, m, d);
    return dt.year == y && dt.month == m && dt.day == d;
  }
}

enum CompanionStage {
  baby('baby', 'Малыш', 1),
  apprentice('apprentice', 'Ученик', 5),
  master('master', 'Мастер', 10),
  legend('legend', 'Легенда', 15);

  final String id;
  final String title;
  final int minLevel;

  const CompanionStage(this.id, this.title, this.minLevel);

  static CompanionStage fromLevel(int level) {
    if (level >= 15) return CompanionStage.legend;
    if (level >= 10) return CompanionStage.master;
    if (level >= 5) return CompanionStage.apprentice;
    return CompanionStage.baby;
  }

  static CompanionStage fromString(String? raw, {int level = 1}) {
    switch (raw?.trim().toLowerCase()) {
      case 'legend':
        return CompanionStage.legend;
      case 'master':
        return CompanionStage.master;
      case 'apprentice':
        return CompanionStage.apprentice;
      case 'baby':
        return CompanionStage.baby;
      default:
        return fromLevel(level);
    }
  }
}

enum CompanionMood {
  happy('happy', 'Радостный'),
  energetic('energetic', 'Бодрый'),
  sleepy('sleepy', 'Спит');

  final String id;
  final String label;

  const CompanionMood(this.id, this.label);

  static CompanionMood fromString(String? raw, {bool isSleeping = false}) {
    if (isSleeping) return CompanionMood.sleepy;
    switch (raw?.trim().toLowerCase()) {
      case 'energetic':
        return CompanionMood.energetic;
      case 'sleepy':
        return CompanionMood.sleepy;
      case 'happy':
      default:
        return CompanionMood.happy;
    }
  }
}

enum CompanionUiMode {
  topIcon('top_icon'),
  desktopCard('desktop_card');

  final String id;

  const CompanionUiMode(this.id);

  static CompanionUiMode fromString(String? raw) {
    return raw?.trim().toLowerCase() == 'desktop_card'
        ? CompanionUiMode.desktopCard
        : CompanionUiMode.topIcon;
  }
}

class ChildCompanion {
  static const int maxEnergy = 100;

  final ZodiacSign zodiacSign;
  final ZodiacElement element;
  final String name;
  final CompanionStage stage;
  final int level;
  final int xp;
  final int energy;
  final CompanionMood mood;
  final int streakDays;
  final String lastCareDate;
  final Map<String, String> equippedItems;
  final List<String> unlockedItems;
  final CompanionUiMode uiDisplayMode;

  const ChildCompanion({
    required this.zodiacSign,
    required this.element,
    required this.name,
    required this.stage,
    required this.level,
    required this.xp,
    required this.energy,
    required this.mood,
    required this.streakDays,
    required this.lastCareDate,
    required this.equippedItems,
    required this.unlockedItems,
    required this.uiDisplayMode,
  });

  int get xpForNextLevel => 100 + ((level - 1).clamp(0, 100) * 40);

  double get levelProgress =>
      xpForNextLevel <= 0 ? 0.0 : (xp / xpForNextLevel).clamp(0.0, 1.0);

  double get energyProgress => (energy / maxEnergy).clamp(0.0, 1.0);

  bool get isSleeping => mood == CompanionMood.sleepy;

  String get careActionLabel {
    switch (element) {
      case ZodiacElement.fire:
        return 'Зажечь искру';
      case ZodiacElement.earth:
        return 'Подпитать силой';
      case ZodiacElement.air:
        return 'Наполнить ветром';
      case ZodiacElement.water:
        return 'Освежить волной';
    }
  }

  /// Создаёт модель с жёсткой привязкой знака зодиака и стихии к [birthDate], если дата задана.
  factory ChildCompanion.fromMap(
    Map<dynamic, dynamic> map, {
    DateTime? birthDate,
  }) {
    final parsedLevel =
        (int.tryParse(map['level']?.toString() ?? '1') ?? 1).clamp(1, 999);
    final parsedEnergy =
        (int.tryParse(map['energy']?.toString() ?? '80') ?? 80)
            .clamp(0, maxEnergy);
    final parsedXp = (int.tryParse(map['xp']?.toString() ?? '0') ?? 0).clamp(
      0,
      999999,
    );
    final parsedStreak =
        (int.tryParse(map['streakDays']?.toString() ?? '0') ?? 0).clamp(
      0,
      99999,
    );

    final rawEquipped = map['equippedItems'] is Map
        ? Map<dynamic, dynamic>.from(map['equippedItems'] as Map)
        : <dynamic, dynamic>{};

    final equipped = <String, String>{
      'skin': rawEquipped['skin']?.toString() ?? 'default',
      'accessory': rawEquipped['accessory']?.toString() ?? 'none',
      'background': rawEquipped['background']?.toString() ?? 'base',
    };

    final unlockedSet = <String>{
      'default',
      'none',
      'base',
      equipped['skin']!,
      equipped['accessory']!,
      equipped['background']!,
    };

    final rawUnlocked = map['unlockedItems'];
    if (rawUnlocked is List) {
      for (final item in rawUnlocked) {
        final value = item?.toString().trim() ?? '';
        if (value.isNotEmpty) unlockedSet.add(value);
      }
    } else if (rawUnlocked is Map) {
      for (final item in rawUnlocked.values) {
        final value = item?.toString().trim() ?? '';
        if (value.isNotEmpty) unlockedSet.add(value);
      }
    }

    final ZodiacSign sign = birthDate != null
        ? ZodiacSign.fromBirthDate(birthDate)
        : ZodiacSign.fromString(map['zodiacSign']?.toString());
    final ZodiacElement element = sign.element;

    final lastCareDate = map['lastCareDate']?.toString() ?? '';
    final isSleepingByDate = _isCareOverdue(lastCareDate);
    final mood = CompanionMood.fromString(
      map['mood']?.toString(),
      isSleeping: isSleepingByDate,
    );

    final computedStage = CompanionStage.fromLevel(parsedLevel);
    final stage = CompanionStage.fromString(
      map['stage']?.toString(),
      level: parsedLevel,
    );

    return ChildCompanion(
      zodiacSign: sign,
      element: element,
      name: (map['name']?.toString().trim().isNotEmpty ?? false)
          ? map['name'].toString().trim()
          : sign.title,
      stage: stage.minLevel > computedStage.minLevel ? stage : computedStage,
      level: parsedLevel,
      xp: parsedXp,
      energy: parsedEnergy,
      mood: mood,
      streakDays: parsedStreak,
      lastCareDate: lastCareDate,
      equippedItems: equipped,
      unlockedItems: unlockedSet.toList(),
      uiDisplayMode: CompanionUiMode.fromString(map['uiDisplayMode']?.toString()),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'zodiacSign': zodiacSign.id,
      'element': element.id,
      'name': name,
      'stage': stage.id,
      'level': level,
      'xp': xp,
      'energy': energy,
      'mood': mood.id,
      'streakDays': streakDays,
      'lastCareDate': lastCareDate,
      'equippedItems': equippedItems,
      'unlockedItems': unlockedItems,
      'uiDisplayMode': uiDisplayMode.id,
    };
  }

  ChildCompanion copyWith({
    ZodiacSign? zodiacSign,
    ZodiacElement? element,
    String? name,
    CompanionStage? stage,
    int? level,
    int? xp,
    int? energy,
    CompanionMood? mood,
    int? streakDays,
    String? lastCareDate,
    Map<String, String>? equippedItems,
    List<String>? unlockedItems,
    CompanionUiMode? uiDisplayMode,
  }) {
    final nextSign = zodiacSign ?? this.zodiacSign;
    final nextElement = element ?? nextSign.element;
    return ChildCompanion(
      zodiacSign: nextSign,
      element: nextElement,
      name: name ?? this.name,
      stage: stage ?? this.stage,
      level: level ?? this.level,
      xp: xp ?? this.xp,
      energy: energy ?? this.energy,
      mood: mood ?? this.mood,
      streakDays: streakDays ?? this.streakDays,
      lastCareDate: lastCareDate ?? this.lastCareDate,
      equippedItems:
          equippedItems ?? Map<String, String>.from(this.equippedItems),
      unlockedItems: unlockedItems ?? List<String>.from(this.unlockedItems),
      uiDisplayMode: uiDisplayMode ?? this.uiDisplayMode,
    );
  }

  static bool _isCareOverdue(String lastCareDate) {
    final parsed = _parseIsoDate(lastCareDate);
    if (parsed == null) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return today.difference(parsed).inDays > 1;
  }

  static DateTime? _parseIsoDate(String raw) {
    final parts = raw.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime(y, m, d);
  }
}