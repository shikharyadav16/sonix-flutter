import 'package:flutter/material.dart';
import 'package:phosphor_icons/phosphor_icons.dart';

/// Names are persisted. Unknown and retired styles resolve to Mono.
enum PlayerStyle {
  mono(
    'Mono',
    'Inter',
    PlayerPalette(
      Color(0xff131416),
      Color(0xff252629),
      Color(0xffefefe4),
      Color(0xffa7a79f),
    ),
    PlayerPalette(
      Color(0xfff3f3eb),
      Color(0xfffdfdf8),
      Color(0xff20201c),
      Color(0xff606058),
    ),
    6,
  ),
  violet(
    'Violet',
    'Poppins',
    PlayerPalette(
      Color(0xff282728),
      Color(0xff1d1c1e),
      Color(0xffcd67ff),
      Color(0xffb3adb7),
    ),
    PlayerPalette(
      Color(0xfff9f5fc),
      Color(0xffffffff),
      Color(0xff8721b6),
      Color(0xff675a6c),
    ),
    8,
  ),
  grove(
    'Grove',
    'Manrope',
    PlayerPalette(
      Color(0xff121716),
      Color(0xff283632),
      Color(0xffb3e3d2),
      Color(0xffbccac6),
    ),
    PlayerPalette(
      Color(0xffedf6f0),
      Color(0xfff9fffc),
      Color(0xff11674f),
      Color(0xff455e57),
    ),
    26,
  ),
  linen(
    'Linen',
    'DMSans',
    PlayerPalette(
      Color(0xff141311),
      Color(0xff252320),
      Color(0xfff6ede1),
      Color(0xffbfb5aa),
    ),
    PlayerPalette(
      Color(0xffffffff),
      Color(0xfff3f3f3),
      Color(0xff080808),
      Color(0xff686868),
    ),
    24,
  ),
  pulse(
    'Pulse',
    'Outfit',
    PlayerPalette(
      Color(0xff181820),
      Color(0xff343542),
      Color(0xffd3ee58),
      Color(0xffbdbccb),
    ),
    PlayerPalette(
      Color(0xfff6f7ed),
      Color(0xfffffffb),
      Color(0xff536b06),
      Color(0xff575e45),
    ),
    24,
  ),
  orbit(
    'Orbit',
    'DMSans',
    PlayerPalette(
      Color(0xff050407),
      Color(0xff211929),
      Color(0xffd7b2ff),
      Color(0xffcdbed6),
    ),
    PlayerPalette(
      Color(0xfffaf5fc),
      Color(0xfffffaff),
      Color(0xff763591),
      Color(0xff634b69),
    ),
    20,
  ),
  prism(
    'Prism',
    'PlusJakartaSans',
    PlayerPalette(
      Color(0xff090910),
      Color(0xff1e1e2b),
      Color(0xffd3e762),
      Color(0xffb3b2c7),
    ),
    PlayerPalette(
      Color(0xfff7f6fc),
      Color(0xffffffff),
      Color(0xff546612),
      Color(0xff59576d),
    ),
    22,
  ),
  bloom(
    'Bloom',
    'Montserrat',
    PlayerPalette(
      Color(0xff0c081a),
      Color(0xff242134),
      Color(0xffef86d8),
      Color(0xffb6aec6),
    ),
    PlayerPalette(
      Color(0xfffff6fb),
      Color(0xffffffff),
      Color(0xffa12678),
      Color(0xff66536b),
    ),
    20,
  ),
  encore(
    'Encore',
    'Inter',
    PlayerPalette(
      Color(0xff101014),
      Color(0xff262327),
      Color(0xffffc736),
      Color(0xffb6b4b9),
    ),
    PlayerPalette(
      Color(0xfffff9eb),
      Color(0xffffffff),
      Color(0xff885203),
      Color(0xff695d50),
    ),
    15,
  ),
  vault(
    'Vault',
    'DMSans',
    PlayerPalette(
      Color(0xff0e0f14),
      Color(0xff1d202d),
      Color(0xffff355a),
      Color(0xffadafbc),
    ),
    PlayerPalette(
      Color(0xfff5f6fb),
      Color(0xffffffff),
      Color(0xffc11642),
      Color(0xff565869),
    ),
    15,
  ),
  backstage(
    'Backstage',
    'SourceSans3',
    PlayerPalette(
      Color(0xff141313),
      Color(0xff252321),
      Color(0xffa4adff),
      Color(0xffc5beb7),
    ),
    PlayerPalette(
      Color(0xfff8f2e9),
      Color(0xfffffbf6),
      Color(0xff404baf),
      Color(0xff645750),
    ),
    5,
  ),
  mulberry(
    'Mulberry',
    'SourceSans3',
    PlayerPalette(
      Color(0xff212021),
      Color(0xff302d30),
      Color(0xffe170b2),
      Color(0xffc4b9c1),
    ),
    PlayerPalette(
      Color(0xfffff6fb),
      Color(0xffffffff),
      Color(0xffa22d74),
      Color(0xff775469),
    ),
    14,
  ),
  press(
    'Press',
    'Inter',
    PlayerPalette(
      Color(0xff111111),
      Color(0xff242422),
      Color(0xfff4f0e9),
      Color(0xffc0bcb7),
    ),
    PlayerPalette(
      Color(0xffeae8e5),
      Color(0xfff7f6f2),
      Color(0xff141312),
      Color(0xff58544e),
    ),
    30,
  ),
  catalog(
    'Catalog',
    'DMSans',
    PlayerPalette(
      Color(0xff2b2b2d),
      Color(0xff3e4043),
      Color(0xfff4cd69),
      Color(0xffc4c6c8),
    ),
    PlayerPalette(
      Color(0xfff4f4f1),
      Color(0xffffffff),
      Color(0xff815404),
      Color(0xff575b5f),
    ),
    9,
  ),
  stereo(
    'Stereo',
    'Outfit',
    PlayerPalette(
      Color(0xff070708),
      Color(0xff1c1c1f),
      Color(0xff57dbfb),
      Color(0xffb2b2bd),
    ),
    PlayerPalette(
      Color(0xffeff9fb),
      Color(0xffffffff),
      Color(0xff00687e),
      Color(0xff4e636c),
    ),
    22,
  ),
  flux(
    'Flux',
    'Manrope',
    PlayerPalette(
      Color(0xff16131d),
      Color(0xff231f2d),
      Color(0xff55f3cf),
      Color(0xffb9b4c8),
    ),
    PlayerPalette(
      Color(0xfff5f4fa),
      Color(0xffffffff),
      Color(0xff006d58),
      Color(0xff545166),
    ),
    18,
  ),
  live(
    'Live',
    'Poppins',
    PlayerPalette(
      Color(0xff070609),
      Color(0xff1c1b20),
      Color(0xffff5081),
      Color(0xffc4c1ca),
    ),
    PlayerPalette(
      Color(0xfffff8fa),
      Color(0xffffffff),
      Color(0xffc41153),
      Color(0xff675c63),
    ),
    10,
  ),
  noir(
    'Noir',
    'PlusJakartaSans',
    PlayerPalette(
      Color(0xff090909),
      Color(0xff212121),
      Color(0xffffffff),
      Color(0xffbbbbbb),
    ),
    PlayerPalette(
      Color(0xfff2f2f2),
      Color(0xffffffff),
      Color(0xff191919),
      Color(0xff616161),
    ),
    7,
  ),
  sunset(
    'Sunset',
    'Montserrat',
    PlayerPalette(
      Color(0xff111114),
      Color(0xff212125),
      Color(0xffff859b),
      Color(0xffbdbac4),
    ),
    PlayerPalette(
      Color(0xfffff5ef),
      Color(0xffffffff),
      Color(0xffb12859),
      Color(0xff605157),
    ),
    12,
  );

