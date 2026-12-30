import 'package:counter/core/legacy_category_icon_ids.dart';
import 'dart:async';
import 'dart:convert';

import 'package:counter/core/category_color_palette.dart';
import 'package:counter/core/category_icon_catalog_generated.g.dart';
import 'package:counter/core/category_icon_labels.dart';
import 'package:counter/core/category_icon_search.dart';
import 'package:counter/core/category_icon_svg_catalog.dart';
import 'package:counter/core/category_icon_legacy_replacements.dart';
import 'package:counter/core/fluent_full_catalog_generated.g.dart';
import 'package:counter/data/models.dart';
import 'package:counter/data/local_sync/category_local_journal.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter_svg/flutter_svg.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CategoryIconChoice {
  const CategoryIconChoice(this.key, this.ru, this.en, this.group, this.synonyms);
  final String key, ru, en, group, synonyms;
}

const List<CategoryIconChoice> _legacyCategoryIconCatalog = [
  CategoryIconChoice('heart', 'Сердце', 'Heart', 'Личное', 'здоровье жизнь love health'),
  CategoryIconChoice('cake', 'Торт', 'Cake', 'Личное', 'еда праздник food birthday'),
  CategoryIconChoice('home', 'Дом', 'Home', 'Личное', 'жилье семья house'),
  CategoryIconChoice('moon', 'Луна', 'Moon', 'Личное', 'сон ночь sleep'),
  CategoryIconChoice('book', 'Книга', 'Book', 'Учёба', 'учеба школа read education'),
  CategoryIconChoice('briefcase', 'Работа', 'Briefcase', 'Работа', 'офис дело проект work'),
  CategoryIconChoice('calendar', 'Календарь', 'Calendar', 'Организация', 'дата план date'),
  CategoryIconChoice('folder', 'Папка', 'Folder', 'Организация', 'список категория directory'),
  CategoryIconChoice('clock', 'Время', 'Clock', 'Организация', 'часы расписание time'),
  CategoryIconChoice('bell', 'Уведомление', 'Bell', 'Организация', 'напоминание alert'),
  CategoryIconChoice('star', 'Звезда', 'Star', 'Организация', 'избранное важное favorite'),
  CategoryIconChoice('camera', 'Камера', 'Camera', 'Творчество', 'фото photography'),
  CategoryIconChoice('cart', 'Покупки', 'Shopping cart', 'Финансы', 'магазин расходы shopping'),
  CategoryIconChoice('lock', 'Замок', 'Lock', 'Организация', 'пароль безопасность security'),
  CategoryIconChoice('archive_box', 'Архив', 'Archive', 'Организация', 'хранение архив'),
  CategoryIconChoice('banknotes', 'Деньги', 'Cash', 'Финансы', 'наличные доход зарплата деньги'),
  CategoryIconChoice('bell_alert', 'Тревога', 'Alert bell', 'Организация', 'уведомление сигнал'),
  CategoryIconChoice('bell_snooze', 'Отложенное уведомление', 'Snoozed bell', 'Организация', 'напоминание'),
  CategoryIconChoice('bolt', 'Энергия', 'Energy', 'Личное', 'электричество молния'),
  CategoryIconChoice('bug_ant', 'Ошибка', 'Bug', 'Работа', 'насекомое баг разработка'),
  CategoryIconChoice('building_office', 'Офис', 'Office building', 'Работа', 'здание бизнес'),
  CategoryIconChoice('building_office_2', 'Небоскрёб', 'Skyscraper', 'Работа', 'город офис'),
  CategoryIconChoice('building_storefront', 'Магазин', 'Storefront', 'Финансы', 'торговля покупки'),
  CategoryIconChoice('calendar_date_range', 'Период', 'Date range', 'Организация', 'календарь даты'),
  CategoryIconChoice('calendar_days', 'День', 'Calendar day', 'Организация', 'расписание'),
  CategoryIconChoice('check_badge', 'Достижение', 'Verified badge', 'Организация', 'успех награда выполнено'),
  CategoryIconChoice('code_bracket', 'Код', 'Code', 'Работа', 'разработка программирование'),
  CategoryIconChoice('computer_desktop', 'Компьютер', 'Computer', 'Работа', 'пк ноутбук техника'),
  CategoryIconChoice('credit_card', 'Банковская карта', 'Credit card', 'Финансы', 'оплата платеж'),
  CategoryIconChoice('device_tablet', 'Планшет', 'Tablet', 'Работа', 'устройство техника'),
  CategoryIconChoice('document_chart_bar', 'Отчёт', 'Report', 'Работа', 'аналитика диаграмма'),
  CategoryIconChoice('document_check', 'Подписанный документ', 'Approved document', 'Работа', 'проверка документ'),
  CategoryIconChoice('envelope_open', 'Прочитанное письмо', 'Read mail', 'Организация', 'почта письма'),
  CategoryIconChoice('exclamation_triangle', 'Предупреждение', 'Warning', 'Организация', 'опасность ошибка'),
  CategoryIconChoice('eye_dropper', 'Пипетка', 'Eyedropper', 'Творчество', 'цвет дизайн'),
  CategoryIconChoice('face_frown', 'Грусть', 'Sad face', 'Личное', 'настроение эмоции'),
  CategoryIconChoice('film', 'Кино', 'Film', 'Творчество', 'фильм видео'),
  CategoryIconChoice('finger_print', 'Отпечаток', 'Fingerprint', 'Личное', 'биометрия безопасность'),
  CategoryIconChoice('hand_raised', 'Рука', 'Raised hand', 'Личное', 'волонтёр помощь'),
  CategoryIconChoice('hand_thumb_up', 'Нравится', 'Thumbs up', 'Личное', 'одобрение'),
  CategoryIconChoice('hand_thumb_down', 'Не нравится', 'Thumbs down', 'Личное', 'отзыв'),
  CategoryIconChoice('home_modern', 'Жилой дом', 'Residential building', 'Личное', 'дом жильё недвижимость'),
  CategoryIconChoice('inbox', 'Входящие', 'Inbox', 'Организация', 'почта'),
  CategoryIconChoice('language', 'Языки', 'Languages', 'Учёба', 'перевод иностранные'),
  CategoryIconChoice('newspaper', 'Новости', 'News', 'Организация', 'газета статьи'),
  CategoryIconChoice('paper_airplane', 'Отправка', 'Send', 'Организация', 'сообщения'),
  CategoryIconChoice('paper_clip', 'Вложения', 'Attachments', 'Организация', 'файлы скрепка'),
  CategoryIconChoice('presentation_chart_line', 'График', 'Line chart', 'Работа', 'рост статистика'),
  CategoryIconChoice('receipt_percent', 'Чек', 'Receipt', 'Финансы', 'скидка процент'),
  CategoryIconChoice('receipt_refund', 'Возврат', 'Refund', 'Финансы', 'покупки чек'),
  CategoryIconChoice('shield_exclamation', 'Безопасность', 'Security alert', 'Работа', 'защита'),
  CategoryIconChoice('sparkles', 'Идеи', 'Sparkles', 'Творчество', 'творчество магия'),
  CategoryIconChoice('speaker_wave', 'Звук', 'Audio', 'Творчество', 'музыка колонка'),
  CategoryIconChoice('ticket', 'Билет', 'Ticket', 'Личное', 'кино поездка'),
  CategoryIconChoice('wifi', 'Wi-Fi', 'Wi-Fi', 'Работа', 'сеть интернет'),
];

