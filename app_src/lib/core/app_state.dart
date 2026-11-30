library;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'dart:ui' show Color;

import '../art/art_focus.dart';
import '../art/art_bundle.dart';
import '../art/art_spec.dart';
import '../art/skin_art.dart';
import '../library/bonds.dart';
import '../library/exclusions.dart';
import '../library/playlists.dart';
import '../library/play_log.dart';
import '../library/tag_layer.dart';
import '../library/tag_overrides.dart';
import '../library/track.dart';
import '../library/weather_variants.dart';
import '../player/queue.dart';
import '../player/snapshot.dart';
import '../context/places.dart';
import '../library/dynamic_playlist.dart';
import '../library/dynamic_mix_resolver.dart';
import '../rules/context_change.dart';
import '../rules/context_rules.dart';
import '../player/queue_mode.dart';
import '../rules/rules_engine.dart';
import '../theme/layout.dart';
import '../theme/personalization.dart';
import '../theme/skin.dart';
import '../theme/theme_preset.dart';
import '../theme/skin_policy.dart';

import 'context_cluster.dart';

class AppState extends ChangeNotifier {
  AppState();

  final SkinPolicy _policy = const SkinPolicy();

  final RulesEngine _engine = const RulesEngine();
  final FeedbackMemory _memory = FeedbackMemory();

  RulesEngine get engine => _engine;

  FeedbackMemory get memory => _memory;

  void forgetLearned(String trackId, ContextBand band) {
    _memory.forget(trackId, band);
    notifyListeners();
  }

  int forgetAllLearned() {
    final n = _memory.learned.length;
    _memory.clear();
    notifyListeners();
    return n;
  }

  final ExclusionList _excluded = ExclusionList();

  final BookmarkList _bookmarks = BookmarkList();

  final FavoritesList _favorites = FavoritesList();

  PlaylistList _playlists = PlaylistList();

  List<Playlist> _derived = const [];
  List<Playlist> get derivedPlaylists => _derived;

  void setDerivedPlaylists(List<Playlist> lists) {
    _derived = List.unmodifiable(lists);
    notifyListeners();
  }

  List<Playlist> get allPlaylists => [..._derived, ..._playlists.all];

  void setPlaylists(PlaylistList lists) {
    _playlists = lists;
    notifyListeners();
  }

  static const int kDynamicMixLimit = 60;

  Playlist? dynamicMix() => _dynamicCache ??= _computeDynamicMix();

  Playlist? _computeDynamicMix() {
    final ctx = _playlistCtx;
    if (ctx == null || _library.isEmpty) return null;
    return _mixResolver.resolve((
      context: ctx,
      library: _library,
      playlists: allPlaylists,
      situationIds: _situationIds,
      bandListName: _currentSituation,
      rules: _contextRules,
      contextEnabled: _contextEnabled,
      honourClock: _clockOn,
      sleeping: _sleeping,
    ));
  }

  static const _mixResolver = DynamicMixResolver();

  List<Track> _contextMixTracks() {
    final mix = dynamicMix();
    if (mix == null) return const [];
    final byId = {for (final t in _library) t.id: t};
    return [
      for (final id in mix.trackIds)
        if (byId[id] != null) byId[id]!,
    ];
  }

  QueueSource get source => _source;

  QueueSource _source = QueueSource.automatic;

  String? get playingFrom => _playingFrom;
  String? _playingFrom;

  QueueMode _mode = QueueMode.dynamic;
  QueueMode get mode => _mode;

  void setMode(QueueMode value) {
    _modeChosen = true;
    if (_mode == value) return;
    _mode = value;
    final q = _queue;
    if (q != null) {
      var live = false;
      switch (value) {
        case QueueMode.fixed:
          final playing = currentTrack;
          if (playing != null) {
            q.replaceSource([playing], keepPlaying: true);
          }
        case QueueMode.dynamic:
          final resolved = _contextMixTracks();
          final keep = currentTrack;
          if (keep == null) break;
          if (resolved.isNotEmpty) {
            live = true;
            q.replaceSource(
              queueForPlayedTrack(
                track: keep,
                mode: QueueMode.dynamic,
                contextMix: resolved,
              ),
              keepPlaying: true,
            );
          } else {
            q.replaceSource([keep], keepPlaying: true);
          }
      }
      _source = live ? QueueSource.live : QueueSource.fixed;
    }
    notifyListeners();
  }

  void toggleMode() =>
      setMode(_mode == QueueMode.dynamic ? QueueMode.fixed : QueueMode.dynamic);

  bool _refillWhenQueueEnds = false;
  bool get refillWhenQueueEnds => _refillWhenQueueEnds;

  bool _contextEnabled = true;
  bool get contextEnabled => _contextEnabled;

  bool _clockOn = true;
  bool get clockOn => _clockOn;

  bool _learnFromSkips = false;
  bool _autoSkin = false;
  bool _weatherVariants = false;
  bool get learnFromSkips => _learnFromSkips;
  bool get autoSkin => _autoSkin;
  bool get weatherVariantsOn => _weatherVariants;

  void applyOptionalFeatures({
    required bool learn,
    required bool autoSkin,
    required bool variants,
  }) {
    final skinMoved = _autoSkin != autoSkin;
    _learnFromSkips = learn;
    _autoSkin = autoSkin;
    _weatherVariants = variants;
    if (skinMoved) notifyListeners();
  }

  void setClockEnabled(bool value) {
    if (_clockOn == value) return;
    _clockOn = value;
    _invalidateDynamic();
    notifyListeners();
  }

  List<Playlist> get visiblePlaylists => _contextEnabled
      ? allPlaylists
      : [
          for (final p in allPlaylists)
            if (!kContextDrivenListIds.contains(p.id)) p,
        ];

  void applyQueuePrefs({
    required bool defaultMode,
    required bool refill,
    bool contextEnabled = true,
  }) {
    _refillWhenQueueEnds = refill;

    if (_contextEnabled != contextEnabled) {
      _contextEnabled = contextEnabled;
      _invalidateDynamic();
    }
    if (!_modeChosen) {
      _mode = defaultMode ? QueueMode.dynamic : QueueMode.fixed;

      return;
    }
    notifyListeners();
  }

  bool _modeChosen = false;

  void restoreMode(QueueMode mode) {
    _mode = mode;
    _modeChosen = true;
  }

  Track? get variantSwappedFrom => _variantSwappedFrom;
  Track? _variantSwappedFrom;

