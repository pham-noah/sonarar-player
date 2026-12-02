// A–Z on the artists list.
//
// `_sortedArtists` already sorted and grouped by letter; the list just had no
// way to jump. In a 400-artist library that is a scroll hunt every time.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:sonarar/library/playlists.dart';
import 'package:sonarar/library/track.dart';
import 'package:sonarar/screens/library_screen.dart';
import 'package:sonarar/theme/skin.dart';

List<Track> _library(List<String> artists) => [
      for (final a in artists)
        Track(
          id: 'i_$a',
          title: 'Song by $a',
          artist: a,
          album: 'A',
          duration: const Duration(seconds: 90),
          file: 'x.m4a',
          cover: '',
          gainDb: 0,
        ),
    ];

Future<void> _pumpArtists(WidgetTester tester, List<Track> tracks) async {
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
          playlists: PlaylistList(),
          onPlay: (_) {},
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
  await tester.tap(find.text('ARTISTS'));
  await tester.pumpAndSettle();
}

double _offset(WidgetTester tester) =>
    tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels;

void main() {
  final wide = [
    for (final l in 'ABCDEFGHIJKLMNOPQRSTUVWXYZ'.split(''))
      for (var n = 0; n < 2; n++) '${l}ulu $n',
  ];

  testWidgets('the rail offers the letters the library actually has',
      (tester) async {
    await _pumpArtists(tester, _library(wide));

    expect(find.text('M'), findsOneWidget);
    expect(find.text('Z'), findsOneWidget);
  });

  testWidgets('a letter jumps the list there', (tester) async {
    await _pumpArtists(tester, _library(wide));
    expect(_offset(tester), 0);

    await tester.tap(find.text('Z'));
    await tester.pumpAndSettle();

    expect(_offset(tester), greaterThan(2000),
        reason: 'the rail drew but the jump went nowhere');
    expect(find.text('Zulu 0'), findsOneWidget,
        reason: 'the jump landed short of the section it named');
  });

  testWidgets('a marked name files under its letter, not under #',
      (tester) async {
    // The list sorts folded: "Ástor" reads as "astor" and lands between Ayo
    // and Beta. The rail read the letter raw and gave it a section of its own.
    await _pumpArtists(tester, _library(['Ayo', 'Ástor Piazzolla', 'Beta']));

    expect(find.text('A'), findsOneWidget);
    expect(find.text('B'), findsOneWidget);
    expect(find.text('#'), findsNothing,
        reason: 'the sort folded the accent and the rail did not, so one '
            'artist became a section that jumped to itself');
  });

  testWidgets('one letter is not a rail', (tester) async {
    await _pumpArtists(
      tester,
      _library([for (var i = 0; i < 30; i++) 'Alpha $i']),
    );

    expect(find.text('A'), findsNothing,
        reason: 'a single-key rail is furniture');
  });

  testWidgets('dragging the rail runs through letters', (tester) async {
    await _pumpArtists(tester, _library(wide));

    final rail = find.text('A');
    expect(rail, findsOneWidget);
    await tester.dragFrom(
      tester.getCenter(find.text('C')),
      const Offset(0, 300),
    );
    await tester.pumpAndSettle();

    expect(_offset(tester), greaterThan(300),
        reason: 'a drag down the rail did not scroll the list');
  });
}
