// Home, first run, big library.
//
// Every rail on Home is derived from play history, and the library dump was
// gated at twelve songs — so the bigger somebody's library was, the emptier
// their first screen got. A 4,000-track phone opened to a greeting, three
// context tiles and one button, then void.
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
  required List<Track> allTracks,
  List<Track> recent = const [],
  VoidCallback? onShuffleAll,
}) async {
  tester.view.physicalSize = const Size(400, 900) * 3;
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    home: Material(
      child: HomeScreen(view: HomeView(
        skin: kSkinCrimson,
        band: 'evening',
        greeting: 'Good night',
        allTracks: allTracks,
        recent: recent,
        onPlay: (_) {},
        onShuffleAll: onShuffleAll,
      )),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a big library with no play history still fills the page',
      (tester) async {
    await _pump(
      tester,
      allTracks: [for (var i = 0; i < 400; i++) _t(i)],
      onShuffleAll: () {},
    );

    expect(find.text('START HERE'), findsOneWidget,
        reason: 'the first screen of a 400-track library is empty again');
    expect(find.text('Title 0'), findsOneWidget,
        reason: 'START HERE drew a band and no covers');
  });

  testWidgets('a small library keeps the honest dump', (tester) async {
    await _pump(tester, allTracks: [for (var i = 0; i < 8; i++) _t(i)]);

    expect(find.text('ALL MUSIC'), findsOneWidget);
    expect(find.text('START HERE'), findsNothing,
        reason: 'eight songs fit on one rail; a "start here" band is noise');
  });

  testWidgets('newest arrivals are the rail when there are any',
      (tester) async {
    await _pump(
      tester,
      allTracks: [for (var i = 0; i < 400; i++) _t(i)],
      recent: [_t(399), _t(398)],
      onShuffleAll: () {},
    );

    expect(find.text('Title 399'), findsOneWidget);
    expect(find.text('Title 0'), findsNothing,
        reason: 'the rail fell back to the alphabetically-first songs');
  });

  testWidgets('the shuffle button plays the library', (tester) async {
    var taps = 0;
    await _pump(
      tester,
      allTracks: [for (var i = 0; i < 400; i++) _t(i)],
      onShuffleAll: () => taps++,
    );

    await tester.tap(find.text('SHUFFLE EVERYTHING'));
    await tester.pump();

    expect(taps, 1,
        reason: 'the only action on the page does nothing when pressed');
  });

  testWidgets('no callback, no dead button', (tester) async {
    await _pump(tester, allTracks: [for (var i = 0; i < 400; i++) _t(i)]);

    expect(find.text('SHUFFLE EVERYTHING'), findsNothing,
        reason: 'a button with no handler is a lie told to a stranger');
  });
}