  String? get _currentSituation => situationVariantTag(
    sky: _playlistCtx?.sky ?? Sky.unknown,
    whereabouts: _playlistCtx?.whereabouts ?? Whereabouts.unknown,
    sleeping: _sleeping,
    band: _playlistCtx?.band,
  );

  List<String> get _situationIds {
    final tag = _currentSituation;
    if (tag == null) return const [];
    return _playlists.byId('v_$tag')?.trackIds ?? const [];
  }

  Playlist? _dynamicCache;

  void _invalidateDynamic() {
    _dynamicCache = null;
    _refreshDynamicInDerived();
  }

  void _refreshDynamicInDerived() {
    if (_derived.isEmpty) return;
    final mix = dynamicMix();
    if (mix == null) return;
    _derived = List.unmodifiable([
      mix,
      ..._derived.where((p) => p.id != kDynamicId),
    ]);
  }

  bool switchToContextQueue() {
    final ctx = _playlistCtx;
    if (ctx == null) return false;

    final base = _engine.playlist(_library, ctx, excluded: _excluded.ids);
    if (base.isEmpty) return false;

    debugPrint(
      '[Sonarar][QUEUE] context switch admitted ${base.length} '
      'of ${_library.length} (excluded=${_excluded.ids.length})',
    );

    _probeQueue('contextSwitch', base.length);
    _queue = PlayQueue(source: base, shuffle: _queue?.isShuffled ?? false);

    _source = QueueSource.live;
    _ended = false;
    notifyListeners();
    return true;
  }

  bool playPlaylistRef(String ref) {
    final want = ref.trim().toLowerCase();
    for (final p in allPlaylists) {
      if (p.id == ref || p.name.toLowerCase() == want) return playPlaylist(p);
    }
    return false;
  }

  /// The raw library, the tag overrides and the retitled copy are one object now;
  /// the getters below keep every read in this class unchanged.
  final TagLayer _tagLayer = TagLayer();

  TagOverrides get tagOverrides => _tagLayer.overrides;

  List<Track> get rawLibrary => _tagLayer.raw;

  void setTagOverrides(TagOverrides overrides) {
    _tagLayer.replaceOverrides(overrides);
    notifyListeners();
  }

  void setTagOverride(String trackId, TagField field, String value) {
    _tagLayer.override(trackId, field, value);
    notifyListeners();
  }

  void clearTagOverride(String trackId, TagField field) {
    _tagLayer.clear(trackId, field);
    notifyListeners();
  }

  void clearAllTagOverrides() {
    _tagLayer.clearAll();
    notifyListeners();
  }

  BondState _bondState = BondState();
  BondState get bondState => _bondState;

  void setBondState(BondState state) {
    _bondState = state;
    notifyListeners();
  }

  void resetBonds({DateTime? at}) {
    _bondState.reset(at: at);
    notifyListeners();
  }

  bool setBondNote(String trackId, String text, {required int rank}) {
    final ok = _bondState.setNote(trackId, text, rank: rank);
    if (ok) notifyListeners();
    return ok;
  }

  /// The context domain — rules, places, manual mode, the last reading — is one
  /// object now; the getters below keep every read in this class unchanged.
  final ContextCluster _context = ContextCluster();

  ContextRules get _contextRules => _context.rules;

  ContextRules get contextRules => _context.rules;

  ContextRules get writtenRules => _context.writtenRules;

  PlaceBook get places => _context.places;

  ManualMode? get manualMode => _context.manualMode;

  PlaylistContext? get _playlistCtx => _context.playlistContext;

  PlayContext? get _lastContext => _context.lastContext;

  void setContextRules(ContextRules rules) {
    _context.setRules(rules);
    _rebuildRules();
    notifyListeners();
  }

  /// Replaces the known places, and the rules derived from them.
  ///
  /// Notifies like every other mutation here, so no screen has to remember to ask
  /// again.
  void setPlaces(PlaceBook book) {
    _context.setPlaces(book);
    _rebuildRules();
    notifyListeners();
  }

  void _rebuildRules() {
    _invalidateDynamic();

    _derivedFrom = null;
    final ctx = _context.playlistContext;
    if (ctx != null) {
      _applyPlaylistContext(ctx, rule: _context.rules.firstMatch(ctx));
    }
    notifyListeners();
  }

  ContextRule? get activeRule {
    final ctx = _playlistCtx;
    if (ctx == null) return null;
    return _contextRules.firstMatch(ctx);
  }

  int? get activeRulePlaylistSize {
    final ref = activeRule?.playlist;
    if (ref == null) return null;
    final want = ref.trim().toLowerCase();
    for (final p in allPlaylists) {
      if (p.id == ref || p.name.toLowerCase() == want) return p.length;
    }
    return null;
  }

  void enterMode(ManualMode mode) {
    if (!_context.enterMode(mode)) return;
    notifyListeners();
    updateContext(_context.lastContext!);
  }

  void exitMode() {
    if (!_context.exitMode()) return;
    _derivedFrom = null;
    notifyListeners();
    final base = _context.lastContext;
    if (base != null) updateContext(base);
  }

  bool playPlaylist(Playlist playlist) {
    final ids = playlist.trackIds.toSet();
    final tracks = _library.where((t) => ids.contains(t.id)).toList();
    if (tracks.isEmpty) {
      debugPrint(
        '[Sonarar][PLAYPRESS] "${playlist.name}" has ${ids.length} ids, '
        'NONE of them in the ${_library.length}-track library',
      );
      return false;
    }

    final byId = {for (final t in tracks) t.id: t};
    final ordered = [
      for (final id in playlist.trackIds)
        if (byId[id] != null) byId[id]!,
    ];
    if (ordered.isEmpty) return false;

    _probeQueue('playPlaylist', ordered.length);
    _queue = PlayQueue(source: ordered, shuffle: _queue?.isShuffled ?? false);

    _source = playlist.id == kDynamicId ? QueueSource.live : QueueSource.fixed;

    _playingFrom = playlist.id == kDynamicId ? null : playlist.name;
    _ended = false;
    notifyListeners();
    return true;
  }

  /// The whole library, shuffled.
  ///
  /// A phone with a few thousand songs and nothing played yet has exactly one
  /// honest action, and it is not "browse": start somewhere. Home offers it as a
  /// button once the library is too big for the small-library dump.
  bool shuffleAll() {
    final tracks = _library;
    if (tracks.isEmpty) return false;

    _probeQueue('shuffleAll', tracks.length);
    _queue = PlayQueue(source: tracks, shuffle: true);

    _source = QueueSource.fixed;
    _playingFrom = null;
    _ended = false;
    notifyListeners();
    return true;
  }

