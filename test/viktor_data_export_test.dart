import 'package:counter/data/ai/viktor_data_export.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Price Reporter last three weeks, inclusive period and category', () {
    final request = ViktorExportIntent.parse(
      'Выгрузи все Records по Price Reporter за последние три недели, включая подкатегории, в CSV.',
      DateTime(2026, 12, 10));
    expect(request.selected, {'records'});
    expect(request.from, DateTime(2026, 11, 20));
    expect(request.to, DateTime(2026, 12, 10));
    expect(request.categoryName, 'Price Reporter');
    expect(request.periodKnown, isTrue);
    expect(request.format, 'csv');
  });
  test('all history requires explicit scope', () {
    expect(ViktorExportIntent.parse('Выгрузи все данные за всё время', DateTime(2026)).periodKnown, isTrue);
    expect(ViktorExportIntent.parse('Выгрузи Records', DateTime(2026)).periodKnown, isFalse);
    expect(ViktorExportIntent.matches('Удали все записи'), isFalse);
  });
  test('invalid date is not a valid range', () {
    final intent = ViktorExportIntent.parse('Export records 2026-02-31', DateTime(2026));
    expect(intent.periodKnown, isFalse);
  });
  test('deep descendants and CSV formula escaping', () {
    expect(ViktorDataExport.descendants([
      {'id':'root','name':'Root'}, {'id':'child','parent_id':'root'},
      {'id':'grand','parent_id':'child'}, {'id':'other','parent_id':'else'}
    ],'root'), {'root','child','grand'});
    expect(ViktorDataExport.csvCell('=1+1'), '"\'=1+1"');
  });
}
