// Home before it has ever found music.
//
// Everything on Home is derived from play history, so a fresh install — the
// screen a new owner sees first — was a greeting, three tiles reporting
// absence, a button offering a mix of nothing, and void.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:sonarar/library/track.dart';
import 'package:sonarar/screens/home_screen.dart';
import 'package:sonarar/theme/skin.dart';

Track _t(int i) => Track(
      id: 't$i',
      title: 'Title $i',
      artist: 'Artist $i',
      album: 'A',
      duration: const Duration(seconds: 90),
      file: 't$i.m4a',
      cover: '',
      gainDb: 0,
    );

Future<void> _pump(
  WidgetTester tester, {
  List<Track> allTracks = const [],
  VoidCallback? onAddMusic,
  VoidCallback? onPlayNowMix,
}) async {
  tester.view.physicalSize = const Size(400, 900) * 3;
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    home: Material(
      child: HomeScreen(
        view: HomeView(
          skin: kSkinCrimson,
          band: 'evening',
          greeting: 'Good night',
          allTracks: allTracks,
          onPlay: (_) {},
          onPlayNowMix: onPlayNowMix,
          onAddMusic: onAddMusic,
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('an install with no music says where to get some',
      (tester) async {
    var taps = 0;
    await _pump(tester, onAddMusic: () => taps++);

    expect(find.text('NO MUSIC YET'), findsOneWidget);
    await tester.tap(find.text('ADD MUSIC'));
    expect(taps, 1, reason: 'the one action on the page does nothing');
  });

  testWidgets('no handler, no button', (tester) async {
    await _pump(tester);

    expect(find.text('ADD MUSIC'), findsNothing,
        reason: 'a button with no handler is a lie told to a stranger');
  });

  testWidgets('a mix of nothing is not offered', (tester) async {
    await _pump(tester, onPlayNowMix: () {}, onAddMusic: () {});

    expect(find.textContaining('PLAY WHAT FITS'), findsNothing,
        reason: 'the button offered a mix of an empty library');
  });

  testWidgets('with music, the card goes and the mix comes back',
      (tester) async {
    await _pump(
      tester,
      allTracks: [for (var i = 0; i < 30; i++) _t(i)],
      onPlayNowMix: () {},
      onAddMusic: () {},
    );

    expect(find.text('NO MUSIC YET'), findsNothing);
    expect(find.textContaining('PLAY WHAT FITS'), findsOneWidget);
  });
}
