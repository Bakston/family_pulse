import 'dart:math';

import 'child_companion.dart';

enum CompanionDialogueContext {
  greeting,
  sleepy,
  fullTank,
  lowEnergy,
  careAction,
  levelUp,
}

class CompanionDialogue {
  static final Random _random = Random();

  static String getPhrase({
    required ChildCompanion companion,
    CompanionDialogueContext? forcedContext,
    String? excludePhrase,
  }) {
    final context = forcedContext ?? resolveContext(companion);
    final pool = _phrasesFor(companion.zodiacSign, context);
    if (pool.isEmpty) return companion.zodiacSign.traitHint;

    if (pool.length == 1) return pool.first;

    final filtered = excludePhrase == null
        ? pool
        : pool.where((item) => item != excludePhrase).toList();
    final candidates = filtered.isEmpty ? pool : filtered;
    return candidates[_random.nextInt(candidates.length)];
  }

  static CompanionDialogueContext resolveContext(ChildCompanion companion) {
    if (companion.isSleeping) {
      return CompanionDialogueContext.sleepy;
    }
    if (companion.energy >= 85) {
      return CompanionDialogueContext.fullTank;
    }
    if (companion.energy < 15) {
      return CompanionDialogueContext.lowEnergy;
    }
    return CompanionDialogueContext.greeting;
  }

