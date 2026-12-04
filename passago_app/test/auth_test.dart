import 'package:flutter_test/flutter_test.dart';
import 'package:passago_app/services/auth_service.dart';
import 'package:passago_app/services/passenger_button_service.dart';
import 'package:passago_app/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  late AppState state;

  setUp(() {
    state = AppState(SimulatedButtonService(), auth: MemoryAuthService());
  });
  tearDown(() => state.dispose());

  test('registering signs the driver in with their own name and body no.',
      () async {
    final error = await state.register(
      name: 'Maria Cruz',
      bodyNo: '42',
      email: 'maria@example.com',
      password: 'secret1',
    );

    expect(error, isNull);
    expect(state.signedIn, isTrue);
    expect(state.driverName, 'Maria Cruz');
    expect(state.driverBodyNo, '42');
  });

  test('a wrong password is refused with a message', () async {
    await state.register(
      name: 'Maria Cruz',
      bodyNo: '42',
      email: 'maria@example.com',
      password: 'secret1',
    );
    state.signOut();

    final error =
        await state.logIn(email: 'maria@example.com', password: 'nope-nope');

    expect(error, isNotNull);
    expect(state.signedIn, isFalse);
  });

  test('log in works after signing out, and the email is not case sensitive',
      () async {
    await state.register(
      name: 'Maria Cruz',
      bodyNo: '42',
      email: 'maria@example.com',
      password: 'secret1',
    );
    state.signOut();

    final error =
        await state.logIn(email: 'Maria@Example.com', password: 'secret1');

    expect(error, isNull);
    expect(state.signedIn, isTrue);
  });

  test('the same email cannot register twice', () async {
    await state.register(
      name: 'A',
      bodyNo: '1',
      email: 'a@example.com',
      password: 'secret1',
    );

    final error = await state.register(
      name: 'B',
      bodyNo: '2',
      email: 'a@example.com',
      password: 'secret2',
    );

    expect(error, isNotNull);
  });

  test('without an account service, log in explains why it cannot work',
      () async {
    final offline = AppState(SimulatedButtonService());
    addTearDown(offline.dispose);

    expect(offline.accountsAvailable, isFalse);
    expect(await offline.logIn(email: 'a@b.c', password: 'secret1'),
        contains('not available'));
  });
}
