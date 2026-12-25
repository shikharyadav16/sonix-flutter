part of 'main.dart';

class _SettingsBottomSheet extends StatefulWidget {
  final UserProfile? userProfile;
  final String currentQuality;
  final String currentLanguage;
  final Duration? Function() getSleepTimerRemaining;
  final Future<void> Function(String name, int age) onSaveProfile;
  final void Function(Duration duration) onSetSleepTimer;
  final VoidCallback onCancelSleepTimer;
  final Future<void> Function(String quality) onQualityChanged;
  final Future<void> Function(String language) onLanguageChanged;
  final Future<void> Function()? onSignOut;

  const _SettingsBottomSheet({
    required this.userProfile,
    required this.currentQuality,
    required this.currentLanguage,
    required this.getSleepTimerRemaining,
    required this.onSaveProfile,
    required this.onSetSleepTimer,
    required this.onCancelSleepTimer,
    required this.onQualityChanged,
    required this.onLanguageChanged,
    this.onSignOut,
  });

  @override
  State<_SettingsBottomSheet> createState() => _SettingsBottomSheetState();
}

class _SettingsBottomSheetState extends State<_SettingsBottomSheet> {
  late String _quality = widget.currentQuality;
  late String _language = widget.currentLanguage;
  late UserProfile? _profile = widget.userProfile;
  Timer? _ticker;
  String _phrase = 'alexa';
  String _sensitivity = 'normal';

  Future<void> _configureWake({String? phrase, String? sensitivity}) async {
    final nextPhrase = phrase ?? _phrase;
    final nextLevel = sensitivity ?? _sensitivity;
    final service = JarvisService.instance;
    final saved = await UserStorage.saveWakeSettings(nextPhrase, nextLevel);
    if (!mounted || !saved) return;
    setState(() {
      _phrase = nextPhrase;
      _sensitivity = nextLevel;
    });
    if (service.isRunningNotifier.value &&
        !await service.start(savePreference: false) &&
        mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Reopen Sonix Music to apply voice settings.'),
        ),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    if (Platform.isAndroid) {
      UserStorage.getWakeSettings().then((settings) {
        if (!mounted) return;
        setState(() {
          _phrase = settings.$1;
          _sensitivity = settings.$2;
        });
      });
    }
    _watchTimer();
  }