  bool playDynamic() {
    final mix = dynamicMix();
    if (mix == null) return false;
    final ok = playPlaylist(mix);
    if (ok) _source = QueueSource.live;
    return ok;
  }

  bool swapToVariant(Track target) {
    final q = _queue;
    if (q == null) return false;
    final from = currentTrack;
    if (from == null || from.id == target.id) return false;
    final moved = q.replaceCurrent(target);
    if (!moved) return false;
    _variantSwappedFrom = from;
    notifyListeners();
    return true;
  }

  bool swapBack() {
    final from = _variantSwappedFrom;
    if (from == null) return false;
    final q = _queue;
    if (q == null) return false;
    if (!q.replaceCurrent(from)) return false;
    _variantSwappedFrom = null;
    notifyListeners();
    return true;
  }

  ExclusionIds get exclusions => _excluded;
  BookmarkMarks get bookmarks => _bookmarks;
  FavoritesView get favorites => _favorites;
  PlaylistsView get playlists => _playlists;

  bool toggleFavorite(String trackId) {
    final liked = _favorites.toggle(trackId);
    notifyListeners();
    return liked;
  }

  bool addFavorite(String trackId) {
    final added = _favorites.add(trackId);
    if (added) notifyListeners();
    return added;
  }

  void setBookmark(String trackId, Duration position) {
    _bookmarks.set(trackId, position);
    notifyListeners();
  }

  int pruneToLibrary(Set<String> liveLibraryIds) {
    final gone =
        _excluded.prune(liveLibraryIds) +
        _bookmarks.prune(liveLibraryIds) +
        _favorites.prune(liveLibraryIds);
    if (gone > 0) notifyListeners();
    return gone;
  }

  void restoreTrackSets({
    required Iterable<String> excludedIds,
    required Map<String, Duration> bookmarks,
    required Iterable<String> favoriteIds,
  }) {
    for (final id in excludedIds) {
      _excluded.exclude(id);
    }
    for (final e in bookmarks.entries) {
      _bookmarks.set(e.key, e.value);
    }
    for (final id in favoriteIds) {
      _favorites.add(id);
    }
    notifyListeners();
  }

  Playlist createPlaylist(String name, {String? id, List<String>? trackIds}) {
    final made = _playlists.create(name, id: id, trackIds: trackIds);
    notifyListeners();
    return made;
  }

  Playlist ensurePlaylist(String name) {
    final made = _playlists.ensure(name);
    notifyListeners();
    return made;
  }

  /// Where a playlist sits, so an undo can put it back in the same place.
  int playlistIndexOf(String id) =>
      _playlists.all.indexWhere((p) => p.id == id);

  bool restorePlaylist(int at, Playlist playlist) {
    if (_playlists.byId(playlist.id) != null) return false;
    _playlists.insert(at, playlist);
    notifyListeners();
    return true;
  }

  void deletePlaylist(String playlistId) {
    _playlists.delete(playlistId);
    notifyListeners();
  }

  bool addTrackToPlaylist(Playlist playlist, String trackId) {
    final added = _playlists.addTrack(playlist, trackId);
    notifyListeners();
    return added;
  }

  bool removeTrackFromPlaylist(Playlist playlist, String trackId) {
    final removed = playlist.remove(trackId);
    notifyListeners();
    return removed;
  }

  /// Puts a track back at the slot it left — the undo for
  /// [removeTrackFromPlaylist].
  bool restoreTrackToPlaylist(Playlist playlist, int at, String trackId) {
    final restored = playlist.insertAt(at, trackId);
    if (restored) notifyListeners();
    return restored;
  }

  void toggleExclusion(String trackId) {
    final was = _excluded.contains(trackId);
    _excluded.toggle(trackId);
    if (was == _excluded.contains(trackId)) return;
    _rebuildQueueKeepingCurrent();
    notifyListeners();
  }

  void toggleBookmark(Track track, Duration position) {
    if (_bookmarks.has(track.id)) {
      _bookmarks.remove(track.id);
    } else {
      _bookmarks.set(track.id, position);
    }
    notifyListeners();
  }

  void _rebuildQueueKeepingCurrent() {
    final ctx = _playlistCtx;
    final q = _queue;
    if (q == null || ctx == null) return;

    final base = _engine.playlist(_library, ctx, excluded: _excluded.ids);

    if (base.isEmpty) return;

    q.replaceSource(base, keepPlaying: true);
  }

  bool playNow(Track track) {
    final q = _queue;
    if (q == null) return false;

    final at = q.order.indexWhere((t) => t.id == track.id);
    if (at < 0) return false;

    q.jumpTo(track.id);
    notifyListeners();
    return true;
  }

  bool playTrack(Track track) {
    final q = _queue;

    final resolved = mode == QueueMode.dynamic
        ? _contextMixTracks()
        : const <Track>[];

    final live = mode == QueueMode.dynamic && resolved.isNotEmpty;
    final next = queueForPlayedTrack(
      track: track,
      mode: live ? QueueMode.dynamic : QueueMode.fixed,
      contextMix: resolved,
    );
    _queue = PlayQueue(source: next, shuffle: q?.isShuffled ?? false);
    if (next.isNotEmpty) _queue!.jumpTo(track.id);
    _source = live ? QueueSource.live : QueueSource.fixed;

    _playingFrom = null;
    _ended = false;
    notifyListeners();
    return true;
  }

  List<Track> get _library => _tagLayer.library;
  List<Track> get library => _library;

  PlaylistContext? _derivedFrom;

  bool _sleeping = false;

  final Set<String> _sleepAdded = {};

  bool get sleeping => _sleeping;

  void setSleeping(bool value) {
    if (_sleeping == value) return;
    _sleeping = value;

    _lastSituationTag = null;
    _applySituationVariants();
    notifyListeners();
  }

  String? _lastSituationTag;

  String? get situationTag => _lastSituationTag;
  PlaylistContext? get playlistContext => _context.playlistContext;

  SkinPreference _pref = const SkinPreference();

  Skin _skin = kSkinAbyss;

  /// Where the library lives, so a screen can resolve a backdrop or cover
  /// without being handed the repository. Set once at boot.
  String? libraryRoot;

  Personalization _personalization = Personalization.defaults;

  /// What the user asked PERSONALIZE for: the photo, the accent's source, and
  /// the Home order. One record, so no screen has to know where its colour came
  /// from — it reads a skin that already carries the answer.
  Personalization get personalization => _personalization;

