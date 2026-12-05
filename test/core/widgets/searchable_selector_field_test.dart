import 'package:admin_dashboard/core/widgets/searchable_selector_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
      'SearchableSelectorField filters by label/subtitle, selects item, and clears selection',
      (tester) async {
    final items = [
      {
        'id': 'e1',
        'label': 'عمر الخلف — برمجة مبتدئ',
        'subtitle': '#T10403 • A1 • المتبقي: 100 ل.س',
      },
      {
        'id': 'e2',
        'label': 'سارة علي — تعويضات سنية',
        'subtitle': '#T10404 • B1 • المتبقي: 250 \$',
      },
    ];

    String? selectedId;

    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => Padding(
                padding: const EdgeInsets.all(16),
                child: SearchableSelectorField<Map<String, String>>(
                  items: items,
                  selectedValue: selectedId,
                  labelText: 'اختر المتدرب / الكورس *',
                  hintText: 'ابحث باسم المتدرب أو الكود...',
                  searchHintText: 'ابحث بالاسم أو الكود...',
                  itemValue: (e) => e['id']!,
                  itemLabel: (e) => e['label']!,
                  itemSubtitle: (e) => e['subtitle'],
                  onChanged: (picked) =>
                      setState(() => selectedId = picked?['id']),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('ابحث باسم المتدرب أو الكود...'), findsOneWidget);

    // Open picker dialog
    await tester.tap(find.byType(SearchableSelectorField<Map<String, String>>));
    await tester.pumpAndSettle();

    expect(find.text('النتائج: 2 من 2'), findsOneWidget);

    // Filter by trainee code inside subtitle
    await tester.enterText(find.byType(TextField), 'T10404');
    await tester.pump();

    expect(find.text('النتائج: 1 من 2'), findsOneWidget);
    expect(find.text('سارة علي — تعويضات سنية'), findsOneWidget);
    expect(find.text('عمر الخلف — برمجة مبتدئ'), findsNothing);

    // Select matching item
    await tester.tap(find.text('سارة علي — تعويضات سنية'));
    await tester.pumpAndSettle();

    expect(selectedId, 'e2');
    expect(find.text('سارة علي — تعويضات سنية'), findsOneWidget);

    // Clear selection
    await tester.tap(find.byIcon(Icons.close));
    await tester.pump();

    expect(selectedId, isNull);
    expect(find.text('ابحث باسم المتدرب أو الكود...'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