/// Everyday objects and activities are the primary category vocabulary.
/// Legacy icon keys remain renderable, but controls are hidden from selection.
final List<CategoryIconChoice> kCategoryIconCatalog =
    List<CategoryIconChoice>.unmodifiable([
  ..._legacyCategoryIconCatalog,
  for (final item in kHumanCategorySubjects)
    CategoryIconChoice(item.key, item.ru, item.en, item.group, item.synonyms),
]);
String _iconLabel(String key) => key.split('_')
    .map((part) => part.isEmpty ? part
        : '${part[0].toUpperCase()}${part.substring(1)}').join(' ');

String _iconGroup(String key) {
  if (RegExp(r'work|briefcase|building|person|people|team|office').hasMatch(key)) return 'Работа';
  if (RegExp(r'money|wallet|credit|cash|coin|payment|cart|shopping|bank').hasMatch(key)) return 'Финансы';
  if (RegExp(r'book|school|academic|education|library|notebook').hasMatch(key)) return 'Учёба';
  if (RegExp(r'camera|photo|paint|brush|music|video|film|color').hasMatch(key)) return 'Творчество';
  if (RegExp(r'calendar|date|clock|folder|list|check|search|filter|archive').hasMatch(key)) return 'Организация';
  if (RegExp(r'heart|home|moon|cake|health|food|sleep').hasMatch(key)) return 'Личное';
  return 'Прочее';
}

/// Safe migration from previous family-specific icon keys to stable semantic IDs.
/// Unknown older choices are kept in local storage without a misleading remap.
const Map<String, String> kPreviousIconAliases = {
  'add': 'plus',
  'alert': 'bell',
  'book_open': 'book',
  'chat': 'chat_bubble_left',
  'checkmark_circle': 'check_circle',
  'data_bar_vertical': 'chart_bar',
  'data_pie': 'chart_pie',
  'delete': 'trash',
  'dismiss': 'x_mark',
  'document_copy': 'document_duplicate',
  'edit': 'pencil',
  'emoji_smile_slight': 'face_smile',
  'food_cake': 'cake',
  'globe': 'globe_alt',
  'hat_graduation': 'academic_cap',
  'image': 'photo',
  'lightbulb': 'light_bulb',
  'location': 'map_pin',
  'lock_closed': 'lock',
  'mail': 'envelope',
  'mic': 'microphone',
  'music_note_1': 'musical_note',
  'people': 'users',
  'person': 'user',
  'print': 'printer',
  'question_circle': 'question_mark_circle',
  'rocket': 'rocket_launch',
  'search': 'magnifying_glass',
  'settings': 'cog',
  'shield_checkmark': 'shield_check',
  'shopping_cart': 'cart',
  'text_bullet_list': 'list_bullet',
  'vehicle_truck': 'truck',
  'video': 'video_camera',
  'weather_moon': 'moon',
  'weather_sunny': 'sun',
};

