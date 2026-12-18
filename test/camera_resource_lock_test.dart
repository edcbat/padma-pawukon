import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:padma_pawukon/services/camera_resource_lock.dart';

void main() {
  test('serializes camera owners and releases in FIFO order', () async {
    final lock = CameraResourceLock.instance;
    final first = await lock.acquire('motion');
    var secondAcquired = false;

    final secondFuture = lock.acquire('spatial').then((lease) {
      secondAcquired = true;
      return lease;
    });

    await Future<void>.delayed(Duration.zero);
    expect(secondAcquired, isFalse);

    await first.release();
    final second = await secondFuture;
    expect(second.owner, 'spatial');

    await second.release();
  });

  test('release is idempotent', () async {
    final lease = await CameraResourceLock.instance.acquire('motion');
    await lease.release();
    await lease.release();

    final next = await CameraResourceLock.instance.acquire('spatial');
    expect(next.owner, 'spatial');
    await next.release();
  });
}
