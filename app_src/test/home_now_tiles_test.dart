// The NOW row on a phone that has never set a place.
//
// It used to spend two of its three tiles saying NO READING and NO FIX. Two
// failure messages, stacked, on the first screen a stranger ever sees — and
// neither of them was a way to fix the thing they were complaining about.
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
  bool hasFix = false,
  String? placeName,
  VoidCallback? onOpenPlaces,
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
        allTracks: [for (var i = 0; i < 20; i++) _t(i)],
        onPlay: (_) {},
        hasFix: hasFix,
        placeName: placeName,
        onOpenPlaces: onOpenPlaces,
      )),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('no place is an invitation, not two failures', (tester) async {
    await _pump(tester, onOpenPlaces: () {});

    expect(find.text('SET A PLACE'), findsOneWidget);
    expect(find.text('NO FIX'), findsNothing,
        reason: 'the row is reporting a fault a stranger cannot act on');
    expect(find.text('NO READING'), findsNothing,
        reason: 'weather without a place is the same absence said twice');
  });

  testWidgets('tapping it goes somewhere', (tester) async {
    var taps = 0;
    await _pump(tester, onOpenPlaces: () => taps++);

    await tester.tap(find.text('SET A PLACE'));
    await tester.pump();

    expect(taps, 1);
  });

  testWidgets('with a place set, the row is three states again', (tester) async {
    await _pump(tester, hasFix: true, placeName: 'Kallio', onOpenPlaces: () {});

    expect(find.text('KALLIO'), findsOneWidget);
    expect(find.text('SET A PLACE'), findsNothing,
        reason: 'the prompt outlived the absence it was asking about');
  });

  testWidgets('no destinations wired, no dead prompt', (tester) async {
    await _pump(tester);

    expect(find.text('SET A PLACE'), findsNothing);
    expect(find.text('NO FIX'), findsOneWidget,
        reason: 'without a handler the tile can only report — and that is honest');
  });
}