  const PlayerStyle(this.label, this.font, this.dark, this.light, this.radius);

  final String label, font;
  final PlayerPalette dark, light;
  final double radius;
  bool get edition => switch (this) {
    mulberry ||
    press ||
    catalog ||
    stereo ||
    flux ||
    live ||
    noir ||
    sunset => true,
    _ => false,
  };
  PlayerPalette palette(bool isLight) => isLight ? light : dark;
  String get defaultMode => this == linen || this == press ? 'light' : 'dark';

  String get titleFont => this == press
      ? 'serif'
      : this == encore
      ? 'RobotoSlab'
      : font;
  FontWeight get weight => switch (this) {
    pulse => FontWeight.w800,
    violet || vault || linen || backstage => FontWeight.w700,
    orbit || mono => FontWeight.w500,
    _ => FontWeight.w600,
  };
  bool get glass =>
      this == grove || this == violet || this == prism || this == orbit;

  static PlayerStyle fromName(String? name) =>
      values.firstWhere((style) => style.name == name, orElse: () => mono);

  ThemeData theme(bool light) {
    final p = palette(light);
    final brightness = light ? Brightness.light : Brightness.dark;
    return ThemeData(
      brightness: brightness,
      fontFamily: font,
      scaffoldBackgroundColor: p.background,
      colorScheme: ColorScheme.fromSeed(
        seedColor: p.accent,
        brightness: brightness,
        primary: p.accent,
        onPrimary: p.onAccent,
        surface: p.surface,
        onSurface: p.ink,
      ),
      cardColor: p.surface,
      dividerColor: p.edge,
      iconTheme: IconThemeData(color: p.ink),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: p.accent),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.surface,
      ),
    );
  }

  Gradient? backdrop(bool isLight) {
    if (isLight) {
      final tint = switch (this) {
        grove => const Color(0xffbfe7d6),
        orbit => const Color(0xffedc5e8),
        prism => const Color(0xffffc9da),
        bloom => const Color(0xffffd8ee),
        encore => const Color(0xfff9dfac),
        backstage => const Color(0xffefd4bf),
        _ => null,
      };
      if (tint == null) return null;
      return RadialGradient(
        center: this == encore || this == backstage
            ? const Alignment(.95, -1)
            : const Alignment(-.7, -1),
        radius: this == prism ? .55 : 1.1,
        colors: [tint, light.background],
      );
    }
    final background = dark.background;
    return switch (this) {
      grove => const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xff081c18),
          Color(0xff295449),
          Color(0xff1d2020),
          Color(0xff111514),
        ],
        stops: [0, .32, .74, 1],
      ),
      orbit => const RadialGradient(
        center: Alignment(-.2, -1),
        radius: 1.35,
        colors: [
          Color(0xffa45793),
          Color(0xff512f60),
          Color(0xff170e20),
          Color(0xff030206),
        ],
      ),
      prism => RadialGradient(
        center: const Alignment(-.88, -1),
        radius: .49,
        colors: [
          const Color(0xffffb6cc),
          const Color(0xff913660),
          const Color(0xff30204a),
          background,
        ],
        stops: const [0, .32, .59, 1],
      ),
      bloom => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [const Color(0xff1b071a), background, const Color(0xff04091a)],
      ),
      encore => RadialGradient(
        center: const Alignment(.92, -.94),
        radius: .77,
        colors: [const Color(0xff443420), background],
      ),
      backstage => LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [const Color(0xff4e3528), background, const Color(0xff28200c)],
      ),
      _ => null,
    };
  }
}