  /// Set by the shell so a change survives the next launch without every
  /// caller having to remember to write the file.
  Future<void> Function(Personalization)? onPersonalizationChanged;

  /// Called when an edit is folded into the active theme, so the theme file
  /// keeps the change across a restart.
  void Function(List<ThemePreset>)? onPresetsChanged;

  /// An edit belongs to the theme you are wearing. The theme is the look, not a
  /// starting point, so this writes the live state back into it — switch away
  /// and back and your version is what returns.
  void _stashActiveTheme() {
    final active = _preset;
    if (active == null) return;
    final edited = ThemePreset(
      id: active.id,
      name: active.name,
      skinId: _skin.id,
      artSkinId: _artSkinOverride,
      languageSkinId: _languageSkin == null || _languageSkin!.id == _skin.id
          ? null
          : _languageSkin!.id,
      layoutId: _layoutId.name,
      personalization: _personalization,
    );
    _preset = edited;
    _userPresets = List.unmodifiable([
      for (final p in _userPresets)
        if (p.id != edited.id) p,
      edited,
    ]);
    onPresetsChanged?.call(_userPresets);
  }

  /// Commits the look you are wearing into the theme you are wearing, on
  /// demand. Edits already fold themselves in; this is the explicit version for
  /// when you want to see that it landed.
  bool overrideActiveTheme() {
    if (_preset == null) return false;
    _stashActiveTheme();
    notifyListeners();
    return true;
  }

  void setPersonalization(Personalization next) {
    if (next.encode() == _personalization.encode()) return;
    _personalization = next;
    _stashActiveTheme();
    // The palette carries the accent and is cached; drop it so nothing keeps
    // painting the previous one.
    _presentationCache = null;
    // Anything listening to the skin as a value has to see the new accent too.
    skinListenable.value = _accented(_skin);
    // ignore: discarded_futures
    onPersonalizationChanged?.call(next);
    notifyListeners();
  }

  /// The skin wearing the accent the personalization asks for. When the source
  /// is the skin this is the skin itself, untouched.
  Skin _accented(Skin base) {
    final chosen = _personalization.base;
    if (chosen != null) base = base.withBase(Color(chosen));
    final accent = _personalization.accent;
    if (accent.source == AccentSource.skin || accent.value == null) return base;
    return base.withAccent(accentFor(base.accent, accent));
  }

  Skin get skin => _accented(_skin);

  Skin get uiSkin => _accented(presentation.asSkin(_skin));

  final ValueNotifier<Skin> skinListenable = ValueNotifier<Skin>(kSkinAbyss);

  /// The language the UI speaks, or null to follow the phone.
  ///
  /// Its own notifier rather than [notifyListeners], because only the MaterialApp
  /// needs to know: a language change must not repaint every widget that happens
  /// to be listening to playback state.
  final ValueNotifier<Locale?> localeListenable = ValueNotifier<Locale?>(null);

  Locale? get locale => localeListenable.value;

  void setLocale(Locale? value) {
    if (localeListenable.value == value) return;
    localeListenable.value = value;
  }

  set _skinValue(Skin next) {
    _skin = next;
    skinListenable.value = _accented(next);
    _presentationCache = null;
  }

  LayoutKind _layoutId = LayoutKind.sonar;
  LayoutKind get layoutId => _layoutId;

  int _paletteIndex = 0;
  int get paletteIndex => _paletteIndex;

  void setLayout(LayoutKind id, {int paletteIndex = 0}) {
    if (_layoutId == id && _paletteIndex == paletteIndex) return;
    _layoutId = id;
    _paletteIndex = paletteIndex;
    _presentationCache = null;
    _stashActiveTheme();
    notifyListeners();
  }

  Presentation? _presentationCache;

  Presentation get presentation => _presentationCache ??= presentationFor(
    _layoutId,
    _accented(_skin),
    paletteIndex: _paletteIndex,
    // SOLID is flat panels, so the base belongs in it. GLASS builds its look
    // out of the translucency of its own palette and SONAR already takes the
    // skin; repainting either would erase what makes them those layouts.
    takeBase: _personalization.base != null && _layoutId == LayoutKind.solid,
  );

  LayoutPalette get palette => presentation.palette;

  MotionSpec get motion => presentation.motion;

  ScreenLayout get arrangement => presentation.arrangement;

  Skin get languageSkin => _languageSkin ?? _skin;

  Skin? _languageSkin;

  ThemePreset? _preset;
  ThemePreset? get preset => _preset;

  List<ThemePreset> _userPresets = const [];
  List<ThemePreset> get userPresets => _userPresets;

  /// One row per theme. An edited built-in keeps its id, so the edit replaces
  /// the shipped row instead of sitting beside it as a near-duplicate.
  List<ThemePreset> get allPresets {
    final byId = {for (final p in kBuiltInPresets) p.id: p};
    for (final p in _userPresets) {
      byId[p.id] = p;
    }
    return byId.values.toList();
  }

  void setUserPresets(List<ThemePreset> presets) {
    _userPresets = List.unmodifiable(presets);
    notifyListeners();
  }

  void applyPreset(ThemePreset preset) {
    _preset = preset;
    // A theme owns its pictures; it does not inherit the last theme's.
    _personalization = preset.personalization ?? const Personalization();
    _skinValue = skinFor(preset.skinId);
    _languageSkin = preset.languageSkinId == null
        ? null
        : skinFor(preset.effectiveLanguageSkin);

    _artSkinOverride = preset.artSkinId;
    _artIndex = 0;
    final layout = _layoutByName(preset.layoutId);
    if (layout != null && layout != _layoutId) {
      _layoutId = layout;
      _presentationCache = null;

      _paletteIndex = 0;
    }
    notifyListeners();
  }

  static LayoutKind? _layoutByName(String? raw) {
    if (raw == null) return null;
    for (final k in LayoutKind.values) {
      if (k.name == raw) return k;
    }
    // Presets written before the rename say 'persona'; they mean Sonar.
    return raw == 'persona' ? LayoutKind.sonar : null;
  }

  void clearPreset() {
    _preset = null;
    _languageSkin = null;
    _artSkinOverride = null;
    followContextAgain();
  }

  SkinId? _artSkinOverride;
  SkinId? get artSkinOverride => _artSkinOverride;

  void setArtSkin(SkinId? id) {
    _artSkinOverride = id;
    _artIndex = 0;
    notifyListeners();
  }

