// Home's one action on a library nobody has played from yet.
//
// The rail that would normally fill Home is built from play history, so the
// fallback for a big unplayed library cannot be "browse more" — there is nothing
// to browse by. It is one press that starts music.
library;

import 'package:flutter_test/flutter_test.dart';

import 'package:sonarar/core/app_state.dart';
import 'package:sonarar/library/track.dart';

Track _t(String id) => Track(
      id: id,
      title: id,
      artist: 'Artist $id',
      album: 'Album',
      duration: const Duration(minutes: 3),
      file: '$id.opus',
      cover: '',
      gainDb: null,
    );

AppState _state([int n = 40]) => AppState()
  ..attachLibrary([for (var i = 0; i < n; i++) _t('t$i')]);

void main() {
  test('shuffle all queues the library', () {
    final state = _state(40);

    expect(state.shuffleAll(), isTrue);

    expect(state.queue!.length, 40,
        reason: 'shuffle all queued a subset of the library');
    expect(
      state.queue!.order.map((t) => t.id).toSet(),
      {for (var i = 0; i < 40; i++) 't$i'},
      reason: 'the queue is not the library',
    );
    expect(state.queue!.isShuffled, isTrue,
        reason: 'the queue plays in catalogue order, which is not a shuffle');
    expect(state.source, QueueSource.fixed,
        reason: 'a fixed library run that ends when the library ends');
  });

  test('an empty library has nothing to shuffle', () {
    final state = _state(0);

    expect(state.shuffleAll(), isFalse);
    expect(state.queue?.length ?? 0, 0);
  });

  test('shuffling twice does not queue the library twice', () {
    final state = _state(12);

    state.shuffleAll();
    state.shuffleAll();

    expect(state.queue!.length, 12);
  });

  test('shuffle all tells the shell something changed', () {
    final state = _state(12);
    var pings = 0;
    state.addListener(() => pings++);

    state.shuffleAll();

    expect(pings, 1,
        reason: 'the queue filled and the mini player never heard about it');
  });
}
