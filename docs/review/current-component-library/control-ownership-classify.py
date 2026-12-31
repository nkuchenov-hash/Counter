import json, csv, collections, pathlib, re
out=pathlib.Path(__file__).parent
role={}
def add(names,family,owner,coverage):
 for n in names.split():role[n]={'family':family,'owner':owner,'coverage':coverage}
add('IconButton BackButton CloseButton','Кнопка с иконкой','AppIconButton · lib/core/widgets/app_icon_button.dart; AppHeader page variant for back','existing')
add('FilledButton ElevatedButton OutlinedButton TextButton RawMaterialButton CupertinoButton','Кнопка','AppButton · lib/core/widgets/app_button.dart','existing')
add('FloatingActionButton','Основное плавающее действие','No generic floating action variant; preserve contextual feature owner until review','gap')
add('Switch SwitchListTile CupertinoSwitch','Переключатель / строка управления','AppSettingsControlRow, AppSettingsSwitchRow · lib/core/widgets/app_settings_layout.dart; missing standalone atom','partial')
add('Checkbox CheckboxListTile Radio RadioListTile RadioGroup','Флажок / одиночный выбор','PlanCardCheckbox is plan-specific (lib/core/widgets/plan_time_task_card/plan_card_controls.dart); generic selectable controls missing','gap')
add('Slider RangeSlider CupertinoSlider','Ползунок / диапазон','PlanningTimelineBoundsSheet (feature-local range) · lib/features/planning/settings/planning_timeline_bounds_sheet.dart; generic range/value owner absent','gap')
add('ChoiceChip FilterChip InputChip ActionChip Chip RawChip','Чип / фильтр / удаляемый чип','CategoryChip, AppRemovableChip · lib/core/widgets/chip_component.dart; generic filter/state variants incomplete','partial')
add('SegmentedButton ToggleButtons','Сегментированный переключатель','appCompactSegmentedButtonStyle / AppCompactSegmentLabel · lib/core/widgets/compact_nav_controls.dart; common full selector absent','partial')
add('TextField TextFormField EditableText SearchBar SearchAnchor CupertinoTextField CupertinoSearchTextField Autocomplete RawAutocomplete','Поле ввода / поиск','AppTextField · lib/core/widgets/app_text_field.dart; editable rich text/auto-complete context may differ','existing')
add('InputDecorator InputDecoration','Поверхность поля','AppTextField · lib/core/widgets/app_text_field.dart; TimezonePickerField and CategoryTreeFormField partial existing domain owners','partial')
add('Form FormField','Форма / состояние валидации','Flutter semantic composition; no standalone visual DS role','structural')
add('Card','Карточка / поверхность','AppSettingsSectionCard / GridCard · lib/core/widgets/app_settings_layout.dart; LifeCard / AppTaskCard · lib/core/widgets/life_card.dart; semantic variants, not blanket replacement','partial')
add('ListTile','Строка навигации / выбора / действия','AppSettingsNavigationRow / SelectionRow / ControlRow / AppMenuActionTile · lib/core/widgets/app_settings_layout.dart; other semantic rows need explicit fit','partial')
add('ExpansionTile ExpansionPanelList ExpansionPanel ExpansionPanelRadio','Раскрывающаяся группа','AppExpansionTile · lib/core/widgets/app_expansion_tile.dart (R4), borderless variant; expansion panel semantics may differ','existing-r4')
add('PopupMenuButton PopupMenuItem CheckedPopupMenuItem PopupMenuDivider MenuAnchor MenuItemButton SubmenuButton MenuBar','Меню / контекстное действие','AppMenuActionTile is row only · lib/core/widgets/app_settings_layout.dart; timezone anchored menu domain-only · lib/core/widgets/timezone_quick_picker.dart; generic menu surface absent','partial')
add('DropdownMenu DropdownButton DropdownButtonFormField','Селектор / выпадающий список','TimezonePickerField / CategoryTreeFormField are specialized; generic AppSettingsSelectorRow not implemented in R4','gap')
add('DropdownMenuItem DropdownMenuEntry','Данные вариантов селектора','Option entries are supporting data, not independent design families','structural')
add('Tab TabBar TabBarView','Вкладки / переключение вида','AppTextModeTab / AppCompactTextTab · lib/core/widgets/compact_nav_controls.dart; TabBarView is structural content host','partial')
add('AppBar SliverAppBar','Заголовок / оболочка','AppHeader variants (R4) + AppSettingsBreadcrumbBar / GlobalAppHeader · lib/core/widgets; shell app bar structural host','partial')
add('NavigationBar NavigationRail NavigationDestination NavigationRailDestination BottomNavigationBar BottomNavigationBarItem Drawer NavigationDrawer','Навигация','ShellSideNavItem / phone shell / ShellCompactBottomNav · lib/app/shell; drawer is separate behavior','partial')
add('AlertDialog SimpleDialog SimpleDialogOption Dialog CupertinoAlertDialog CupertinoActionSheet CupertinoActionSheetAction CupertinoPopupSurface BottomSheet','Диалог / шторка','showConfirmDialog · lib/core/widgets/confirm_dialog.dart; showAppFormDialog · app_button.dart; AppEditSheetSurface/showAppEditSheet · lib/features/shared/activity_detail_sheet.dart; universal adaptive shell incomplete','partial')
add('DatePickerDialog TimePickerDialog DateRangePickerDialog CalendarDatePicker CupertinoDatePicker CupertinoTimerPicker showDatePicker showTimePicker showDateRangePicker','Календарь / время','showAppDateOnlyPicker / showAppTimeOnlyPicker / showOmniDateTimePickerDialog · lib/core/widgets/omni_date_time_picker_dialog.dart; GlobalAppHeader date-navigation distinct','existing')
add('showDialog showAdaptiveDialog showGeneralDialog showModalBottomSheet showBottomSheet showCupertinoModalPopup showCupertinoDialog','Маршрут диалога / шторки','Route host protocol only; existing showConfirmDialog, showAppFormDialog, showAppEditSheet, showCategoryTreeSheet / timezone specific. Need common adaptive route policy, not one display widget.','partial')
add('showMenu','Маршрут меню','Existing timezone quick picker anchor; general menu route missing','partial')
add('SnackBar SnackBarAction showSnackBar','Тост / обратная связь','AppSnack · lib/core/app_snackbar.dart (success/error/warning layer, simple text); retry/undo/action variants absent','partial')
add('CircularProgressIndicator CupertinoActivityIndicator','Загрузка','AppLoading · lib/core/widgets/app_loading.dart; inline button loading implemented at action owner','existing')
add('LinearProgressIndicator','Прогресс','PlanCardProgressRow · lib/core/widgets/plan_time_task_card/plan_card_progress.dart is plan-specific; generic determinate progress role absent','gap')
add('RefreshIndicator','Жест обновления','Flutter scroll interaction; not a card/button variant; common refresh semantics review if repeated','structural')
add('Tooltip','Подсказка','Flutter semantics overlay; current AppIconButton tooltip and app theme, no separate visual family by default','structural')
add('Badge Banner MaterialBanner showMaterialBanner','Статус / баннер','AppEmptyState / AppErrorState and shell status owners cover different semantics; generic banner/badge owner not established','gap')