  void setLanguageSkin(SkinId? id) {
    _languageSkin = id == null ? null : skinFor(id);
    notifyListeners();
  }

  SkinPreference get preference => _pref;

  void updateContext(PlayContext incoming) {
    final previous = _context.lastContext;
    final decision = _context.update(incoming, honourClock: _clockOn);

    final resolved = _policy.resolve(
      ctx: decision.context,
      pref: _pref,
      previousCtx: previous,
    );

    if (decision.bandChanged && _preset == null) _pref = const SkinPreference();

    final rule = decision.rule;
    final nextId = _preset != null
        ? _preset!.skinId
        : ((!_clockOn || !_autoSkin)
              ? _skin.id
              : ((!_pref.isManual && rule?.theme != null)
                    ? rule!.theme!
                    : resolved));
    final next = skinFor(nextId);
    if (next.id != _skin.id) {
      _skinValue = next;
      _artIndex = 0;
      notifyListeners();
    }

    _applyPlaylistContext(decision.playlist, rule: rule);
  }

  void _applyPlaylistContext(PlaylistContext ctx, {ContextRule? rule}) {
    _context.setPlaylistContext(ctx);

    _invalidateDynamic();

    if (_library.isEmpty) return;

    if (_queueRestored && _source != QueueSource.live) {
      _queueRestored = false;
      _derivedFrom = ctx;
      notifyListeners();
      return;
    }
    _queueRestored = false;

    if (!contextChanged(_derivedFrom, ctx)) {
      return;
    }
    _derivedFrom = ctx;

    final ref = rule?.playlist;
    if (ref != null && _source != QueueSource.live) {
      final want = ref.trim().toLowerCase();
      for (final p in allPlaylists) {
        if (p.id == ref || p.name.toLowerCase() == want) {
          if (_makeQueue(p)) return;
          break;
        }
      }
    }

    final keep = currentTrack?.id;
    final ordered = _source == QueueSource.live
        ? _contextMixTracks()
        : _engine.playlist(_library, ctx, excluded: _excluded.ids);
    if (ordered.isEmpty) {
      if (_source == QueueSource.live) {
        final keep = currentTrack;
        _queue = PlayQueue(
          source: keep == null ? const [] : [keep],
          shuffle: _queue?.isShuffled ?? false,
        );
        notifyListeners();
      }
      return;
    }

    _probeQueue('situationReplan', ordered.length);
    final q = PlayQueue(source: ordered, shuffle: _queue?.isShuffled ?? false);
    if (keep != null) q.jumpTo(keep);
    _queue = q;
    _applySituationVariants();
    notifyListeners();
  }

  void _applySituationVariants() {
    final q = _queue;
    if (q == null) return;

    if (_sleeping) _applySleepOverride(q);
    if (!_sleeping) _removeSleepOverride(q);

    if (_source != QueueSource.live) return;
    if (!_weatherVariants) return;
    final situationNow = situationVariantTag(
      sky: _playlistCtx?.sky ?? Sky.unknown,
      whereabouts: _playlistCtx?.whereabouts ?? Whereabouts.unknown,
      sleeping: _sleeping,

      band: _playlistCtx?.band,
    );
    if (situationNow == _lastSituationTag) return;
    _lastSituationTag = situationNow;
    if (situationNow == null) return;

    final plan = planWeatherVariants(
      queue: q.order,
      currentIndex: q.index,
      library: _library,
      sky: _playlistCtx?.sky ?? Sky.unknown,
      whereabouts: _playlistCtx?.whereabouts ?? Whereabouts.unknown,
    );

    final additions = <Track>[
      ...plan.add,
      ..._seededVariantAdditions(queue: q, tag: situationNow),
    ];

    if (plan.replaceCurrent == null && additions.isEmpty) return;

    final from = plan.replacedFrom;

    final replacement = _sleeping ? null : plan.replaceCurrent;
    if (replacement != null) {
      q.replaceCurrent(replacement);
      _variantSwappedFrom = from;
    }

    for (final t in additions) {
      q.append(t);
    }
  }

  void _applySleepOverride(PlayQueue q) {
    final list = _playlists.byId('v_instrumental');
    if (list == null) return;
    final byId = {for (final t in _library) t.id: t};
    final want = [
      for (final id in list.trackIds)
        if (byId[id] != null) byId[id]!,
    ];
    if (want.isEmpty) return;

    final already = {for (final t in q.order) t.id};
    _sleepAdded
      ..clear()
      ..addAll([
        for (final t in want)
          if (!already.contains(t.id)) t.id,
      ]);

    q.promoteToNext(want);
  }

  void _removeSleepOverride(PlayQueue q) {
    final list = _playlists.byId('v_instrumental');
    if (list == null) return;

    final ids = _sleepAdded.toSet();
    final playing = currentTrack?.id;
    for (final id in ids) {
      if (id == playing) continue;
      q.remove(id);
    }
  }

  List<Track> _seededVariantAdditions({
    required PlayQueue queue,
    required String tag,
  }) {
    final list = _playlists.byId('v_$tag');
    if (list == null) return const [];
    final byId = {for (final t in _library) t.id: t};
    final queued = {for (final t in queue.order) t.id};
    return [
      for (final id in list.trackIds)
        if (!queued.contains(id) && byId[id] != null) byId[id]!,
    ];
  }

  bool _makeQueue(Playlist playlist) {
    final byId = {for (final t in _library) t.id: t};
    final ordered = [
      for (final id in playlist.trackIds)
        if (byId[id] != null) byId[id]!,
    ];
    if (ordered.isEmpty) return false;

    final keep = currentTrack?.id;

    final lead = ordered.length < 3
        ? [...ordered, ..._contextMixTracks()]
        : ordered;

    final q = PlayQueue(source: lead, shuffle: _queue?.isShuffled ?? false);
    if (keep != null) q.jumpTo(keep);
    if (lead.length != ordered.length) {
      debugPrint(
        '[Sonarar][QUEUEPROBE] makeQueue: rule list had ${ordered.length}, '
        'built ${lead.length} (library=${_library.length})',
      );
    } else {
      _probeQueue('makeQueue', lead.length);
    }
    _queue = q;
    _ended = false;

    _applySituationVariants();
    notifyListeners();
    return true;
  }