/// Explicit subject whitelist: toolbar/navigation symbols cannot leak into
/// the category picker just because a backing icon exists.
const List<String> kLegacyCategorySubjectKeys = [
  // Familiar objects only. More specialized/business and UI controls
  // remain renderable for existing categories, not added to Everyday.
  'home', 'heart', 'briefcase', 'calendar', 'folder', 'clock', 'star',
  'book', 'cart', 'cake', 'moon', 'bell', 'lock', 'camera', 'wallet',
  'gift', 'phone', 'document', 'cloud', 'tag', 'trophy', 'map',
  'key', 'light_bulb', 'musical_note', 'sun', 'photo', 'paint_brush',
  'map_pin', 'shopping_bag', 'tv', 'food', 'fire', 'face_smile',
];

// Existing font artwork keeps exact identity. New selectable glyphs are
// genuine pinned SVGs with their own stable IDs and never replace old keys.
// Old saved category IDs keep their original identifiers. Their display artwork
// uses official Fluent or an exact-subject, optically harmonized replacement.
const _legacyOnlyArtworkKeys = <String>{
  'door', 'wardrobe', 'yoga', 'chair', 'fridge', 'microwave', 'bath', 'flowers',
};
const Map<String, String> _legacySupplementalArtwork = {
  'yoga': 'health__exercise_yoga',
  'fridge': 'fluent__refrigerator',
  'microwave': 'fluent__microwave',
  'bath': 'phosphor__bathtub',
};

CategorySupplementalIcon? _supplementalArtworkFor(String? key) =>
    kLegacyCategoryReplacementArtwork[key] ??
    kCategorySupplementalIcons[_legacySupplementalArtwork[key] ?? key];

typedef _CategoryGlyphPair = (IconData, IconData);

_CategoryGlyphPair _glyphPair(MatchedCategoryIcon icon) =>
    (icon.fluentOutline, icon.fluentFilled);

final Set<_CategoryGlyphPair> _officialFluentPairs = <_CategoryGlyphPair>{
  for (final icon in kFullFluentCategoryIcons.values) _glyphPair(icon),
};

// Semantic keys also repeat across legacy and everyday labels (e.g. TV,
// shopping bag and food). A set deduplicates identifiers *before* artworks
// are deduplicated by Fluent glyph identity.
final List<String> _everydayCandidateKeys = List<String>.unmodifiable(
  <String>{
    for (final item in kHumanCategorySubjects) item.key,
    ...kLegacyCategorySubjectKeys,
  },
);

final Map<_CategoryGlyphPair, String> _everydayRepresentatives = () {
  final selected = <_CategoryGlyphPair, String>{};
  for (final key in _everydayCandidateKeys) {
    if (_legacyOnlyArtworkKeys.contains(key)) continue;
    final icon = kMatchedCategoryIcons[key];
    if (icon == null) continue;
    final glyph = _glyphPair(icon);
    if (_officialFluentPairs.contains(glyph)) {
      selected.putIfAbsent(glyph, () => key);
    }
  }
  return Map<_CategoryGlyphPair, String>.unmodifiable(selected);
}();

bool isSelectableCategoryIconKey(String key) {
  // This function controls new picker choices only, not saved category validity.
  if (_legacyOnlyArtworkKeys.contains(key)) return false;
  if (kCategorySupplementalIcons.containsKey(key) ||
      _additionalEverydayFluent.containsKey(key)) return true;
  final icon = kMatchedCategoryIcons[key];
  if (icon == null) return false;
  return _everydayRepresentatives[_glyphPair(icon)] == key;
}

/// The canonical *picker* ID for an old alias/full-Fluent ID, by exact
/// Regular+Filled artwork identity. Never rewrite existing category records.
final Map<_CategoryGlyphPair, String> _fluentRepresentativeKeys = {
  for (final entry in kFullFluentCategoryIcons.entries)
    _glyphPair(entry.value): entry.key,
};

String? categoryPickerRepresentative(String key) {
  // Existing saved keys keep exact artwork; do not mutate old Favorites IDs.
  if (_legacyOnlyArtworkKeys.contains(key)) return null;
  if (kCategorySupplementalIcons.containsKey(key)) return key;
  final icon = kMatchedCategoryIcons[key] ?? kFullFluentCategoryIcons[key];
  if (icon == null) return null;
  final glyph = _glyphPair(icon);
  if (!_officialFluentPairs.contains(glyph)) return null;
  return _everydayRepresentatives[glyph] ??
      _fluentRepresentativeKeys[glyph];
}

/// Deliberately small human-first starter collection. The old v1 defaults
/// unintentionally selected the entire technical catalog (~100+ icons).
const List<String> kStarterCategoryIcons = [
  'dog', 'cat', 'tree', 'car', 'taxi', 'bicycle', 'person', 'family',
  'house', 'couch', 'bed', 'tv', 'washer', 'fridge', 'clothes_hanger',
  'dumbbell', 'soccer', 'sports', 'game', 'movie', 'coffee', 'pizza',
  'book_open', 'notebook', 'camera_photo', 'music', 'beach', 'mountain',
  'flowers', 'heart_health', 'walking', 'shopping_bag', 'suitcase',
  'calendar_date', 'wallet_money', 'work', 'gift_box', 'pet',
];

