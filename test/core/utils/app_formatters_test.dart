import 'package:admin_dashboard/core/utils/app_formatters.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppFormatters.amount', () {
    test('formats whole numbers without trailing zeros', () {
      expect(AppFormatters.amount.format(0), '0');
      expect(AppFormatters.amount.format(100), '100');
      expect(AppFormatters.amount.format(150000), '150,000');
    });

    test('preserves up to two decimal places without rounding to integer', () {
      expect(AppFormatters.amount.format(17.5), '17.5');
      expect(AppFormatters.amount.format(17.50), '17.5');
      expect(AppFormatters.amount.format(0.5), '0.5');
      expect(AppFormatters.amount.format(1250.25), '1,250.25');
      expect(AppFormatters.amount.format(12.346), '12.35');
    });
  });
}
