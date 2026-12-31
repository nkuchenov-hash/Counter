# R7 — проверенный тестовый кандидат и незакрытые визуальные решения

31 декабря 2026 г., 22:26 UTC. Только изолированная тестовая версия; не релиз Android/Web, не main, не изменение рабочих данных. Согласование пяти изменений: `Sentinel_42ac0d74f8188191986304838faa01df` (21:56 UTC), ответ на `Sentinel_3592ab2c313081918a37efcf444767c8`, пакет `Sentinel_e819da43ca208191a4ff69f85c3ee01a`.

## Исходники и воспроизводимость

- Исходный production main `1ca001b7f1d83ef087ae707b36ba4a3e61e35fef`; exact R6 tree `2ce8f61b341fb217f459653c2cd9a5d82a335545`; локальный R7 review commit `9c511e9f92112166f2357e416f6ef9eebd976582`, tree `228622a4041a487f93bc788cef5f02a5e00e2525`; 556 Dart файлов fingerprint `1ef37f5bb407fa6917d27d8315029738c372f5230d23bb42d2a6b2a12127c223`. Локальный review commit не является релизом и не выдается за опубликованный source branch.
- Восстанавливаемый архив, полный binary patch от main + delta от exact R6, тесты, изображения и явные неподтверждённые test-only предложения: `libfile_355e0e20af588191920b1aa0023f93b3` SHA256 `c150cc03ab522507f97bcd1e9f1cd66f9b6d9153134c065c1d923b2a1b8fad52`. Patch от main SHA256 `9cf01d1ba3003103b5361de82f3e6f81b29a82bc80693795276020a61c3d4899`.
- Фактический R7 index 273 записи, 125 live (124 direct +1 CalendarMonthDayCell host-only), 51 основные визуальные семьи; SHA256 `3bd55379f8baae09e3990de10c42547a9eaddf33c11e0b4c3d23c843e65e998c`. 273/273 actual declaration locators, 1592 moved +425 unchanged source lines, 48 historical references явно отмечены, 167 constructor signature +544 exact literal specs +265 geometry/role lines. Это не новый полный analyzer reachability graph; точная Notes route поправка основана на 63 связях в 17 существующих записях, обратные связи сохранены. Неиспользуемые компоненты не возвращены в видимый каталог.

## Проверено в исходниках и реальных widget fixtures

| Пункт | Результат | Доказательства |
|---|---|---|
| 1. Quick tags | provider-safe stand host 40 dp, тот же компонент, реальные toggle callbacks; 320/390/1440 both themes | gate1/2/theme log, 18/18 |
| 2. «Записи» | один заголовок; фильтр, сочетания и Reset сохранены | 18/18, Notes combined screen + query 10/10 |
| 3. Theme picker | 320 dp min height88, нет 17 dp обрезки; 390 ratio125×96.2 и127×97.7 прежний; обе темы | `libfile_ce455cea62488191b4f94e510f1335ae`, 18/18 |
| 4. Body16 | Onest semantic Body16 (1.5/.5, 400/600/700). Мигрированы 36 обычных smaller sites/derived roles и49 same-size literals; адаптивные input, tabs/chips. 14/14 typography +6/6 zero-width-shift shared scroll viewport. | `R7_BODY_TYPOGRAPHY_STATUS.md`, `r7-body-record-scrollbar-v2.log` |
| 5. Calendar | 5/10/15/60 min height5.33/10.67/16/64; полное описание в реальной выбранной панели дня; Calendar-only preserve explicit duration, mock PATCH ACK, журнал пуст; route/date/collapse. 6/6 actual route scenarios both themes 320/390/1440. | `libfile_5447b58e2f3c8191ad506c05b6ce8aba`, `libfile_f4578d4588cc8191b6c141ba39099372`, `libfile_a4a8341b3510819193c936b59572f059` |
| Общая библиотека | 33 новых direct contexts×6=198,91 ранее проверенных direct×6=546, один host-only. Итог 744 direct renders, 51/51 native tests включая28 real callbacks и10 combined filters. | `r7-final-native-matrices.log`; index above |

## Не скрывать незавершённое и не применять без отдельного согласования

1. Нижняя навигация: буквальные полные названия Body16 требуют минимум396.19 dp без внешних отступов, с текущими14+14=424.19. 390 dp одна строка физически невозможна; no shrink/abbrev. Реальные тесты 8/8 измерили два ряда150 dp при390/100%, три ряда290 dp при390/200%, четыре ряда382 dp при320/200%. Изменения в исходниках отсутствуют. `libfile_6edd9d03d4948191886431c99cda0ec5`, архив `libfile_c95aeda8b4388191a86dc03be8d33969`. Нужен выбор компромисса, например компактная accessibility-only icon row с полными semantic labels и видимым названием выбранной вкладки, что не равно исходно требуемым постоянным видимым полным названиям.
2. Actual Timeline quick entry 320/200%: поле2.4→256 dp, 390/200% IME field40.4→326, полноценные названия и общие controls в адаптивных строках. 16/16 test-only visual checks incl. metadata and ordinary geometry unchanged. `libfile_20e4b3c73b38819192131efa553ddf6f`, `libfile_b1c7732e22808191b194f494110d3541`.
3. Реальный редактор записи: metadata label overflow34 dp при320/200%; proposed stack without normal geometry change `libfile_08d117892f1881919d03bf1dd7214fed`. Full route/editor 5/8 (4 normal pass;390/200 IME open pass; 3 max-scale fail). 390/200 IME closed header bottom764>footer pill top748 by16. Реальный save callback и mock POST exact owner/title/30min interval, durable pending journal сохранён при mock HTTP0; удалённый ACK не заявляется. Фактические полновысотные кадры `libfile_c186dc7f848c819183a9f90568e97003`. Нужны дополнительная responsive metadata/header/footer comp, не входят в R7.
4. Calendar 320/200 date/ruler clipping и390/200 ruler clipping `libfile_a319648146c4819190ce11d29c7d692f`; тесные month cells12/13; пять обычных sub16 PlanCard labels, Notes table13 и bottom nav11 derived остаются неразрешёнными, не исключения. Шесть noninteractive time-ruler/diagnostic sites остаются разрешёнными. Увеличение без изменения геометрии недопустимо.
5. Notes checklist tap20×20→44×44, glyph20 и x редактора54 сохраняются 4/4 `libfile_3234c98d4d9881918de03756104f92cf`; Notes table13→Body16 with adaptive measure+3dp cursor reserve, original horizontal scroll 4/4 `libfile_c1ed7c1322c0819184510a689c9446cd`. Не применены.
6. Реальные шаблоны, clipping при максимальном text scale, все варианты nullable API и dependency coverage не считать полнопроверенными только потому что 125 stands имеют минимум1 живой пример. Android emulator/KVM недоступен; платформенный nonlinear max scale, физический телефон, реальная клавиатура и actual Windows classic scrollbar не подтверждены.

## Web gate

Отдельный plugin-free build, точный prefix allowlist GET/HEAD credentials omit, блок storage/cookie/IndexedDB/CacheStorage/SW/WebSocket и off-path fetch/XHR. Exact R6 guarded baseline ready, no unexpected request, 11/11 prohibited calls threw SecurityError и отдельные synthetic preseed values unchanged. R7 deployment допустим только после static app backend/auth keys gate, real Chromium smoke, exact bytes isolated prefix and production/old previews identical. Статус Web публикуется отдельной записью после проверки. Не изменять production.
