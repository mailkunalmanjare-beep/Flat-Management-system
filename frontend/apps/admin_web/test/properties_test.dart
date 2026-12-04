import 'package:admin_web/data/properties.dart';
import 'package:admin_web/screens/property_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_kit/ui_kit.dart';

void main() {
  test('property tile counts flats and occupied flats from the embedded rows', () {
    final p = PropertySummary.fromJson({
      'id': 'p1',
      'name': 'Tower A',
      'city': 'Pune',
      'flats': [
        {'status': 'OCCUPIED'},
        {'status': 'VACANT'},
        {'status': 'OCCUPIED'},
      ],
    });
    expect((p.flatCount, p.occupied), (3, 2));
  });

  test('flat status colours follow uiux.md §4', () {
    expect(flatTone('OCCUPIED'), ChipTone.success);
    expect(flatTone('MAINTENANCE'), ChipTone.warning);
    expect(flatTone('VACANT'), ChipTone.neutral);
  });

  test('import result lists skipped rows with their reason', () {
    final r = ImportResult.fromJson({
      'created': 2,
      'errors': [
        {'row': 3, 'number': 'A-102', 'message': 'Flat A-102 already exists here'},
      ],
    });
    expect(r.created, 2);
    expect(r.errors.single, (row: 3, number: 'A-102', message: 'Flat A-102 already exists here'));
  });

  test('flat detail read carries property and block names', () {
    final f = FlatRow.fromJson({
      'id': 'f1', 'block_id': 'b1', 'number': 'A-101', 'floor': 1, 'type': '2BHK', 'area_sqft': 950, 'status': 'VACANT',
      'properties': {'name': 'Tower A'}, 'blocks': {'name': 'A'},
    });
    expect((f.propertyName, f.blockName, f.areaSqft), ('Tower A', 'A', 950.0));
  });
}