  void recordPlayOutcome({
    required Track track,
    required Duration positionWhenStopped,
    Duration skipThreshold = kSkipThreshold,
  }) {
    final ctx = _playlistCtx;
    if (ctx == null) return;
    final outcome = classifyOutcome(
      positionWhenStopped: positionWhenStopped,
      trackDuration: track.duration,
      skipThreshold: skipThreshold,
    );
    final feedback = switch (outcome) {
      PlayOutcome.completed => SkipFeedback.accepted,
      PlayOutcome.skippedEarly => SkipFeedback.rejected,

      PlayOutcome.skippedLate => SkipFeedback.none,
    };
    if (feedback == SkipFeedback.none) return;

    if (_learnFromSkips) _memory.record(track.id, ctx.band, feedback);
  }

  PlayEvent? playEventFor({
    required Track track,
    required Duration positionWhenStopped,
    DateTime? at,
  }) {
    final ctx = _playlistCtx;
    if (ctx == null) return null;
    return PlayEvent(
      trackId: track.id,
      at: at ?? DateTime.now(),
      band: ctx.band.name,
      positionMs: positionWhenStopped.inMilliseconds,
      durationMs: track.duration.inMilliseconds,

      raining: ctx.raining,
      mode: ctx.mode?.name,
    );
  }


  void chooseSkinManually(SkinId id) {
    _pref = SkinPreference(manualSkin: id, setAt: DateTime.now());
    final next = skinFor(id);
    if (next.id != _skin.id) {
      _skinValue = next;
      _artIndex = 0;
      notifyListeners();
    }
  }

  void followContextAgain() {
    _pref = const SkinPreference();
    final ctx = _lastContext;
    if (ctx != null) {
      final resolved = _policy.skinForContext(ctx);
      final next = skinFor(resolved);
      if (next.id != _skin.id) {
        _skinValue = next;
        _artIndex = 0;
        notifyListeners();
      }
    }
  }

  int _artIndex = 0;
  int get artIndex => _artIndex;

  /// Bundles found on disk. Empty until the library root is known.
  List<ArtBundle> _bundles = const [];
  List<ArtBundle> get bundles => _bundles;

  void setArtBundles(List<ArtBundle> bundles) {
    _bundles = bundles;
    if (_personalization.bundle != null &&
        !bundles.any((b) => b.name == _personalization.bundle)) {
      // The folder is gone: fall back rather than showing nothing at all.
      _personalization = _personalization.copyWith(clearBundle: true);
    }
    notifyListeners();
  }

  SkinArtSet get artSet {
    final chosen = _personalization.bundle;
    if (chosen != null) {
      for (final bundle in _bundles) {
        if (bundle.name == chosen) return bundle.set;
      }
    }
    return artFor(_artSkinOverride ?? _skin.id);
  }

  /// A picture by key, so the backdrop layer can wear an art piece without
  /// knowing how bundles are stored.
  SkinArt? artByKey(String key) {
    for (final bundle in _bundles) {
      for (final piece in bundle.set.pieces) {
        if (piece.key == key) return _wearing(piece);
      }
    }
    return null;
  }

  /// True when this place already wears a backdrop picture, art or photo. The
  /// in-screen art wash must then stay out of the way: one picture per place.
  bool backdropOwnsSurface(SurfaceId surface) =>
      _personalization.backdropFor(surface).isSet;

  SkinArt? get art {
    final piece = artSet.atOrNull(_artIndex);
    return piece == null ? null : _wearing(piece);
  }

  /// The picture as it should be drawn: its own framing, or the one the look
  /// file holds for it. One place applies this, so no caller can forget.
  SkinArt _wearing(SkinArt art) {
    final spec = specFor(art);
    if (spec == art.spec) return art;
    return SkinArt(
      key: art.key,
      assetPath: art.assetPath,
      aspect: art.aspect,
      focus: art.focus,
      fullBleed: art.fullBleed,
      spec: spec,
    );
  }

  /// Whether a picture was chosen at all, rather than inherited from a layout.
  /// The chrome decides how art is composed; it does not get to hide a picture
  /// the user picked.
  bool get artChosen =>
      _personalization.bundle != null ||
      _personalization.surfaces.values.any((look) => look.art != null);

  /// The framing for a picture: its own spec.json, or the one the look file
  /// holds when the picture is a shipped asset that cannot carry a file.
  ArtSpec specFor(SkinArt art) => _personalization.specFor(art.key, art.spec);

  /// The picture this place wears: its own, or the one set everywhere.
  SkinArt? artForSurface(SurfaceId surface) {
    final chosen = _personalization.surfaces[surface]?.art;
    if (chosen != null) {
      for (final bundle in _bundles) {
        for (final piece in bundle.set.pieces) {
          if (piece.key == chosen) return _wearing(piece);
        }
      }
    }
    return art;
  }

  bool get hasArt => artSet.hasArt;

  /// A new track moves every worn picture on to the next frame of its own
  /// bundle, so places that chose their own art keep pace with the one set
  /// everywhere instead of freezing on one image.
  void cycleArtForTrack() {
    nextArt();
    _advanceBackdropArt();
    // A place wearing art as its backdrop obeys the same switch as EVERYWHERE,
    // so turning FOLLOW TRACK off stops every picture, not just the default.
    if (!_personalization.backdrop.followTrack) return;
    if (_personalization.surfaces.isEmpty) return;
    final next = Map<SurfaceId, SurfaceLook>.from(_personalization.surfaces);
    var changed = false;
    for (final entry in _personalization.surfaces.entries) {
      final key = entry.value.art;
      if (key == null) continue;
      for (final bundle in _bundles) {
        final at = bundle.set.pieces.indexWhere((p) => p.key == key);
        if (at < 0 || bundle.set.length < 2) continue;
        final piece = bundle.set.pieces[(at + 1) % bundle.set.length];
        next[entry.key] = entry.value.copyWith(art: piece.key);
        changed = true;
        break;
      }
    }
    if (!changed) return;
    _personalization = _personalization.copyWith(surfaces: next);
    _presentationCache = null;
    notifyListeners();
  }

  /// The backdrop wears an art bundle: walk to the next frame of that bundle on
  /// every track. This is the one thing a photo could never do, and it is why
  /// the two layers became one.
  void _advanceBackdropArt() {
    final spec = _personalization.backdrop;
    final key = spec.artKey;
    if (key == null || !spec.followTrack) return;
    for (final bundle in _bundles) {
      final at = bundle.set.pieces.indexWhere((p) => p.key == key);
      if (at < 0) continue;
      if (bundle.set.length < 2) return;
      final piece = bundle.set.pieces[(at + 1) % bundle.set.length];
      _personalization = _personalization.copyWith(
        backdrop: spec.copyWith(artKey: piece.key),
      );
      return;
    }
  }

