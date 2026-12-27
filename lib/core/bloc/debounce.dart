import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';

/// Event transformer that waits until events stop arriving for [duration],
/// then handles only the last one. Typing "civic" sends five events; the
/// search runs once, 300ms after the last key.
///
/// The handler itself is restartable: if a new event gets through while the
/// previous one is still being handled, the old one is cancelled.
EventTransformer<E> debounceRestartable<E>(Duration duration) {
  return (events, mapper) =>
      restartable<E>()(_debounce(events, duration), mapper);
}

Stream<T> _debounce<T>(Stream<T> source, Duration duration) {
  Timer? timer;
  StreamSubscription<T>? subscription;
  late final StreamController<T> controller;

  controller = StreamController<T>(
    onListen: () {
      subscription = source.listen(
        (event) {
          timer?.cancel();
          timer = Timer(duration, () => controller.add(event));
        },
        onError: controller.addError,
        onDone: () {
          timer?.cancel();
          controller.close();
        },
      );
    },
    onCancel: () {
      timer?.cancel();
      return subscription?.cancel();
    },
  );
  return controller.stream;
}
