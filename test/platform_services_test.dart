import 'package:arcane_ui_platform/arcane_ui_platform.dart';
import 'package:test/test.dart';

void main() {
  test(
    'a scoped service can override a handler without changing its parent',
    () async {
      final services = PlatformServices()
        ..register(Operation.read, (key) => Result.success('app/$key'));
      final scoped = services.scoped();

      expect(scoped.supports(Operation.read), isTrue);
      expect((await scoped.call(Operation.read, 'theme')).value, 'app/theme');

      scoped.register(
        Operation.read,
        (key) async => Result.success('tab/$key'),
      );
      expect((await scoped.call(Operation.read, 'theme')).value, 'tab/theme');
      expect((await services.call(Operation.read, 'theme')).value, 'app/theme');
    },
  );

  test('an unregistered service reports unavailable', () async {
    final services = PlatformServices();
    expect(services.supports(Operation.secureRead), isFalse);
    final result = await services.call(Operation.secureRead, 'token');
    expect(result.status, ServiceStatus.unavailable);
    expect(result.value, isNull);
  });
}
