library;

import '../library/search_fold.dart';

import 'dart:async';

import '../l10n/script.dart';

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/l10n.dart';

import '../library/dynamic_playlist.dart';
import '../library/playlists.dart';
import '../library/rediscovery.dart';
import '../library/downloaded_tracks.dart';
import '../library/track.dart';
import '../theme/layout.dart';
import '../theme/motion.dart';
import '../core/time_format.dart';
import '../theme/skin.dart';
import '../theme/tokens.dart';
import '../theme/layout_kit.dart';
import '../widgets/panel_bodies.dart';
import '../widgets/cover_play_button.dart';
import '../widgets/devices.dart';
import '../widgets/swipe_panel.dart';
import 'app_header.dart';
import 'app_sidebar.dart';
import 'library_browser.dart';
import '../widgets/stagger_in.dart';

const double kLibraryRowHeight = 64;

const Key kLibraryRowSlideKey = Key('library-row-slide');

const double kQueueThreshold = 110;
const double kLikeThreshold = 110;

const double kSwipeTravelCap = 140;

enum _SwipeAction { queue, like }

enum SwipeOutcome { queued, alreadyQueued, liked, unliked, nothing }

enum _PlaylistKind { seeded, custom }

/// Everything the library screen is handed, in one object.
///
/// The screen has forty-five things to draw and answer; naming them once here
/// keeps the shell's wiring countable and lets a caller keep a view around
/// instead of re-deriving forty-five arguments.
class LibraryScreenView {
  const LibraryScreenView({
    required this.tracks,
    required this.coverPathFor,
    required this.skin,
    this.libraryRoot,
    this.accessDenied = false,
    this.missingCount = 0,
    this.onRescan,
    this.onManage,
    this.onTogglePlay,
    this.playingTrackId,
    this.isPlaying = false,
    this.onQueue,
    this.onLike,
    this.likedIds = const {},
    this.likedOrder = const [],
    this.searchRequest = 0,
    this.topRequest = 0,
    this.onChooseFolder,
    this.onFindMusic,
    this.closeListRequest = 0,
    this.onListOpenChanged,
    this.artistRequest,
    this.onPlay,
    this.onAddSongs,
    this.onAddSongsTo,
    this.onAddTracksToPlaylist,
    this.playlists,
    this.visiblePlaylists,
    this.headerScrollsAway = false,
    this.contentMaxWidth,
    this.derivedPlaylists = const [],
    this.dynamicBlurb,
    this.entryToken = 0,
    this.searchOnly = false,
    this.rankedList = false,
    this.grid = false,
    this.playlistSort = 'recents',
    this.pinnedPlaylistIds = const [],
    this.recentPlaylistIds = const [],
    this.onPlaylistSort,
    this.onTogglePin,
    this.onPlaylistGrid,
    this.headerMark,
    this.playlistGrid,
    this.onPlaylistOpened,
    this.onDragToQueue,
    this.headerArt,
    this.onOpenPlaylist,
    this.onPlayPlaylist,
    this.onOpenArtist,
    this.onCreatePlaylist,
    this.onDeletePlaylist,
    this.onRemoveFromPlaylist,
  });

  final void Function(Track)? onDragToQueue;

  final int entryToken;

  final List<Track> tracks;
  final String? Function(Track) coverPathFor;
  final Skin skin;
  final String? libraryRoot;

  /// The OS refused to read the folder. A *failure*, and it used to be drawn as
  /// the same "no music yet" page as an empty library, so the only hint anything
  /// was wrong was a folder that would not come back.
  final bool accessDenied;

  /// Songs the manifest knows and the disk no longer has.
  final int missingCount;

  final VoidCallback? onRescan;

  final void Function(Track)? onManage;

  final void Function(Track)? onTogglePlay;

  final String? playingTrackId;

  final bool isPlaying;

  final SwipeOutcome Function(Track)? onQueue;

  final SwipeOutcome Function(Track)? onLike;

  final Set<String> likedIds;

  final List<String> likedOrder;

  final int searchRequest;

  /// Bumped when the shell wants this list back at the top — a re-tap on the
  /// Library tab. A counter rather than a callback so the position stays where
  /// it lives, in this screen's own scroll controller.
  final int topRequest;

  /// Opens the folder picker from the empty library. Without it the empty
  /// state can only name the folder it wanted, which is not an action.
  final VoidCallback? onChooseFolder;

  /// Opens the downloader. A local-first app still has one way to add music
  /// without a desktop, and it lives beside the library, not in the tab bar.
  final VoidCallback? onFindMusic;

  final int closeListRequest;

  final ValueChanged<bool>? onListOpenChanged;

  final String? artistRequest;

  final void Function(Track)? onPlay;

  final PlaylistsView? playlists;

  final bool headerScrollsAway;

  final double? contentMaxWidth;

  final List<Playlist>? visiblePlaylists;

  final List<Playlist> derivedPlaylists;

  final String? dynamicBlurb;

  final bool searchOnly;

  final Widget? headerArt;

  final bool rankedList;

  final bool grid;

  final String playlistSort;

  final List<String> pinnedPlaylistIds;

  final List<String> recentPlaylistIds;

  final ValueChanged<String>? onPlaylistSort;

  final ValueChanged<String>? onTogglePin;

  final ValueChanged<bool>? onPlaylistGrid;

  final Widget? headerMark;

  final bool? playlistGrid;

  final ValueChanged<Playlist>? onPlaylistOpened;

  final void Function(Playlist)? onOpenPlaylist;
  final void Function(Playlist)? onPlayPlaylist;
  final void Function(String artist)? onOpenArtist;

  final void Function(String name)? onCreatePlaylist;

  final VoidCallback? onAddSongs;

  final void Function(Playlist playlist)? onAddSongsTo;

  /// Several tracks into one playlist, in one action. The row menu can only
  /// add the row it was opened on, which is why bulk selection needed a door.
  final void Function(Playlist playlist, List<Track> tracks)?
      onAddTracksToPlaylist;
  final void Function(Playlist)? onDeletePlaylist;