# Exact source role owners: not a blanket core/shared directory exemption.
def rightful(r):
 f,n,o=r['file'],r['name'],r['owner']
 if f=='lib/core/theme.dart' and r['namedConstructor']=='styleFrom':return 'theme token owner'
 if f=='lib/core/app_snackbar.dart' and n in {'SnackBar','showSnackBar','SnackBarAction'} and o.startswith('AppSnack.'):return 'AppSnack feedback owner'
 if f.endswith('/app_button.dart'):
  if o.startswith('AppButton.') and n in {'FilledButton','OutlinedButton','TextButton','CircularProgressIndicator'}:return 'AppButton implementation / inline loading'
  if o.startswith('showAppFormDialog') and n in {'showDialog','AlertDialog','Form'}:return 'shared form-dialog presentation owner'
 if f.endswith('/app_icon_button.dart') and o.startswith('AppIconButton.') and n in {'IconButton','CircularProgressIndicator'}:return 'AppIconButton implementation / inline loading'
 if f.endswith('/app_loading.dart') and o.startswith('AppLoading.') and n=='CircularProgressIndicator':return 'AppLoading owner'
 if f.endswith('/app_text_field.dart') and o.startswith('AppTextField.') and n in {'TextField','TextFormField','InputDecoration','InputDecorator','EditableText','FormField'}:return 'AppTextField implementation'
 if f.endswith('/app_expansion_tile.dart') and o.startswith('AppExpansionTile.') and n=='ExpansionTile':return 'AppExpansionTile owner (R4)'
 if f.endswith('/app_settings_layout.dart'):
  allowed={'AppSettingsSectionCard':{'Card'},'AppSettingsGridCard':{'Card'},'AppSettingsNavigationRow':{'ListTile'},'AppSettingsSelectionRow':{'ListTile'},'AppMenuActionTile':{'ListTile'},'AppSettingsControlRow':{'SwitchListTile','Switch'},'AppSettingsSwitchRow':{'SwitchListTile','Switch'}}
  if n in allowed.get(o.split('.')[0],set()):return o.split('.')[0]+' role owner'
 if f.endswith('/chip_component.dart') and n=='InputChip' and o.startswith('AppRemovableChip.'):return 'AppRemovableChip owner'
 if f.endswith('/confirm_dialog.dart') and o.startswith('showConfirmDialog') and n in {'showDialog','AlertDialog'}:return 'shared confirm-dialog presentation owner'
 if f.endswith('/compact_nav_controls.dart') and o.startswith('appCompactSegmentedButtonStyle') and n=='SegmentedButton' and r['namedConstructor']=='styleFrom':return 'shared segmented style (partial, no full component)'
 if f.endswith('/omni_date_time_picker_dialog.dart') and n in {'CalendarDatePicker','CupertinoDatePicker','showModalBottomSheet','showDialog','Form'}:return 'canonical date/time picker engine/route owner'
 if f.endswith('/app_settings_breadcrumb_bar.dart') and n=='AppBar' and o.startswith('AppSettingsBreadcrumbBar.'):return 'settings header shell host'
 if f.endswith('/activity_detail_sheet.dart') and n=='showModalBottomSheet' and o.startswith('showAppEditSheet'):return 'shared editor sheet route owner'
 return ''

