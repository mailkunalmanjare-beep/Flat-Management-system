import 'package:flutter_test/flutter_test.dart';
import 'package:resident_app/resident_session.dart';

void main() {
  test('signed-out users only see the login page', () {
    expect(redirectFor(ResidentStatus.signedOut, '/bills'), '/login');
    expect(redirectFor(ResidentStatus.signedOut, '/login'), isNull);
  });

  test('P2-RES-02 AC: a login without an invite lands on the "ask your owner" page', () {
    expect(redirectFor(ResidentStatus.noInvite, '/'), '/no-access');
    expect(redirectFor(ResidentStatus.notResident, '/bills'), '/no-access');
    expect(redirectFor(ResidentStatus.noInvite, '/no-access'), isNull);
  });

  test('a linked resident goes home from the sign-in pages and stays on app pages', () {
    expect(redirectFor(ResidentStatus.ready, '/login'), '/');
    expect(redirectFor(ResidentStatus.ready, '/no-access'), '/');
    expect(redirectFor(ResidentStatus.ready, '/bills/123'), isNull);
  });
}
