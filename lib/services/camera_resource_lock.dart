import 'dart:async';

/// Serializes ownership of Android camera resources shared by separate routes.
///
/// A lease must be released only after the owning camera/ARCore session has
/// stopped and disposed. The FIFO tail prevents Motion and Spatial Matrix
/// from opening competing camera sessions.
class CameraResourceLock {
  CameraResourceLock._();

  static final CameraResourceLock instance = CameraResourceLock._();

  Future<void> _tail = Future<void>.value();

  Future<CameraResourceLease> acquire(String owner) async {
    final previous = _tail;
    final releaseSignal = Completer<void>();
    _tail = releaseSignal.future;

    await previous;
    return CameraResourceLease._(owner, releaseSignal);
  }
}

class CameraResourceLease {
  CameraResourceLease._(this.owner, this._releaseSignal);

  final String owner;
  final Completer<void> _releaseSignal;
  bool _released = false;

  Future<void> release() async {
    if (_released) return;
    _released = true;
    if (!_releaseSignal.isCompleted) {
      _releaseSignal.complete();
    }
  }
}
