library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:sonarar/core/app_state.dart';
import 'package:sonarar/library/track.dart';
import 'package:sonarar/main.dart';
import 'package:sonarar/theme/layout.dart';
import 'package:sonarar/theme/skin_policy.dart';

import 'shell_probe.dart';

Track _t(String id) => Track(
  id: id,
  title: 'Beneath the Mask',
  artist: 'ATLUS Sound Team',
  album: 'Persona 5',
  duration: const Duration(minutes: 4),
  file: '$id.opus',
  cover: '',
  gainDb: null,
);

/// A play/pause is the most common thing a thumb does, and it used to rebuild
/// the whole shell: the scaffold, the drawer, the skin, the backdrop image. Only
/// two regions actually read the player — the mini player and the tab content —
/// so only those two may rebuild. This test fails both ways: a ping that does
/// not repaint the content leaves a stale pause icon, and a ping that rebuilds
/// the frame puts the cost back.
void main() {
  testWidgets('a playback ping repaints the content and not the shell frame', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(420, 860) * 3;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final state = AppState();
    state.attachLibrary([for (var i = 0; i < 12; i++) _t('t$i')]);
    state.updateContext(
      const PlayContext(
        band: ContextBand.evening,
        whereabouts: Whereabouts.home,
        sky: Sky.unknown,
        localHour: 19,
      ),
    );
    state.setLayout(LayoutKind.sonar);
    state.playTrack(state.library.first);

    await tester.pumpWidget(MaterialApp(home: HomeShell(state: state)));
    await tester.pump(const Duration(milliseconds: 50));
    HomeShellStateProbe.shellCall(tester, 'debugFinishLoading');
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }

    final frames =
        HomeShellStateProbe.shellCall(tester, 'debugFrameBuilds') as int;
    final content =
        HomeShellStateProbe.shellCall(tester, 'debugContentBuilds') as int;

    HomeShellStateProbe.shellCall(tester, 'debugPlayerPing');
    await tester.pump();

    final framesAfter =
        HomeShellStateProbe.shellCall(tester, 'debugFrameBuilds') as int;
    final contentAfter =
        HomeShellStateProbe.shellCall(tester, 'debugContentBuilds') as int;

    expect(
      contentAfter,
      greaterThan(content),
      reason:
          'the playback ping did not reach the tab content: the playing '
          'track keeps drawing whatever it drew when the frame last built.',
    );
    expect(
      framesAfter,
      frames,
      reason:
          'a play/pause rebuilt the shell frame — the scaffold, drawer, '
          'skin and backdrop do not change with playback, so that is the cost '
          'this scoping exists to remove.',
    );
  });
}
