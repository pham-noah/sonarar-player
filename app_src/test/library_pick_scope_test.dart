// A selection belongs to the list it was made on.
//
// The bar's actions read the visible rows, so a pick that a search filter or a
// view switch has taken off screen can no longer be acted on — and a bar that
// says "3 SELECTED" over a list of none is a lie.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:sonarar/library/playlists.dart';
import 'package:sonarar/library/track.dart';
import 'package:sonarar/screens/library_screen.dart';
import 'package:sonarar/theme/skin.dart';

Track _t(int i, String title) => Track(
      id: 't$i',
      title: title,
      artist: 'Artist ${i % 3}',
      album: 'A',
      duration: const Duration(seconds: 90),
      file: 't$i.m4a',
      cover: '',
      gainDb: 0,
    );

Future<void> _pump(WidgetTester tester, List<Track> tracks) async {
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
          onQueue: (_) => SwipeOutcome.queued,
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
  await tester.tap(find.text('SONGS'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('filtering away a picked row un-picks it', (tester) async {
    await _pump(tester, [
      _t(0, 'Alpha'),
      _t(1, 'Beta'),
      _t(2, 'Alphabet'),
      _t(3, 'Gamma'),
    ]);

    await tester.longPress(find.text('Alpha'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gamma'));
    await tester.pumpAndSettle();
    expect(find.text('2 SELECTED'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.search_rounded));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'alp');
    await tester.pumpAndSettle();

    // Alpha and Alphabet survive the filter; Gamma does not.
    expect(find.text('1 SELECTED'), findsOneWidget,
        reason: 'the bar kept counting a row the filter had hidden');

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(find.textContaining('SELECTED'), findsNothing,
        reason: 'a selection over an empty result still held the bar open');
  });

  testWidgets('changing view drops the selection', (tester) async {
    await _pump(tester, [for (var i = 0; i < 6; i++) _t(i, 'Title $i')]);

    await tester.longPress(find.text('Title 1'));
    await tester.pumpAndSettle();
    expect(find.text('1 SELECTED'), findsOneWidget);

    await tester.tap(find.text('ARTISTS'));
    await tester.pumpAndSettle();

    expect(find.text('1 SELECTED'), findsNothing,
        reason: 'the selection outlived the list it was made on');
  });

  testWidgets('search results cannot start a selection', (tester) async {
    await _pump(tester, [for (var i = 0; i < 6; i++) _t(i, 'Title $i')]);

    await tester.tap(find.byIcon(Icons.search_rounded));
    await tester.pumpAndSettle();
    await tester.longPress(find.text('Title 2'));
    await tester.pumpAndSettle();

    expect(find.textContaining('SELECTED'), findsNothing,
        reason: 'the search list started a selection it has no bar for');
  });
}