final List<String> kDefaultCategoryIconKeys = List<String>.unmodifiable(
  <String>{
    for (final key in kStarterCategoryIcons)
      if (categoryPickerRepresentative(key) case final String canonical)
        if (canonical.isNotEmpty) canonical,
  },
);

/// The default collections from older builds are recognizable by exact ID
/// set. Only those autogenerated sets are migrated; user-custom sets survive.
bool isLegacyAutoSelectedCollection(Iterable<String> source) {
  final keys = source.toSet();
  if (keys.isEmpty || keys.length != source.length) return false;
  const firstDefault = <String>[
    'home', 'heart', 'briefcase', 'calendar', 'folder', 'clock', 'star',
    'book', 'cart', 'cake', 'moon', 'bell', 'lock', 'camera', 'wallet',
    'gift', 'phone', 'document', 'cloud', 'tag', 'trophy', 'map',
    'key', 'light_bulb', 'pencil', 'musical_note',
  ];
  final oldIntersection = kMatchedCategoryIcons.keys.take(103).toSet();
  final oldExpanded = kMatchedCategoryIcons.keys.take(144).toSet();
  final oldAll = <String>{
    for (final item in kHumanCategorySubjects) item.key,
    ...kLegacyCategorySubjectKeys.where(kMatchedCategoryIcons.containsKey),
    ...<String>[
      'user', 'users', 'truck', 'beaker', 'globe_alt', 'house',
      'building_office', 'building_storefront', 'banknotes',
      'credit_card', 'calendar_days', 'calendar_date_range',
      'check_badge', 'computer_desktop', 'device_tablet', 'film',
      'inbox', 'newspaper', 'ticket', 'wifi', 'archive_box',
    ].where(kMatchedCategoryIcons.containsKey),
  };
  return (keys.length == firstDefault.length &&
          keys.containsAll(firstDefault)) ||
      (keys.length == oldIntersection.length &&
          keys.containsAll(oldIntersection)) ||
      (keys.length == oldExpanded.length && keys.containsAll(oldExpanded)) ||
      (keys.length == oldAll.length && keys.containsAll(oldAll));
}

const List<String> kCategorySubjectGroups = [
  'Все', 'Люди', 'Животные', 'Природа', 'Транспорт', 'Дом', 'Спорт',
  'Одежда', 'Еда', 'Увлечения', 'Учёба', 'Здоровье', 'Работа',
  'Финансы', 'Организация', 'Личное', 'Творчество', 'Прочее',
];

const Map<String, String> _groupNamesEn = {
  'Все': 'All', 'Люди': 'People', 'Животные': 'Animals',
  'Природа': 'Nature', 'Транспорт': 'Transport', 'Дом': 'Home',
  'Спорт': 'Sports', 'Одежда': 'Clothing', 'Еда': 'Food',
  'Увлечения': 'Hobbies', 'Учёба': 'Learning',
  'Здоровье': 'Health', 'Работа': 'Work', 'Финансы': 'Finance',
  'Организация': 'Planning', 'Личное': 'Personal',
  'Творчество': 'Creative', 'Прочее': 'Other',
};
String categorySubjectGroupName(String group, {required bool russian}) =>
    russian ? group : (_groupNamesEn[group] ?? group);

// These are already in the pinned font, but are useful everyday subjects
// rather than technical controls. Promote the same stable ID/artwork.
const Map<String, CategoryIconChoice> _additionalEverydayFluent = {
  'fluent__showerhead': CategoryIconChoice('fluent__showerhead', 'Душ',
      'Shower', 'Дом', 'душевая лейка | принять душ | мыться | showerhead'),
  'fluent__broom': CategoryIconChoice('fluent__broom', 'Уборка',
      'Cleaning', 'Дом', 'веник | метла | подметать | уборка дома | house cleaning | clean house | broom | clean'),
  'fluent__sleep': CategoryIconChoice('fluent__sleep', 'Сон',
      'Sleep', 'Личное', 'спать | отдых | ночной сон | sleeping'),
};

const Map<String, String> _everydaySearchAliases = {
  'washer': 'стирка | стирать бельё | стиральная машина | laundry | wash clothes',
  'dumbbell': 'гантели | силовая тренировка | тренажёрный зал | gym | workout',
  'sports': 'спорт | тренировка | тренировок | спортивная тренировка | спортивные тренировки | физкультура | fitness | exercise',
  'work': 'работа | рабочая встреча | офис | employment | job | briefcase',
  'car': 'машина | транспорт | автомобиль | поездка | vehicle | transport',
  'bed': 'кровать | постель | спальня | bed | bedtime',
  'walking': 'прогулка | ходьба | пешком | walk',
};

