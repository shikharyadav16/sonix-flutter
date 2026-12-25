import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:song_player_mobile/jarvis_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:song_player_mobile/app_update_service.dart';
import 'package:song_player_mobile/audio_handler.dart';
import 'package:song_player_mobile/connectivity_service.dart';
import 'package:song_player_mobile/no_internet_screen.dart';
import 'package:song_player_mobile/update_required_screen.dart';
import 'package:song_player_mobile/crossfade_player.dart';
import 'package:song_player_mobile/main.dart';
import 'package:song_player_mobile/themes/player_style.dart';
import 'package:song_player_mobile/user_storage.dart';

class _Player extends Fake implements CrossfadePlayer {
  @override
  VoidCallback? onPrepareNextTrack;
  @override
  VoidCallback? onAutoCrossfadeTriggered;
  @override
  bool playing = false;
  String? loaded;
  Duration? resumedAt;
  @override
  bool get isCrossfading => false;
  @override
  Future<void> switchStream(AudioSource source, Duration position) async {
    loaded = (source as UriAudioSource).uri.toString();
    resumedAt = position;
  }

  @override
  ProcessingState get processingState => ProcessingState.ready;
  @override
  Duration get position => const Duration(seconds: 55);
  @override
  Duration get duration => const Duration(minutes: 3);
  @override
  Stream<bool> get playingStream => const Stream.empty();
  @override
  Stream<Duration> get positionStream => const Stream.empty();
  @override
  Stream<Duration?> get durationStream => const Stream.empty();
  @override
  Stream<ProcessingState> get processingStateStream => const Stream.empty();
  @override
  Future<void> setEqualizerEnabled(bool enabled) async {}
  @override
  Future<void> setAllEqualizerBands(List<double> gains) async {}
  @override
  Future<void> setBassBoost(double intensity) async {}
  @override
  Future<AndroidEqualizerParameters?> getEqualizerParameters() async => null;
  @override
  Future<void> pause() async {
    playing = false;
  }

  @override
  Future<void> play() async {
    playing = true;
  }

  @override
  Future<void> stop() async {
    playing = false;
  }

  @override
  Future<void> playDirect(
    AudioSource source, {
    bool fadeCurrentOut = false,
  }) async {
    loaded = (source as UriAudioSource).uri.toString();
    resumedAt = null;
    playing = true;
  }
}

Future<void> _advance(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder.first);
  await _advance(tester);
}

