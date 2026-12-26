import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/core/network/connection_status.dart';
import 'package:katalog_siparis/core/network/offline_fallback.dart';

import '../helpers/offline_overrides.dart';

void main() {
  testWidgets('kopunca aralikla yoklar, yanit gelince baglanir ve durur',
      (tester) async {
    final network = TestNetwork()..online = false;
    var probes = 0;
    final container = ProviderContainer(overrides: [
      connectionProbeProvider.overrideWithValue(() {
        probes++;
        return network.probe();
      }),
    ]);
    container.read(connectionProvider.notifier).reportOffline();
    expect(container.read(connectionProvider), isFalse);

    await tester.pump(ConnectionController.firstProbeDelay);
    expect(probes, 1);
    await tester.pump(ConnectionController.probeInterval);
    expect(probes, 2);
    expect(container.read(connectionProvider), isFalse);

    network.online = true;
    await tester.pump(ConnectionController.probeInterval);
    expect(container.read(connectionProvider), isTrue);
    await tester.pump(ConnectionController.probeInterval * 3);
    expect(probes, 3);
    container.dispose();
  });

  test('401 yaniti da sunucuya ulasildi demektir', () async {
    final container = ProviderContainer(overrides: [
      connectionProbeProvider.overrideWithValue(() => throw serverError(401)),
    ]);
    addTearDown(container.dispose);
    container.read(connectionProvider.notifier).reportOffline();
    await container.read(connectionProvider.notifier).check();
    expect(container.read(connectionProvider), isTrue);
  });

  group('OfflineFallback', () {
    Future<String> read(Object error,
            {bool local = true, bool online = true}) =>
        OfflineFallback(
          isOnline: () => online,
          hasLocalData: () async => local,
        ).read(remote: () => throw error, local: () async => 'cihaz');

    test('baglanti hatasi ve zaman asiminda yerel veri', () async {
      expect(await read(connectionError()), 'cihaz');
      expect(await read(timeoutError()), 'cihaz');
    });

    for (final status in [401, 403, 404, 500]) {
      test('$status yerele dusmez', () async {
        await expectLater(read(serverError(status)), throwsA(anything));
      });
    }

    test('cihazda veri yoksa hata oldugu gibi kalir', () async {
      await expectLater(
          read(connectionError(), local: false), throwsA(isA<Exception>()));
    });

    test('kopukken sunucu hic beklenmez', () async {
      expect(await read(StateError('cagrilmamali'), online: false), 'cihaz');
    });
  });
}