List<CategoryIconChoice> _buildSharedCatalog() {
  final metadata = {for (final item in kCategoryIconCatalog) item.key: item};
  final result = <CategoryIconChoice>[];
  final seen = <_CategoryGlyphPair>{};
  for (final key in _everydayCandidateKeys) {
    if (!isSelectableCategoryIconKey(key)) continue;
    final icon = kMatchedCategoryIcons[key]!;
    seen.add(_glyphPair(icon));
    final fluentAlias = _fluentRepresentativeKeys[_glyphPair(icon)] ?? key;
    final name = fluentAlias.replaceFirst('fluent__', '');
    final localized = localizeFluentIconName(name);
    final source = metadata[key] ??
        CategoryIconChoice(key, localized.label, _iconLabel(key),
            _iconGroup(key), key.replaceAll('_', ' '));
    result.add(CategoryIconChoice(
        source.key, source.ru, source.en, source.group,
        '${source.synonyms} | ${name.replaceAll('_', ' ')} | '
        '${localized.label} | ${localized.aliases} | ${_everydaySearchAliases[key] ?? ''}'));
  }
  for (final entry in _additionalEverydayFluent.entries) {
    final icon = kFullFluentCategoryIcons[entry.key]!;
    if (seen.add(_glyphPair(icon))) result.add(entry.value);
  }
  for (final entry in kCategorySupplementalIcons.entries) {
    final icon = entry.value;
    result.add(CategoryIconChoice(
        entry.key, icon.ru, icon.en, icon.group, icon.aliases));
  }
  return List<CategoryIconChoice>.unmodifiable(result);
}

class CategoryIconSelection {
  const CategoryIconSelection(this.key, {this.filled = false});
  final String key;
  final bool filled;
  Map<String, dynamic> toJson() => {'key': key, 'filled': filled};
  static CategoryIconSelection? fromJson(dynamic value) {
    if (value is! Map || value['key'] is! String) return null;
    final key = value['key'] as String;
    // Retain older device-local keys. Unmatched artwork renders as a folder,
    // but the original saved value is not silently replaced or deleted.
    return CategoryIconSelection(CategoryIconStore.canonicalKey(key) ?? key,
        filled: value['filled'] == true);
  }
  @override
  bool operator ==(Object other) =>
      other is CategoryIconSelection && key == other.key && filled == other.filled;
  @override
  int get hashCode => Object.hash(key, filled);
}

/// The composition root supplies the Brain; core never imports DatabaseService.
class CategoryIconAccountSource {
  const CategoryIconAccountSource({
    required this.owner, required this.profile, required this.roots,
    required this.changes, required this.stage,
  });
  final String? Function() owner;
  final String? Function() profile;
  final List<CategoryRule> Function() roots;
  final Stream<List<CategoryRule>> Function() changes;
  final Future<void> Function(CategoryRule category, String key, bool filled,
      {required bool legacyImport}) stage;
}

/// Local-first stable category artwork. Old codepoints remain intact;
/// authenticated selections use the owner-scoped durable Brain queue.
class CategoryIconStore extends ChangeNotifier {
  CategoryIconStore._();
  static final instance = CategoryIconStore._();
  // Legacy preferences remain an archive/fallback and seed empty server
  // slots only for their exact category. New owned edits live in the Brain.
  final Map<String, CategoryIconSelection> _values = {};
  Future<void>? _loadFuture;
  StreamSubscription<List<CategoryRule>>? _categorySubscription;
  CategoryIconAccountSource? _accountSource;
  Map<String, CategoryRule> _visibleRules = {};
  bool _preferencesLoaded = false;

  /// Bound once per authenticated composition root. Never scans the Brain
  /// from an icon widget build; the subscription keeps an exact-key index.
  void bindAccountSource(CategoryIconAccountSource? source) {
    final old = _categorySubscription;
    _categorySubscription = null;
    if (old != null) unawaited(old.cancel());
    _accountSource = source;
    _visibleRules = {};
    _visibleSignature = {};
    _visibleOwner = null;
    if (source != null && _preferencesLoaded) _subscribeAccount();
  }

  void _subscribeAccount() {
    final source = _accountSource;
    if (source == null || _categorySubscription != null) return;
    _onCategoriesChanged(source.roots());
    _categorySubscription = source.changes().listen((roots) {
      if (identical(source, _accountSource)) _onCategoriesChanged(roots);
    }, onError: (Object error) {
      debugPrint('Category icon catalog subscription: $error');
    });
  }
  final Set<String> _legacyAttempted = {};
  Map<String, String> _visibleSignature = {};
  String? _visibleOwner;
  bool _legacyImportRunning = false, _legacyImportRequested = false;
  static final List<CategoryIconChoice> _selectableCatalog =
      _buildSharedCatalog();

  // Only one tile per exact Fluent Regular/Filled pair. The curated
  // everyday name wins over a second fluent__ alias for the same artwork.
  static final List<CategoryIconChoice> _fullFluentCatalog =
      _buildUniqueFullFluentCatalog();

  static List<CategoryIconChoice> _buildUniqueFullFluentCatalog() {
    final choices = List<CategoryIconChoice>.from(_selectableCatalog);
    final seen = <_CategoryGlyphPair>{};
    for (final choice in _selectableCatalog) {
      final icon = kMatchedCategoryIcons[choice.key] ??
          kFullFluentCategoryIcons[choice.key];
      if (icon != null) seen.add(_glyphPair(icon));
    }
    for (final entry in kFullFluentCategoryIcons.entries) {
      if (!seen.add(_glyphPair(entry.value))) continue;
      final key = entry.key;
      final name = key.substring('fluent__'.length);
      final localized = localizeFluentIconName(name);
      choices.add(CategoryIconChoice(key, localized.label, _iconLabel(name),
          'Fluent', localized.aliases));
    }
    return List<CategoryIconChoice>.unmodifiable(choices);
  }

