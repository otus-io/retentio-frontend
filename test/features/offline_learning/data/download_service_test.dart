import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/features/offline_learning/data/download_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('srs.app.retentio/download_service');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late List<String> calls;

  setUp(() {
    calls = [];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return null;
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  Future<void> report(String method, bool running) =>
      messenger.handlePlatformMessage(
        channel.name,
        channel.codec.encodeMethodCall(MethodCall(method, running)),
        (_) {},
      );

  test('runs from the first start to the last stop', () async {
    final service = DownloadService();
    await service.start();
    await service.start();
    await service.stop();
    expect(calls, ['start']);

    await service.stop();
    expect(calls, ['start', 'stop']);
  });

  test('follows what Android reports', () async {
    final service = DownloadService();
    await service.start();
    // Only asked for so far.
    expect(service.running.value, isFalse);

    await report('running', true);
    expect(service.running.value, isTrue);
    await report('other', false);
    expect(service.running.value, isTrue);
    await report('running', false);
    expect(service.running.value, isFalse);
  });

  test('a refused start is not thrown', () async {
    messenger.setMockMethodCallHandler(
      channel,
      (_) async => throw PlatformException(code: 'not_allowed'),
    );
    final service = DownloadService();
    await service.start();
    expect(service.running.value, isFalse);
  });

  test('asks again only for a wanted service that is not running', () async {
    final service = DownloadService();
    await service.restart();
    expect(calls, isEmpty);

    await service.start();
    await service.restart();
    expect(calls, ['start', 'start']);

    await report('running', true);
    await service.restart();
    expect(calls, ['start', 'start']);
    await report('running', false);
  });

  test('does nothing on other platforms', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final service = DownloadService();
    await service.start();
    await service.stop();
    expect(calls, isEmpty);
  });
}