def classify(r):
 n,g,f,o=r['name'],r['group'],r['file'],r['owner']; info=role.get(n,{'family':g,'owner':'','coverage':'unmapped'})
 legit=rightful(r)
 if legit:policy='role-owner primitive'
 elif r['form']=='tearoff':policy='reference only (not construction)'
 elif r['namedConstructor']=='styleFrom':policy='local style factory (not widget)'
 elif n in {'Form','FormField','TabBarView','DropdownMenuItem','DropdownMenuEntry'}:policy='structural/option data (not separate visual role)'
 elif n in {'Tooltip','RefreshIndicator'}:policy='SDK semantics/gesture (review only if visual override)'
 elif n.startswith('show') and n in {'showDialog','showAdaptiveDialog','showGeneralDialog','showModalBottomSheet','showBottomSheet','showCupertinoModalPopup','showCupertinoDialog','showMenu','showSnackBar','showMaterialBanner','showDatePicker','showTimePicker','showDateRangePicker'}:policy='presentation route call (not a second visual control)'
 elif n in {'InputDecoration','InputDecorator'}:policy='field style composition (reuse shared surface where equivalent)'
 elif r['layer']=='admin/lab':policy='lab-specific specimen, review separately'
 elif '/wear/' in f:policy='wear-specific review (preserve form-factor behavior)'
 elif info['coverage'].startswith('existing'):policy='existing role — candidate migration after semantic fit'
 elif info['coverage']=='partial':policy='existing partial role — choose/extend semantic variant'
 elif info['coverage']=='gap':policy='missing generic role — review candidate, no class-per-call'
 else:policy='context/specialized, verify before decision'
 return {**r,'semanticFamily':info['family'],'roleOwner':info['owner'],'coverage':info['coverage'],'policy':policy,'ownerEvidence':legit}

for version in ['baseline','r4']:
 d=json.load(open(out/f'{version}-controls.json')); rows=d['rows'];raw=[r for r in rows if r['group'] not in ['canonical','layout','surface-style','interaction','glyph']]; mapped=[classify(r) for r in raw]
 result={'revision':d['revision'],'parsedFiles':d['files'],'syntaxDiagnostics':d['diagnostics'],'rawAstSites':len(mapped),'policyCounts':dict(collections.Counter(r['policy'] for r in mapped)),'byLayer':dict(collections.Counter(r['layer'] for r in mapped)),'byFamily':dict(collections.Counter(r['semanticFamily'] for r in mapped)),'byName':dict(collections.Counter(r['name'] for r in mapped)),'rows':mapped}
 (out/f'{version}-ownership.json').write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n')
 with open(out/f'{version}-ownership.csv','w') as f:
  cols=['file','line','column','owner','layer','name','form','namedConstructor','semanticFamily','coverage','policy','roleOwner','ownerEvidence','bindingEvidence','visualArgs','excerpt'];w=csv.DictWriter(f,cols,extrasaction='ignore');w.writeheader();w.writerows(mapped)
 print(version,len(mapped),result['policyCounts'])
 missing=set(r['name'] for r in mapped if r['coverage']=='unmapped');print('unmapped',missing)