  static List<CategoryIconChoice> catalogFor({bool includeFullFluent = false}) =>
      includeFullFluent ? _fullFluentCatalog : _selectableCatalog;

  static final _catalogByKey = <String, CategoryIconChoice>{
    for (final icon in _fullFluentCatalog) icon.key: icon,
  };
  static final _legacyByKey = <String, CategoryIconChoice>{
    for (final icon in kCategoryIconCatalog) icon.key: icon,
  };
  static final _everydayKeys = _selectableCatalog.map((e) => e.key).toSet();
  static final _searchIndex = CategoryIconSearchIndex<CategoryIconChoice>([
    for (final item in _fullFluentCatalog)
      CategoryIconSearchDocument(item, key: item.key, russian: item.ru,
          english: item.en, aliases: item.synonyms,
          preferredAliases: _everydaySearchAliases[item.key] ??
              _additionalEverydayFluent[item.key]?.synonyms ??
              kCategorySupplementalIcons[item.key]?.aliases ?? '',
          everyday: _everydayKeys.contains(item.key)),
  ]);

  static List<CategoryIconChoice> search(String query) => _searchIndex.search(query);

  /// Read labels without changing a saved key. Aliases may refer to exactly
  /// the same artwork; unmatched legacy keys still render the neutral folder.
  static CategoryIconChoice choiceFor(String key) {
    final canonical = canonicalKey(key) ?? key;
    final replacement = kLegacyCategoryReplacementArtwork[canonical];
    if (replacement != null) return CategoryIconChoice(canonical, replacement.ru, replacement.en, replacement.group, replacement.aliases);
    final representative = categoryPickerRepresentative(canonical);
    final existing = _catalogByKey[canonical] ?? _legacyByKey[canonical] ??
        _catalogByKey[representative];
    if (existing != null) return existing;
    if (kFullFluentCategoryIcons.containsKey(canonical)) {
      final name = canonical.substring('fluent__'.length);
      final localized = localizeFluentIconName(name);
      return CategoryIconChoice(canonical, localized.label, _iconLabel(name),
          'Fluent', localized.aliases);
    }
    return CategoryIconChoice(key, 'Папка', 'Folder', 'Прочее', '');
  }

  /// Legacy font glyphs keep their original separate variants. A new
  /// outline-only licensed glyph never pretends to have a filled version.
  static bool supportsFill(String key) =>
      _supplementalArtworkFor(canonicalKey(key))?.supportsFill ?? true;

  // Kept for existing callers; now includes the approved supplement as well.
  static int get fullFluentCount => _fullFluentCatalog.length;
  static bool isValidKey(String key) =>
      _legacyOnlyArtworkKeys.contains(key) ||
      kMatchedCategoryIcons.containsKey(key) ||
      kFullFluentCategoryIcons.containsKey(key) ||
      kCategorySupplementalIcons.containsKey(key) ||
      _legacySupplementalArtwork.containsKey(key) ||
      kLegacyCategoryReplacementArtwork.containsKey(key);
  static String? canonicalKey(String key) => isValidKey(key)
      ? key : kPreviousIconAliases[key];

  List<String> _quickKeys = List<String>.from(kDefaultCategoryIconKeys);
  List<String> get quickKeys => List<String>.unmodifiable(_quickKeys);
  List<CategoryIconChoice> get quickCatalog {
    return List<CategoryIconChoice>.unmodifiable([
      for (final key in _quickKeys)
        if (_catalogByKey.containsKey(key)) _catalogByKey[key]!,
    ]);
  }

  static List<String> _uniqueFavoriteKeys(Iterable<String> keys) =>
      <String>{
        for (final key in keys)
          if (categoryPickerRepresentative(key) case final String canonical)
            if (canonical.isNotEmpty) canonical,
      }.toList();

  Future<void> setQuickKeys(Iterable<String> values) async {
    await ensureLoaded();
    // Only one favorite per icon image, including older aliases.
    // Material fallbacks remain renderable in old categories, not in pickers.
    final next = _uniqueFavoriteKeys(values);
    if (_sameStrings(_quickKeys, next)) return;
    final previous = List<String>.from(_quickKeys);
    _quickKeys = next;
    notifyListeners();
    try {
      await CategoryLocalJournal.writeQuick(
          await SharedPreferences.getInstance(), jsonEncode(next));
    } catch (_) {
      _quickKeys = previous;
      notifyListeners();
      rethrow;
    }
  }

  static bool _sameStrings(List<String> a, List<String> b) =>
      a.length == b.length &&
      List.generate(a.length, (i) => a[i] == b[i]).every((same) => same);