class PlayerPalette {
  const PlayerPalette(
    this.background,
    this.surface,
    this.accent,
    this.secondary,
  );
  final Color background, surface, accent, secondary;
  Color get ink =>
      ThemeData.estimateBrightnessForColor(background) == Brightness.light
      ? const Color(0xff17161c)
      : const Color(0xfffafafa);
  Color get onAccent =>
      accent.computeLuminance() > .179 ? Colors.black : Colors.white;
  Color get edge => ink.withValues(alpha: .13);
}

/// Above the Navigator so settings and overlays update with the current home.
class Appearance extends InheritedWidget {
  const Appearance({
    super.key,
    required this.style,
    required this.select,
    required this.modes,
    required this.selectMode,
    required super.child,
  });
  final PlayerStyle style;
  final ValueChanged<PlayerStyle> select;
  final Map<PlayerStyle, String> modes;
  final ValueChanged<String> selectMode;
  String modeFor(PlayerStyle design) => modes[design] ?? design.defaultMode;
  bool isLight(PlayerStyle design, BuildContext context) =>
      switch (modeFor(design)) {
        'light' => true,
        'dark' => false,
        _ => MediaQuery.platformBrightnessOf(context) == Brightness.light,
      };

  static Appearance? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<Appearance>();
  static PlayerStyle styleOf(BuildContext context) =>
      of(context)?.style ?? PlayerStyle.mono;

