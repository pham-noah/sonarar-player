library;

import 'dart:io';

import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../l10n/script.dart';

import '../core/track_labels.dart';
import '../context/context_icons.dart';
import 'app_header.dart';
import '../context/place_icons.dart';
import '../context/weather_codes.dart';
import '../library/home_rails.dart';
import '../library/playlists.dart';
import '../library/track.dart';
import '../theme/layout.dart';
import '../theme/personalization.dart';
import '../theme/skin.dart';
import '../theme/tokens.dart';
import '../widgets/art_scrim.dart';
import '../widgets/panel_bodies.dart';

enum HomeTab { home, quickPick, fromLibrary, genre, recap }
/// Everything the home screen is handed, in one object.
///
/// The rails, the header art and the callbacks the shell wires; naming them once
/// keeps the widget's interface one argument instead of thirty-four.
class HomeView {
  const HomeView({
    required this.skin,
    required this.band,
    this.continueTrack,
    this.jumpBackIn = const [],
    this.heavyRotation = const [],
    this.greeting,
    this.headerMark,
    this.nowMixName,
    this.onPlayNowMix,
    this.newFromLibrary = const [],
    this.mostPlayed = const [],
    this.likedSongs = const [],
    this.recentPlaylist,
    this.onOpenRecentPlaylist,
    this.libraryPlaylists = const [],
    this.genreLists = const [],
    this.recapTracks = const [],
    this.home = HomeLayout.defaults,
    this.onOpenPersonalize,
    this.recapLabel = '',
    this.allTracks = const [],
    this.onOpenRecap,
    this.onPlayPlaylist,
    this.rediscover = const [],
    this.onOpenRediscover,
    this.coverPathFor,
    this.onPlay,
    this.weather = WeatherCondition.unknown,
    this.placeName,
    this.placeIcon,
    this.hasFix = false,
    this.contextEnabled = true,
    this.headerArt,
    this.recent = const [],
    this.onShuffleAll,
    this.onOpenPlaces,
    this.onAddMusic,
  });


  final Skin skin;

  /// The picture this place wears, if it wears one.
  final Widget? headerArt;

  /// What arrived in the library last, newest first. Without this, downloaded
  /// music only ever appeared in Library — Home had no rail that could show a
  /// track with no play history and no playlist.
  final List<Track> recent;

  /// Play the whole library shuffled. Shown on the one screen that has nothing
  /// else to offer: a big library nobody has played from yet.
  final VoidCallback? onShuffleAll;

  /// Where the NOW row sends somebody who has not set a place. Without it the
  /// row can only report the absence.
  final VoidCallback? onOpenPlaces;

  /// Opens the folder the library is read from. Home is where a new install
  /// lands, and a page that never mentions music cannot be the front door.
  final VoidCallback? onAddMusic;

  final String? band;

  final Track? continueTrack;

  final List<Track> jumpBackIn;

  final List<Track> heavyRotation;

  final String? greeting;

  final Widget? headerMark;

  final String? nowMixName;

  final VoidCallback? onPlayNowMix;

  final List<Track> newFromLibrary;

  final List<Track> rediscover;

  final VoidCallback? onOpenRediscover;

  final String? Function(Track)? coverPathFor;

  final void Function(Track)? onPlay;

  final List<Track> mostPlayed;

  final List<Track> likedSongs;

  final Playlist? recentPlaylist;

  final VoidCallback? onOpenRecentPlaylist;

  final List<PlaylistPlays> libraryPlaylists;

  final List<Playlist> genreLists;

  final List<Track> recapTracks;

  /// Which sections this page draws, and in what order. NOW is pinned at the
  /// top — it is the header's own context row, not a section that can be moved
  /// under the lists.
  final HomeLayout home;

  /// A visible door. The drawer hides Settings well enough that a feature
  /// living only behind it is a feature nobody finds.
  final VoidCallback? onOpenPersonalize;

  final String recapLabel;

  final void Function(Playlist)? onPlayPlaylist;

  final VoidCallback? onOpenRecap;



  final List<Track> allTracks;