  /// A transient browser/device storage error must not poison every later
  /// save attempt with the same cached failed Future.
  Future<void> ensureLoaded() {
    if (_loadFuture != null) return _loadFuture!;
    final pending = _load().catchError((Object error, StackTrace stack) {
      _loadFuture = null;
      Error.throwWithStackTrace(error, stack);
    });
    _loadFuture = pending;
    return pending;
  }
  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = await CategoryLocalJournal.readIconPreferences(prefs);
    final savedQuick = saved.quick;
    if (savedQuick != null) {
      try {
        final raw = jsonDecode(savedQuick);
        if (raw is List) {
          final keys = raw.whereType<String>().where(isValidKey).toSet().toList();
          // A persisted favorites list is a user choice, including an empty
          // list. Starter icons apply only where no list has been saved.
          _quickKeys = _uniqueFavoriteKeys(keys);
        }
      } on FormatException { /* Keep the established defaults. */ }
    }
    for (final entry in saved.selections.entries) {
      try {
        final parsed = CategoryIconSelection.fromJson(jsonDecode(entry.value));
        if (parsed != null) _values[entry.key] = parsed;
      } on FormatException { /* Original preference bytes remain untouched. */ }
    }
    _preferencesLoaded = true;
    _subscribeAccount();
    notifyListeners();
  }

  Iterable<CategoryRule> _flattenCategories(List<CategoryRule> roots) sync* {
    for (final category in roots) {
      yield category;
      if (category.children != null) yield* _flattenCategories(category.children!);
    }
  }

  void _onCategoriesChanged(List<CategoryRule> roots) {
    final owner = _accountSource?.owner();
    _visibleRules = {
      if (owner != null)
        for (final rule in _flattenCategories(roots)) keyFor(rule): rule,
    };
    final next = <String, String>{
      for (final entry in _visibleRules.entries)
        entry.key: '${entry.value.iconKey}:${entry.value.iconFilled}:${entry.value.iconRevision}',
    };
    final changed = _visibleOwner != owner || !mapEquals(_visibleSignature, next);
    _visibleOwner = owner;
    _visibleSignature = next;
    if (changed) notifyListeners();
    if (owner == null || _values.isEmpty) return;
    if (_legacyImportRunning) {
      _legacyImportRequested = true;
      return;
    }
    unawaited(_importLegacyChoices(owner));
  }

  Future<void> _importLegacyChoices(String owner) async {
    if (_legacyImportRunning) return;
    _legacyImportRunning = true;
    final source = _accountSource;
    try {
      if (source == null) return;
      final rules = _flattenCategories(source.roots()).toList();
      for (final rule in rules) {
        if (!identical(_accountSource, source) || source.owner() != owner) break;
        // Only a verified server row on this exact profile. A legacy local
        // synthetic ID must not be reinterpreted as a different user's row.
        final backend = rule.backendRowId;
        if (backend == null || backend.isEmpty || rule.isArchived ||
            rule.iconRevision != 0 || (rule.iconKey?.isNotEmpty ?? false)) continue;
        final local = _values[keyFor(rule)];
        if (local == null || !RegExp(r'^[A-Za-z0-9_-]{1,160}$').hasMatch(local.key)) continue;
        final marker = '$owner:$backend';
        if (!_legacyAttempted.add(marker)) continue;
        try {
          await source.stage(rule, local.key, local.filled,
              legacyImport: true);
        } catch (error) {
          // No deletion and no silent overwrite. A future catalog event may
          // retry an unsuccessful durable capture.
          _legacyAttempted.remove(marker);
          debugPrint('Legacy category icon capture deferred: $error');
        }
      }
    } finally {
      _legacyImportRunning = false;
      if (_legacyImportRequested) {
        _legacyImportRequested = false;
        final current = _accountSource?.owner();
        if (current != null) unawaited(_importLegacyChoices(current));
      }
    }
  }

  static String keyFor(CategoryRule rule) {
    final backendId = rule.backendRowId;
    if (backendId != null && backendId.isNotEmpty) {
      // PocketBase IDs survive category renames and reordering.
      return 'pb:' + backendId;
    }
    return 'local:' + rule.id.toString() + ':' +
        (rule.normalizedId ?? rule.categoryKey);
  }
  CategoryIconSelection? explicitFor(CategoryRule rule) {
    final current = _visibleRules[keyFor(rule)] ?? rule;
    final key = current.iconKey;
    // Confirmed or pending account selection wins over an unversioned
    // old-device preference. The legacy data is never deleted.
    if (key != null && key.isNotEmpty) {
      return CategoryIconSelection(canonicalKey(key) ?? key,
          filled: current.iconFilled);
    }
    return _values[keyFor(rule)];
  }

  CategoryIconSelection selectionFor(CategoryRule rule) =>
      explicitFor(rule) ?? CategoryIconSelection(_legacyKey(rule));

  Future<void> setSelection(CategoryRule category, CategoryIconSelection choice) async {
    if (!isValidKey(choice.key)) throw ArgumentError.value(choice.key);
    await ensureLoaded();
    final source = _accountSource;
    if (source != null && (source.owner() != null || source.profile() != null)) {
      // Never pretend that an authenticated edit is saved on all devices if
      // its category/owner cannot be verified.
      final pending = source.stage(category, choice.key, choice.filled, legacyImport: false);
      notifyListeners();
      try { await pending; } finally { notifyListeners(); }
      return;
    }
    // A genuinely local standalone category (including offline draft/test
    // harness) has no authenticated backend to sync to. Keep its explicit
    // local choice with the same durable Web IndexedDB preference archive.
    final key = keyFor(category);
    final previous = _values[key];
    _values[key] = choice;
    notifyListeners();
    try {
      await CategoryLocalJournal.writeLocalSelection(
          await SharedPreferences.getInstance(), key, jsonEncode(choice.toJson()));
    } catch (_) {
      if (_values[key] == choice) {
        if (previous == null) {
          _values.remove(key);
        } else {
          _values[key] = previous;
        }
        notifyListeners();
      }
      rethrow;
    }
  }

  /// Best-effort initial mapping; never overwrites the original Material codepoint.
  static String _legacyKey(CategoryRule rule) {
    final cp = rule.iconCodePoint;
    if (cp == LegacyCategoryIconIds.workRounded ||
        cp == LegacyCategoryIconIds.workOutlineRounded) return 'briefcase';
    if (cp == LegacyCategoryIconIds.homeRounded) return 'home';
    if (cp == LegacyCategoryIconIds.favoriteRounded ||
        cp == LegacyCategoryIconIds.favoriteBorderRounded ||
        cp == LegacyCategoryIconIds.fitnessCenterRounded) return 'heart';
    if (cp == LegacyCategoryIconIds.restaurantRounded ||
        cp == LegacyCategoryIconIds.localCafeRounded) return 'cake';
    if (cp == LegacyCategoryIconIds.bedtimeOutlined ||
        cp == LegacyCategoryIconIds.bedRounded) return 'moon';
    if (cp == LegacyCategoryIconIds.bookRounded ||
        cp == LegacyCategoryIconIds.schoolRounded ||
        cp == LegacyCategoryIconIds.menuBookOutlined) return 'book';
    if (cp == LegacyCategoryIconIds.scheduleRounded ||
        cp == LegacyCategoryIconIds.accessTimeRounded) return 'clock';
    if (cp == LegacyCategoryIconIds.shoppingCartOutlined ||
        cp == LegacyCategoryIconIds.accountBalanceWalletOutlined) return 'cart';
    if (cp == LegacyCategoryIconIds.cameraAltOutlined) return 'camera';
    if (cp == LegacyCategoryIconIds.starOutlineRounded) return 'star';
    final n = rule.name.toLowerCase();
    if (n.contains('работ') || n.contains('work') || n.contains('office')) return 'briefcase';
    if (n.contains('дом') || n.contains('home')) return 'home';
    if (n.contains('сон') || n.contains('sleep')) return 'moon';
    if (n.contains('здоров') || n.contains('health') ||
        n.contains('жизн') || n.contains('life')) return 'heart';
    if (n.contains('еда') || n.contains('food')) return 'cake';
    if (n.contains('учеб') || n.contains('книг') || n.contains('school')) return 'book';
    if (n.contains('финанс') || n.contains('покуп') || n.contains('money')) return 'cart';
    if (n.contains('время') || n.contains('time')) return 'clock';
    return 'folder';
  }
}

