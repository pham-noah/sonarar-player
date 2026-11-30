// The search key, on a phone that has playlists and no songs yet.
//
// The guard was `view.tracks.isEmpty ? null : _openSearch`, so somebody who had
// made lists but had not imported audio yet had no way to search the lists they
// had made. Search looks through playlists too.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:sonarar/library/playlists.dart';
import 'package:sonarar/library/track.dart';
import 'package:sonarar/screens/library_screen.dart';
import 'package:sonarar/theme/skin.dart';

Future<void> _pump(
  WidgetTester tester, {
  required List<Track> tracks,
  required PlaylistsView playlists,
}) async {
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
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('playlists and no songs still has a way to search',
      (tester) async {
    await _pump(
      tester,
      tracks: const [],
      playlists: PlaylistList([
        Playlist(id: 'pl_a', name: 'Long drives'),
      ]),
    );

    expect(find.byIcon(Icons.search_rounded), findsOneWidget,
        reason: 'the search key vanished because the track list was empty');

    await tester.tap(find.byIcon(Icons.search_rounded));
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsOneWidget,
        reason: 'the key was there and opened nothing');
  });

  testWidgets('an empty library has no search key', (tester) async {
    await _pump(
      tester,
      tracks: const [],
      playlists: PlaylistList(),
    );

    expect(find.byIcon(Icons.search_rounded), findsNothing,
        reason: 'searching nothing is still a dead end');
  });

  testWidgets('songs alone is enough', (tester) async {
    await _pump(
      tester,
      tracks: [
        Track(
          id: 't0',
          title: 'Title',
          artist: 'Artist',
          album: 'A',
          duration: const Duration(seconds: 90),
          file: 't0.m4a',
          cover: '',
          gainDb: 0,
        ),
      ],
      playlists: PlaylistList(),
    );

    expect(find.byIcon(Icons.search_rounded), findsOneWidget);
  });
}