  final WeatherCondition weather;
  final String? placeName;
  final IconData? placeIcon;
  final bool hasFix;
  final bool contextEnabled;

}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.view});

  final HomeView view;

  /// Static because [HomeScreen] is rebuilt as a new widget: the index belongs
  /// to the library, not to the build, and [identical] on `allTracks` says when
  /// the library itself changed.
  static List<Track>? _indexedTracks;
  static Map<String, Track> _trackIndex = const {};

  @override
  Widget build(BuildContext context) {
    final sections = <Widget>[
      for (final section in view.home.visible)
        ...switch (section) {
          HomeSection.now => const <Widget>[],
          HomeSection.continueListening => _continueSection(context),
          HomeSection.recentlyAdded => _recentSection(context),
          HomeSection.rediscover => _rediscoverSection(context),
          HomeSection.jumpBackIn => _jumpBackInSection(context),
          HomeSection.quickPick => _quickPickSection(context),
          HomeSection.fromLibrary => _fromLibrarySection(context),
          HomeSection.recap => _recapSection(context),
        },
    ];

    // Every rail above is earned from play history. A first install has none of
    // them, so Home was a greeting over an empty page — and the old guard made
    // that worse the bigger the library was: below twelve songs the library was
    // drawn as one rail, above twelve nothing was. The newest arrivals are the
    // honest rail at that size, and one action: play the lot shuffled.
    final railsEnabled = view.home.visible.any((s) => s != HomeSection.now);
    final startPool = view.recent.isNotEmpty ? view.recent : view.allTracks;
    final smallLibrary = view.allTracks.length <= kNewFromLibraryFloor;
    final fallback = sections.isEmpty && railsEnabled && startPool.isNotEmpty
        ? <Widget>[
            _bandText(
              context,
              smallLibrary
                  ? l10nOf(context).homeAllMusic
                  : l10nOf(context).homeStartHere,
            ),
            _coverRail(context, startPool.take(kRailLength).toList()),
            if (view.onShuffleAll != null) ...[
              const SizedBox(height: 12),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: view.onShuffleAll,
                child: Container(
                  // 14 above the glyph and 14 below is the 48 the rest of the
                  // app presses. At 12 this was a 44px target on the only
                  // button a first-run Home offers.
                  padding:
                      const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
                  decoration: BoxDecoration(
                    border: Border.all(color: view.skin.accent),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.shuffle_rounded,
                          color: view.skin.accent, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          l10nOf(context).homeShuffleEverything,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Type.capsFloor(context,
                              color: view.skin.accent),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 24),
          ]
        : const <Widget>[];

    final list = SafeArea(
      bottom: false,
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          8,
          16,
          PresentationScope.of(context, fallback: view.skin)
              .arrangement
              .bottomClearance,
        ),
        children: [
          if (view.greeting != null)
            AppScreenHeader(
              skin: view.skin,
              title: view.greeting!,
              hero: true,
              mark: view.headerMark,
              trailing: view.onOpenPersonalize == null
                  ? null
                  : IconButton(
                      key: const Key('open-personalize'),
                      onPressed: view.onOpenPersonalize,
                      icon: Icon(Icons.tune_rounded, color: view.skin.accentInk),
                      tooltip: l10nOf(context).homePersonalize,
                    ),
            ),

        if (view.contextEnabled) ...[
          _bandText(context, l10nOf(context).homeNow),
          Row(
            children: [
              _stateTile(
                context,
                _bandIcon(view.band),
                view.band ?? l10nOf(context).homeNoBand,
                dim: view.band == null,
              ),
              const SizedBox(width: 8),
              // With no place set there is no weather either, so the row used to
              // spend two of its three tiles saying NO READING and NO FIX — two
              // failure messages where the app should be asking for the one
              // thing it needs.
              if (!view.hasFix && view.onOpenPlaces != null)
                _stateTile(
                  context,
                  Icons.add_location_alt_rounded,
                  l10nOf(context).homeSetPlace,
                  actionable: true,
                  onTap: view.onOpenPlaces,
                )
              else ...[
                _stateTile(
                  context,
                  weatherIcon(view.weather) ?? Icons.help_outline_rounded,
                  weatherName(l10nOf(context), view.weather),
                  dim: view.weather == WeatherCondition.unknown,
                ),
                const SizedBox(width: 8),
                _stateTile(
                  context,
                  view.hasFix
                      ? (view.placeIcon ?? kDefaultPlaceIcon)
                      : Icons.location_searching_rounded,
                  view.hasFix
                      ? ((view.placeName == null ||
                              view.placeName!.trim().isEmpty)
                          ? l10nOf(context).homeElsewhere
                          : capsFor(context, view.placeName!))
                      : l10nOf(context).homeNoFix,
                  dim: !view.hasFix ||
                      view.placeName == null ||
                      view.placeName!.trim().isEmpty,
                ),
              ],
            ],
          ),

          // Nothing to play is not a mix. The button went on offering one on
          // a phone whose library had not been found yet.
          if (view.onPlayNowMix != null &&
              (view.allTracks.isNotEmpty || view.recent.isNotEmpty)) ...[
            const SizedBox(height: 12),
            GestureDetector(
              onTap: view.onPlayNowMix,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),                decoration: BoxDecoration(
                  color: view.skin.accent,
                ),
                child: Row(
                  children: [
                    Icon(Icons.play_arrow_rounded,
                        color: view.skin.onAccent,
                        size: 24),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        view.nowMixName == null
                            ? l10nOf(context).homePlayWhatFits
                            : capsFor(context, l10nOf(context).homePlayWhatFitsNamed(view.nowMixName!)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Type.capsFloor(context, color: view.skin.onAccent),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (view.allTracks.isEmpty && view.recent.isEmpty) ...[
            const SizedBox(height: 12),
            _firstRunCard(context),
          ],
          const SizedBox(height: 24),
        ],

        ...sections,
        ...fallback,

        ],
      ),
    );

    final art = view.headerArt;
    if (art == null) return list;
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: 320,
          child: IgnorePointer(child: art),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: 320,
          child: ArtScrim(color: view.skin.background),
        ),
        list,
      ],
    );
  }

  List<Widget> _continueSection(BuildContext context) {
    if (view.continueTrack == null) return const [];
    return [
      _bandText(context, l10nOf(context).homeContinue),
      _continueRow(context, view.continueTrack!),
      const SizedBox(height: 24),
    ];
  }

  List<Widget> _rediscoverSection(BuildContext context) {
    if (view.rediscover.isEmpty) return const [];
    return [
      GestureDetector(
        onTap: view.onOpenRediscover,
        child: _bandText(context, l10nOf(context).homeRediscover),
      ),
      _coverRail(context, view.rediscover),
      const SizedBox(height: 24),
    ];
  }

  List<Widget> _jumpBackInSection(BuildContext context) {
    if (view.jumpBackIn.isEmpty) return const [];
    return [
      _bandText(context, l10nOf(context).homeJumpBackIn),
      _coverRail(context, view.jumpBackIn),
      const SizedBox(height: 24),
    ];
  }

  List<Widget> _quickPickSection(BuildContext context) {
    final seen = <String>{};
    final pool = <Track>[
      for (final t in view.mostPlayed)
        if (seen.add(t.id)) t,
      for (final t in view.likedSongs)
        if (seen.add(t.id)) t,
    ];
    if (pool.isEmpty) return const [];
    return [
      _bandText(context, l10nOf(context).homeQuickPick),
      _QuickPickPager(
        skin: view.skin,
        pool: pool,
        coverPathFor: view.coverPathFor,
        onPlay: view.onPlay,
      ),
      const SizedBox(height: 24),
    ];
  }

  List<Widget> _fromLibrarySection(BuildContext context) {
    if (view.libraryPlaylists.isEmpty) return const [];
    return [
      _bandText(context, l10nOf(context).homeFromLibrary),
      _playlistRail(context, view.libraryPlaylists),
      const SizedBox(height: 24),
    ];
  }

  Widget _playlistRail(BuildContext context, List<PlaylistPlays> lists) {
    final pal = PresentationScope.of(context, fallback: view.skin).palette;
    return SizedBox(
      height: 104 + 6 + 2 * 26 + 4,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: lists.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final entry = lists[i];
          final p = entry.playlist;
          return GestureDetector(

            onTap: view.onPlayPlaylist == null ? null : () => view.onPlayPlaylist!(p),
            child: SizedBox(
              width: 104,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  AspectRatio(
                    aspectRatio: 1,
                    child: _playlistCover(p),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    p.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: LayoutSpec.fontFloor,
                      fontWeight: FontWeight.w800,
                      color: pal.textPrimary,
                    ),
                  ),
                  Text(

                    entry.plays > 0
                        ? l10nOf(context).homeCardPlays(entry.plays, p.length)
                        : l10nOf(context).homeCardSongs(p.length),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: LayoutSpec.fontFloor, color: pal.textSecondary),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _playlistCover(Playlist p) {
    final first = tracksOf(p);
    final cover = first.isEmpty ? null : view.coverPathFor?.call(first.first);
    // The stat lives in the cache, so this costs nothing on the next build.
    final art = coverProviderFor(cover, width: 312);
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: view.skin.edge(0.28)),
      ),
      child: art == null
          ? ColoredBox(
              color: view.skin.panel,
              child: Icon(Icons.queue_music_rounded, color: view.skin.accentDeep, size: 30),
            )
          // Full-size art in a small slot is a decode the UI never uses.
          : Image(
              image: art,
              fit: BoxFit.cover,
            ),
    );
  }

  // ignore: unused_element
  List<Widget> _genreSection(BuildContext context) {
    final withTracks = [
      for (final p in view.genreLists)
        if (tracksOf(p).isNotEmpty) p,
    ];
    if (withTracks.isEmpty) return const [];
    return [
      _bandText(context, l10nOf(context).homeGenre),
      for (final p in withTracks) ...[
        Padding(
          padding: const EdgeInsets.only(bottom: 8),          child: Text(
            p.name,
            style: TextStyle(
              fontSize: LayoutSpec.fontFloor,
              fontWeight: FontWeight.w800,
              color: view.skin.textSecondary,
            ),
          ),
        ),
        _coverRail(context, tracksOf(p)),
        const SizedBox(height: 16),
      ],
      const SizedBox(height: 4),
    ];
  }

  List<Widget> _recentSection(BuildContext context) {
    if (view.recent.isEmpty) return const [];
    return [
      _bandText(context, l10nOf(context).homeRecentlyAdded),
      SizedBox(
        height: 104 + 6 + 2 * 20 + 10,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: view.recent.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (_, i) {
            final t = view.recent[i];
            final cover = view.coverPathFor?.call(t);
            final play = view.onPlay;
            return GestureDetector(
              onTap: play == null ? null : () => play(t),
              child: SizedBox(
                width: 104,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AspectRatio(
                      aspectRatio: 1,
                      child: Container(
                        color: view.skin.panel,
                        child: cover == null
                            ? Icon(Icons.music_note_rounded,
                                size: 26,
                                color: view.skin.secondary(0.6))
                            : Image.file(
                                File(cover),
                                fit: BoxFit.cover,
                                cacheWidth: 320,
                                errorBuilder: (_, __, ___) => Icon(
                                    Icons.music_note_rounded,
                                    size: 26,
                                    color: view.skin.textSecondary),
                              ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      titleWithoutArtist(t.title, t.artist),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: LayoutSpec.fontFloor,
                        fontWeight: FontWeight.w700,
                        color: view.skin.textPrimary,
                      ),
                    ),
                    Text(
                      t.artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: LayoutSpec.fontFloor,
                        color: view.skin.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
      const SizedBox(height: 24),
    ];
  }

  List<Widget> _recapSection(BuildContext context) {
    if (view.recapTracks.isEmpty) return const [];
    return [
      _bandText(context, 'RECAP — ${capsFor(context, view.recapLabel)}'),
      _recapCard(context),
      const SizedBox(height: 24),
    ];
  }

  Widget _recapCard(BuildContext context) {
    final pal = PresentationScope.of(context, fallback: view.skin).palette;
    final first = view.recapTracks.first;
    final cover = view.coverPathFor?.call(first);
    return GestureDetector(
      onTap: view.onOpenRecap,
      child: Container(
        padding: const EdgeInsets.all(8),        decoration: BoxDecoration(
          color: pal.surface,
          border: Border.all(color: pal.border),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 72,
              height: 72,
              child: _coverFill(cover, 216, pal.surface),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'RECAP — ${capsFor(context, view.recapLabel)}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: pal.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10nOf(context).homeRecapSongs(view.recapTracks.length),
                    style: TextStyle(fontSize: LayoutSpec.fontFloor, color: pal.textSecondary),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: pal.textSecondary),
          ],
        ),
      ),
    );
  }

  /// One id index per library. [tracksOf] runs once per playlist card per
  /// build, so an index rebuilt inside that loop costs playlists × tracks.
  List<Track> tracksOf(Playlist p) {
    final all = view.allTracks;
    if (!identical(_indexedTracks, all)) {
      _indexedTracks = all;
      _trackIndex = {for (final t in all) t.id: t};
    }
    final byId = _trackIndex;
    return [
      for (final id in p.trackIds)
        if (byId[id] != null) byId[id]!,
    ];
  }

  Widget _bandText(BuildContext context, String label) => Padding(
        padding: const EdgeInsets.fromLTRB(0, 4, 0, 8),
        child: Text(
          label,
          style: Type.capsFloor(context, color: view.skin.accentInk).copyWith(
            // The view.band sits on artwork, so it needs a shadow of its own.
            shadows: [
              Shadow(
                color: Colors.black.withValues(alpha: 0.85),
                blurRadius: 6,
                offset: const Offset(0, 1),
              ),
            ],
          ),
        ),
      );

  Widget _continueRow(BuildContext context, Track t) {
    final pal = PresentationScope.of(context, fallback: view.skin).palette;
    return GestureDetector(
      onTap: view.onPlay == null ? null : () => view.onPlay!(t),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(

          color: pal.surface,
          border: Border.all(color: pal.border),
        ),
        child: Row(
          children: [
            _coverBox(context, t, 64),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    titleWithoutArtist(t.title, t.artist),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: pal.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    t.artist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Type.bodyBase(context, color: pal.textSecondary),
                  ),
                ],
              ),
            ),
            Icon(Icons.play_arrow_rounded, color: pal.accentInk, size: 26),
          ],
        ),
      ),
    );
  }

  // 104px cover + 6px gap + two 16px lines. The floor raised the lines and a
  // fixed 150 clipped them by 6px; the height now comes from what is in the tile.
  /// The state Home never had: a library with nothing in it.
  ///
  /// Everything else on this page is derived from what has been played, so an
  /// install that has not been pointed at a folder had a greeting, three tiles
  /// reporting absence, and a void — with the one thing worth doing nowhere on
  /// screen.
  Widget _firstRunCard(BuildContext context) {
    final l10n = l10nOf(context);
    final skin = view.skin;
    final act = view.onAddMusic;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(
        border: Border.all(color: skin.accent.withValues(alpha: 0.7), width: 1),
      ),
      child: Row(
        children: [
          Icon(Icons.library_music_outlined, color: skin.accent, size: 26),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              l10n.homeNoMusic,
              style: Type.caps(context, color: skin.textPrimary),
            ),
          ),
          if (act != null)
            Semantics(
              button: true,
              label: l10n.homeAddMusic,
              onTap: act,
              excludeSemantics: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: act,
                child: Container(
                  // The first button a new install meets was 33px tall, sized
                  // by its 11px caps label; it is a button, so it is 48.
                  constraints: const BoxConstraints(minHeight: Space.tap),
                  alignment: Alignment.center,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  color: skin.accent,
                  child: Text(
                    l10n.homeAddMusic,
                    style: Type.caps(context, color: skin.onAccent),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _coverRail(BuildContext context, List<Track> tracks) => SizedBox(
        height: 104 + 6 + 2 * 26 + 4,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: tracks.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (_, i) => _coverTile(context, tracks[i]),
        ),
      );

  Widget _coverTile(BuildContext context, Track t) {
    final pal = PresentationScope.of(context, fallback: view.skin).palette;
    return GestureDetector(

      onTap: view.onPlay == null ? null : () => view.onPlay!(t),
      child: SizedBox(
        width: 104,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _coverBox(context, t, 104),
            const SizedBox(height: 8),
            Text(
              t.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: LayoutSpec.fontFloor,
                fontWeight: FontWeight.w700,
                color: pal.textPrimary,
              ),
            ),
            Text(
              t.artist,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Type.bodyBase(context, color: pal.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _coverBox(BuildContext context, Track t, double size) {
    final pal = PresentationScope.of(context, fallback: view.skin).palette;
    final path = view.coverPathFor?.call(t);
    return Container(
      width: size,
      height: size,
      color: pal.surface,
      child: (path == null || path.isEmpty)
          ? Icon(Icons.music_note, color: pal.accentInk, size: size * 0.34)
          : Image.file(
              File(path),
              width: size,
              height: size,
              fit: BoxFit.cover,

              cacheWidth: (size * 3).round(),
              errorBuilder: (_, __, ___) =>
                  Icon(Icons.music_note, color: pal.accentInk, size: size * 0.34),
            ),
    );
  }

  Widget _stateTile(
    BuildContext context,
    IconData icon,
    String label, {
    bool dim = false,
    bool actionable = false,
    VoidCallback? onTap,
  }) {
    final pal = PresentationScope.of(context, fallback: view.skin).palette;
    // One state language: selected (or "read") is the accent *surface* with
    // `onAccent` on it, the same as `KitSegment`. This row used to say
    // "selected" with an outline and a tinted glyph while the segment beside it
    // said "selected" with a fill, and a 2px border for one state and 1px for
    // the other made the silhouette itself the signal.
    //
    // `actionable` is the third state and it is deliberately not a fill: an
    // accent outline on the panel means "press me" — the same language as the
    // shuffle button below — while a fill still means "this is what you are".
    final fill = dim || actionable ? pal.surface : pal.accent;
    final ink = actionable
        ? pal.accent
        : (dim ? pal.textSecondary : pal.onAccent);
    final tile = Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: fill,
          border: Border.all(
              color: actionable
                  ? pal.accent
                  : (dim ? pal.border : pal.accent)),
        ),
        child: Column(
          children: [
            Icon(icon, size: 20, color: ink),
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: Type.capsFloor(context, color: ink),
              ),
            ),
          ],
        ),
    );
    return Expanded(
      child: onTap == null
          ? tile
          : Semantics(
              button: true,
              label: label,
              onTap: onTap,
              excludeSemantics: true,
              child: GestureDetector(
                onTap: onTap,
                behavior: HitTestBehavior.opaque,
                child: tile,
              ),
            ),
    );
  }

  static IconData _bandIcon(String? band) {
    switch (band) {
      case 'morning':
        return Icons.wb_sunny_rounded;
      case 'afternoon':
        return Icons.light_mode_rounded;
      case 'evening':
        return Icons.wb_twilight_rounded;
      case 'night':
        return Icons.nightlight_round;
      default:
        return Icons.schedule_rounded;
    }
  }
}

class _QuickPickPager extends StatefulWidget {
  const _QuickPickPager({
    required this.skin,
    required this.pool,
    required this.coverPathFor,
    required this.onPlay,
  });

  final Skin skin;
  final List<Track> pool;
  final String? Function(Track)? coverPathFor;
  final void Function(Track)? onPlay;

  @override
  State<_QuickPickPager> createState() => _QuickPickPagerState();
}

class _QuickPickPagerState extends State<_QuickPickPager> {
  static const int _perPage = 4;

  /// Shuffled once per pool, not once per build. Home rebuilds whenever the
  /// player state changes, and a reshuffle under a finger already on its way
  /// down swaps the card for a different track.
  late List<Track> _shuffled = _shuffleOf(widget.pool);

  static List<Track> _shuffleOf(List<Track> pool) => [...pool]..shuffle();

  static bool _samePool(List<Track> a, List<Track> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].id != b[i].id) return false;
    }
    return true;
  }

  @override
  void didUpdateWidget(_QuickPickPager old) {
    super.didUpdateWidget(old);
    if (!_samePool(old.pool, widget.pool)) _shuffled = _shuffleOf(widget.pool);
  }

  @override
  Widget build(BuildContext context) {
    final shuffled = _shuffled;
    final pages = (shuffled.length / _perPage).ceil();
    if (pages == 0) return const SizedBox();
    return SizedBox(
      height: kQuickPickRowHeight * _perPage,
      child: PageView.builder(
        itemCount: pages,
        itemBuilder: (_, page) {
          final slice = shuffled.skip(page * _perPage).take(_perPage).toList();
          return Column(
            children: [
              for (final t in slice)
                SizedBox(
                  height: kQuickPickRowHeight,
                  child: _QuickPickRow(
                    skin: widget.skin,
                    track: t,
                    coverPath: widget.coverPathFor?.call(t),
                    onTap: widget.onPlay == null
                        ? null
                        : () => widget.onPlay!(t),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// A cover painted at the size it is drawn, or a flat panel when there is none.
/// The existence stat is cached inside [coverProviderFor], so a row that
/// rebuilds no longer touches the filesystem.
Widget _coverFill(String? path, int width, Color fallback) {
  final art = coverProviderFor(path, width: width);
  return art == null
      ? ColoredBox(color: fallback)
      : Image(image: art, fit: BoxFit.cover);
}

const double kQuickPickRowHeight = 56;

class _QuickPickRow extends StatelessWidget {
  const _QuickPickRow({
    required this.skin,
    required this.track,
    required this.coverPath,
    required this.onTap,
  });

  final Skin skin;
  final Track track;
  final String? coverPath;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final pal = PresentationScope.of(context, fallback: skin).palette;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Row(
        children: [
          SizedBox(
            width: 44,
            height: 44,
            child: _coverFill(coverPath, 132, skin.panel),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  track.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: LayoutSpec.fontFloor,
                    fontWeight: FontWeight.w700,
                    color: pal.textPrimary,
                  ),
                ),
                Text(
                  track.artist,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: LayoutSpec.fontFloor, color: pal.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
