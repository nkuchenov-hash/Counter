# REVIEW ONLY — реальные компоненты Flutter

Исходный main: `1ca001b7f1d83ef087ae707b36ba4a3e61e35fef`. [Компонентный контракт](../reports/SETTINGS_COMPONENT_CONTRACT_2026-12-30.md). Это **предложение для согласования**, не утверждённые правки и не релиз. Файлы .patch и .dart.txt хранятся исключительно как evidence в docs. Проверка выполнялась в отдельном detached worktree. Не применять патч к production или выпускать APK/Web без утверждения конкретных изменений и полного регресса.

## Интерактивный каталог Flutter Web для согласования (30.12)

[Открыть реальные компоненты в браузере](https://nkuchenov-hash.github.io/Counter/design-ideas/settings-component-review/?v=0ba70a3). Режимы «Сейчас» и «Предложение» используют соответственно исходный и проверенный новый Dart shared widgets; темы, строки, поля, иконки и кнопки интерактивны. Этот отдельный review не приложение и не доступ к production Component Lab/admin: только синтетические данные в памяти. Внешний стеклянный заголовок остается отдельным нерешённым вопросом (в каталоге он не воспроизводится как вариант для утверждения).

Исходники standalone: [review entrypoint](settings_component_review_main.dart.txt), [plugin-free bootstrap](settings_review_bootstrap.dart.txt). Flutter Web/CanvasKit compiled dart2js, локальные Onest/Fluent/SDK Roboto fallback; сторонняя авторизация/плагины/production SharedPreferences не инициализируются. Полный каталог и поиск используют реальные статические glyphs/индекс, favorites изолированы в памяти; дерево использует синтетические callbacks, создание категорий отключено. Никаких настоящих API/аккаунта/истории. Pages commit `0ba70a3337acfc94a909766a2203f91e7bc5224f`: JS 4758155 байт SHA-256 `856d798b0a78d5c84e08259a2745132779e83ade07d6b0b3daae0ceddbfb215a`; HTTPS GET 200, совпали index, loader, JS, FontManifest, Onest, Roboto и CanvasKit chromium. Production index и lifeos-build.txt не изменились; без service worker и без приложения/релиза.

Проверка 390: actual Flutter accessibility tree, реальный switch, sheet completion и range touch drag, открытие существующего календаря/дерева, категория и Icon gallery/поиск; запросы только к своему standalone пути и 0 обращений к web storage. При автоматизированном прохождении неизменённых Omni и CategoryTree обнаружены две безстековые JS ошибки в момент закрытия календаря/перехода; маршруты рендерились и продолжали работать, это отдельные дефекты для проверки и не повод утверждать leaf contract. Финальный отдельный HTTPS smoke первого блока прошёл на 390 и 1440: на каждом 11 запросов строго к отдельному пути, 0 внешних, 0 обращений к web storage, 0 JS ошибок. Проверены реальный switch, четыре варианта mobile sheet/desktop menu, range drag touch/mouse, icon gallery и русский поиск «туалет», темы, режимы «Сейчас/Предложение». 30.12 production index.html и lifeos-build.txt до/после — те же blob SHA. Каталог предназначен только для визуального согласования, не считается подтверждением backend, физического Android или полного выпуска.

## Что именно показано

- `AppSettingsGroupHeading` — реальная существующая внешняя titleMedium 16/600, group/form используют один заголовок; card surface/20 radius, без самостоятельной рамки; `_SettingsRowTokens` — реальные 24px поля, ведущий слот 42, gap 16 (совпадает с прежним ListTile header), text 16/500, secondary 14; разделитель вычисляется от колонки текущей строки без/с leading.
- `AppControlTarget` — общий интерактивный target: hover только mouse, pressed immediately on down, up/cancel/move clear, keyboard focus, навигационная строка владеет всем hit region до radius, общий group owner соединяет ровно прилегающий divider; самостоятельный selector/switch не делает подпись кнопкой.
- `AppSettingsColumnWidth.preferences`, `AppSettingsTabBar` — сохраняют рабочую карточку 720px, один envelope с двумя обыкновенными 24px полями; header/tabs/cards совпадают (x=360–1080 на 1440). Две строки штатных chips, icon/text/цвета сохранены. Другие страницы сохраняют прежний standard width.
- Реальное Planning: старый `PlanningTimelineBoundsSheet` (range −3…27 и overnight, исходный save callback); inline `AppSettingsSelectorRow` использует два существующих placement режима, desktop anchored menu/compact sheet. Реальное Notes: completion dropdown заменён тем же selector, четыре прежних значения stay/bottom/hide/archive и callback неизменны. Остальные функции Planning, Notes и других групп остаются; navigation refactor leaf отдельно.
- `AppIconSelectionTile` в двух существующих icon grids: мягкая нейтральная заливка, no border/check; реальные keys/glyphs/search; обычный 14+ текст и короткий search hint. Настоящие Omni picker и CategoryTreeSheet в первом таком review оставлены как есть. Избранное/полный каталог и потребители сохраняют существующие семантики.

### Незакрытый конфликт верхнего стекла — отдельное решение до акцепта

Первый мобильный title попадает под канонический feather высотой 162dp. В промежуточном компактном review (spacer 56) raster ink заголовка y93–104, разность пикового серого уровня текста и фона 73/255 light и 89/255 dark. При безопасном начале около 95% текущего feather ink y159–170: 155/255 и 173/255 соответственно. **+66px пустого пространства** нежелательны. Это измерение серых уровней реального Flutter raster, не WCAG contrast ratio. Шрифт и цвет одни и те же; причиной является стекло. В текущем архивном patch есть безопасный вариант, но он не предлагается как автоматически согласованный. Согласовать отдельно common-header solution, предпочтительно сохранить компактный старт и ограничить blur/tint на читаемом контенте только в исходном scroll положении, с сохранением прежнего стекла на реальном прокручивании. Нужен отдельный visual fixture и проверка scroll/no seam/no flicker. Не менять approved glass geometry, не делать overlay/gradient duplicate или per-screen workaround. Если это невозможно без пересмотра контракта, предложить пользователю выбор плотности/читаемости.

## Проверки

- Baseline: `app_control_consistency_test.dart` 30/30 PASS (Flutter 3.41.6).
- Review-only: итоговая совместная suite **51/51 PASS**: 30 существующих consistency, 4 renderer fixtures (390/1440 light/dark, настоящие Onest/Material/Fluent, actual Omni/category/icon), 13 geometry/interaction (320/360/390/461/1024/1440 × 2 темы, nav hover seam, touch down/cancel/up, switch/selector vs label, single nav keyboard Tab/Enter/Space), 4 actual Settings roots through synthetic offline fixture; реальный вход/Back с прокруткой, 720px title/tabs/card и не больше 2 desktop tab rows. Дополнительный повтор root suite **4/4 PASS**: открыли реальные Notes completion menu/sheet и нашли все 4 варианта, отменили без сохранения.
- Старый consistency тест «day length aligns with legacy header» в раннем review выявил неверный gap 12 vs реальный ListTile 16. Возвращён реальный 16; все 30 исходных тестов снова проходят без ослабления ожидаемых значений.
- Это Flutter test engine, а не физический телефон/реальный Web browser, подписанный APK, production auth или сохранение Backend. 200% текст, фактический browser scrollbar и физический platform interaction — отдельная следующая фаза. Все S01–S18 остаются открыты до согласованной миграции и integration. Тестовые prefs/синтетический read-only tree, отсутствие авторизованного запроса; admin gate не менялся.

## Воспроизведение

Только в отдельном checkout указанного main. Скопируйте patch и три `.dart.txt` в отдельную папку; создайте detached worktree, примените review patch (не production), скопируйте test fixtures в `test/` с окончанием `.dart`. Для рендера приложите SDK Flutter 3.41.6, штатный pub cache проекта (fluentui_system_icons-1.1.273), bundled Onest, package-qualified Fluent Regular/Filled. Переменные `FLUTTER_ROOT` и `PUB_CACHE` указывают на реальные локальные каталоги SDK/кэша. Подготовьте зависимости обычным способом проекта (offline если кэш полный); никакой внешний сервер для fixture не нужен. Создайте `review-evidence/`, запускайте:

```sh
flutter test --no-pub test/app_control_consistency_test.dart \
  test/settings_review_evidence_test.dart \
  test/settings_review_geometry_test.dart \
  test/settings_review_roots_test.dart --reporter expanded
```

[Патч только для ревью](SETTINGS_COMPONENT_REVIEW_ONLY_2026-12-30.patch) · SHA-256 `95316572113525ebba892d5b6fc54e43ad8969e88f2af578d5cb5edc98987211` (155518 байт). Formatter в изолированном checkout расширил diff; финальная production миграция должна быть узкой и без нерелевантной переразметки после утверждения. [Renderer fixture](settings_review_evidence_test.dart.txt) · [Geometry fixture](settings_review_geometry_test.dart.txt) · [Actual settings roots](settings_review_roots_test.dart.txt).

Не переносить изменения чужих экранов из shared component автоматически без checks registered consumers и соответствующего before/after. Сначала согласовать первый набор, затем отдельный common-header fix, потом все 18 конкретных Sxx и остальные компоненты.