  final void Function(Playlist, Track)? onRemoveFromPlaylist;
}

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key, required this.view});

  final LibraryScreenView view;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  /// The screen's arguments, named once. Everything the state reads comes
  /// through here, so the widget itself only has to carry the object.
  LibraryScreenView get view => widget.view;

  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();
  final _listController = ScrollController();

  /// Returns the list to its first row. A re-tap on the tab is the only way to
  /// ask for this, and it is a jump when the user asked for no motion — a
  /// 200ms glide is still a glide, and the point of the tap is to arrive.
  void _popToTop() {
    if (!_listController.hasClients || _listController.offset <= 0) return;
    final duration = Motion.of(context, Motion.base);
    if (duration == Duration.zero) {
      _listController.jumpTo(0);
    } else {
      unawaited(
        _listController.animateTo(
          0,
          duration: duration,
          curve: Curves.easeOutCubic,
        ),
      );
    }
  }

  static const double _kLibraryBottomAir = 16;

  double get _clearance =>
      PresentationScope.of(
        context,
        fallback: view.skin,
      ).arrangement.bottomClearance +
      _kLibraryBottomAir;

  int? _cursor;
  String _filter = '';

  LibraryView _view = LibraryView.playlists;

  List<String>? _sortedArtistsCache;

  List<String> get _sortedArtists {
    final cached = _sortedArtistsCache;
    if (cached != null) return cached;
    return _sortedArtistsCache = _byArtist.keys.toList()..sort(compareFolded);
  }

  _PlaylistKind? _playlistFilter;

  bool? _playlistGrid;

  bool _kindChoicesOpen = false;

  LibraryView? _pickedView;

  bool get _playlistsAreGrid => _playlistGrid ?? view.playlistGrid ?? view.grid;

  /// The library's own search screen. It opens from the header, stands open
  /// when the caller asks for it, and used to exist only behind a keyboard
  /// shortcut — no phone has one of those.
  late bool _searchOpen = view.searchOnly;

  bool get _searchOnly => _searchOpen;

  Playlist? _openPlaylist;

  String? _openArtist;
  late List<Track> _visible = view.tracks;

  /// The artists list has its own scroller: the A–Z rail jumps it to a letter,
  /// and a jump is a scroll, not a filter.
  final ScrollController _artistScroll = ScrollController();

  /// Rows held for a bulk action. Non-empty means selection mode is on, which
  /// is what turns "six songs into a playlist" from six trips into one.
  ///
  /// The track is held, not just its id: a row can be picked in an artist's
  /// list or inside a playlist, where the library's own visible list has no
  /// copy of it. Resolving picks through `_visible` silently emptied the bar
  /// for those two lists, which is why this is a map.
  final Map<String, Track> _picked = <String, Track>{};

  bool get _selecting => _picked.isNotEmpty;

  /// Playlists a selection can go into. Derived and seeded lists are not user
  /// targets, so a library without one leaves the action off the bar instead of
  /// drawing a press that opens nothing.
  List<Playlist> get _pickTargets => [
        for (final p in view.playlists?.all ?? const <Playlist>[])
          if (!isDerivedPlaylistId(p.id) && !isSeededPlaylistId(p.id)) p,
      ];

  bool get _canAddPicks => view.onAddTracksToPlaylist != null;

  /// Selection earns its place only when the bar above it has an action —
  /// and the bar lives on the library list, not on search results. `onManage`
  /// is not one of them: the bar has no manage button, so a view that wired
  /// only that would open a bar holding a count and a close button.
  bool get _canBulk =>
      !_searchOnly &&
      (view.onQueue != null ||
      view.onLike != null ||
      _canAddPicks);

  void _startPicking(Track t) {
    setState(() {
      _picked[t.id] = t;
      _cursor = null;
    });
    unawaited(HapticFeedback.selectionClick());
  }

  void _togglePick(Track t) {
    setState(() {
      if (_picked.remove(t.id) == null) _picked[t.id] = t;
      _cursor = null;
    });
  }

  void _clearPicks() => setState(_picked.clear);

  List<Track> get _pickedTracks => _picked.values.toList(growable: false);

  /// Whether search has anything to look through. Playlists are searchable
  /// objects in their own right.
  bool get _hasSearchableContent =>
      view.tracks.isNotEmpty || (view.playlists?.length ?? 0) > 0;

  late Map<String, List<Track>> _byArtist = groupByArtist(view.tracks);

  /// Id to track, rebuilt with [_byArtist]: a playlist row asks for one cover
  /// by id, and rebuilding the index per row per frame was O(playlists×tracks).
  late Map<String, Track> _tracksById = _indexTracks(view.tracks);

  static Map<String, Track> _indexTracks(List<Track> tracks) => {
    for (final t in tracks) t.id: t,
  };

  int get _artistCount => _byArtist.length;

  @override
  void didUpdateWidget(LibraryScreen old) {
    super.didUpdateWidget(old);
    if (old.view.entryToken != view.entryToken) {
      _view = LibraryView.playlists;
      _playlistFilter = null;
      _openPlaylist = null;
      _openArtist = null;
      _cursor = null;
    }

    if (old.view.tracks != view.tracks ||
        !setEquals(old.view.likedIds, view.likedIds)) {
      _byArtist = groupByArtist(view.tracks);
      _tracksById = _indexTracks(view.tracks);

      _sortedArtistsCache = null;
      _applyFilter();
    }

    if (old.view.searchOnly != view.searchOnly) {
      _searchOpen = view.searchOnly;
    }

    if (old.view.topRequest != view.topRequest) _popToTop();

    if (old.view.searchRequest != view.searchRequest) {
      // The field only exists once the search screen is open, so the request
      // opens it and asks for focus on the frame after — focusing a node that
      // is not in the tree is the same as not asking.
      _searchOpen = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _searchFocus.requestFocus();
        _searchController.selection = TextSelection(
          baseOffset: 0,
          extentOffset: _searchController.text.length,
        );
      });
    }

    if (view.closeListRequest != old.view.closeListRequest) {
      _closeOpenList();
    }

    if (view.artistRequest != null &&
        view.artistRequest != old.view.artistRequest) {
      setState(() => _applyArtistRequest(view.artistRequest));
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocus.dispose();
    _listController.dispose();
    _artistScroll.dispose();
    super.dispose();
  }

  void _openSearch() {
    setState(() => _searchOpen = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _searchFocus.requestFocus();
    });
  }

  void _closeSearch() {
    _searchController.clear();
    _filter = '';
    setState(() {
      _searchOpen = false;
      _visible = view.tracks;
      _picked.clear();
    });
  }

  void _applyFilter() {
    final terms = Track.searchTerms(_filter);
    setState(() {
      _visible = terms.isEmpty
          ? view.tracks
          : view.tracks
                .where((t) => t.matchesTerms(terms))
                .toList(growable: false);
      // A picked row that the filter just hid cannot be acted on — the bar's
      // actions read the visible list — so it stops being picked.
      _picked.removeWhere((id, _) => !_visible.any((t) => t.id == id));

      if (_cursor != null) {
        _cursor = _visible.isEmpty
            ? null
            : _cursor!.clamp(0, _visible.length - 1);
      }
    });
  }

  void _moveCursor(int delta) {
    if (_visible.isEmpty) return;

    final from = _cursor ?? (delta > 0 ? -1 : 0);
    final next = (from + delta).clamp(0, _visible.length - 1);
    setState(() => _cursor = next);
    _revealCursor();
  }

  void _revealCursor() {
    final i = _cursor;
    if (i == null || !_listController.hasClients) return;
    const rowHeight = kLibraryRowHeight;
    final position = _listController.position;
    final rowTop = i * rowHeight;
    final rowBottom = rowTop + rowHeight;

    final margin = rowHeight;
    if (rowTop - margin < position.pixels) {
      _listController.jumpTo(
        (rowTop - margin).clamp(0.0, position.maxScrollExtent),
      );
    } else if (rowBottom + margin >
        position.pixels + position.viewportDimension) {
      _listController.jumpTo(
        (rowBottom + margin - position.viewportDimension).clamp(
          0.0,
          position.maxScrollExtent,
        ),
      );
    }
  }

  void _playCursor() {
    final i = _cursor;
    if (i == null || i >= _visible.length) return;
    view.onPlay?.call(_visible[i]);
  }

  @override
  void initState() {
    super.initState();
    _applyFilter();

    _applyArtistRequest(view.artistRequest);

    // The tab is built lazily, so a search requested from another screen can
    // arrive before the first frame — the request has to be honoured here as
    // well as on a rebuild.
    if (view.searchRequest > 0) {
      _searchOpen = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _searchFocus.requestFocus();
      });
    }
  }

  void _applyArtistRequest(String? artist) {
    if (artist == null || artist.isEmpty) return;
    _view = LibraryView.artists;
    _openArtist = artist;
    _openPlaylist = null;
    _cursor = null;
    _picked.clear();
  }

  void _selectView(LibraryView v) {
    setState(() {
      _view = v;

      _openPlaylist = null;
      _openArtist = null;
      _cursor = null;
      // The bar acts on the list it sits over. A new list is a new selection.
      _picked.clear();
    });
  }

  Widget _capped(Widget child) => view.contentMaxWidth == null
      ? child
      : Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: view.contentMaxWidth!),
            child: child,
          ),
        );

  bool get debugListOpen => _openPlaylist != null || _openArtist != null;

  @override
  Widget build(BuildContext context) {
    final skin = view.skin;

    if (_searchOnly) {
      final fullArt = view.headerArt;
      return ColoredBox(
        color:
            PresentationScope.of(context, fallback: skin).palette.pageFill ??
            PresentationScope.of(context, fallback: skin).palette.background,
        child: Stack(
          children: [
            if (fullArt != null)
              Positioned.fill(
                child: IgnorePointer(
                  child: Opacity(opacity: 0.20, child: fullArt),
                ),
              ),
            SafeArea(
              child: _capped(
                Column(
                  children: [
                    _header(
                      skin,
                      title: l10nOf(context).librarySearch,
                      countLabel: l10nOf(context)
                          .librarySearchFound(_visible.length),
                      onNewPlaylist: _closeSearch,
                      newPlaylistIcon: Icons.close_rounded,
                    ),
                    _searchField(skin),
                    const SizedBox(height: 4),
                    Expanded(child: _body(skin)),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    final page = Column(
      children: [
        if (!view.headerScrollsAway) ...[
          _head(skin),
          const SizedBox(height: 4),
        ],
        Expanded(child: _body(skin)),
      ],
    );

    return ColoredBox(
      color:
          PresentationScope.of(context, fallback: skin).palette.pageFill ??
          PresentationScope.of(context, fallback: skin).palette.background,
      child: SafeArea(child: _capped(page)),
    );
  }

  void _toggleGrid() {
    unawaited(HapticFeedback.selectionClick());
    view.onPlaylistGrid!(!_playlistsAreGrid);
  }

  Widget _sortSegment(Skin skin, String label, String value) {
    final on = view.playlistSort == value;

    // Three chips that announce as one run of text — "RECENTS UPDATED A–Z" —
    // leave a screen reader with no way to tell which sort is on, or that any
    // of them can be pressed. One node per chip, each saying whether it is the
    // selected one.
    return Semantics(
      button: true,
      selected: on,
      label: label,
      excludeSemantics: true,
      enabled: view.onPlaylistSort != null,
      onTap: view.onPlaylistSort == null
          ? null
          : () => view.onPlaylistSort!(value),
      // 36 of ink inside 48 of target: the chip stays the size the header
      // wants and the thing your thumb has to hit does not. At 27 the three
      // chips were the smallest targets on a screen whose whole job is
      // tapping them.
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: view.onPlaylistSort == null
            ? null
            : () => view.onPlaylistSort!(value),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Container(
            constraints: const BoxConstraints(minHeight: 36),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: on
                  ? skin.accentAt(0.92)
                  : skin.background.withValues(alpha: 0.45),
              border: Border.all(color: on ? skin.accent : skin.borderStrong),
            ),
            // widthFactor 1 keeps the chip as wide as its word: a bare
            // `alignment:` on the container expands it to the whole row, which
            // turned three chips into three full-width bars.
            child: Align(
              alignment: Alignment.center,
              widthFactor: 1,
              child: Text(
                label,
                style: TextStyle(
                  fontSize: kBrowserChipFont,
                  letterSpacing: trackingFor(context, 0.3),
                  fontWeight: FontWeight.w800,
                  color: on ? skin.onAccent : skin.textPrimary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _playlistCell(Skin skin, Playlist p) {
    final pinned = view.pinnedPlaylistIds.contains(p.id);
    return GestureDetector(
      onTap: () => _openList(p),

      onLongPress: () => _playlistActions(p),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: Container(
              decoration: BoxDecoration(
                border: Border.all(
                  color: pinned ? skin.accent : skin.edge(0.28),
                  width: pinned ? 2 : 1,
                ),
              ),
              child: _coverOfFirst(p) == null
                  ? Center(
                      child: Icon(
                        Icons.queue_music_rounded,
                        color: skin.textSecondary,
                        size: 30,
                      ),
                    )
                  : Image(image: _coverOfFirst(p)!, fit: BoxFit.cover),
            ),
          ),

          if (pinned) ...[
            const SizedBox(height: 8),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.push_pin_rounded, color: skin.accentInk, size: 14),
                const SizedBox(width: 4),

                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      l10nOf(context).libraryPinned,
                      maxLines: 1,
                      style: Type.caps(context, color: skin.accentInk),
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  p.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: LayoutSpec.fontSmall,
                    fontWeight: FontWeight.w800,
                    color: skin.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _openList(Playlist p) {
    setState(() {
      _openPlaylist = p;
      _cursor = null;
      _picked.clear();
    });
    view.onPlaylistOpened?.call(p);

    view.onListOpenChanged?.call(true);
  }

  void _closeOpenList() {
    if (_openPlaylist == null && _openArtist == null) return;
    setState(() {
      _openPlaylist = null;
      _openArtist = null;
      _cursor = null;
      _picked.clear();
    });
    view.onListOpenChanged?.call(false);
  }

  Widget _kindChip(Skin skin, String label, _PlaylistKind kind) {
    final on = _playlistFilter == kind;
    return GestureDetector(
      onTap: () => setState(() {
        _playlistFilter = on ? null : kind;
        _kindChoicesOpen = false;

        _pickedView = on ? null : LibraryView.playlists;
      }),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
        decoration: BoxDecoration(
          color: on
              ? skin.accentAt(0.92)
              : skin.background.withValues(alpha: 0.45),
          border: Border.all(color: on ? skin.accent : skin.borderStrong),
        ),
        child: Text(
          label,
          maxLines: 1,
          style: TextStyle(
            fontSize: kBrowserChipFont,
            letterSpacing: trackingFor(context, 0.3),
            fontWeight: FontWeight.w800,
            color: on ? skin.onAccent : skin.textPrimary,
          ),
        ),
      ),
    );
  }

  bool get _showBrowserBar =>
      view.tracks.isNotEmpty &&
      _openPlaylist == null &&
      _openArtist == null &&
      view.playlists != null;

  Playlist? get _openListForAdd {
    final opened = _openPlaylist;
    if (opened != null && view.onAddSongsTo != null) return opened;
    return null;
  }

  bool get _plusAddsSongs => _openListForAdd != null || view.onAddSongs != null;

  VoidCallback? get _plusAction {
    final target = _openListForAdd;
    if (target != null) return () => view.onAddSongsTo!(target);
    if (view.onAddSongs != null) return view.onAddSongs;
    return view.onCreatePlaylist == null ? null : _newPlaylistDialog;
  }

  Widget _head(Skin skin) => _headStrip(
    skin,
    Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _header(
          skin,
          onNewPlaylist: _plusAction,
          newPlaylistIcon: _plusAddsSongs
              ? Icons.playlist_add_rounded
              : Icons.add_rounded,
          // Searching nothing is a dead end; the empty state carries the
          // action instead.
          // Search finds playlists too, so an empty track list is not an empty
          // library — that guard hid the door on a phone holding twenty lists
          // and no songs.
          onSearch: (!_hasSearchableContent) ? null : _openSearch,
          onFindMusic: view.onFindMusic,
        ),

        if (_showBrowserBar)
          LibraryBrowserBar(
            skin: skin,
            current: _view,

            onSelect: (v) {
              if (v == _view) {
                setState(() {
                  if (v == LibraryView.playlists) {
                    _pickedView = _pickedView == v ? null : v;
                    _kindChoicesOpen = _pickedView == LibraryView.playlists;
                    _playlistFilter = null;
                  } else {
                    _pickedView = _pickedView == v ? null : v;
                  }
                });
                return;
              }
              setState(() {
                _kindChoicesOpen = false;
                _pickedView = v;

                _playlistFilter = null;
              });
              _selectView(v);
            },
            playlistCount: view.playlists?.length ?? 0,
            artistCount: _artistCount,
            songCount: view.tracks.length,
            besidePlaylists: !_kindChoicesOpen
                ? const []
                : [
                    _kindChip(
                      skin,
                      l10nOf(context).librarySeeded,
                      _PlaylistKind.seeded,
                    ),
                    const SizedBox(width: 4),
                    _kindChip(
                      skin,
                      l10nOf(context).libraryCustom,
                      _PlaylistKind.custom,
                    ),
                  ],
            pickedView: _pickedView,
            filterLabel: _playlistFilter?.name,

            onClearFilter: () => setState(() {
              _playlistFilter = null;
              _kindChoicesOpen = false;
              _pickedView = null;
            }),
          ),
      ],
    ),
  );

  Widget _headStrip(Skin skin, Widget head, {bool scrim = true}) {
    final art = view.headerArt;
    if (art == null) return head;
    final artLayer = Positioned(
      left: 0,
      right: 0,
      top: 0,
      bottom: 0,

      child: IgnorePointer(child: art),
    );

    final stack = Stack(
      clipBehavior: Clip.hardEdge,
      children: [
        artLayer,
        if (scrim)
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    skin.background.withValues(alpha: 0.42),
                    skin.background.withValues(alpha: 0.80),
                  ],
                ),
                border: Border(
                  bottom: BorderSide(color: skin.accentAt(0.45), width: 2),
                ),
              ),
            ),
          ),
        head,
      ],
    );
    return stack;
  }

  Widget _header(
    Skin skin, {
    String? title,
    String? countLabel,

    VoidCallback? onNewPlaylist,

    IconData newPlaylistIcon = Icons.add_rounded,

    /// Shown beside the "+" — the library's search had no door of its own.
    VoidCallback? onSearch,

    /// Opens the downloader.
    VoidCallback? onFindMusic,
  }) {
    final presentation = PresentationScope.of(context, fallback: skin);
    final heading = title ?? l10nOf(context).libraryTitle;
    final isAppHeader =
        presentation.kit.chrome.libraryHeader == HeaderForm.appHeader;

    // A banner is now a 14% wash of the accent on the page (P0-5 demoted it from
    // a solid slab), so its keys are ink either way: `skin.background` was
    // white-on-cream once the banner stopped being a fill — crimson shipped a "+"
    // nobody could see, and Minimal shipped two.
    final actionColour = skin.accentInk;

    // A header key used to be a bare glyph: the right target size, no name. A
    // screen reader got "button" beside "LIBRARY" and nothing to choose
    // between, on the three keys that are the only way in to search, download
    // and a new playlist.
    Widget? action(
      IconData icon,
      Color color,
      VoidCallback? tap,
      String semantic,
    ) => tap == null
        ? null
        : Semantics(
            button: true,
            label: semantic,
            excludeSemantics: true,
            onTap: tap,
            child: GestureDetector(
              onTap: () {
                unawaited(HapticFeedback.selectionClick());
                tap();
              },
              child: SizedBox(
                // 48dp: a header key is a key, not a glyph in a corner.
                width: Space.tap,
                height: Space.tap,
                child: Center(child: Icon(icon, size: 26, color: color)),
              ),
            ),
          );

    final findButton = action(
      Icons.download_rounded,
      actionColour,
      onFindMusic,
      l10nOf(context).libraryFindMusic,
    );
    final searchButton = action(
      Icons.search_rounded,
      actionColour,
      onSearch,
      l10nOf(context).librarySearch,
    );
    final plusButton = action(
      newPlaylistIcon,
      actionColour,
      onNewPlaylist,
      l10nOf(context).libraryNewPlaylist,
    );
    final buttons = <Widget>[
      if (findButton != null) findButton,
      if (searchButton != null) searchButton,
      if (plusButton != null) plusButton,
    ];
    final trailing = buttons.isEmpty
        ? null
        : Row(mainAxisSize: MainAxisSize.min, children: buttons);

    if (isAppHeader) {
      return AppScreenHeader(
        skin: skin,
        title: heading,
        mark: view.headerMark,
        trailing: trailing,
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 20, 8),
      child: Row(
        children: [
          if (view.headerMark != null)
            SidebarMarkButton(
              mark: view.headerMark!,
              size: AppScreenHeader.markSize,
            ),
          Expanded(
            child: SectionBand(skin: skin, label: heading, trailing: trailing),
          ),
        ],
      ),
    );
  }

  Widget _searchField(Skin skin) {
    final slant = skin.skewDegrees * (3.14159265 / 180);
    final square = slant.abs() < 0.001;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Transform(
        transform: Matrix4.skewX(-slant * 0.5),
        alignment: Alignment.centerLeft,
        child: Container(
          decoration: BoxDecoration(
            color: skin.accent,
            borderRadius: square ? BorderRadius.circular(12) : null,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Transform(
            transform: Matrix4.skewX(slant * 0.5),
            alignment: Alignment.centerLeft,
            child: TextField(
              controller: _searchController,
              focusNode: _searchFocus,
              // The field is an accent surface, so everything on it is
              // `onAccent`: the ink and the fill are a pair, and textPrimary on
              // a pale accent (Minimal, Bloom) was the unreadable half of it.
              style: TextStyle(
                fontSize: LayoutSpec.fontBase,
                fontWeight: FontWeight.w700,
                color: skin.onAccent,
              ),
              cursorColor: skin.onAccent,
              onChanged: (v) {
                _filter = v;
                _applyFilter();
              },
              decoration: InputDecoration(
                hintText: l10nOf(context).librarySearchHint,
                hintStyle: TextStyle(
                  fontSize: LayoutSpec.fontBase,
                  color: skin.onAccent.withValues(alpha: 0.72),
                ),
                border: InputBorder.none,
                isDense: true,
                prefixIcon: Icon(
                  Icons.search_rounded,
                  color: skin.onAccent,
                  size: 26,
                ),
                prefixIconConstraints: const BoxConstraints(
                  minWidth: 36,
                  minHeight: 36,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Playlists whose name carries every word of the query.
  ///
  /// The search key is offered as soon as either half of the library has
  /// content, so a playlist has to be findable too — otherwise the one user
  /// who has lists and no audio is sent into a list of nothing.
  List<Playlist> _playlistHits() {
    final all = view.playlists?.all ?? const <Playlist>[];
    final terms = Track.searchTerms(_filter);
    if (terms.isEmpty) {
      // Nothing typed yet: a playlists-only library still gets its lists,
      // which is what the key was opened for.
      return view.tracks.isEmpty ? all.take(8).toList() : const <Playlist>[];
    }
    final out = <Playlist>[];
    for (final p in all) {
      final name = foldForLibrarySearch(p.name);
      if (terms.every(name.contains)) out.add(p);
      if (out.length == 8) break;
    }
    return out;
  }

  Widget _searchBody(Skin skin) {
    final hits = _playlistHits();
    final rows = _visible;

    if (hits.isEmpty) {
      if (view.tracks.isNotEmpty) return _list(skin);
      return _noMatches(skin);
    }

    // Lead-in rows break the fixed row extent, so the extent is spent only
    // where there is no lead: search results are the exception, not the list.
    final band = hits.length;
    return Focus(
      autofocus: true,
      child: ListView.builder(
        controller: _listController,
        padding: EdgeInsets.only(bottom: _clearance),
        itemCount: 1 + band + rows.length,
        itemBuilder: (context, i) {
          if (i == 0) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: SectionBand(
                skin: skin,
                label: l10nOf(context).libraryPlaylists,
              ),
            );
          }
          if (i <= band) {
            final p = hits[i - 1];
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: PlaylistRow(
                skin: skin,
                playlist: p,
                cover: _coverOfFirst(p),
                pinned: view.pinnedPlaylistIds.contains(p.id),
                onOpen: () {
                  _closeSearch();
                  _openList(p);
                },
              ),
            );
          }
          return _rowAt(i - 1 - band, rows, skin);
        },
      ),
    );
  }

  Widget _noMatches(Skin skin) => Center(
        child: Padding(
          padding: const EdgeInsets.all(Space.xl),
          child: Text(
            l10nOf(context).libraryNoMatches,
            textAlign: TextAlign.center,
            style: Type.bodyBase(context, color: skin.textSecondary),
          ),
        ),
      );

  Widget _body(Skin skin) {
    if (_searchOnly) return _searchBody(skin);
    // With no tracks and no playlists there is nothing to browse: the one
    // screen worth drawing is the empty state, which carries the folder button.
    // A playlist the user built outlives the library, so it still browses.
    if (view.tracks.isEmpty && (view.playlists?.length ?? 0) == 0) {
      return _list(skin);
    }
    if (_openPlaylist != null || _openArtist != null) {
      return _filteredList(skin);
    }
    switch (_view) {
      case LibraryView.playlists:
        return _playlistsView(skin);
      case LibraryView.artists:
        return _artistsView(skin);
      case LibraryView.songs:
        return _list(skin);
    }
  }

  Widget _filteredList(Skin skin) {
    final name = _openPlaylist?.name ?? _openArtist ?? '';
    final tracks = _tracksForOpen();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GestureDetector(
          onTap: _closeOpenList,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: Row(
              children: [
                Icon(Icons.arrow_back_rounded, color: skin.accentInk, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: LayoutSpec.fontLabel,
                      fontWeight: FontWeight.w800,
                      color: skin.accentInk,
                    ),
                  ),
                ),
                Text(
                  '${tracks.length}',
                  style: TextStyle(
                    fontSize: LayoutSpec.fontLabel,
                    color: skin.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: tracks.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      _openPlaylist != null
                          ? l10nOf(context).libraryEmptyPlaylist
                          : l10nOf(context).libraryEmptyArtist,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: LayoutSpec.fontBase,
                        color: skin.textSecondary,
                        height: 1.35,
                      ),
                    ),
                  ),
                )
              : _list(skin, tracks, _openPlaylist),
        ),
      ],
    );
  }

  List<Track> _tracksForOpen() {
    final pl = _openPlaylist;
    if (pl != null) {
      // The index is already held by this State: rebuilding it per build was
      // an O(tracks) map allocation every time the open list repainted.
      final byId = _tracksById;
      return [
        for (final id in pl.trackIds)
          if (byId[id] != null) byId[id]!,
      ];
    }
    final artist = _openArtist;
    if (artist == null) return const [];
    // [_byArtist] is already grouped by the trimmed artist name and keeps
    // library order, so an open artist page asks its map instead of scanning
    // every track again on each build while the list scrolls.
    return _byArtist[artist] ?? const [];
  }

  Widget _playlistsView(Skin skin) {
    final all =
        view.visiblePlaylists ?? view.playlists?.all ?? const <Playlist>[];
    var derived = [
      for (final p in all)
        if (isDerivedPlaylistId(p.id)) p,
    ];
    var seeded = [
      for (final p in all)
        if (!isDerivedPlaylistId(p.id) && isSeededPlaylistId(p.id)) p,
    ];
    var custom = [
      for (final p in all)
        if (!isDerivedPlaylistId(p.id) && !isSeededPlaylistId(p.id)) p,
    ];

    List<Playlist> arrange(List<Playlist> input) {
      final pinned = view.pinnedPlaylistIds.toSet();
      final all = view.playlists?.all ?? const <Playlist>[];
      final fileOrder = {for (var i = 0; i < all.length; i++) all[i].id: i};
      int byFileOrder(Playlist a, Playlist b) {
        final ia = fileOrder[a.id];
        final ib = fileOrder[b.id];

        if (ia == null && ib == null) {
          return compareFolded(a.name, b.name);
        }
        if (ia == null) return 1;
        if (ib == null) return -1;
        return ib.compareTo(ia);
      }

      int bySort(Playlist a, Playlist b) {
        switch (view.playlistSort) {
          case 'alpha':
            return compareFolded(a.name, b.name);
          case 'updated':
            if (a.updatedAt == 0 && b.updatedAt == 0) return byFileOrder(a, b);
            if (a.updatedAt == 0) return 1;
            if (b.updatedAt == 0) return -1;
            return b.updatedAt.compareTo(a.updatedAt);
          default:
            if (a.createdAt == 0 && b.createdAt == 0) return byFileOrder(a, b);
            if (a.createdAt == 0) return 1;
            if (b.createdAt == 0) return -1;
            return b.createdAt.compareTo(a.createdAt);
        }
      }

      final isPinned = [
        for (final p in input)
          if (pinned.contains(p.id)) p,
      ]..sort(bySort);
      final rest = [
        for (final p in input)
          if (!pinned.contains(p.id)) p,
      ]..sort(bySort);
      return [...isPinned, ...rest];
    }

    final liked = likedAsPlaylist(
      orderedIds: view.likedOrder,
      name: l10nOf(context).libraryLikedSongs,
    );

    final lists = arrange(switch (_playlistFilter) {
      _PlaylistKind.seeded => seeded,
      _PlaylistKind.custom => custom,
      null => [...seeded, ...custom],
    });

    return ListView(
      padding: EdgeInsets.only(bottom: _clearance),
      children: [
        if (view.headerScrollsAway) _head(skin),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Row(
            // Two ends: the chips take what they need, the toggle keeps the
            // right edge. spaceBetween does that without a `Spacer`, which
            // would have split the width with the Flexible and wrapped the
            // chips at 100% as well.
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Three chips and a toggle on one line is right at 100% and 127
              // pixels too wide at 200%. Wrapping keeps every sort reachable at
              // any scale, and Flexible lets them wrap instead of overflowing.
              Flexible(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _sortSegment(
                      skin,
                      l10nOf(context).libraryRecents,
                      'recents',
                    ),
                    _sortSegment(
                      skin,
                      l10nOf(context).libraryUpdated,
                      'updated',
                    ),
                    _sortSegment(skin, 'A–Z', 'alpha'),
                  ],
                ),
              ),
              const SizedBox(width: 8),

              // A 24 dp glyph with no name: the only way to change how
              // playlists are drawn was the smallest thing in the header, and
              // it announced nothing at all. The a11y probe missed it because
              // its fixture passed a null callback, so the control it drew was
              // dead and had no semantics to complain about.
              Semantics(
                button: true,
                toggled: _playlistsAreGrid,
                label: l10nOf(context).libraryPlaylistsGrid,
                excludeSemantics: true,
                enabled: view.onPlaylistGrid != null,
                onTap: view.onPlaylistGrid == null ? null : () => _toggleGrid(),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: view.onPlaylistGrid == null ? null : _toggleGrid,
                  child: SizedBox(
                    width: Space.tap,
                    height: Space.tap,
                    child: Icon(
                      _playlistsAreGrid
                          ? Icons.view_list_rounded
                          : Icons.grid_view_rounded,
                      color: view.onPlaylistGrid == null
                          ? skin.secondary(0.4)
                          : skin.accentInk,
                      size: 24,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (!_playlistsAreGrid)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: PlaylistRow(
              skin: skin,
              playlist: liked,
              cover: _coverOfFirst(liked),

              pinned: view.pinnedPlaylistIds.contains(kLikedPlaylistId),
              onOpen: () => _openList(liked),
              onLongPress: () => _playlistActions(liked),
              onPlay: view.onPlayPlaylist == null
                  ? null
                  : () => view.onPlayPlaylist!(liked),
            ),
          ),
        if (!_playlistsAreGrid && _playlistFilter != _PlaylistKind.custom)
          for (final p in derived)
            if (p.id != kRediscoverId &&
                (p.id == kDownloadedId || (p.id != kDynamicId && !p.isEmpty)))
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: PlaylistRow(
                  skin: skin,
                  playlist: p,
                  cover: _coverOfFirst(p),
                  pinned: view.pinnedPlaylistIds.contains(p.id),
                  onOpen: () => _openList(p),

                  onLongPress: () => _playlistActions(p),
                  onPlay: view.onPlayPlaylist == null
                      ? null
                      : () => view.onPlayPlaylist!(p),
                ),
              ),

        if (lists.isEmpty && !derived.any((p) => p.id != kRediscoverId))
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
            child: Text(
              l10nOf(context).libraryNoPlaylists,
              style: TextStyle(
                fontSize: LayoutSpec.fontBase,
                color: skin.textSecondary,
              ),
            ),
          )
        else if (_playlistsAreGrid)
          LayoutBuilder(
            builder: (context, constraints) {
              const gap = 12.0;

              final cell = (constraints.maxWidth - 40 - gap * 2) / 3;
              final cells = <Widget>[
                _playlistCell(skin, liked),
                if (_playlistFilter != _PlaylistKind.custom)
                  for (final p in derived)
                    if (p.id != kRediscoverId &&
                        (p.id == kDownloadedId ||
                            (p.id != kDynamicId && !p.isEmpty)))
                      _playlistCell(skin, p),
                for (final p in lists) _playlistCell(skin, p),
              ];
              return Wrap(
                spacing: gap,
                runSpacing: 14,
                children: [
                  for (final entry in cells.asMap().entries)
                    StaggerIn(
                      index: entry.key,
                      style: StaggerStyle.shelf,
                      child: SizedBox(width: cell, child: entry.value),
                    ),
                ],
              );
            },
          )
        else
          for (final entry in lists.asMap().entries)
            StaggerIn(
              index: entry.key,
              style: StaggerStyle.shelf,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: PlaylistRow(
                  skin: skin,
                  playlist: entry.value,

                  cover: _coverOfFirst(entry.value),
                  pinned: view.pinnedPlaylistIds.contains(entry.value.id),

                  onOpen: () => _openList(entry.value),
                  onPlay: (view.onPlayPlaylist == null || entry.value.isEmpty)
                      ? null
                      : () => view.onPlayPlaylist!(entry.value),
                  onLongPress: () => _playlistActions(entry.value),
                ),
              ),
            ),
      ],
    );
  }

  Widget _artistsView(Skin skin) {
    final grouped = _byArtist;

    final names = _sortedArtists;

    if (names.isEmpty) {
      return Center(
        child: Text(
          l10nOf(context).libraryNoArtists,
          style: TextStyle(
            fontSize: LayoutSpec.fontBase,
            color: skin.textSecondary,
          ),
        ),
      );
    }

    final withHeader = view.headerScrollsAway;
    final letters = _letterSections(names);

    final list = ListView.builder(
      controller: _artistScroll,
      padding: EdgeInsets.only(
        bottom: _clearance,
        right: letters.length > 1 ? 18 : 0,
      ),
      itemCount: names.length + (withHeader ? 1 : 0),
      itemBuilder: (context, i) {
        if (withHeader && i == 0) return _head(skin);
        final name = names[i - (withHeader ? 1 : 0)];
        final tracks = grouped[name]!;
        return StaggerIn(
          index: i,
          style: StaggerStyle.shelf,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: ArtistRow(
              skin: skin,
              artist: name,
              count: tracks.length,
              cover: _coverOf(tracks.first),
              onOpen: () => setState(() {
                _openArtist = name;
                _cursor = null;
                _picked.clear();
              }),
            ),
          ),
        );
      },
    );

    if (letters.length < 2) return list;
    return Stack(
      children: [
        list,
        Positioned(
          top: 4,
          bottom: 4,
          right: 0,
          child: _LetterRail(
            skin: skin,
            letters: letters,
            onPick: (l) => _jumpToArtist(l, names, withHeader),
          ),
        ),
      ],
    );
  }

  /// The letter an artist files under, read the way the list is sorted.
  ///
  /// The rail has to speak `compareFolded`'s language. Names sort folded —
  /// "Ástor Piazzolla" sits between ABBA and Blur — but the letter was read
  /// raw, so one accented artist grew a '#' between A and B that the rail
  /// offered as its own section and jumped to a single row. Anything that is
  /// still not Latin goes to one section rather than twenty-six dead keys.
  static String _letterOf(String name) {
    final folded = foldForLibrarySearch(name.trim());
    if (folded.isEmpty) return '#';
    final ch = String.fromCharCode(folded.runes.first).toUpperCase();
    return RegExp(r'^[A-Z]$').hasMatch(ch) ? ch : '#';
  }

  List<String> _letterSections(List<String> names) {
    final out = <String>[];
    for (final n in names) {
      final l = _letterOf(n);
      if (out.isEmpty || out.last != l) out.add(l);
    }
    return out;
  }

  /// Rows here are uniform, so the row's offset is `index / count` of the whole
  /// scrollable height. No estimate tables, no keys on unbuilt rows.
  void _jumpToArtist(String letter, List<String> names, bool withHeader) {
    if (!_artistScroll.hasClients) return;
    final rows = names.length + (withHeader ? 1 : 0);
    if (rows == 0) return;
    final idx = names.indexWhere((n) => _letterOf(n) == letter);
    if (idx < 0) return;
    final pos = _artistScroll.position;
    final total = pos.maxScrollExtent + pos.viewportDimension;
    final target = ((idx + (withHeader ? 1 : 0)) / rows) * total;
    _artistScroll.jumpTo(target.clamp(0.0, pos.maxScrollExtent));
  }

  ImageProvider? _coverOfFirst(Playlist p) {
    if (p.isEmpty) return null;
    final t = _tracksById[p.trackIds.first];
    return t == null ? null : _coverOf(t);
  }

  ImageProvider? _coverOf(Track t, {int decodeWidth = 120}) {
    final path = view.coverPathFor(t);
    if (path == null || path.isEmpty) return null;
    final base = coverProviderFor(path);
    if (base == null) return null;
    return ResizeImage.resizeIfNeeded(decodeWidth, null, base);
  }

  Future<void> _newPlaylistDialog() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: PresentationScope.uiSkin(
          context,
          view.skin,
        ).background,
        title: Text(
          l10nOf(context).libraryNewPlaylist,
          style: TextStyle(color: view.skin.textPrimary),
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: TextStyle(color: view.skin.textPrimary),
          decoration: InputDecoration(
            hintText: l10nOf(context).libraryPlaylistName,
          ),
          onSubmitted: (v) => Navigator.of(ctx).pop(v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(l10nOf(context).libraryCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text),
            child: Text(l10nOf(context).libraryCreate),
          ),
        ],
      ),
    );
    controller.dispose();
    final trimmed = (name ?? '').trim();
    if (trimmed.isEmpty) return;
    view.onCreatePlaylist?.call(trimmed);
  }

  Future<void> _playlistActions(Playlist p) async {
    final seeded = isSeededPlaylistId(p.id);
    final owned = !isDerivedPlaylistId(p.id) && !seeded;
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: PresentationScope.uiSkin(context, view.skin).background,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (view.onTogglePin != null)
              ListTile(
                leading: Icon(
                  view.pinnedPlaylistIds.contains(p.id)
                      ? Icons.push_pin_rounded
                      : Icons.push_pin_outlined,
                  color: view.skin.accentInk,
                ),
                title: Text(
                  view.pinnedPlaylistIds.contains(p.id)
                      ? l10nOf(ctx).libraryUnpinPrompt(p.name)
                      : l10nOf(ctx).libraryPinPrompt(p.name),
                  style: TextStyle(color: view.skin.textPrimary),
                ),
                onTap: () => Navigator.of(ctx).pop('pin'),
              ),
            if (owned)
              ListTile(
                title: Text(
                  l10nOf(ctx).libraryRenamePrompt(p.name),
                  style: TextStyle(color: view.skin.textPrimary),
                ),
                onTap: () => Navigator.of(ctx).pop('rename'),
              ),
            if (owned)
              ListTile(
                title: Text(
                  l10nOf(ctx).libraryDeletePrompt(p.name),
                  style: TextStyle(color: view.skin.accentInk),
                ),
                onTap: () => Navigator.of(ctx).pop('delete'),
              ),
            if (seeded || isDerivedPlaylistId(p.id))
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Text(
                  isDerivedPlaylistId(p.id)
                      ? l10nOf(context).librarySeededNote
                      : l10nOf(context).libraryDerivedNote,
                  style: TextStyle(
                    fontSize: LayoutSpec.fontLabel,
                    color: view.skin.textSecondary,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    if (action == 'pin') {
      view.onTogglePin?.call(p.id);
    }
    if (action == 'delete') {
      view.onDeletePlaylist?.call(p);
    }
  }

  Widget _list(Skin skin, [List<Track>? source, Playlist? inPlaylist]) {
    final rows = source ?? _visible;
    if (view.tracks.isEmpty) {
      final l10n = l10nOf(context);
      // Empty and unreadable are different states with different exits. An
      // unreadable folder used to draw "No music yet — choose a folder", which
      // is advice for a situation the user is not in (F-20).
      final broken = view.accessDenied || view.missingCount > 0;
      final root = view.libraryRoot;
      return Center(
        child: SingleChildScrollView(
          key: Key(broken ? 'library-unreadable' : 'library-empty'),
          // The bottom air is the same clearance every other scroll view
          // reserves: at 320dp the empty state's last control (and the folder
          // path under it) was painting behind the mini player.
          padding: EdgeInsets.fromLTRB(
            Space.xl,
            Space.xl,
            Space.xl,
            _clearance,
          ),
          // The empty library used to name a path and stop there. An empty
          // state that cannot be acted on is a dead end, so the one control
          // that fixes it sits under the sentence.
          //
          // IntrinsicWidth + stretch is what makes the two controls one block:
          // they were 172 and 192 wide, two different widths stacked on the
          // same centre line, which reads as a mistake rather than a hierarchy.
          child: IntrinsicWidth(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(
                  broken
                      ? (view.accessDenied
                            ? Icons.folder_off_rounded
                            : Icons.folder_delete_rounded)
                      : Icons.library_music_outlined,
                  size: 64,
                  color: broken ? skin.accentInk : skin.textSecondary,
                ),
                const SizedBox(height: 24),
                Text(
                  broken
                      ? (view.accessDenied
                            ? l10n.libraryUnreadableTitle
                            : l10n.libraryMissingTitle)
                      : l10n.libraryEmptyTitle,
                  style: Type.display(context, color: skin.textPrimary),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  broken
                      ? (view.accessDenied
                            ? l10n.libraryUnreadableBody
                            : l10n.libraryMissingBody)
                      : l10n.libraryEmptyBody,
                  style: Type.bodyBase(context, color: skin.textSecondary),
                  textAlign: TextAlign.center,
                ),
                if (view.onChooseFolder != null) ...[
                  const SizedBox(height: 24),
                  Semantics(
                    button: true,
                    label: l10n.libraryChooseFolder,
                    child: GestureDetector(
                      onTap: view.onChooseFolder,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: Space.xl,
                          vertical: Space.lg,
                        ),
                        constraints: const BoxConstraints(minHeight: Space.tap),
                        color: skin.accent,
                        child: Text(
                          l10n.libraryChooseFolder,
                          // The two controls are stretched to one width, so the
                          // label has to say centre or it hangs off the left.
                          textAlign: TextAlign.center,
                          style: Type.caps(context, color: skin.onAccent),
                        ),
                      ),
                    ),
                  ),
                ],
                if (view.onFindMusic != null) ...[
                  const SizedBox(height: 8),
                  Semantics(
                    button: true,
                    label: l10n.libraryFindMusic,
                    child: GestureDetector(
                      onTap: view.onFindMusic,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: Space.xl,
                          vertical: Space.md,
                        ),
                        // 12 of padding over a 20 dp cap is 44, under the 48 dp
                        // floor: the outlined exit was the one control on the
                        // empty state a thumb could miss.
                        constraints: const BoxConstraints(minHeight: Space.tap),
                        decoration: BoxDecoration(
                          border: Border.all(color: skin.accent, width: 1.5),
                        ),
                        child: Text(
                          l10n.libraryFindMusic,
                          textAlign: TextAlign.center,
                          style: Type.caps(context, color: skin.accentInk),
                        ),
                      ),
                    ),
                  ),
                ],
                if (root != null && root.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  Text(
                    '${l10n.settingsMusicFolder}\n$root',
                    style: TextStyle(
                      fontSize: LayoutSpec.fontLabel,
                      color: skin.textSecondary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }

    if (_visible.isEmpty) {
      return Center(
        child: Text(
          l10nOf(context).libraryNothingMatches(_filter),
          style: TextStyle(
            fontSize: LayoutSpec.fontBase,
            color: skin.textSecondary,
          ),
        ),
      );
    }

    final body = CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
            _moveCursor(1),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
            _moveCursor(-1),
        const SingleActivator(LogicalKeyboardKey.enter): _playCursor,
        const SingleActivator(LogicalKeyboardKey.numpadEnter): _playCursor,
      },
      child: Focus(
        autofocus: true,

        child: (view.grid || view.headerScrollsAway)
            ? CustomScrollView(
                controller: _listController,
                slivers: [
                  if (view.headerScrollsAway)
                    SliverToBoxAdapter(child: _head(skin)),
                  if (view.grid)
                    SliverPadding(
                      padding: EdgeInsets.only(bottom: _clearance),
                      sliver: SliverGrid.builder(
                        itemCount: rows.length,
                        gridDelegate:
                            const SliverGridDelegateWithMaxCrossAxisExtent(
                              maxCrossAxisExtent: 150,
                              childAspectRatio: 0.78,
                              mainAxisSpacing: 10,
                              crossAxisSpacing: 10,
                            ),
                        itemBuilder: (context, i) => RepaintBoundary(
                          // A scrolling grid repaints only the tiles that moved.
                          child: _gridCard(context, i, rows, skin, inPlaylist),
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: EdgeInsets.only(bottom: _clearance),
                      sliver: SliverList.builder(
                        itemCount: rows.length,
                        itemBuilder: (context, i) => _rowAt(i, rows, skin),
                      ),
                    ),
                ],
              )
            : ListView.builder(
                controller: _listController,
                padding: EdgeInsets.only(bottom: _clearance),
                itemCount: rows.length,

                itemExtent: kLibraryRowHeight,
                itemBuilder: (context, i) => _rowAt(
                  i,
                  rows,
                  skin,
                  inPlaylist: inPlaylist,
                  source: source,
                ),
              ),
      ),
    );

    if (!_selecting) return body;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _selectionBar(skin),
        Expanded(child: body),
      ],
    );
  }

  /// The bar that replaces nothing and covers nothing: it sits above the rows
  /// it acts on, so the one you just picked is still visible.
  Widget _selectionBar(Skin skin) {
    final l10n = l10nOf(context);
    final picked = _pickedTracks;
    final canQueue = view.onQueue != null && picked.isNotEmpty;
    final canLike = view.onLike != null && picked.isNotEmpty;
    final canPlaylist = _canAddPicks &&
        _pickTargets.isNotEmpty &&
        picked.isNotEmpty;

    Widget action(IconData icon, String label, VoidCallback? onTap) => Semantics(
          button: true,
          label: label,
          enabled: onTap != null,
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: SizedBox(
              width: Space.tap,
              height: Space.tap,
              child: Icon(
                icon,
                size: 22,
                color: onTap == null
                    ? skin.onAccent.withValues(alpha: 0.4)
                    : skin.onAccent,
              ),
            ),
          ),
        );

    return Container(
      color: skin.accent,
      padding: const EdgeInsets.only(left: 4, right: 4),
      child: Row(
        children: [
          action(Icons.close_rounded, l10n.libraryCancel, _clearPicks),
          Expanded(
            child: Text(
              l10n.librarySelected(picked.length),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Type.caps(context, color: skin.onAccent),
            ),
          ),
          if (canQueue)
            action(Icons.playlist_add_rounded, l10n.libraryQueue, () {
              final queue = view.onQueue!;
              for (final t in picked) {
                queue(t);
              }
              _clearPicks();
            }),
          if (canPlaylist)
            action(Icons.playlist_add_check_rounded, l10n.libraryAddToPlaylist,
                _pickPlaylistForPicked),
          if (canLike)
            action(Icons.favorite_border_rounded, l10n.libraryLike, () {
              final like = view.onLike!;
              for (final t in picked) {
                like(t);
              }
              _clearPicks();
            }),
        ],
      ),
    );
  }

  Future<void> _pickPlaylistForPicked() async {
    final add = view.onAddTracksToPlaylist;
    if (add == null) return;
    final tracks = _pickedTracks;
    if (tracks.isEmpty) return;

    final targets = _pickTargets;
    if (targets.isEmpty) return;

    final chosen = await showModalBottomSheet<Playlist>(
      context: context,
      backgroundColor: PresentationScope.uiSkin(context, view.skin).background,
      // Playlists are unbounded and a sheet that hugs its content is the wrong
      // shape for a list: eight of them ran off the top of the screen and the
      // rest were unreachable. A minimum-size column still hugs a short list;
      // `Flexible` gives the long one somewhere to scroll.
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding:
                  const EdgeInsets.fromLTRB(Space.lg, Space.md, Space.lg, 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  l10nOf(ctx).libraryAddToPlaylist,
                  style: Type.caps(ctx, color: view.skin.accentInk),
                ),
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final p in targets)
                    ListTile(
                      title: Text(
                        capsFor(ctx, p.name),
                        style: TextStyle(color: view.skin.textPrimary),
                      ),
                      onTap: () => Navigator.of(ctx).pop(p),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (chosen == null) return;
    add(chosen, tracks);
    _clearPicks();
  }

  Widget _rowAt(
    int i,
    List<Track> rows,
    Skin skin, {
    Playlist? inPlaylist,
    List<Track>? source,
  }) => StaggerIn(
    index: i,

    style: StaggerStyle.shelf,
    child: _TrackRow(
      track: rows[i],
      coverPath: view.coverPathFor(rows[i]),
      skin: skin,
      onManage: view.onManage,

      onCoverTap: view.onTogglePlay == null
          ? null
          : () {
              final t = rows[i];
              if (view.playingTrackId == t.id) {
                view.onTogglePlay!(t);
              } else {
                view.onPlay?.call(t);
              }
            },

      isPlaying: view.isPlaying,

      isLiked: view.likedIds.contains(rows[i].id),
      onQueue: view.onQueue == null ? null : (t) => view.onQueue!(t),
      onDragToQueue: view.onDragToQueue,

      dragLabel: rows[i].title,
      onLike: view.onLike == null
          ? null
          : (t) {
              if (inPlaylist != null) {
                view.onRemoveFromPlaylist?.call(inPlaylist, t);
              } else {
                view.onLike!(t);
              }
            },
      inPlaylist: inPlaylist != null,

      onSelect: _selecting
          ? () => _togglePick(rows[i])
          : () => setState(() => _cursor = i),
      selected: _selecting
          ? _picked.containsKey(rows[i].id)
          : (_cursor == i && source == null),
      // Only offer selection when the bar it opens will have something to do.
      onPick: _canBulk ? () => _startPicking(rows[i]) : null,
      picking: _selecting,
      index: i,

      ranked: view.rankedList,
    ),
  );

  Widget _gridCard(
    BuildContext context,
    int i,
    List<Track> rows,
    Skin skin,
    Playlist? inPlaylist,
  ) {
    final t = rows[i];
    final playing = view.playingTrackId == t.id;
    final pal = PresentationScope.of(context, fallback: skin).palette;

    Widget coverBox = Container(
      decoration: BoxDecoration(
        color: pal.surface,
        border: Border.all(
          color: playing ? pal.accent : pal.border,
          width: playing ? 2 : 1,
        ),
      ),
      child: view.coverPathFor(t) == null
          ? null
          : Image.file(
              File(view.coverPathFor(t)!),
              fit: BoxFit.cover,
              // Decoding a full-size cover per tile is what makes a grid
              // stutter while it is still moving. Tiles are small; ask small.
              cacheWidth: 320,
            ),
    );

    final drag = view.onDragToQueue;
    if (drag != null) {
      coverBox = LongPressDraggable<Track>(
        data: t,
        dragAnchorStrategy: pointerDragAnchorStrategy,
        feedback: _TrackRowState.dragFeedback(
          skin: skin,
          label: t.title,
          coverPath: view.coverPathFor(t),
          addLabel: l10nOf(context).libraryAddToQueue,
          size: 56,
        ),
        childWhenDragging: Opacity(opacity: 0.3, child: coverBox),
        child: coverBox,
      );
    }

    return GestureDetector(
      onTap: view.onPlay == null ? null : () => view.onPlay!(t),

      onLongPress: view.onManage == null ? null : () => view.onManage!(t),
      behavior: HitTestBehavior.opaque,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: coverBox),
          const SizedBox(height: 8),
          Text(
            t.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: LayoutSpec.fontLabel,
              fontWeight: FontWeight.w600,
              color: playing ? pal.accentInk : pal.textPrimary,
            ),
          ),
          Text(
            t.artist,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: LayoutSpec.fontLabel,
              color: pal.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _TrackRow extends StatefulWidget {
  const _TrackRow({
    required this.track,
    required this.coverPath,
    required this.skin,
    this.index = 0,
    this.ranked = false,
    this.onManage,
    this.onQueue,
    this.onDragToQueue,
    this.dragLabel = '',
    this.onLike,
    this.isLiked = false,
    this.isPlaying = false,
    this.onSelect,
    this.selected = false,
    this.onCoverTap,
    this.inPlaylist = false,
    this.onPick,
    this.picking = false,
  });

  final Track track;
  final String? coverPath;
  final Skin skin;

  final int index;

  final bool ranked;

  final void Function(Track)? onManage;

  final void Function(Track)? onQueue;

  final void Function(Track)? onDragToQueue;

  final String dragLabel;

  final void Function(Track)? onLike;

  final bool isLiked;

  final bool isPlaying;

  final VoidCallback? onSelect;

  final bool selected;

  final bool inPlaylist;

  final VoidCallback? onCoverTap;

  /// Long-press: start selecting this row. Selection is how six songs get into
  /// a queue without six trips through a per-row sheet.
  final VoidCallback? onPick;

  /// Selection is live: rows show a box instead of a rank, and a tap toggles.
  final bool picking;

  @override
  State<_TrackRow> createState() => _TrackRowState();
}

class _TrackRowState extends State<_TrackRow> {
  bool _hovered = false;

  double _dx = 0;

  @visibleForTesting
  double get horizontalOffset => _dx;

  _SwipeAction? get _pending {
    if (_dx >= kQueueThreshold) return _SwipeAction.queue;
    if (-_dx >= kLikeThreshold) return _SwipeAction.like;
    return null;
  }

  Track get track => widget.track;
  Skin get skin => widget.skin;
  String? get coverPath => widget.coverPath;
  void Function(Track)? get onManage => widget.onManage;
  bool get isLiked => widget.isLiked;
  bool get isPlaying => widget.isPlaying;
  bool get selected => widget.selected;
  VoidCallback? get onSelect => widget.onSelect;
  VoidCallback? get onCoverTap => widget.onCoverTap;
  void Function(Track)? get onQueue => widget.onQueue;
  void Function(Track)? get onDragToQueue => widget.onDragToQueue;
  String get dragLabel => widget.dragLabel;
  bool get inPlaylist => widget.inPlaylist;
  void Function(Track)? get onLike => widget.onLike;
  VoidCallback? get onPick => widget.onPick;
  bool get picking => widget.picking;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: _build(),
    );
  }

  Widget _build() {
    return Stack(
      fit: StackFit.passthrough,
      children: [
        if (_dx > 4)
          Positioned.fill(
            child: SwipePanel(
              side: SwipeSide.left,
              progress: _dx / kQueueThreshold,
              icon: Icons.playlist_add_rounded,
              label: l10nOf(context).libraryQueue,
              skin: skin,
            ),
          ),
        if (_dx < -4)
          Positioned.fill(
            child: SwipePanel(
              side: SwipeSide.right,
              progress: -_dx / kLikeThreshold,
              icon: inPlaylist
                  ? Icons.remove_circle_outline_rounded
                  : (isLiked
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded),
              label: inPlaylist
                  ? l10nOf(context).libraryRemove
                  : (isLiked
                        ? l10nOf(context).libraryUnlike
                        : l10nOf(context).libraryLike),
              skin: skin,
            ),
          ),
        Transform.translate(
          key: kLibraryRowSlideKey,
          offset: Offset(_dx, 0),
          child: GestureDetector(
            onTap: onSelect,

            onLongPress: onPick ?? (onManage == null ? null : () => onManage!(track)),

            behavior: HitTestBehavior.opaque,

            onHorizontalDragUpdate:
                (widget.onQueue == null && widget.onLike == null) || picking
                ? null
                : (d) {
                    final wasArmed = _pending != null;
                    setState(() {
                      _dx = (_dx + d.delta.dx).clamp(
                        -kSwipeTravelCap,
                        kSwipeTravelCap,
                      );
                    });
                    // Crossing either threshold arms the gesture; the tick says so
                    // without a label, and the row is still where the finger is.
                    if (!wasArmed && _pending != null) {
                      unawaited(HapticFeedback.selectionClick());
                    }
                  },
            onHorizontalDragCancel: () => setState(() => _dx = 0),
            onHorizontalDragEnd: (_) {
              final action = _pending;
              setState(() => _dx = 0);

              switch (action) {
                case _SwipeAction.queue:
                  unawaited(HapticFeedback.mediumImpact());
                  widget.onQueue?.call(track);
                case _SwipeAction.like:
                  unawaited(HapticFeedback.mediumImpact());
                  widget.onLike?.call(track);
                case null:
                  break;
              }
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
              child: Stack(
                fit: StackFit.passthrough,
                children: [
                  Column(
                    mainAxisSize: MainAxisSize.min,

                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        children: [
                          if (picking)
                            _PickBox(skin: skin, on: selected, width: 28)
                          else
                            BigNumeral(
                              skin: skin,
                              value: widget.index + 1,
                              dim: !widget.ranked,
                              width: 28,
                            ),
                          const SizedBox(width: 8),
                          _cover(),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  track.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: LayoutSpec.fontLabel,
                                    color: skin.textPrimary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  track.artist,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: LayoutSpec.fontLabel,
                                    color: skin.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (isLiked) ...[
                            const SizedBox(width: 8),
                            Icon(
                              Icons.favorite_rounded,
                              color: skin.accentInk,
                              size: 15,
                            ),
                          ],
                          const SizedBox(width: 12),
                          Text(
                            _fmt(track.duration),
                            style: TextStyle(
                              fontSize: LayoutSpec.fontLabel,
                              color: skin.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),

                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    width: 3,
                    child: AnimatedContainer(
                      duration: Motion.of(context, Motion.row),
                      curve: Curves.easeOut,
                      color: (selected || _hovered)
                          ? skin.accent
                          : Colors.transparent,
                    ),
                  ),

                  Positioned.fill(
                    child: IgnorePointer(
                      child: AnimatedContainer(
                        duration: Motion.of(context, Motion.row),
                        curve: Curves.easeOut,

                        color: (_hovered || selected)
                            ? skin.panel
                            : Colors.transparent,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _cover() {
    const size = 56.0;
    final button = CoverPlayButton(
      skin: skin,
      cover: coverProviderFor(coverPath, width: (size * 3).round()),
      size: size,

      fallbackIcon: Icons.music_note,
      fallbackIconColor: skin.accentDeep,

      fallbackIconSize: 26,
      isPlaying: widget.isPlaying == true,

      fadeKey: track.id,

      onTogglePlay: onCoverTap,
    );

    final drag = onDragToQueue;
    if (drag == null) return button;
    return LongPressDraggable<Track>(
      data: track,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: _dragFeedback(skin, size),
      childWhenDragging: Opacity(opacity: 0.3, child: button),
      child: button,
    );
  }

  static Widget dragFeedback({
    required Skin skin,
    required String label,
    required String? coverPath,
    required String addLabel,
    required double size,
  }) {
    final path = coverPath;
    return Material(
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: skin.panel,
          border: Border.all(color: skin.accent, width: 2),
          boxShadow: Elevation.e2(light: skin.isLight),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: size,
              height: size,
              child: (path != null && path.isNotEmpty)
                  ? Image(
                      image: ResizeImage(
                        FileImage(File(path)),
                        width: (size * 2).round(),
                      ),
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Icon(
                        Icons.music_note,
                        color: skin.accentDeep,
                        size: 26,
                      ),
                    )
                  : Icon(Icons.music_note, color: skin.accentDeep, size: 26),
            ),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 180),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: LayoutSpec.fontLabel,
                      fontWeight: FontWeight.w700,
                      color: skin.textPrimary,
                    ),
                  ),
                  Text(
                    addLabel,
                    style: TextStyle(
                      fontSize: LayoutSpec.fontLabel,
                      color: skin.accentInk,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dragFeedback(Skin skin, double size) => dragFeedback(
    skin: skin,
    label: dragLabel,
    coverPath: coverPath,
    addLabel: l10nOf(context).libraryAddToQueue,
    size: size,
  );

  static String _fmt(Duration d) => mmss(d);
}


/// The rank slot, wearing a check box while a selection is live. Same slot,
/// same width, so nothing on the row shifts when selection starts.
class _PickBox extends StatelessWidget {
  const _PickBox({required this.skin, required this.on, required this.width});

  final Skin skin;
  final bool on;
  final double width;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Align(
        alignment: Alignment.centerLeft,
        child: Container(
          width: 18,
          height: 18,
          decoration: BoxDecoration(
            color: on ? skin.accent : Colors.transparent,
            border: Border.all(
              color: on
                  ? skin.accent
                  : skin.accentInk.withValues(alpha: on ? 1 : 0.55),
              width: 1.5,
            ),
          ),
          child: on
              ? Icon(Icons.check_rounded, size: 13, color: skin.onAccent)
              : null,
        ),
      ),
    );
  }
}


/// A–Z on the artists list. Letters that exist, not twenty-six that mostly do
/// not; a drag up or down the rail runs through them the way a thumb expects.
class _LetterRail extends StatefulWidget {
  const _LetterRail({
    required this.skin,
    required this.letters,
    required this.onPick,
  });

  final Skin skin;
  final List<String> letters;
  final void Function(String letter) onPick;

  @override
  State<_LetterRail> createState() => _LetterRailState();
}

class _LetterRailState extends State<_LetterRail> {
  String? _active;

  /// The rail's vertical padding, subtracted before the letters are counted:
  /// the column starts six pixels in, so a raw fraction of the box height sent
  /// the top of the strip to the second letter and the bottom to nothing.
  static const double _inset = 6;

  void _pickAt(double dy, double height) {
    final n = widget.letters.length;
    final span = height - 2 * _inset;
    if (n == 0 || span <= 0) return;
    final i = (((dy - _inset) / span) * n).floor().clamp(0, n - 1);
    final letter = widget.letters[i];
    if (letter == _active) return;
    setState(() => _active = letter);
    widget.onPick(letter);
  }

  void _rest() {
    if (_active == null) return;
    setState(() => _active = null);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (d) => _pickAt(d.localPosition.dy, box.maxHeight),
        onTapUp: (_) => _rest(),
        onTapCancel: _rest,
        onVerticalDragStart: (d) => _pickAt(d.localPosition.dy, box.maxHeight),
        onVerticalDragUpdate: (d) => _pickAt(d.localPosition.dy, box.maxHeight),
        onVerticalDragEnd: (_) => _rest(),
        child: Container(
          width: 18,
          padding: const EdgeInsets.symmetric(vertical: _inset),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              // The strip is dragged, which a screen reader cannot do. Each
              // letter is also a button, so the same jump is one double-tap.
              for (final l in widget.letters)
                Semantics(
                  button: true,
                  label: l,
                  onTap: () => widget.onPick(l),
                  excludeSemantics: true,
                  child: Text(
                    l,
                    textAlign: TextAlign.center,
                    style: Type.capsFloor(
                      context,
                      color: l == _active
                          ? widget.skin.accent
                          : widget.skin.textSecondary,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
