// The library's song list, held.
//
// Before this, `onLongPress` opened a one-row sheet, which is fine for "what is
// this song" and useless for "these six into that playlist". Long-press now
// starts a selection; the bar above the rows acts on all of it at once.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:sonarar/library/playlists.dart';
import 'package:sonarar/library/track.dart';
import 'package:sonarar/screens/library_screen.dart';
import 'package:sonarar/theme/skin.dart';

Track _t(int i) => Track(
      id: 't$i',
      title: 'Title $i',
      artist: 'Artist ${i % 3}',
      album: 'A',
      duration: const Duration(seconds: 90),
      file: 't$i.m4a',
      cover: '',
      gainDb: 0,
    );

Future<void> _pump(
  WidgetTester tester, {
  required List<Track> tracks,
  SwipeOutcome Function(Track)? onQueue,
  SwipeOutcome Function(Track)? onLike,
  void Function(Playlist, List<Track>)? onAddTracksToPlaylist,
  PlaylistsView? playlists,
}) async {
  playlists ??= PlaylistList();
  tester.view.physicalSize = const Size(400, 900) * 3;
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    home: Material(
      child: LibraryScreen(
        view: LibraryScreenView(
          tracks: tracks,
          coverPathFor: (_) => null,
          skin: kSkinCrimson,
          playlists: playlists,
          onPlay: (_) {},
          onQueue: onQueue,
          onLike: onLike,
          onAddTracksToPlaylist: onAddTracksToPlaylist,
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
  // The song list is the third chip; playlists is where the screen opens.
  await tester.tap(find.text('SONGS'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('long-press starts a selection, tap adds to it', (tester) async {
    await _pump(
      tester,
      tracks: [for (var i = 0; i < 8; i++) _t(i)],
      onQueue: (_) => SwipeOutcome.queued,
    );

    expect(find.text('1 SELECTED'), findsNothing);

    await tester.longPress(find.text('Title 2'));
    await tester.pumpAndSettle();
    expect(find.text('1 SELECTED'), findsOneWidget,
        reason: 'long-press still opens a sheet instead of selecting');

    await tester.tap(find.text('Title 5'));
    await tester.pumpAndSettle();
    expect(find.text('2 SELECTED'), findsOneWidget,
        reason: 'a tap during selection played the song instead of picking it');
  });

  testWidgets('the bar queues everything picked, once each', (tester) async {
    final queued = <String>[];
    await _pump(
      tester,
      tracks: [for (var i = 0; i < 8; i++) _t(i)],
      onQueue: (t) {
        queued.add(t.id);
        return SwipeOutcome.queued;
      },
    );

    await tester.longPress(find.text('Title 0'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Title 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.playlist_add_rounded));
    await tester.pumpAndSettle();

    expect(queued, ['t0', 't1']);
    expect(find.text('2 SELECTED'), findsNothing,
        reason: 'the bar stayed open after the action ran');
  });

  testWidgets('a whole selection goes into one playlist', (tester) async {
    final playlists = PlaylistList([
      Playlist(id: 'pl_a', name: 'Driving'),
    ]);
    Playlist? into;
    List<Track>? added;

    await _pump(
      tester,
      tracks: [for (var i = 0; i < 8; i++) _t(i)],
      playlists: playlists,
      onAddTracksToPlaylist: (p, ts) {
        into = p;
        added = ts;
      },
    );

    await tester.longPress(find.text('Title 3'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Title 6'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.playlist_add_check_rounded));
    await tester.pumpAndSettle();

    await tester.tap(find.text('DRIVING'));
    await tester.pumpAndSettle();

    expect(into?.id, 'pl_a');
    expect(added?.map((t) => t.id), ['t3', 't6']);
  });

  testWidgets('with no playlist to add to, the bar does not offer one',
      (tester) async {
    await _pump(
      tester,
      tracks: [for (var i = 0; i < 8; i++) _t(i)],
      onQueue: (_) => SwipeOutcome.queued,
      onAddTracksToPlaylist: (_, __) {},
      playlists: PlaylistList(),
    );

    await tester.longPress(find.text('Title 2'));
    await tester.pumpAndSettle();

    expect(find.text('1 SELECTED'), findsOneWidget);
    expect(find.byIcon(Icons.playlist_add_check_rounded), findsNothing,
        reason: 'the action opened an empty sheet — a press that does nothing');
  });

  testWidgets('closing the bar keeps the rows', (tester) async {
    await _pump(
      tester,
      tracks: [for (var i = 0; i < 8; i++) _t(i)],
      onQueue: (_) => SwipeOutcome.queued,
    );

    await tester.longPress(find.text('Title 4'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();

    expect(find.text('1 SELECTED'), findsNothing);
    expect(find.text('Title 4'), findsOneWidget,
        reason: 'closing the selection took the list with it');
  });

  testWidgets('a selection made inside a playlist still has actions',
      (tester) async {
    final queued = <String>[];
    final list = PlaylistList([
      Playlist(id: 'pl_a', name: 'Drives', trackIds: const ['t0', 't1', 't2']),
    ]);
    await _pump(tester,
        tracks: [_t(0), _t(1), _t(2)],
        playlists: list,
        onQueue: (t) {
          queued.add(t.id);
          return SwipeOutcome.queued;
        });

    await tester.tap(find.text('PLAYLISTS'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Drives'));
    await tester.pumpAndSettle();
    await tester.longPress(find.text('Title 0'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Title 2'));
    await tester.pumpAndSettle();

    expect(find.text('2 SELECTED'), findsOneWidget,
        reason: 'the bar resolved picks against the library list, not this one');

    await tester.tap(find.byIcon(Icons.playlist_add_rounded));
    await tester.pumpAndSettle();
    expect(queued, ['t0', 't2']);
  });
}