  @override
  bool updateShouldNotify(Appearance oldWidget) =>
      style != oldWidget.style || modes != oldWidget.modes;
}

class StylePicker extends StatelessWidget {
  const StylePicker({super.key});

  @override
  Widget build(BuildContext context) {
    final appearance = Appearance.of(context)!;
    final current = appearance.style;
    final colors = Theme.of(context).colorScheme;
    return SafeArea(
      child: FractionallySizedBox(
        heightFactor: .88,
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: colors.onSurface.withValues(alpha: .2),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 8, 8),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Choose a theme',
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    icon: const Icon(PhosphorIconsRegular.x),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                itemCount: PlayerStyle.values.length,
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 240,
                  mainAxisExtent: 160,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                ),
                itemBuilder: (_, index) {
                  final style = PlayerStyle.values[index];
                  final selected = current == style;
                  return Semantics(
                    selected: selected,
                    button: true,
                    child: InkWell(
                      key: ValueKey('choose-${style.name}'),
                      borderRadius: BorderRadius.circular(18),
                      onTap: () {
                        Navigator.pop(context);
                        if (!selected) appearance.select(style);
                      },
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            width: selected ? 2 : 1,
                            color: selected
                                ? colors.primary
                                : colors.onSurface.withValues(alpha: .16),
                          ),
                        ),
                        child: Column(
                          children: [
                            Expanded(child: _Preview(style)),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 7,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      style.label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: style.titleFont,
                                        fontWeight: style.weight,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                  if (selected)
                                    Icon(
                                      PhosphorIconsFill.checkCircle,
                                      size: 19,
                                      color: colors.primary,
                                    )
                                  else if (style == PlayerStyle.mono)
                                    const Text(
                                      'Default',
                                      style: TextStyle(fontSize: 10),
                                    ),
                                ],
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
    );
  }
}

// Miniature players share the real typography, cover silhouettes and colors.
class _Preview extends StatelessWidget {
  const _Preview(this.style);
  final PlayerStyle style;

  @override
  Widget build(BuildContext context) {
    final s = style;
    final light = Appearance.of(context)!.isLight(s, context);
    final p = s.palette(light);
    final round =
        s == PlayerStyle.orbit ||
        s == PlayerStyle.prism ||
        s == PlayerStyle.press ||
        s == PlayerStyle.stereo;
    final wide =
        s == PlayerStyle.sunset ||
        s == PlayerStyle.live ||
        s == PlayerStyle.backstage ||
        s == PlayerStyle.bloom ||
        s == PlayerStyle.pulse;
    final vinyl =
        s == PlayerStyle.orbit ||
        s == PlayerStyle.press ||
        s == PlayerStyle.stereo;
    final cover = Container(
      width: wide ? 106 : 49,
      height: 49,
      padding: EdgeInsets.all(vinyl ? 6 : 0),
      decoration: BoxDecoration(
        color: vinyl ? Colors.black54 : null,
        border: vinyl ? Border.all(color: p.accent) : null,
        shape: round ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: round ? null : BorderRadius.circular(s.radius * .45),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: round ? BoxShape.circle : BoxShape.rectangle,
          borderRadius: round ? null : BorderRadius.circular(s.radius * .45),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              s == PlayerStyle.linen ? const Color(0xfff7dabd) : p.accent,
              Color.lerp(p.surface, const Color(0xff9f62a4), .5)!,
              p.background,
            ],
          ),
        ),
        child: const Icon(
          PhosphorIconsFill.waveform,
          color: Colors.white,
          size: 21,
        ),
      ),
    );
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: p.background,
        gradient: s.backdrop(light),
        borderRadius: BorderRadius.circular(13),
      ),
      child: ExcludeSemantics(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: 116,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                cover,
                const SizedBox(height: 6),
                Text(
                  'Sonix Music',
                  style: TextStyle(
                    color: p.ink,
                    fontFamily: s.titleFont,
                    fontWeight: s.weight,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(PhosphorIconsFill.skipBack, size: 10, color: p.ink),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Icon(
                        PhosphorIconsFill.playCircle,
                        size: 20,
                        color: p.accent,
                      ),
                    ),
                    Icon(PhosphorIconsFill.skipForward, size: 10, color: p.ink),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