  void _watchTimer() {
    _ticker?.cancel();
    if (widget.getSleepTimerRemaining() == null) return;
    _ticker = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (widget.getSleepTimerRemaining() == null) timer.cancel();
      setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _editProfile() async {
    final form = GlobalKey<FormState>();
    var name = _profile?.name ?? '';
    var age = _profile?.age ?? 0;
    final save = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit profile'),
        scrollable: true,
        content: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                initialValue: name,
                textCapitalization: TextCapitalization.words,
                maxLength: AppConstants.maxFullNameLength,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(labelText: 'Name'),
                onChanged: (value) => name = value.trim(),
                validator: (_) {
                  if (name.length < 2) return 'Enter at least 2 characters';
                  if (name.split(RegExp(r'\s+')).first.length >
                      AppConstants.maxFirstNameLength) {
                    return 'First name can have up to ${AppConstants.maxFirstNameLength} characters';
                  }
                  return null;
                },
              ),
              TextFormField(
                initialValue: age == 0 ? '' : '$age',
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'Age (optional)',
                ),
                onChanged: (value) => age = int.tryParse(value) ?? 0,
                validator: (_) => age != 0 && (age < 5 || age > 120)
                    ? 'Enter an age from 5 to 120'
                    : null,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) Navigator.pop(ctx, true);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (save != true || !mounted) return;
    await widget.onSaveProfile(name, age);
    if (mounted) {
      setState(
        () => _profile = (_profile ?? UserProfile(name: name, age: age))
            .copyWith(name: name, age: age, language: _language),
      );
    }
  }

  Future<void> _choose(
    String title,
    String current,
    Map<String, String> choices,
    ValueChanged<String> onChanged, {
    String? note,
  }) async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => _MenuSheet(
        title: title,
        children: [
          if (note != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Text(note, style: Theme.of(ctx).textTheme.bodyMedium),
            ),
          for (final item in choices.entries)
            ListTile(
              title: Text(item.value),
              selected: item.key == current,
              trailing: item.key == current
                  ? const Icon(PhosphorIconsFill.checkCircle)
                  : null,
              onTap: () => Navigator.pop(ctx, item.key),
            ),
        ],
      ),
    );
    if (mounted && selected != null && current != selected) onChanged(selected);
  }

  Future<void> _sleep() async {
    final result = await showModalBottomSheet<Duration>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (ctx) =>
          _TimerPicker(active: widget.getSleepTimerRemaining() != null),
    );
    if (!mounted || result == null) return;
    if (result == Duration.zero) {
      widget.onCancelSleepTimer();
    } else {
      widget.onSetSleepTimer(result);
    }
    _watchTimer();
    setState(() {});
  }

  String get _remaining {
    final left = widget.getSleepTimerRemaining();
    if (left == null) return 'Off';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${left.inHours > 0 ? "${left.inHours}:" : ""}${two(left.inMinutes % 60)}:${two(left.inSeconds % 60)}';
  }

  Future<void> _wakeWord(bool enable) async {
    final service = JarvisService.instance;
    if (!enable) {
      await service.stop();
      return;
    }
    final granted =
        await service.hasMicrophonePermission() ||
        await service.requestMicrophonePermission();
    if (!mounted) return;
    if (granted && await service.start()) return;
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            granted
                ? 'Could not start voice control'
                : 'Allow microphone access to use voice control',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final appearance = Appearance.of(context)!;
    final style = appearance.style;
    final p = style.palette(appearance.isLight(style, context));
    final name = _profile?.name.trim() ?? '';
    Widget section(String title, List<Widget> children) => Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 5, bottom: 9),
            child: Text(
              title.toUpperCase(),
              style: TextStyle(
                color: p.secondary,
                fontWeight: FontWeight.w700,
                fontSize: 11,
                letterSpacing: 1.5,
              ),
            ),
          ),
          Material(
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
              side: BorderSide(color: p.ink.withValues(alpha: .07)),
            ),
            color: p.surface,
            child: Column(children: children),
          ),
        ],
      ),
    );
    final separator = Divider(indent: 54, height: 1, color: p.edge);
    Widget setting(
      IconData icon,
      String label,
      String value,
      VoidCallback tap,
    ) => ListTile(
      onTap: tap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      leading: Icon(icon, color: p.ink, size: 22),
      minLeadingWidth: 22,
      title: Text(
        label,
        style: TextStyle(
          color: p.ink,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(value, style: TextStyle(color: p.secondary, fontSize: 13)),
          const SizedBox(width: 6),
          Icon(PhosphorIconsRegular.caretRight, size: 15, color: p.secondary),
        ],
      ),
    );
    return FractionallySizedBox(
      heightFactor: .94,
      child: Material(
        color: p.background,
        clipBehavior: Clip.antiAlias,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              const _Handle(),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 4, 12, 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Settings',
                        style: TextStyle(
                          color: p.ink,
                          fontFamily: style.titleFont,
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -.7,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.pop(context),
                      icon: Icon(
                        PhosphorIconsRegular.x,
                        color: p.ink,
                        size: 22,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 22),
                  children: [
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 5),
                      onTap: _editProfile,
                      leading: CircleAvatar(
                        radius: 25,
                        backgroundColor: p.accent,
                        foregroundColor: p.onAccent,
                        foregroundImage:
                            (_profile?.photoUrl.isNotEmpty ?? false)
                            ? NetworkImage(_profile!.photoUrl)
                            : null,
                        child: Text(
                          name.isEmpty
                              ? 'S'
                              : name.characters.first.toUpperCase(),
                          style: const TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      title: Text(
                        name.isEmpty ? 'Your profile' : name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: p.ink,
                          fontWeight: FontWeight.w700,
                          fontSize: 17,
                        ),
                      ),
                      subtitle: Text(
                        (_profile?.email.isNotEmpty ?? false)
                            ? _profile!.email
                            : 'Edit profile',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: p.secondary, fontSize: 13),
                      ),
                      trailing: Icon(
                        PhosphorIconsRegular.pencilSimple,
                        color: p.secondary,
                        size: 20,
                      ),
                    ),
                    section('Appearance', [
                      ListTile(
                        key: const ValueKey('theme-settings'),
                        contentPadding: const EdgeInsets.fromLTRB(
                          16,
                          10,
                          16,
                          5,
                        ),
                        onTap: () => showModalBottomSheet<void>(
                          context: context,
                          useSafeArea: true,
                          isScrollControlled: true,
                          builder: (_) => const StylePicker(),
                        ),
                        leading: Container(
                          height: 50,
                          width: 50,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                p.accent,
                                Color.lerp(p.accent, p.background, .64)!,
                              ],
                            ),
                          ),
                          child: Icon(
                            PhosphorIconsFill.vinylRecord,
                            color: p.onAccent,
                            size: 30,
                          ),
                        ),
                        title: Text(
                          'Player theme',
                          style: TextStyle(fontSize: 13, color: p.secondary),
                        ),
                        subtitle: Text(
                          style.label,
                          style: TextStyle(
                            fontFamily: style.titleFont,
                            fontWeight: style.weight,
                            fontSize: 20,
                            color: p.ink,
                          ),
                        ),
                        trailing: Icon(
                          PhosphorIconsRegular.caretRight,
                          size: 18,
                          color: p.secondary,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 14),
                        child: Container(
                          decoration: BoxDecoration(
                            color: p.ink.withValues(alpha: .07),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          padding: const EdgeInsets.all(4),
                          child: Row(
                            children: [
                              for (final (key, label, icon) in const [
                                ('light', 'Light', PhosphorIconsRegular.sun),
                                ('dark', 'Dark', PhosphorIconsRegular.moon),
                                (
                                  'system',
                                  'System',
                                  PhosphorIconsRegular.deviceMobile,
                                ),
                              ])
                                Expanded(
                                  child: Builder(
                                    builder: (ctx) {
                                      final selected =
                                          appearance.modeFor(style) == key;
                                      final color = selected
                                          ? p.onAccent
                                          : p.secondary;
                                      return Semantics(
                                        selected: selected,
                                        button: true,
                                        child: InkWell(
                                          borderRadius: BorderRadius.circular(
                                            13,
                                          ),
                                          onTap: () =>
                                              appearance.selectMode(key),
                                          child: AnimatedContainer(
                                            duration: const Duration(
                                              milliseconds: 180,
                                            ),
                                            height: 44,
                                            decoration: BoxDecoration(
                                              color: selected
                                                  ? p.accent
                                                  : Colors.transparent,
                                              borderRadius:
                                                  BorderRadius.circular(13),
                                            ),
                                            child: Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                Icon(
                                                  icon,
                                                  color: color,
                                                  size: 17,
                                                ),
                                                const SizedBox(width: 5),
                                                Flexible(
                                                  child: Text(
                                                    label,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      color: color,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ]),
                    section('Playback', [
                      setting(
                        PhosphorIconsRegular.waveform,
                        'Audio quality',
                        _quality.replaceFirst('kbps', ' kbps'),
                        () => _choose(
                          'Streaming quality',
                          _quality,
                          const {
                            '320kbps': '320 kbps · Best',
                            '160kbps': '160 kbps · High',
                            '96kbps': '96 kbps · Data saver',
                            '48kbps': '48 kbps · Low',
                          },
                          (v) {
                            setState(() => _quality = v);
                            widget.onQualityChanged(v);
                          },
                          note:
                              'Choose the quality for online playback. Downloads always use the highest available quality.',
                        ),
                      ),
                      separator,
                      setting(
                        PhosphorIconsRegular.globe,
                        'Music language',
                        _language,
                        () => _choose(
                          'Music language',
                          _language,
                          const {'English': 'English', 'Hindi': 'Hindi'},
                          (v) {
                            setState(() => _language = v);
                            widget.onLanguageChanged(v);
                          },
                        ),
                      ),
                      separator,
                      setting(
                        PhosphorIconsRegular.moonStars,
                        'Sleep timer',
                        _remaining,
                        _sleep,
                      ),
                    ]),
                    if (Platform.isAndroid)
                      section('Voice control', [
                        ValueListenableBuilder<bool>(
                          valueListenable:
                              JarvisService.instance.isRunningNotifier,
                          builder: (ctx, on, _) => SwitchListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 4,
                            ),
                            activeThumbColor: p.onAccent,
                            activeTrackColor: p.accent,
                            value: on,
                            onChanged: _wakeWord,
                            secondary: Icon(
                              PhosphorIconsRegular.microphone,
                              color: p.ink,
                              size: 22,
                            ),
                            title: Text(
                              'Wake by voice',
                              style: TextStyle(
                                color: p.ink,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              'With Sonix Music open, say “${UserStorage.wakePhrases[_phrase]}” and wait for the greeting.',
                              style: TextStyle(
                                color: p.secondary,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                        separator,
                        setting(
                          PhosphorIconsRegular.waveform,
                          'Wake phrase',
                          UserStorage.wakePhrases[_phrase]!,
                          () => _choose(
                            'Wake phrase',
                            _phrase,
                            UserStorage.wakePhrases,
                            (v) => _configureWake(phrase: v),
                          ),
                        ),
                        separator,
                        setting(
                          PhosphorIconsRegular.slidersHorizontal,
                          'Sensitivity',
                          UserStorage.wakeSensitivity[_sensitivity]!,
                          () => _choose(
                            'Sensitivity',
                            _sensitivity,
                            const {
                              'high': 'High · Easier to trigger',
                              'normal': 'Balanced',
                              'low': 'Low · Fewer accidental triggers',
                            },
                            (v) => _configureWake(sensitivity: v),
                          ),
                        ),
                        separator,
                        setting(
                          PhosphorIconsRegular.info,
                          'Voice model',
                          'openWakeWord',
                          () async {
                            final notice = await rootBundle.loadString(
                              'lib/models/NOTICE.txt',
                            );
                            if (!context.mounted) return;
                            showDialog<void>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: const Text('Voice models'),
                                content: SingleChildScrollView(
                                  child: SelectableText(
                                    'Wake word detection runs on this phone. Android handles your spoken song request after the greeting.\n\n$notice',
                                  ),
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(ctx),
                                    child: const Text('Done'),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ]),
                    if (widget.onSignOut != null)
                      section('Account', [
                        ListTile(
                          onTap: () async {
                            final confirm = await showDialog<bool>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: const Text('Sign out?'),
                                content: const Text(
                                  'You will need to sign in with Google again to access Sonix Music.',
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(ctx, false),
                                    child: const Text('Cancel'),
                                  ),
                                  FilledButton(
                                    onPressed: () => Navigator.pop(ctx, true),
                                    child: const Text('Sign out'),
                                  ),
                                ],
                              ),
                            );
                            if (confirm != true || !context.mounted) return;
                            Navigator.pop(context);
                            await widget.onSignOut!();
                          },
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 2,
                          ),
                          leading: Icon(
                            PhosphorIconsRegular.signOut,
                            color: AppConstants.colorAccentRed,
                            size: 22,
                          ),
                          minLeadingWidth: 22,
                          title: const Text(
                            'Sign out',
                            style: TextStyle(
                              color: AppConstants.colorAccentRed,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ]),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Handle extends StatelessWidget {
  const _Handle();
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 12, bottom: 6),
    width: 38,
    height: 4,
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .19),
      borderRadius: BorderRadius.circular(3),
    ),
  );
}

class _MenuSheet extends StatelessWidget {
  const _MenuSheet({required this.title, required this.children});
  final String title;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        12,
        0,
        12,
        14 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const _Handle(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 0, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      fontFamily: Appearance.styleOf(context).titleFont,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(PhosphorIconsRegular.x, size: 20),
                ),
              ],
            ),
          ),
          ...children,
        ],
      ),
    ),
  );
}

class _TimerPicker extends StatefulWidget {
  const _TimerPicker({required this.active});
  final bool active;
  @override
  State<_TimerPicker> createState() => _TimerPickerState();
}

class _TimerPickerState extends State<_TimerPicker> {
  int hours = 0, minutes = 30;
  bool custom = false;
  @override
  Widget build(BuildContext context) => _MenuSheet(
    title: 'Sleep timer',
    children: [
      for (final n in [15, 30, 60])
        ListTile(
          title: Text(n == 60 ? '1 hour' : '$n minutes'),
          leading: const Icon(PhosphorIconsRegular.timer),
          onTap: () => Navigator.pop(context, Duration(minutes: n)),
        ),
      if (!custom)
        ListTile(
          title: const Text('Custom duration'),
          leading: const Icon(PhosphorIconsRegular.clock),
          onTap: () => setState(() => custom = true),
        )
      else
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              for (final isHours in [true, false])
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: TextFormField(
                      initialValue: isHours ? '0' : '30',
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(2),
                      ],
                      decoration: InputDecoration(
                        labelText: isHours ? 'Hours' : 'Minutes',
                      ),
                      onChanged: (v) => setState(() {
                        final number = int.tryParse(v) ?? 0;
                        if (isHours) {
                          hours = number;
                        } else {
                          minutes = number;
                        }
                      }),
                    ),
                  ),
                ),
              FilledButton(
                onPressed: hours + minutes == 0 || minutes > 59
                    ? null
                    : () => Navigator.pop(
                        context,
                        Duration(hours: hours, minutes: minutes),
                      ),
                child: const Text('Start'),
              ),
            ],
          ),
        ),
      if (widget.active)
        ListTile(
          leading: const Icon(PhosphorIconsRegular.xCircle),
          title: const Text('Cancel timer'),
          onTap: () => Navigator.pop(context, Duration.zero),
        ),
    ],
  );
}
