import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _shareChannel = MethodChannel('dev.fluttercommunity.plus/share');

/// Records share_plus calls; returns the list of argument maps.
List<Map<Object?, Object?>> mockShareChannel() {
  final calls = <Map<Object?, Object?>>[];
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(_shareChannel, (call) async {
    calls.add(call.arguments as Map<Object?, Object?>);
    return 'dev.fluttercommunity.plus/share/success';
  });
  addTearDown(() => messenger.setMockMethodCallHandler(_shareChannel, null));
  return calls;
}