class CategorySvgIcon extends StatelessWidget {
  const CategorySvgIcon({super.key, required this.selection,
    this.size = 24, this.color, this.semanticLabel});
  final CategoryIconSelection selection;
  final double size;
  final Color? color;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final tint = categoryIconGlyphColor(
      color ?? Theme.of(context).colorScheme.onSurface,
    );
    // A removed/unknown old key renders neutrally until the user reselects.
    final canonical = CategoryIconStore.canonicalKey(selection.key);
    final supplement = _supplementalArtworkFor(canonical);
    if (supplement != null) {
      return SvgPicture.string(supplement.svgFor(selection.filled),
          width: size, height: size, fit: BoxFit.contain,
          colorFilter: ColorFilter.mode(tint, BlendMode.srcIn),
          semanticsLabel: semanticLabel,
          excludeFromSemantics: semanticLabel == null);
    }
    final artwork = kMatchedCategoryIcons[canonical] ??
        kFullFluentCategoryIcons[canonical] ??
        kMatchedCategoryIcons['folder']!;
    final glyph = selection.filled
        ? artwork.fluentFilled
        : artwork.fluentOutline;
    // Paint the original Fluent glyph exactly once. Overlaying a stroked
    // Text on Icon uses different font metrics and causes a double contour.
    return Icon(glyph, size: size, color: tint,
        semanticLabel: semanticLabel);
  }
}

class CategoryGlyph extends StatelessWidget {
  const CategoryGlyph({super.key, required this.category,
    this.size = 24, this.color, this.selected = false});
  final CategoryRule category;
  final double size;
  final Color? color;
  final bool selected;
  @override
  Widget build(BuildContext context) {
    final store = CategoryIconStore.instance;
    unawaited(store.ensureLoaded());
    return AnimatedBuilder(
      animation: store,
      builder: (context, child) {
        // Row selection does not change Outline/Fill; the saved icon choice
        // must render identically in the editor and every category list.
        final choice = store.selectionFor(category);
        return CategorySvgIcon(
          selection: choice,
          size: size, color: color, semanticLabel: category.name,
        );
      },
    );
  }
}