Future<void> _start(
  WidgetTester tester, {
  String? style,
  String? mode,
  List<Song> liked = const [],
  double width = 390,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, width < 360 ? 640 : 844);
  addTearDown(tester.view.reset);
  await audioHandler.player.stop();
  SharedPreferences.setMockInitialValues({});
  await UserStorage.saveProfile(name: 'Maya', age: 22);
  if (style != null) await UserStorage.savePlayerStyle(style);
  if (mode != null) {
    await UserStorage.saveThemeMode(mode, style: style ?? 'mono');
  }
  await UserStorage.saveLikedSongsRaw([
    for (final song in liked) song.toJson(),
    for (final title in ['Golden Hour', 'Daylight'])
      Song(
        id: 'offline_$title',
        title: title,
        artist: 'Sonix',
        duration: 180,
        streamUrl: '/local.mp3',
      ).toJson(),
  ]);
  await tester.pumpWidget(const SonixApp());
  await _advance(tester);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    ConnectivityService.instance.overrideForTesting = true;
    AppUpdateService.instance.checkOverrideForTesting = () async => null;
    audioHandler = SonixAudioHandler(player: _Player());
    // Use the same glyph metrics as the app for layout and overflow checks.
    final fonts =
        jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
    for (final family in fonts) {
      final loader = FontLoader(family['family']);
      for (final face in family['fonts']) {
        loader.addFont(rootBundle.load(face['asset']));
      }
      await loader.load();
    }
  });

  test('Jarvis recognizes natural song requests and preserves titles', () {
    expect(
      JarvisService.songQuery('Hey Jarvis, play Levitating by Dua Lipa.'),
      'Levitating Dua Lipa',
    );
    expect(JarvisService.songQuery('Starboy बजाओ'), 'Starboy');
    expect(JarvisService.songQuery('Play Life Goes On'), 'Life Goes On');
    expect(
      JarvisService.songQuery('Alexa, play Blinding Lights'),
      'Blinding Lights',
    );
    expect(JarvisService.songQuery('Hey Mycroft, play Golden'), 'Golden');
  });

  testWidgets('Wake phrase and sensitivity persist and reach Android', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    expect(await UserStorage.getWakeSettings(), ('alexa', 'normal'));
    expect(await UserStorage.saveWakeSettings('hey_mycroft', 'high'), isTrue);
    expect(await UserStorage.saveWakeSettings('unknown', 'low'), isFalse);
    expect(await UserStorage.getWakeSettings(), ('hey_mycroft', 'high'));
    const channel = MethodChannel('com.example.song_player_mobile/jarvis');
    final messenger = tester.binding.defaultBinaryMessenger;
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final service = JarvisService.instance;
    expect(await service.start(), isTrue);
    await service.onAppBackground();
    await service.onAppForeground();
    expect(
      calls.where((c) => c.method == 'startJarvis').map((c) => c.arguments),
      List.filled(2, {'phrase': 'hey_mycroft', 'sensitivity': 'high'}),
    );
    await service.stop();
  });

  testWidgets(
    'Mono replaces the retired theme and handles unknown preferences',
    (tester) async {
      expect(PlayerStyle.fromName(null), PlayerStyle.mono);
      await _start(tester, style: 'unknown');
      expect(PlayerStyle.fromName('original'), PlayerStyle.mono);
      expect(
        Appearance.styleOf(tester.element(find.byType(SonixHome))),
        PlayerStyle.mono,
      );
      await _tap(tester, find.byTooltip('Library'));
      await _tap(tester, find.text('Settings'));
      await _tap(tester, find.text('Light'));
      await _tap(tester, find.byKey(const ValueKey('theme-settings')));
      await _tap(tester, find.byKey(const ValueKey('choose-grove')));
      expect(await UserStorage.getPlayerStyle(), 'grove');
      expect(find.text('Hello Maya!'), findsOneWidget);
      await _tap(tester, find.text('Light'));
      await _tap(tester, find.text('Dark'));
      expect(await UserStorage.getThemeMode(style: 'grove'), 'dark');
      expect(
        Theme.of(tester.element(find.byType(SonixHome))).brightness,
        Brightness.dark,
      );
      await _tap(tester, find.byKey(const ValueKey('theme-settings')));
      await _tap(tester, find.byKey(const ValueKey('choose-mono')));
      expect(await UserStorage.getThemeMode(), 'light');
      expect(
        Theme.of(tester.element(find.byType(SonixHome))).brightness,
        Brightness.light,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'System mode follows the device and persists for the selected theme',
    (tester) async {
      final platform = tester.binding.platformDispatcher;
      addTearDown(platform.clearPlatformBrightnessTestValue);
      platform.platformBrightnessTestValue = Brightness.light;
      await _start(tester, style: 'pulse', width: 320);
      await _tap(tester, find.byTooltip('Library'));
      await _tap(tester, find.text('Settings'));
      await _tap(tester, find.text('System'));
      final home = tester.element(find.byType(SonixHome));
      expect(Theme.of(home).brightness, Brightness.light);
      platform.platformBrightnessTestValue = Brightness.dark;
      await _advance(tester);
      expect(Theme.of(home).brightness, Brightness.dark);
      expect(await UserStorage.getThemeMode(style: 'pulse'), 'system');
      expect(await UserStorage.getThemeMode(), 'dark');
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  for (final style in PlayerStyle.values) {
    for (final mode in ['light', 'dark']) {
      testWidgets('${style.label} $mode opens music, lyrics and queue', (
        tester,
      ) async {
        await _start(tester, style: style.name, mode: mode, width: 320);
        final home = tester.element(find.byType(SonixHome));
        expect(Appearance.styleOf(home), style);
        expect(Theme.of(home).brightness.name, mode);
        expect(
          Theme.of(home).scaffoldBackgroundColor,
          style.palette(mode == 'light').background,
        );
        expect(tester.takeException(), isNull);
        await _tap(tester, find.byTooltip('Search'));
        expect(find.text('Trending Searches'), findsOneWidget);
        await _tap(tester, find.byTooltip('Back to Home'));
        await _tap(tester, find.byTooltip('Library'));
        await _tap(tester, find.text('Liked Songs').last);
        await _tap(tester, find.text('Play all'));
        expect(audioHandler.player.playing, isTrue);
        await tester.tap(find.byKey(const ValueKey('mini-player')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 90));
        final flying = find.byKey(const ValueKey('moving-cover'));
        expect(flying, findsOneWidget);
        expect(tester.getSize(flying).width, greaterThan(46));
        await _advance(tester);
        expect(
          find.text('Now Playing').evaluate().isNotEmpty ||
              find.text('Playing Now').evaluate().isNotEmpty,
          isTrue,
        );
        await _tap(tester, find.text('Lyrics'));
        expect(find.text('Player'), findsOneWidget);
        await _tap(tester, find.text('Up next'));
        expect(find.text('Daylight'), findsWidgets);
        await _tap(tester, find.byTooltip('Collapse'));
        await _tap(tester, find.byTooltip('Minimize'));
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  }
  testWidgets(
    'Player follows a drag both ways, snaps back and handles Android Back',
    (tester) async {
      await _start(tester, style: 'mono');
      await _tap(tester, find.byTooltip('Library'));
      await _tap(tester, find.text('Liked Songs').last);
      await _tap(tester, find.text('Play all'));
      final mini = find.byKey(const ValueKey('mini-player'));
      final art = find.byKey(const ValueKey('moving-cover'));
      final start = tester.getCenter(mini);
      final drag = await tester.startGesture(start);
      await drag.moveBy(const Offset(0, -26));
      await tester.pump();
      await drag.moveBy(const Offset(0, -155));
      await tester.pump();
      final small = tester.getRect(art);
      await drag.moveBy(const Offset(0, -220));
      await tester.pump();
      final large = tester.getRect(art);
      expect(large.width, greaterThan(small.width));
      expect(large.top, lessThan(small.top));
      await drag.up();
      await _advance(tester);
      expect(find.byTooltip('Minimize'), findsOneWidget);
      final down = await tester.startGesture(const Offset(190, 153));
      await down.moveBy(const Offset(0, 30));
      await tester.pump();
      await down.moveBy(const Offset(0, 390));
      await tester.pump();
      expect(art, findsOneWidget);
      await down.up();
      await _advance(tester);
      expect(find.byTooltip('Minimize'), findsNothing);
      expect(tester.getCenter(mini), start);
      await tester.drag(mini, const Offset(0, -90));
      await _advance(tester);
      expect(find.byTooltip('Minimize'), findsNothing);
      await _tap(tester, mini);
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(art, findsOneWidget);
      await _advance(tester);
      expect(find.byTooltip('Minimize'), findsNothing);
      expect(audioHandler.player.playing, isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('Search finds local tracks, filters and edits recent searches', (
    tester,
  ) async {
    await _start(tester, width: 320);
    await _tap(tester, find.byTooltip('Search'));
    expect(find.text('Browse music'), findsOneWidget);
    final field = find.byType(TextField);
    await tester.enterText(field, 'hour golden');
    await _advance(tester);
    expect(find.text('Golden Hour'), findsOneWidget);
    expect(find.text('Daylight'), findsNothing);
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await _advance(tester);
    expect(find.text('Golden Hour'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect((await UserStorage.getRecentSearches()).first, 'hour golden');
    await _tap(tester, find.text('Artists'));
    expect(find.text('Golden Hour'), findsNothing);
    await tester.ensureVisible(find.text('Your library'));
    await _advance(tester);
    await _tap(tester, find.text('Your library'));
    expect(find.text('Golden Hour'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
    await _tap(tester, find.byTooltip('More options'));
    expect(find.text('Download'), findsNothing);
    expect(find.text('Play Next'), findsOneWidget);
    await _tap(tester, find.text('Play'));
    expect(audioHandler.player.playing, isTrue);
    await _tap(tester, find.byTooltip('Clear'));
    await _tap(tester, find.byTooltip('Remove hour golden'));
    expect(await UserStorage.getRecentSearches(), isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'Browse starts a real search and moving the cursor keeps the results',
    (tester) async {
      await _start(tester, style: 'grove', mode: 'light');
      await _tap(tester, find.byTooltip('Search'));
      await _tap(tester, find.text('Dance'));
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.controller!.text, 'Dance');
      field.controller!.selection = const TextSelection.collapsed(offset: 2);
      await _advance(tester);
      expect(find.text('Artists'), findsOneWidget);
      await _tap(tester, find.byTooltip('Clear'));
      await tester.enterText(find.byType(TextField), 'gold');
      await tester.enterText(find.byType(TextField), 'day');
      await _advance(tester);
      expect(find.text('Daylight'), findsOneWidget);
      expect(find.text('Golden Hour'), findsNothing);
      await _tap(tester, find.byTooltip('Clear'));
      await _tap(tester, find.text('Clear all'));
      expect(await UserStorage.getRecentSearches(), isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('Changing design keeps the current song and playlist', (
    tester,
  ) async {
    await _start(tester, style: 'grove', width: 320);
    await _tap(tester, find.byTooltip('Library'));
    await _tap(tester, find.text('Liked Songs').last);
    await _tap(tester, find.text('Play all'));
    final home = tester.state(find.byType(SonixHome));
    await _tap(tester, find.byTooltip('Library'));
    await _tap(tester, find.text('Settings'));
    await _tap(tester, find.byKey(const ValueKey('theme-settings')));
    await _tap(tester, find.byKey(const ValueKey('choose-linen')));
    expect(await UserStorage.getPlayerStyle(), 'linen');
    expect(tester.state(find.byType(SonixHome)), same(home));
    await tester.binding.handlePopRoute();
    await _advance(tester);
    await _tap(tester, find.byKey(const ValueKey('mini-player')));
    expect(audioHandler.player.playing, isTrue);
    expect(find.text('Golden Hour'), findsWidgets);
    await _tap(tester, find.text('Up next'));
    expect(find.text('Daylight'), findsWidgets);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  test(
    'Audio quality chooses valid bitrates independent of source ordering',
    () {
      final song = Song(
        id: 'trial',
        title: 'Trial',
        artist: 'Singer',
        streamUrl: 'https://example.org/96.mp4',
        downloadUrls: const [
          {'quality': '160 kbps', 'url': 'https://example.org/160.mp4'},
          {'quality': '320kbps', 'url': ''},
          {'quality': '96kbps', 'url': 'https://example.org/96.mp4'},
          {'quality': '48kbps', 'url': 'https://example.org/48.mp4'},
        ],
      );
      expect(song.downloadUrl, 'https://example.org/160.mp4');
      expect(song.playbackUrl('320kbps'), song.downloadUrl);
      expect(song.playbackUrl('128kbps'), 'https://example.org/96.mp4');
      expect(song.playbackUrl('48kbps'), 'https://example.org/48.mp4');
      final local = Song(
        id: 'offline_1',
        title: 'One',
        artist: 'Singer',
        streamUrl: '/music/one.mp3',
        downloadUrls: song.downloadUrls,
      );
      expect(local.playbackUrl('48kbps'), '/music/one.mp3');
      expect(local.downloadUrl, isNull);
    },
  );

  testWidgets('Streaming quality switches the current song at its position', (
    tester,
  ) async {
    final track = Song(
      id: 'trial',
      title: 'Trial',
      artist: 'Singer',
      downloadUrls: const [
        {'quality': '160kbps', 'url': 'https://example.org/160.mp4'},
        {'quality': '320kbps', 'url': 'https://example.org/320.mp4'},
        {'quality': '48kbps', 'url': 'https://example.org/48.mp4'},
      ],
    );
    await _start(tester, style: 'grove', liked: [track]);
    final player = audioHandler.player as _Player;
    await _tap(tester, find.byTooltip('Library'));
    await _tap(tester, find.text('Settings'));
    await _tap(tester, find.text('Audio quality'));
    expect(find.textContaining('Downloads always'), findsOneWidget);
    await _tap(tester, find.text('160 kbps · High'));
    await _tap(tester, find.byTooltip('Close'));
    await _tap(tester, find.byTooltip('Library'));
    await _tap(tester, find.text('Liked Songs').last);
    await _tap(tester, find.text('Trial'));
    expect(player.loaded, 'https://example.org/160.mp4');
    await _tap(tester, find.byTooltip('Library'));
    await _tap(tester, find.text('Settings'));
    await _tap(tester, find.text('Audio quality'));
    await _tap(tester, find.text('48 kbps · Low'));
    expect(player.loaded, 'https://example.org/48.mp4');
    expect(player.resumedAt, const Duration(seconds: 55));
    expect(player.playing, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'NoInternetScreen renders cleanly in light and dark themes with no buttons',
    (tester) async {
      for (final brightness in [Brightness.light, Brightness.dark]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: brightness),
            home: const NoInternetScreen(),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text('NO INTERNET'), findsOneWidget);
        expect(
          find.text(
            "Something went wrong. Try refreshing the page or checking your internet connection. We'll see you in a moment!",
          ),
          findsOneWidget,
        );
        expect(find.text('Waiting for connection...'), findsOneWidget);
        expect(find.byType(ElevatedButton), findsNothing);
        expect(find.byType(OutlinedButton), findsNothing);
        expect(find.byType(TextButton), findsNothing);
        expect(find.byType(IconButton), findsNothing);
        expect(tester.takeException(), isNull);
      }
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Offline launch shows NoInternetScreen and reconnect checks version',
    (tester) async {
      addTearDown(() {
        ConnectivityService.instance.setStateForTesting(true);
        AppUpdateService.instance.checkOverrideForTesting = () async => null;
        AppUpdateService.instance.resultOverrideForTesting = null;
      });
      SharedPreferences.setMockInitialValues({});
      ConnectivityService.instance.setStateForTesting(false);
      AppUpdateService.instance.checkOverrideForTesting = () async =>
          const AppUpdateInfo(
            installedVersion: '3.0.3',
            latestVersion: '4.0.0',
            updateUrl: 'https://example.com',
            message: 'Download latest from official website.',
          );

      await tester.pumpWidget(const SonixApp());
      await _advance(tester);

      // Signed-out offline user gets fullscreen buttonless NoInternetScreen.
      expect(find.byType(NoInternetScreen), findsOneWidget);
      expect(find.text('NO INTERNET'), findsOneWidget);
      expect(find.byType(ElevatedButton), findsNothing);
      expect(find.byType(OutlinedButton), findsNothing);
      expect(find.byType(TextButton), findsNothing);

      // Internet turns on with version mismatch -> shows UpdateRequiredScreen.
      ConnectivityService.instance.setStateForTesting(true);
      await _advance(tester);
      expect(find.byType(UpdateRequiredScreen), findsOneWidget);
      expect(find.text('UPDATE REQUIRED'), findsOneWidget);

      // Drops offline again -> back to NoInternetScreen.
      ConnectivityService.instance.setStateForTesting(false);
      await _advance(tester);
      expect(find.byType(NoInternetScreen), findsOneWidget);

      // Reconnects while version server is temporarily unreachable ->
      // cached forced update MUST NOT be bypassed!
      AppUpdateService.instance.resultOverrideForTesting = () async =>
          const UpdateCheckResult.unreachable();
      ConnectivityService.instance.setStateForTesting(true);
      await _advance(tester);
      expect(find.byType(UpdateRequiredScreen), findsOneWidget);
      AppUpdateService.instance.resultOverrideForTesting = null;

      // Drops offline again, then reconnects with matching version -> normal OnboardingScreen appears.
      ConnectivityService.instance.setStateForTesting(false);
      await _advance(tester);
      AppUpdateService.instance.checkOverrideForTesting = () async => null;
      ConnectivityService.instance.setStateForTesting(true);
      await _advance(tester);
      expect(find.text('Continue with Google'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Signed-in offline blocks Home/Liked/My Playlists and keeps Offline/Equalizer/Settings',
    (tester) async {
      addTearDown(() {
        ConnectivityService.instance.setStateForTesting(true);
        AppUpdateService.instance.checkOverrideForTesting = () async => null;
        AppUpdateService.instance.resultOverrideForTesting = null;
      });
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      await UserStorage.saveProfile(name: 'Maya', age: 22);
      ConnectivityService.instance.setStateForTesting(false);
      AppUpdateService.instance.checkOverrideForTesting = () async => null;

      await tester.pumpWidget(const SonixApp());
      await _advance(tester);

      // Home shows embedded buttonless NoInternetScreen on default Mono theme.
      expect(find.byType(NoInternetScreen), findsOneWidget);
      expect(find.text('NO INTERNET'), findsOneWidget);

      // Offline Songs is reachable from the offline dock.
      await _tap(tester, find.byTooltip('Offline'));
      expect(find.byType(NoInternetScreen), findsNothing);
      expect(find.text('Offline Songs'), findsWidgets);

      // Library menu shows My Playlists and Liked Songs locked, while
      // Equalizer & Settings remain usable.
      await _tap(tester, find.byTooltip('Library'));
      expect(find.text('Requires internet'), findsNWidgets(2));
      await _tap(tester, find.text('My Playlists'));
      expect(
        find.text('Connect to the internet to access My Playlists.'),
        findsOneWidget,
      );

      // Dismiss the snackbar covering the dock, then verify Liked Songs is blocked.
      await tester.pump(const Duration(seconds: 3));
      await _advance(tester);
      await _tap(tester, find.byTooltip('Library'));
      await _tap(tester, find.text('Liked Songs'));
      expect(find.byType(NoInternetScreen), findsOneWidget);

      // Equalizer opens cleanly offline.
      await _tap(tester, find.byTooltip('Library'));
      await _tap(tester, find.text('Equalizer'));
      expect(find.text('Equalizer'), findsWidgets);
      await tester.binding.handlePopRoute();
      await _advance(tester);

      // Settings opens cleanly offline.
      await _tap(tester, find.byTooltip('Settings'));
      expect(find.text('Settings'), findsWidgets);
      await _tap(tester, find.byTooltip('Close'));

      // Internet returns -> normal Home screen unlocks automatically.
      ConnectivityService.instance.setStateForTesting(true);
      await _advance(tester);
      expect(find.byType(NoInternetScreen), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'UpdateRequiredScreen renders cleanly in light and dark themes',
    (tester) async {
      const info = AppUpdateInfo(
        installedVersion: '3.0.3',
        latestVersion: '4.0.0',
        updateUrl: 'https://example.com',
        message:
            'To continue using Sonix Music, download the latest version from our official website.',
      );
      expect(info.needsUpdate, isTrue);
      expect(AppUpdateService.isMajorUpdate('1.1.3', '2.0.0'), isTrue);
      expect(AppUpdateService.isMajorUpdate('3.0.3', '4.0.0'), isTrue);
      expect(AppUpdateService.isMajorUpdate('v3.0.3+7', 'v4.0.0'), isTrue);
      expect(AppUpdateService.isMajorUpdate('3.0.3', '3.0.4'), isFalse);
      expect(AppUpdateService.isMajorUpdate('3.0.3', '3.1.0'), isFalse);
      expect(AppUpdateService.isMajorUpdate('4.0.0', '3.9.9'), isFalse);
      expect(AppUpdateService.normalizeVersion('v3.0.3+7'), '3.0.3');

      final jsParsed = AppUpdateService.parseVersionPayload('''
// Comment header https://example.com
window.SONIX_VERSION = {
  "latestVersion": "3.0.0",
  "updateUrl": "https://example.pages.dev/download", /* inline note */
  "message": "Update now!",
};
''');
      expect(jsParsed?['latestVersion'], '3.0.0');
      expect(jsParsed?['updateUrl'], 'https://example.pages.dev/download');
      expect(jsParsed?['message'], 'Update now!');

      final esmParsed = AppUpdateService.parseVersionPayload(
        'export default {"latestVersion":"4.0.0","updateUrl":"https://example.com"};',
      );
      expect(esmParsed?['latestVersion'], '4.0.0');

      final jsonParsed = AppUpdateService.parseVersionPayload(
        '{"latestVersion":"2.0.0","updateUrl":"https://example.com"}',
      );
      expect(jsonParsed?['latestVersion'], '2.0.0');

      for (final brightness in [Brightness.light, Brightness.dark]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: brightness),
            home: UpdateRequiredScreen(info: info, onRecheck: () async {}),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text("It's time to update\nyour app."), findsOneWidget);
        expect(find.text('Update Now'), findsOneWidget);
        expect(find.textContaining('official website'), findsOneWidget);
        expect(find.textContaining('App Store'), findsNothing);
        expect(find.text('v3.0.3  →  v4.0.0'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Onboarding shows Google Sign-In and language selector without name/age',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(const SonixApp());
      await _advance(tester);

      expect(find.text('Continue with Google'), findsOneWidget);
      expect(find.text('English'), findsOneWidget);
      expect(find.text('Hindi'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(find.text('Skip'), findsNothing);
      expect(find.text('Get Started'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('Profile, language, quality and sleep timer stay editable', (
    tester,
  ) async {
    await _start(tester);
    await _tap(tester, find.byTooltip('Library'));
    await _tap(tester, find.text('Settings'));
    await _tap(tester, find.text('Edit profile'));
    await tester.enterText(find.byType(TextFormField).first, 'June');
    await _tap(tester, find.text('Save'));
    expect((await UserStorage.getProfile())?.name, 'June');
    await _tap(tester, find.text('Music language'));
    await _tap(tester, find.text('Hindi'));
    expect(await UserStorage.getLanguage(), 'Hindi');
    await _tap(tester, find.text('Audio quality'));
    await _tap(tester, find.text('160 kbps · High'));
    expect(await UserStorage.getSongQuality(), '160kbps');
    await _tap(tester, find.text('Sleep timer'));
    await _tap(tester, find.text('15 minutes'));
    await _tap(tester, find.text('Sleep timer'));
    await _tap(tester, find.text('Cancel timer'));
    expect(find.text('Off'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'My Playlists saves local songs, plays, renames, removes and deletes',
    (tester) async {
      await _start(tester, style: 'grove', mode: 'light', width: 320);
      await _tap(tester, find.byTooltip('Library'));
      await _tap(tester, find.text('My Playlists'));
      await _tap(tester, find.text('New playlist'));
      await tester.enterText(find.byType(TextFormField), 'Morning run');
      await _tap(tester, find.text('Create'));
      await _tap(tester, find.text('Add songs'));
      await _tap(tester, find.text('Golden Hour').last);
      await _tap(tester, find.text('Daylight').last);
      await _tap(tester, find.text('Add (2)'));
      final raw = (await UserStorage.getPlaylists()).single;
      expect(raw['title'], 'Morning run');
      expect(raw['songs'].length, 2);
      expect(raw['songs'][0]['streamUrl'], '/local.mp3');
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(const SonixApp());
      await _advance(tester);
      await _tap(tester, find.byTooltip('Library'));
      await _tap(tester, find.text('My Playlists'));
      await _tap(tester, find.text('Morning run'));
      await _tap(tester, find.text('Add songs'));
      expect(find.text('Already added'), findsNWidgets(2));
      await _tap(tester, find.byTooltip('Close'));
      await _tap(tester, find.text('Play all'));
      expect(audioHandler.player.playing, isTrue);
      await _tap(tester, find.byTooltip('Playlist options'));
      expect(find.byTooltip('Play playlist'), findsOneWidget);
      expect(find.text('Add songs').hitTestable(), findsOneWidget);
      await _tap(tester, find.text('Rename playlist'));
      await tester.enterText(find.byType(TextFormField), 'Evening');
      await _tap(tester, find.text('Save'));
      expect((await UserStorage.getPlaylists()).single['title'], 'Evening');
      await tester.ensureVisible(find.byTooltip('More options').first);
      await _advance(tester);
      await _tap(tester, find.byTooltip('More options'));
      await _tap(tester, find.text('Remove from Playlist'));
      expect((await UserStorage.getPlaylists()).single['songs'].length, 1);
      await _tap(tester, find.byTooltip('Playlist options'));
      await _tap(tester, find.text('Delete playlist'));
      await _tap(tester, find.text('Delete'));
      expect(await UserStorage.getPlaylists(), isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('Song menu adds to a new personal playlist in Mono', (
    tester,
  ) async {
    await _start(tester);
    await tester.longPress(find.text('Faded').first);
    await _advance(tester);
    await _tap(tester, find.text('Add to Playlist'));
    await _tap(tester, find.text('New playlist'));
    await tester.enterText(find.byType(TextFormField), 'Weekend');
    await _tap(tester, find.text('Create'));
    expect(
      (await UserStorage.getPlaylists()).single['songs'][0]['title'],
      'Faded',
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'Android downloads the best quality regardless of streaming quality',
    (tester) async {
      const channel = MethodChannel(
        'com.example.song_player_mobile/offline_audio',
      );
      final messenger = tester.binding.defaultBinaryMessenger;
      final requests = <MethodCall>[];
      var done = false;
      messenger.setMockMethodCallHandler(channel, (call) async {
        requests.add(call);
        if (call.method == 'enqueueAudio') return 42;
        if (call.method == 'audioDownloadStatus') {
          return {'42': done ? '' : 'pending'};
        }
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await _start(
        tester,
        style: 'grove',
        liked: [
          Song(
            id: 'sample',
            title: 'A/B?',
            artist: 'Singer',
            downloadUrls: const [
              {'quality': '320kbps', 'url': 'https://example.org/320.mp4'},
              {'quality': '160kbps', 'url': 'https://example.org/160.mp4'},
            ],
          ),
        ],
      );
      await _tap(tester, find.byTooltip('Library'));
      await _tap(tester, find.text('Settings'));
      await _tap(tester, find.text('Audio quality'));
      await _tap(tester, find.text('160 kbps · High'));
      await _tap(tester, find.byTooltip('Close'));
      await _tap(tester, find.byTooltip('Library'));
      await _tap(tester, find.text('Liked Songs').last);
      await _tap(tester, find.byTooltip('More options'));
      await _tap(tester, find.text('Download'));
      final call = requests.firstWhere((r) => r.method == 'enqueueAudio');
      expect(call.arguments['name'], 'Singer - A B.m4a');
      expect(call.arguments['url'], 'https://example.org/320.mp4');
      expect((await UserStorage.pendingDownloads()).keys, contains('42'));
      await tester.pump(const Duration(seconds: 3));
      await _advance(tester);
      expect(requests.last.method, 'audioDownloadStatus');
      done = true;
      await tester.pump(const Duration(seconds: 3));
      await _advance(tester);
      expect(await UserStorage.pendingDownloads(), isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  const voice = MethodChannel('com.example.song_player_mobile/jarvis');
  Future<void> nativeVoice(
    WidgetTester tester,
    String method, [
    Map<String, dynamic>? arguments,
  ]) async {
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      voice.name,
      const StandardMethodCodec().encodeMethodCall(
        MethodCall(method, arguments),
      ),
      (_) {},
    );
    await tester.pump();
  }

  testWidgets(
    'An unattended wake failure returns to music and re-arms the listener',
    (tester) async {
      final methods = <String>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(voice, (call) async {
        methods.add(call.method);
        return !call.method.contains('Permission');
      });
      addTearDown(() => messenger.setMockMethodCallHandler(voice, null));
      await _start(tester);
      await UserStorage.saveJarvisEnabled(true);
      await audioHandler.player.play();
      await nativeVoice(tester, 'onWakeWordDetected');
      await _advance(tester);
      expect(find.byTooltip('Try again'), findsOneWidget);
      expect(audioHandler.player.playing, isFalse);
      await tester.pump(const Duration(seconds: 11));
      await _advance(tester);
      expect(find.byTooltip('Try again'), findsNothing);
      expect(methods, contains('resumeWakeWordListening'));
      expect(audioHandler.player.playing, isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Mic requests access before listening and does not enable the wake word',
    (tester) async {
      final calls = <String>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      var granted = false;
      messenger.setMockMethodCallHandler(voice, (call) async {
        calls.add(call.method);
        if (call.method == 'hasMicrophonePermission' ||
            call.method == 'requestMicrophonePermission') {
          return granted;
        }
        return true;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(voice, null));
      await _start(tester, width: 320);
      await audioHandler.player.play();
      await _tap(tester, find.byTooltip('Jarvis'));
      await _advance(tester);
      expect(audioHandler.player.playing, isFalse);
      expect(find.text('Type instead'), findsOneWidget);
      expect(calls, contains('requestMicrophonePermission'));
      expect(calls, isNot(contains('startSpeechRecognition')));
      granted = true;
      await _tap(tester, find.byTooltip('Try again'));
      expect(calls, contains('startSpeechRecognition'));
      await nativeVoice(tester, 'onSpeechReady');
      await nativeVoice(tester, 'onSpeechRmsChanged', {'rms': 8.5});
      await nativeVoice(tester, 'onSpeechPartial', {'text': 'Play Levitating'});
      await _advance(tester);
      expect(find.text('Listening'), findsOneWidget);
      expect(find.text('Play Levitating'), findsOneWidget);
      await _tap(tester, find.byTooltip('Close Jarvis'));
      expect(audioHandler.player.playing, isTrue);
      expect(calls, contains('cancelSpeechRecognition'));
      expect(calls, isNot(contains('resumeWakeWordListening')));
      expect(await UserStorage.isJarvisEnabled(), isFalse);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Voice search handles one final result, shows artwork and supports adding the match',
    (tester) async {
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(voice, (_) async => true);
      addTearDown(() => messenger.setMockMethodCallHandler(voice, null));
      await JarvisService.instance.init();
      final song = Song(id: 'test', title: 'Levitating', artist: 'Dua Lipa');
      final received = <String>[];
      Song? added;
      await tester.pumpWidget(
        MaterialApp(
          home: JarvisListeningOverlay(
            recent: [song],
            hasHistory: false,
            wakeWord: false,
            search: (text) async {
              received.add(text);
              return [
                song,
                Song(id: '2', title: 'Another song', artist: 'Singer'),
              ];
            },
            add: (track) => added = track,
          ),
        ),
      );
      await _advance(tester);
      await nativeVoice(tester, 'onSpeechReady');
      await nativeVoice(tester, 'onSpeechResult', {'text': 'Play Levitating'});
      await nativeVoice(tester, 'onSpeechResult', {'text': 'Late duplicate'});
      await _advance(tester);
      expect(received, ['Play Levitating']);
      expect(find.text('Song found'), findsOneWidget);
      expect(find.text('Levitating'), findsOneWidget);
      await _tap(tester, find.text('Add to Playlist'));
      expect(added, same(song));
      await tester.pump(const Duration(seconds: 4));
      expect(find.text('More matches'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
