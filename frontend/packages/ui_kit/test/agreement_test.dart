import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_kit/ui_kit.dart';

/// ADR-044: shared rent agreement form.
void main() {
  test('months of a term', () {
    expect(agreementMonths(DateTime(2026, 12, 1), DateTime(2027, 10, 31)), 11);
    expect(agreementMonths(DateTime(2026, 12, 15), DateTime(2027, 11, 14)), 11);
    expect(agreementMonths(DateTime(2026, 12, 15), DateTime(2027, 11, 13)), 10);
    expect(agreementMonths(DateTime(2026, 12, 1), DateTime(2026, 12, 10)), 1);
  });

  testWidgets('a missing required upload and a full Aadhaar number are refused', (tester) async {
    tester.view.physicalSize = const Size(900, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final p = AgreementPerson(const {'name': 'Ravi', 'mobile': '+919800000000', 'address': 'Pune', 'aadhaarLast4': '98'}, witness: true);
    final form = GlobalKey<FormState>();
    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(),
      home: Scaffold(
        body: Form(
          key: form,
          child: Column(children: [
            AgreementPersonFields(person: p, l: (k) => k),
            AgreementUploads(
                files: p.files, keys: const ['aadhaarKey', 'photoKey'], optional: const {'photoKey'}, l: (k) => k,
                upload: (_) async => (key: 'agreements/o/w.pdf', name: 'w.pdf')),
          ]),
        ),
      ),
    ));
    expect(form.currentState!.validate(), isFalse);
    await tester.pump();
    expect(find.text('badLast4'), findsOneWidget);
    expect(find.text('needFile'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('agr-aadhaarLast4')), '9876');
    await tester.tap(find.text('upload').first);
    await tester.pumpAndSettle();
    expect(form.currentState!.validate(), isTrue);
    expect(p.toJson(), {
      'name': 'Ravi', 'mobile': '+919800000000', 'address': 'Pune', 'aadhaarLast4': '9876', 'aadhaarKey': 'agreements/o/w.pdf', //
    });
  });
}
