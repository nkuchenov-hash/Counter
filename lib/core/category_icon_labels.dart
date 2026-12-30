import 'package:counter/core/category_icon_ru_vocabulary.dart';

/// Reviewed compound names take priority over literal token translations.
/// Any technical compound not listed here still gets a Russian descriptor and
/// all translated word aliases, including official non-24px metadata.
const Map<String, String> kFluentRussianPhrases = {
  'arrow left': 'Стрелка влево',
  'arrow right': 'Стрелка вправо',
  'arrow up': 'Стрелка вверх',
  'arrow down': 'Стрелка вниз',
  'arrow clockwise': 'Поворот по часовой стрелке',
  'arrow counterclockwise': 'Поворот против часовой стрелки',
  'arrow sync': 'Синхронизация',
  'arrow download': 'Скачать',
  'arrow upload': 'Загрузить',
  'animal dog': 'Собака',
  'animal cat': 'Кошка',
  'animal rabbit': 'Кролик',
  'animal turtle': 'Черепаха',
  'animal paw': 'Лапа',
  'vehicle car': 'Автомобиль',
  'vehicle cab': 'Такси',
  'vehicle bicycle': 'Велосипед',
  'vehicle bus': 'Автобус',
  'vehicle truck': 'Грузовик',
  'vehicle motorcycle': 'Мотоцикл',
  'vehicle ship': 'Корабль',
  'vehicle subway': 'Метро',
  'vehicle tractor': 'Трактор',
  'vehicle cable car': 'Канатная дорога',
  'food apple': 'Яблоко',
  'food cake': 'Торт',
  'food carrot': 'Морковь',
  'food chicken leg': 'Куриная ножка',
  'food egg': 'Яйцо',
  'food fish': 'Рыба',
  'food grains': 'Крупа',
  'food pizza': 'Пицца',
  'food toast': 'Тост',
  'drink coffee': 'Кофе',
  'drink beer': 'Пиво',
  'drink wine': 'Вино',
  'drink margarita': 'Коктейль Маргарита',
  'sport soccer': 'Футбол',
  'sport basketball': 'Баскетбол',
  'sport baseball': 'Бейсбол',
  'sport hockey': 'Хоккей',
  'sport american football': 'Американский футбол',
  'weather sunny': 'Солнечная погода',
  'weather cloudy': 'Облачная погода',
  'weather rain': 'Дождливая погода',
  'weather snow': 'Снег',
  'weather thunderstorm': 'Гроза',
  'weather fog': 'Туман',
  'weather partly cloudy': 'Переменная облачность',
  'weather rain showers': 'Ливень',
  'weather snow shower': 'Снегопад',
  'weather blowing snow': 'Метель',
  'weather duststorm': 'Пыльная буря',
  'text align left': 'Выравнивание текста по левому краю',
  'text align right': 'Выравнивание текста по правому краю',
  'text align center': 'Выравнивание текста по центру',
  'text align justify': 'Выравнивание текста по ширине',
  'text bold': 'Полужирный текст',
  'text italic': 'Курсив',
  'text underline': 'Подчёркнутый текст',
  'text strikethrough': 'Зачёркнутый текст',
  'text lowercase': 'Строчные буквы',
  'text uppercase': 'Прописные буквы',
  'text word count': 'Количество слов',
  'text line spacing': 'Межстрочный интервал',
  'document pdf': 'Документ PDF',
  'data pie': 'Круговая диаграмма',
  'data bar': 'Столбчатая диаграмма',
  'data histogram': 'Гистограмма',
  'data scatter': 'Точечная диаграмма',
  'data waterfall': 'Каскадная диаграмма',
  'data treemap': 'Древовидная диаграмма',
  'data line': 'Линейный график',
  'building office': 'Офисное здание',
  'building factory': 'Завод',
  'building lighthouse': 'Маяк',
  'building mosque': 'Мечеть',
  'building shop': 'Магазин',
  'building skyscraper': 'Небоскрёб',
  'building townhouse': 'Таунхаус',
  'calendar work week': 'Рабочая неделя',
  'calendar day': 'День календаря',
  'calendar month': 'Месяц календаря',
  'calendar today': 'Сегодня',
  'hand thumb up': 'Нравится',
  'hand thumb down': 'Не нравится',
  'person walking': 'Ходьба',
  'person running': 'Бег',
  'person swimming': 'Плавание',
  'person support': 'Поддержка',
  'shield checkmark': 'Защита подтверждена',
  'settings cog': 'Настройки',
  'credit card': 'Банковская карта',
  'money calculator': 'Калькулятор финансов',
  'shopping cart': 'Тележка для покупок',
  'shopping bag': 'Сумка для покупок',
  'lightbulb filament': 'Лампа накаливания',
  'phone mobile': 'Мобильный телефон',
  'video camera': 'Видеокамера',
  'wifi off': 'Wi-Fi отключён',
  'bluetooth off': 'Bluetooth отключён',
  'battery charge': 'Зарядка аккумулятора',
  'eye off': 'Скрытый просмотр',
  'heart pulse': 'Сердечный пульс',
  'chair office': 'Офисное кресло',
  'showerhead': 'Душевая лейка',
  'washer': 'Стиральная машина',
  'dishwasher': 'Посудомоечная машина',
  'clothes hanger': 'Вешалка для одежды',
  'hourglass': 'Песочные часы',
  'microscope': 'Микроскоп',
  'swimming pool': 'Бассейн',
};

/// A label plus searchable Russian token/phrase variations. We use a
/// compositional descriptor for technical combinations instead of pretending
/// every variant has a hand-written sentence. Every source token is covered.
({String label, String aliases}) localizeFluentIconName(String name) {
  final tokens = name.split('_');
  final parts = <String>[];
  final aliases = <String>{
    for (final token in tokens) kFluentRussianTokens[token] ?? token,
  };
  var i = 0;
  while (i < tokens.length) {
    var matched = false;
    for (var n = 4; n >= 1; n--) {
      if (i + n > tokens.length) continue;
      final phrase = tokens.sublist(i, i + n).join(' ');
      final localized = kFluentRussianPhrases[phrase];
      if (localized == null) continue;
      parts.add(localized);
      aliases.add(localized);
      i += n;
      matched = true;
      break;
    }
    if (matched) continue;
    final translated = kFluentRussianTokens[tokens[i]] ?? tokens[i];
    parts.add(translated.split(',').first.trim());
    i++;
  }
  final label = parts.join(' · ');
  return (label: label.isEmpty ? label :
      '${label[0].toUpperCase()}${label.substring(1)}',
    aliases: aliases.join(' | '));
}