  void nextArt() {
    _artIndex = artSet.nextIndex(_artIndex);
    notifyListeners();
  }

  void previousArt() {
    _artIndex = artSet.previousIndex(_artIndex);
    notifyListeners();
  }

  void selectArt(int index) {
    if (index < 0 || index >= artSet.length) return;
    _artIndex = index;
    notifyListeners();
  }

  final Map<String, ArtFocus> _artFocus = {};

  ArtFocus get artFocus {
    final piece = art;
    if (piece == null) return ArtFocus.centre;
    return _artFocus[piece.key] ?? piece.focus;
  }

  ArtFocus focusForPiece(SkinArt piece) => _artFocus[piece.key] ?? piece.focus;

  bool hasCustomFocus(SkinArt piece) => _artFocus.containsKey(piece.key);

  void setArtFocus(ArtFocus focus) {
    final piece = art;
    if (piece == null) return;

    if (focus == piece.focus) {
      _artFocus.remove(piece.key);
    } else {
      _artFocus[piece.key] = focus.clamped();
    }
    notifyListeners();
  }

  void resetArtFocus() {
    final piece = art;
    if (piece == null) return;
    if (_artFocus.remove(piece.key) != null) notifyListeners();
  }

  Map<String, ArtFocus> get artFocusMap => Map.unmodifiable(_artFocus);

  final ValueNotifier<Duration> position = ValueNotifier(Duration.zero);
  final ValueNotifier<Duration?> duration = ValueNotifier(null);

  @override
  void dispose() {
    skinListenable.dispose();
    position.dispose();
    duration.dispose();
    _queueChanges.dispose();
    super.dispose();
  }

  PlayQueue? _queue;
  PlayQueue? get queue => _queue;

  /// Fires when the queue changed but nothing else did.
  ///
  /// A reorder, a removal, a shuffle: the shell rebuilt its whole tree for each of
  /// them, because one notifier spoke for every domain. Widgets that draw the queue
  /// listen to this; the rest of the app does not have to.
  final ChangeNotifier _queueChanges = ChangeNotifier();

  Listenable get queueChanges => _queueChanges;

  void _queueEdited() => _queueChanges.notifyListeners();

  Track? get currentTrack => _queue?.current;

  void attachLibrary(List<Track> tracks, {PlaybackSnapshot? resume}) {
    _tagLayer.replaceRaw(tracks);

    // A library arriving without a snapshot must not reset playback.
    if (resume == null && _queue?.current != null) {
      final playing = _queue!.current!;
      final ctx = _playlistCtx;
      final fresh = _mode == QueueMode.fixed
          ? _queue!.order
          : (ctx == null
                ? _library
                : _engine.playlist(_library, ctx, excluded: _excluded.ids));
      final base = fresh.isEmpty || fresh.any((t) => t.id == playing.id)
          ? fresh
          : [...fresh, playing];
      _queue!.replaceSource(base.isEmpty ? [playing] : base, keepPlaying: true);
      notifyListeners();
      return;
    }

    final List<Track> base;
    if (resume != null && resume.disbanded) {
      base = const <Track>[];
    } else if (_playlistCtx == null && _mode == QueueMode.fixed) {
      final wanted = resume?.trackId;
      final one = wanted == null
          ? const <Track>[]
          : _library
                .where((t) => t.id == wanted)
                .take(1)
                .toList(growable: false);
      base = one;
    } else {
      final fromContext = _playlistCtx == null
          ? _library
          : _engine.playlist(_library, _playlistCtx!, excluded: _excluded.ids);
      base = fromContext.isEmpty ? _library : fromContext;
    }

    final q = PlayQueue(source: base, shuffle: resume?.shuffle ?? false);
    _queue = q;

    if (resume != null && !resume.isStale) {
      q.restoreOrder(resume.queueIds);
      q.jumpTo(resume.trackId);
      _queueRestored = resume.queueIds.isNotEmpty;

      final key = resume.artKey;
      if (key.isNotEmpty) {
        final at = artSet.indexOfKey(key);
        if (at >= 0) _artIndex = at;
      }

      _repeat = switch (resume.repeat) {
        'all' => RepeatMode.all,
        'one' => RepeatMode.one,
        _ => RepeatMode.off,
      };

      _artFocus
        ..clear()
        ..addAll(resume.artFocus);
    }

    notifyListeners();
  }

  bool _queueRestored = false;

  void _probeQueue(String site, int len) {
    if (len < 3) {
      debugPrint(
        '[Sonarar][QUEUEPROBE] $site built a queue of $len '
        '(library=${_library.length})',
      );
    }
  }

  Playlist? saveQueueAsPlaylist(String name) {
    final q = _queue;
    if (q == null || q.order.isEmpty) return null;
    final trimmed = name.trim();
    if (trimmed.isEmpty) return null;

    final made = _playlists.create(
      trimmed,
      trackIds: [for (final t in q.order) t.id],
    );
    notifyListeners();
    return made;
  }

  bool refillFromContext({bool allowLibraryFallback = true}) {
    final ended = currentTrack;
    if (ended == null) return false;
    final inLibrary = {for (final t in _library) t.id: t};

    final mix = dynamicMix();
    var resolved = <Track>[
      if (mix != null)
        for (final id in mix.trackIds)
          if (inLibrary[id] != null && id != ended.id) inLibrary[id]!,
    ];

    if (resolved.isEmpty) {
      if (!allowLibraryFallback) return false;
      final pool = [
        for (final t in _library)
          if (t.id != ended.id) t,
      ]..shuffle();
      resolved = pool.take(kDynamicMixLimit).toList(growable: false);
    }
    if (resolved.isEmpty) return false;
    _queue = PlayQueue(source: [ended, ...resolved], shuffle: false);

    _queue!.jumpTo(resolved.first.id);
    _source = QueueSource.live;
    _ended = false;
    notifyListeners();
    return true;
  }

  PlaybackSnapshot snapshot({int positionMs = 0, double volume = 1.0}) =>
      PlaybackSnapshot(
        trackId: currentTrack?.id ?? '',
        positionMs: positionMs,
        queueIds:
            _queue?.order.map((t) => t.id).toList(growable: false) ?? const [],
        queueIndex: _queue?.index ?? 0,
        shuffle: _queue?.isShuffled ?? false,
        queueMode: _mode == QueueMode.fixed ? 'fixed' : 'dynamic',
        disbanded: _queue == null,
        artKey: art?.key ?? '',
        savedAt: DateTime.now(),
        volume: volume,
        artFocus: artFocusMap,
      );

