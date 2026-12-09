import 'package:counter/app/design_lab/editor_lab.dart';
import 'package:counter/core/theme.dart';
import 'package:counter/l10n/dictionary.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('ru');
  currentLocale.value = 'ru';
  runApp(MaterialApp(
    title: 'LIFE OS Motion Lab',
    debugShowCheckedModeBanner: false,
    locale: const Locale('ru'),
    supportedLocales: const [Locale('ru'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: appLightTheme,
    darkTheme: appDarkTheme,
    home: const NativeEditorMotionLab(),
  ));
}