  static List<String> _phrasesFor(
    ZodiacSign sign,
    CompanionDialogueContext context,
  ) {
    switch (sign) {
      case ZodiacSign.aries:
        switch (context) {
          case CompanionDialogueContext.greeting:
            return [
              'Готов к новым рекордам! Какая задача первая?',
              'Огонь внутри на максимуме — давай двигаться вперёд!',
              'Я на страже твоих побед. Нажми на меня, если нужен заряд бодрости!',
            ];
          case CompanionDialogueContext.sleepy:
            return [
              'Хр-р… даже самым смелым героям нужен отдых. Разбудишь уходом?',
              'Дремлю и коплю силы. Ничего не потеряно — просто покорми меня огнём!',
            ];
          case CompanionDialogueContext.fullTank:
            return [
              'Бак энергии почти полный! Давай пустим её в XP прямо сейчас!',
              'Энергии через край — жми на уход, освободим место для новых побед!',
            ];
          case CompanionDialogueContext.lowEnergy:
            return [
              'Энергия на исходе! Выполни задание или выдержи лимит экрана.',
              'Нужно подзарядиться — заглянем в список дел?',
            ];
          case CompanionDialogueContext.careAction:
            return [
              'Вот это заряд! Чувствую, как растут силы!',
              'Отлично! Место в баке освободилось, опыт пошёл вверх!',
            ];
          case CompanionDialogueContext.levelUp:
            return [
              'Новый уровень! Мы стали ещё мощнее!',
              'Ура! Пламя стало ярче — двигаемся к следующей вершине!',
            ];
        }

      case ZodiacSign.taurus:
        switch (context) {
          case CompanionDialogueContext.greeting:
            return [
              'Шаг за шагом — так строятся самые крепкие победы.',
              'Спокойный ритм и порядок приносят лучший результат.',
              'Рад тебя видеть! Как проходит день?',
            ];
          case CompanionDialogueContext.sleepy:
            return [
              'Тихо посапываю под тёплым пледом… заглянешь ко мне позже?',
              'Я просто прилёг отдохнуть. Всё твоё снаряжение на месте.',
            ];
          case CompanionDialogueContext.fullTank:
            return [
              'Запасы энергии полны. Самое время вложить их в развитие!',
              'Бак заполнен до краёв — давай переведём энергию в опыт.',
            ];
          case CompanionDialogueContext.lowEnergy:
            return [
              'Запасы энергии почти закончились. Пора пополнить их полезным делом.',
              'Чтобы расти дальше, нам пригодится немного свежей энергии.',
            ];
          case CompanionDialogueContext.careAction:
            return [
              'Приятная забота! Силы прибавляются уверенно и надёжно.',
              'Спасибо! Теперь в баке снова есть место для новых наград.',
            ];
          case CompanionDialogueContext.levelUp:
            return [
              'Новый уровень достигнут! Упорство всегда окупается.',
              'Мы стали сильнее и устойчивее. Так держать!',
            ];
        }

      case ZodiacSign.gemini:
        switch (context) {
          case CompanionDialogueContext.greeting:
            return [
              'Привет-привет! У меня уже три идеи, как провести этот день!',
              'Любопытно, какое задание ты выполнишь следующим?',
              'Я тут! Нажимай на меня — поделюсь настроением!',
            ];
          case CompanionDialogueContext.sleepy:
            return [
              'М-м… смотрел сон про далёкие созвездия. Уже просыпаюсь!',
              'Немного задремал, пока тебя не было. Все уровни на месте!',
            ];
          case CompanionDialogueContext.fullTank:
            return [
              'Ого, энергия почти на 100%! Скорее трать её в опыт, чтобы не пропадала!',
              'Бак забит под завязку! Нажми кнопку ухода — освободим место!',
            ];
          case CompanionDialogueContext.lowEnergy:
            return [
              'Энергии маловато — давай добудем ещё за задания или лимит времени!',
              'Мне бы немного свежего ветра и энергии из твоих задач!',
            ];
          case CompanionDialogueContext.careAction:
            return [
              'Класс! Свежий ветер в паруса и плюс к опыту!',
              'Здорово! Теперь можно снова собирать энергию за привычки!',
            ];
          case CompanionDialogueContext.levelUp:
            return [
              'Уровень вырос! Столько всего нового впереди!',
              'Есть новый уровень! Мы отличная команда!',
            ];
        }

      case ZodiacSign.cancer:
        switch (context) {
          case CompanionDialogueContext.greeting:
            return [
              'Очень рад, что ты зашёл. Вместе нам всё по плечу.',
              'Я рядом и всегда поддерживаю тебя в твоих делах.',
              'Спокойной волной движемся к твоей большой цели.',
            ];
          case CompanionDialogueContext.sleepy:
            return [
              'Тихо качаюсь на волнах сна… когда будешь готов, просто поухаживай за мной.',
              'Я отдохнул и ничуть не обиделся. Рад, что ты вернулся!',
            ];
          case CompanionDialogueContext.fullTank:
            return [
              'Волна энергии достигла максимума! Пора превратить её в XP.',
              'Бак почти полон — давай потратим энергию на рост!',
            ];
          case CompanionDialogueContext.lowEnergy:
            return [
              'Энергии осталось совсем чуть-чуть. Пополним её полезными делами?',
              'Заглянем в задания — там ждёт новая энергия заботы.',
            ];
          case CompanionDialogueContext.careAction:
            return [
              'Спасибо за тепло и заботу! Мне сразу стало бодрее.',
              'Волна силы прошла! Опыт вырос, а место в баке освободилось.',
            ];
          case CompanionDialogueContext.levelUp:
            return [
              'Новый уровень! Я так горжусь нашими успехами!',
              'Мы стали ещё ближе к следующей стадии эволюции!',
            ];
        }

      case ZodiacSign.leo:
        switch (context) {
          case CompanionDialogueContext.greeting:
            return [
              'Сияем ярко! Сегодня отличный день для больших свершений.',
              'Настоящий лидер держит слово и не забывает о своём спутнике!',
              'Я в отличной форме — покажем высший класс?',
            ];
          case CompanionDialogueContext.sleepy:
            return [
              'Даже звёздам нужен перерыв… но один уход — и я снова в центре внимания!',
              'Дремал в лучах заката. Никаких штрафов — просто пора размяться!',
            ];
          case CompanionDialogueContext.fullTank:
            return [
              'Энергия сияет на максимуме! Скорее вкладывай её в опыт!',
              'Бак почти полон — пора прокачаться и освободить место для новых наград!',
            ];
          case CompanionDialogueContext.lowEnergy:
            return [
              'Солнечный запас на исходе. Пора выполнить задание!',
              'Нужно подкрепиться энергией — проверим список задач?',
            ];
          case CompanionDialogueContext.careAction:
            return [
              'Блестяще! Опыт прибавился, энергия пошла в дело!',
              'Вот это королевский уход! Готов принимать новые награды!',
            ];
          case CompanionDialogueContext.levelUp:
            return [
              'Новый уровень! Мы сияем ещё ярче!',
              'Великолепно! Ещё один шаг к легендарному облику!',
            ];
        }

      case ZodiacSign.virgo:
        switch (context) {
          case CompanionDialogueContext.greeting:
            return [
              'Всё под контролем: задачи, режим и наш прогресс.',
              'Аккуратность в мелочах приводит к большим победам.',
              'Готов помочь тебе держать отличный темп каждый день.',
            ];
          case CompanionDialogueContext.sleepy:
            return [
              'Режим энергосбережения включён. После ухода сразу вернусь в строй.',
              'Отдыхаю без потери прогресса. Рад видеть тебя снова!',
            ];
          case CompanionDialogueContext.fullTank:
            return [
              'Шкала энергии почти на 100%. Оптимальный момент перевести её в XP!',
              'Чтобы новые награды не упирались в потолок, пора сделать уход.',
            ];
          case CompanionDialogueContext.lowEnergy:
            return [
              'Уровень энергии низкий. Самое время закрыть пару дел из списка.',
              'Для следующего шага развития нужно немного энергии заботы.',
            ];
          case CompanionDialogueContext.careAction:
            return [
              'Отличный расчёт: энергия переведена в опыт, бак свободен.',
              'Всё чётко! Прогресс записан, двигаемся дальше.',
            ];
          case CompanionDialogueContext.levelUp:
            return [
              'Уровень повышен! Система работает идеально.',
              'Превосходный результат — планомерный рост даёт плоды!',
            ];
        }

      case ZodiacSign.libra:
        switch (context) {
          case CompanionDialogueContext.greeting:
            return [
              'Баланс учёбы, отдыха и экрана — вот наш главный секрет!',
              'Приятно снова оказаться с тобой на одной волне.',
              'Гармония в делах помогает расти легко и с удовольствием.',
            ];
          case CompanionDialogueContext.sleepy:
            return [
              'Тихий отдых восстановил равновесие. Разбудишь меня уходом?',
              'Я немного задремал, но весь наш прогресс бережно сохранён.',
            ];
          case CompanionDialogueContext.fullTank:
            return [
              'Энергии накопилось под завязку! Пора уравновесить её новым опытом.',
              'Бак почти полон — давай потратим энергию на прокачку!',
            ];
          case CompanionDialogueContext.lowEnergy:
            return [
              'Чаша энергии опустела. Пополним её полезными привычками?',
              'Самое время заработать немного энергии за задачи или лимит экрана.',
            ];
          case CompanionDialogueContext.careAction:
            return [
              'Прекрасный баланс! Энергия пошла в рост, место освободилось.',
              'Спасибо! Чувствую лёгкость и прилив опыта.',
            ];
          case CompanionDialogueContext.levelUp:
            return [
              'Новый уровень! Гармония приносит отличные плоды!',
              'Мы поднялись выше — поздравляю нас обоих!',
            ];
        }

      case ZodiacSign.scorpio:
        switch (context) {
          case CompanionDialogueContext.greeting:
            return [
              'Собранность и сила воли — вот что делает нас непобедимыми.',
              'Я вижу твою решимость. Доведём начатое до конца!',
              'Глубокий фокус помогает преодолеть любую преграду.',
            ];
          case CompanionDialogueContext.sleepy:
            return [
              'Коплю силы в тишине… одно действие ухода — и я снова в деле.',
              'Даже в спячке я не теряю ни единицы опыта. Возвращайся в ритм!',
            ];
          case CompanionDialogueContext.fullTank:
            return [
              'Энергия достигла предела! Направь её в XP, чтобы не сдерживать поток.',
              'Бак почти полон — самое время превратить запас в силу!',
            ];
          case CompanionDialogueContext.lowEnergy:
            return [
              'Резерв энергии на минимуме. Пора добыть новую в заданиях.',
              'Нужен свежий импульс — выполним задачу или выдержим лимит экрана?',
            ];
          case CompanionDialogueContext.careAction:
            return [
              'Мощно! Энергия переплавлена в чистый опыт.',
              'Отлично. Пространство для новых наград снова открыто.',
            ];
          case CompanionDialogueContext.levelUp:
            return [
              'Новый уровень! Наша сила стала ещё глубже.',
              'Отличный прорыв! Продолжаем в том же духе.',
            ];
        }

      case ZodiacSign.sagittarius:
        switch (context) {
          case CompanionDialogueContext.greeting:
            return [
              'Вперёд навстречу приключениям! Что интересного сегодня?',
              'Каждый выполненный пункт — шаг к новым горизонтам!',
              'Я готов к старту! Посмотрим, как далеко мы продвинемся.',
            ];
          case CompanionDialogueContext.sleepy:
            return [
              'Привал на звёздной тропе… покормишь меня уходом, и снова в путь!',
              'Немного вздремнул после дороги. Весь прогресс в целости!',
            ];
          case CompanionDialogueContext.fullTank:
            return [
              'Энергия бьёт ключом! Трать её на XP, чтобы собирать новую!',
              'Почти 100%! Давай прокачаемся и освободим место в рюкзаке!',
            ];
          case CompanionDialogueContext.lowEnergy:
            return [
              'Запасы в дороге закончились — пора заглянуть в задания!',
              'Нужна свежая энергия для следующего рывка!',
            ];
          case CompanionDialogueContext.careAction:
            return [
              'Отличный рывок! Опыт вырос, дорога свободна!',
              'Супер! Теперь можно снова собирать награды за привычки!',
            ];
          case CompanionDialogueContext.levelUp:
            return [
              'Новый уровень! Открываем следующий горизонт!',
              'Ура! Наш маршрут становится ещё интереснее!',
            ];
        }

      case ZodiacSign.capricorn:
        switch (context) {
          case CompanionDialogueContext.greeting:
            return [
              'Дисциплина и терпение приводят на самую вершину.',
              'Стабильный прогресс каждый день — лучший план.',
              'Я здесь и готов фиксировать твои новые достижения.',
            ];
          case CompanionDialogueContext.sleepy:
            return [
              'Короткая передышка на маршруте. Уход вернёт меня в рабочий режим.',
              'Отдыхаю без потери достижений. Продолжим восхождение?',
            ];
          case CompanionDialogueContext.fullTank:
            return [
              'Энергия почти на максимуме. Пора конвертировать её в опыт!',
              'Бак заполнен — не держи ресурс без дела, жми на уход.',
            ];
          case CompanionDialogueContext.lowEnergy:
            return [
              'Энергия на нуле. Пора выполнить задание и пополнить резерв.',
              'Для следующего шага вверх нужна энергия заботы.',
            ];
          case CompanionDialogueContext.careAction:
            return [
              'Принято! Энергия переведена в опыт, резерв освобождён.',
              'Надёжный шаг вперёд. Так и достигаются вершины.',
            ];
          case CompanionDialogueContext.levelUp:
            return [
              'Новый уровень покорен! Отличная выдержка!',
              'Высота взята! Двигаемся к следующей стадии.',
            ];
        }

      case ZodiacSign.aquarius:
        switch (context) {
          case CompanionDialogueContext.greeting:
            return [
              'Свежий взгляд на привычные дела творит чудеса!',
              'Интересно, какой рекорд мы поставим сегодня?',
              'Я на связи! Нажимай на меня, если захочешь поболтать.',
            ];
          case CompanionDialogueContext.sleepy:
            return [
              'Перезагружаю звёздные контуры… разбуди меня заботой!',
              'Немного задремал в облаках. Все твои достижения сохранены!',
            ];
          case CompanionDialogueContext.fullTank:
            return [
              'Аккумулятор почти на 100%! Самое время влить энергию в XP!',
              'Бак полон — освободи место для новых идей и наград!',
            ];
          case CompanionDialogueContext.lowEnergy:
            return [
              'Заряд на минимуме! Пополним его полезными делами?',
              'Нужен импульс энергии — заглянем в список заданий?',
            ];
          case CompanionDialogueContext.careAction:
            return [
              'Отличный апгрейд! Опыт вырос, бак снова готов к работе!',
              'Энергия успешно преобразована в прогресс!',
            ];
          case CompanionDialogueContext.levelUp:
            return [
              'Апгрейд завершён — новый уровень!',
              'Мы вышли на новую орбиту! Отличная работа!',
            ];
        }

      case ZodiacSign.pisces:
        switch (context) {
          case CompanionDialogueContext.greeting:
            return [
              'Мечты сбываются, когда каждый день делаешь к ним маленький шаг.',
              'Тихая вода хранит большую силу. Рад быть с тобой!',
              'Вместе мы легко проплывём через любые задачи дня.',
            ];
          case CompanionDialogueContext.sleepy:
            return [
              'Плыву по тихим снам… когда захочешь, просто поухаживай за мной.',
              'Я отдохнул в глубине и ничего не растерял. Рад тебя видеть!',
            ];
          case CompanionDialogueContext.fullTank:
            return [
              'Поток энергии почти полон! Пора превратить его в опыт.',
              'Бак заполнен до краёв — давай сделаем уход и освободим место!',
            ];
          case CompanionDialogueContext.lowEnergy:
            return [
              'Ручеёк энергии почти иссяк. Пополним его добрыми делами?',
              'Заглянем в задания — там ждёт новая порция энергии.',
            ];
          case CompanionDialogueContext.careAction:
            return [
              'Спасибо за заботу! Волна опыта поднялась выше.',
              'Как приятно! Теперь в баке снова есть место для новых наград.',
            ];
          case CompanionDialogueContext.levelUp:
            return [
              'Новый уровень! Наша сказка становится ярче!',
              'Чудесно! Мы стали на шаг ближе к новой форме!',
            ];
        }
    }
  }
}