  double? _restoredVolume;
  double? get restoredVolume => _restoredVolume;
  void setRestoredVolume(double v) => _restoredVolume = v.clamp(0.0, 1.0);

  RepeatMode _repeat = RepeatMode.off;
  RepeatMode get repeatMode => _repeat;
  bool get isShuffled => _queue?.isShuffled ?? false;

  void cycleRepeat() {
    _repeat = switch (_repeat) {
      RepeatMode.off => RepeatMode.all,
      RepeatMode.all => RepeatMode.one,
      RepeatMode.one => RepeatMode.off,
    };
    _queueEdited();
    _repeatChanged();
  }

  void setRepeat(RepeatMode mode) {
    if (_repeat == mode) return;
    _repeat = mode;
    _queueEdited();
    _repeatChanged();
  }

  VoidCallback? onRepeatChanged;

  void _repeatChanged() => onRepeatChanged?.call();

  bool advance({bool automatic = false}) {
    final q = _queue;
    if (q == null) return false;
    _ended = false;
    final moved = q.next(wrap: _repeat == RepeatMode.all);
    notifyListeners();
    return moved != null || !automatic;
  }

  void toggleShuffle() {
    final q = _queue;
    if (q == null) return;
    q.setShuffle(!q.isShuffled);
    _queueEdited();
  }

  bool _ended = false;
  bool get queueEnded => _ended;

  void stopAtEnd() {
    _ended = true;
    notifyListeners();
  }

  /// What happens when the current track ends.
  ///
  /// [advanceFor] is the only place that decides this; asking it directly is
  /// what keeps this from being a second, slightly different copy of the rules.
  AutoAdvanceMode autoAdvanceAction() => advanceFor(
        mode: _mode,
        repeatOne: _repeat == RepeatMode.one,
        repeatAll: _repeat == RepeatMode.all,
        hasNext: _queue != null && _queue!.index + 1 < _queue!.length,
      );

  void nextTrack() {
    final q = _queue;
    if (q == null) return;

    q.next(wrap: _repeat == RepeatMode.all);
    notifyListeners();
  }

  void previousTrack() {
    final q = _queue;
    if (q == null) return;
    q.previous();
    notifyListeners();
  }

  bool playTrackElsewhere(Track track) {
    final q = _queue;
    if (q == null) return playTrack(track);
    final inQueue = q.order.any((t) => t.id == track.id);
    if (!inQueue) q.appendSource([track]);
    playTrackNow(track.id);
    return true;
  }

  bool disbandQueue() {
    if (_queue?.current == null) return false;

    _queue = null;
    _playingFrom = null;
    _source = QueueSource.fixed;
    _ended = true;
    _platformMoved = false;
    notifyListeners();
    return true;
  }

  void playTrackNow(String trackId, {bool reload = true}) {
    final q = _queue;
    if (q == null) return;
    final moved = q.jumpTo(trackId);
    if (!moved && reload) return;

    _ended = false;

    if (!reload) {
      _platformMoved = true;
    } else {
      _platformMoved = false;
    }
    notifyListeners();
  }

  bool get trackChangeCameFromPlatform => _platformMoved;
  bool _platformMoved = false;

  void clearPlatformTrackChange() => _platformMoved = false;

  bool moveInQueue(int from, int to) {
    final q = _queue;
    if (q == null) return false;
    if (!q.move(from, to)) return false;
    _queueEdited();
    return true;
  }

  bool moveInUpcoming(int from, int to) {
    final q = _queue;
    if (q == null) return false;

    final offset = q.index + 1;
    if (from < 0 || offset + from >= q.length) return false;
    if (to < 0 || offset + to >= q.length) return false;
    return moveInQueue(offset + from, offset + to);
  }

  bool removeFromQueue(String trackId) {
    final q = _queue;
    if (q == null) return false;
    final wasCurrent = q.current?.id == trackId;
    if (!q.remove(trackId)) return false;
    // Removing what is playing is a track change, not a queue edit: the shell has
    // to follow it to whatever plays next.
    if (wasCurrent) {
      notifyListeners();
    } else {
      _queueEdited();
    }

    return wasCurrent;
  }

  /// The undo half of [removeFromQueue]: same track, same slot.
  bool restoreToQueue(int at, Track track) {
    final q = _queue;
    if (q == null) return false;
    if (!q.insertAt(at, track)) return false;
    _queueEdited();
    return true;
  }

  int clearUpcoming() => takeUpcoming().length;

  /// Clears what is up next and hands it back for [restoreUpcoming].
  List<Track> takeUpcoming() {
    final q = _queue;
    if (q == null) return const [];
    final dropped = q.takeUpcoming();
    if (dropped.isNotEmpty) _queueEdited();
    return dropped;
  }

  /// Puts a cleared run back after the playing track, in the order it was in.
  ///
  /// Used by the undo on "clear upcoming": a queue of twenty tracks is one tap
  /// away from empty, and without this the only recovery is to rebuild it.
  bool restoreUpcoming(List<Track> tracks) {
    final q = _queue;
    if (q == null || tracks.isEmpty) return false;
    var restored = 0;
    for (final track in tracks) {
      if (q.insertAt(q.length, track)) restored++;
    }
    if (restored > 0) _queueEdited();
    return restored > 0;
  }

  @visibleForTesting
  bool setQueueForTest(List<Track> tracks) {
    if (tracks.isEmpty) return false;
    _queue = PlayQueue(source: tracks, shuffle: false);
    _source = QueueSource.fixed;
    _ended = false;
    _queueEdited();
    return true;
  }

  bool addToQueue(Track track) {
    final q = _queue;
    if (q == null) return false;
    if (!q.append(track)) return false;
    _queueEdited();
    return true;
  }

  bool playNextInQueue(Track track) {
    final q = _queue;
    if (q == null) return false;
    q.playNext(track);
    _queueEdited();
    return true;
  }

  bool isCurrent(String trackId) => _queue?.current?.id == trackId;

  List<Track> get queueOrder => _queue?.order ?? const [];

  int get queueIndex {
    final q = _queue;
    if (q == null || q.isEmpty) return -1;
    return q.index;
  }

  List<Track> get upNext => _queue?.upcoming ?? const [];

  List<Track> get played => _queue?.played ?? const [];

  int get upNextCount {
    final q = _queue;
    if (q == null || q.isEmpty) return 0;
    final remaining = q.length - q.index - 1;
    return remaining < 0 ? 0 : remaining;
  }
}
