import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// How long the overlay takes to fade in or out.
const Duration betterPlayerMotionDuration = Duration(milliseconds: 160);

/// The colours of things drawn over the video: controls, badges, the
/// gesture pill. The picture is dark whatever the app's theme, so these stay
/// fixed: white ink and black glass. The accent is kept to the timeline.
abstract final class BetterPlayerColors {
  /// A control at rest: black at 45%.
  static const Color idle = Color(0x73000000);

  /// The FliXtended brand gold, the same value as the app's
  /// LiquidGlass.gold. Kept as the brand constant only: the hairlines
  /// on glass controls and modal sheets follow the theme's primary
  /// (beta91 item 4a), which IS this gold in the brand theme and the
  /// dynamic colour when Material 3 monochrome is on.
  static const Color gold = Color(0xFFC5A577);

  /// A glass control at rest: a light, near-clear fill — the picture
  /// shows through it almost untouched. Beta104: the dark tint is gone
  /// (Aadil, Nov 26 — the beta100 shared blur read as one huge pill
  /// across the centre controls, and the blur itself cost frames on
  /// the home screen too, on his phone and a friend's). Beta108: the
  /// beta107 per-button blur is gone too (Aadil, Nov 26 — the
  /// shape-matched filters still read as rectangles over the video on
  /// his phone). No BackdropFilter anywhere in the player controls
  /// (see [BetterPlayerControlButton]) — the fill, the hairline and
  /// the top sheen are what still read as glass.
  static const Color glassFill = Color(0x29FFFFFF);

  /// A control under the finger: near-white, with a black icon.
  static const Color pressed = Color(0xF2FFFFFF);

  /// Panels over the picture in the dark modes.
  static const Color panel = Color(0xFF161616);
  static const Color panelRaised = Color(0xFF262626);

  static const Color foreground = Color(0xFFFFFFFF);
  static const Color secondary = Color(0xFFD4D4D4);
  static const Color muted = Color(0xFFA3A3A3);
  static const Color hairline = Color(0x1FFFFFFF);
}

/// The liquid-glass sheen: a soft white wash along the top edge fading
/// out a few pixels down, as on the app's LiquidGlass. Painted, not a
/// gradient [DecoratedBox], so the overlay's scrim stays the only
/// gradient box in the controls tree.
///
/// Beta109 problem 8: the control buttons NO LONGER use this — its
/// clip (the button's radius on an 18dp-tall box) did not follow the
/// button's circle, so the wash rendered as a rectangular slab behind
/// every control. Only the modal sheet still uses it, where the clip
/// matches the panel it sits on.
class _GlassSheen extends StatelessWidget {
  const _GlassSheen({required this.borderRadius});

  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ClipRRect(
        borderRadius: borderRadius,
        child: const CustomPaint(painter: _GlassSheenPainter()),
      ),
    );
  }
}

class _GlassSheenPainter extends CustomPainter {
  const _GlassSheenPainter();

  static const double _height = 18;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..shader = ui.Gradient.linear(
        Offset.zero,
        const Offset(0, _height),
        const <Color>[Color(0x1AFFFFFF), Color(0x00FFFFFF)],
      );
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, _height), paint);
  }

  @override
  bool shouldRepaint(_GlassSheenPainter oldDelegate) => false;
}

/// The colours of the panels the player opens (sheets, lists, menus). They
/// follow the app: near-white in Light, a step off black in the dark modes.
@immutable
class BetterPlayerPanelColors extends ThemeExtension<BetterPlayerPanelColors> {
  const BetterPlayerPanelColors({
    required this.page,
    required this.panel,
    required this.raised,
    required this.foreground,
    required this.secondary,
    required this.muted,
    required this.hairline,
    required this.selectedFill,
    required this.pill,
    required this.onPill,
    required this.track,
  });

  static const BetterPlayerPanelColors dark = BetterPlayerPanelColors(
    page: Color(0xFF000000),
    panel: BetterPlayerColors.panel,
    raised: BetterPlayerColors.panelRaised,
    foreground: BetterPlayerColors.foreground,
    secondary: BetterPlayerColors.secondary,
    muted: BetterPlayerColors.muted,
    hairline: BetterPlayerColors.hairline,
    selectedFill: Color(0x14FFFFFF),
    pill: BetterPlayerColors.pressed,
    onPill: Color(0xFF000000),
    track: Color(0x3DFFFFFF),
  );

  /// Light panels on [page], the app's own page colour.
  factory BetterPlayerPanelColors.light(Color page) {
    const ink = Color(0xFF141516);
    Color lift(double alpha) => Color.alphaBlend(ink.withValues(alpha: alpha), page);
    return BetterPlayerPanelColors(
      page: page,
      panel: page,
      raised: lift(.07),
      foreground: ink,
      secondary: const Color(0xFF2F3134),
      muted: const Color(0xFF5C5F63),
      hairline: ink.withValues(alpha: .12),
      selectedFill: ink.withValues(alpha: .06),
      pill: ink.withValues(alpha: .95),
      onPill: const Color(0xFFFFFFFF),
      track: ink.withValues(alpha: .16),
    );
  }

  /// Use the host app's scaffold surface in every mode, including AMOLED
  /// and custom themes, rather than switching to a separate player palette.
  factory BetterPlayerPanelColors.fromTheme(ThemeData theme) {
    final page = theme.scaffoldBackgroundColor;
    final ink = theme.colorScheme.onSurface;
    Color lift(double alpha) => Color.alphaBlend(ink.withValues(alpha: alpha), page);
    return BetterPlayerPanelColors(
      page: page,
      panel: page,
      raised: lift(.07),
      foreground: ink,
      secondary: ink.withValues(alpha: .86),
      muted: ink.withValues(alpha: .65),
      hairline: ink.withValues(alpha: .12),
      selectedFill: ink.withValues(alpha: .08),
      pill: ink.withValues(alpha: .95),
      onPill: ThemeData.estimateBrightnessForColor(ink) == Brightness.dark ? Colors.white : Colors.black,
      track: ink.withValues(alpha: .24),
    );
  }

  /// The screen behind a portrait player, around the video.
  final Color page;

  /// A sheet's background.
  final Color panel;

  /// Tiles and placeholders on a panel.
  final Color raised;
  final Color foreground;
  final Color secondary;
  final Color muted;
  final Color hairline;

  /// Behind the chosen row.
  final Color selectedFill;

  /// The main button, and what is written on it.
  final Color pill;
  final Color onPill;

  /// The unfilled part of a slider or bar.
  final Color track;

  bool get isLight => ThemeData.estimateBrightnessForColor(panel) == Brightness.light;

  /// The panel colours in effect; the dark ones anywhere no panel theme was
  /// set, which is over the video.
  static BetterPlayerPanelColors of(BuildContext context) =>
      Theme.of(context).extension<BetterPlayerPanelColors>() ?? dark;

  @override
  BetterPlayerPanelColors copyWith() => this;

  @override
  BetterPlayerPanelColors lerp(BetterPlayerPanelColors? other, double t) {
    if (other == null) return this;
    return BetterPlayerPanelColors(
      page: Color.lerp(page, other.page, t)!,
      panel: Color.lerp(panel, other.panel, t)!,
      raised: Color.lerp(raised, other.raised, t)!,
      foreground: Color.lerp(foreground, other.foreground, t)!,
      secondary: Color.lerp(secondary, other.secondary, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      hairline: Color.lerp(hairline, other.hairline, t)!,
      selectedFill: Color.lerp(selectedFill, other.selectedFill, t)!,
      pill: Color.lerp(pill, other.pill, t)!,
      onPill: Color.lerp(onPill, other.onPill, t)!,
      track: Color.lerp(track, other.track, t)!,
    );
  }
}

/// The colours of the TV player's panels (menus and prompts opened over the
/// picture). They follow the app the way its own TV screens do, built from
/// the theme's page colour: a panel a shade off the page, so near-black in
/// Lights Out and near-white in Light, and focus filled with the page's ink.
@immutable
class BetterPlayerTvPanelColors {
  const BetterPlayerTvPanelColors._({
    required this.dark,
    required this.panel,
    required this.foreground,
    required this.muted,
    required this.disabled,
    required this.idleFill,
    required this.track,
    required this.focusFill,
    required this.onFocus,
    required this.onFocusMuted,
    required this.onFocusTrack,
  });

  factory BetterPlayerTvPanelColors.fromTheme(ThemeData theme) {
    final dark = theme.colorScheme.brightness == Brightness.dark;
    final page = theme.scaffoldBackgroundColor;
    final ink = dark ? const Color(0xfff7f7f7) : const Color(0xff141516);
    return BetterPlayerTvPanelColors._(
      dark: dark,
      panel: Color.alphaBlend(ink.withValues(alpha: dark ? .045 : .035), page).withValues(alpha: .96),
      foreground: ink,
      muted: dark ? const Color(0xffa7a8a8) : const Color(0xff5c5f63),
      disabled: ink.withValues(alpha: .38),
      idleFill: ink.withValues(alpha: .14),
      track: ink.withValues(alpha: .24),
      focusFill: ink.withValues(alpha: .95),
      onFocus: dark ? Colors.black : Colors.white,
      onFocusMuted: dark ? Colors.black54 : Colors.white70,
      onFocusTrack: dark ? Colors.black12 : Colors.white24,
    );
  }

  static final Expando<BetterPlayerTvPanelColors> _cache = Expando<BetterPlayerTvPanelColors>(
    'BetterPlayerTvPanelColors',
  );

  /// The colours for the theme in effect at [context], built once per theme.
  static BetterPlayerTvPanelColors of(BuildContext context) {
    final theme = Theme.of(context);
    return _cache[theme] ??= BetterPlayerTvPanelColors.fromTheme(theme);
  }

  final bool dark;

  /// A panel's background.
  final Color panel;

  /// Titles, labels and icons.
  final Color foreground;
  final Color muted;
  final Color disabled;

  /// A control at rest.
  final Color idleFill;

  /// The unfilled part of a bar.
  final Color track;

  /// A focused control: white on a dark page, near-black on a light one,
  /// with [onFocus] for what is on it.
  final Color focusFill;
  final Color onFocus;
  final Color onFocusMuted;
  final Color onFocusTrack;
}

/// The panels' theme. It follows the app's mode (light panels in Light,
/// dark ones otherwise) unless [dark] asks for the dark panels whatever the
/// mode, for anything drawn over the video. The app's accent stays `primary`
/// for progress; buttons are ink pills, never the accent.
ThemeData betterPlayerPanelTheme(ThemeData inherited, {bool dark = false}) {
  final accent = inherited.colorScheme.primary;
  final colors = dark ? BetterPlayerPanelColors.dark : BetterPlayerPanelColors.fromTheme(inherited);
  // Retain every app color role. A default ColorScheme here introduces an
  // unrelated secondary accent in overscroll indicators and other controls.
  final scheme = inherited.colorScheme.copyWith(
    brightness: dark ? Brightness.dark : inherited.brightness,
    onPrimary: ThemeData.estimateBrightnessForColor(accent) == Brightness.dark ? Colors.white : Colors.black,
    surface: colors.panel,
    onSurface: colors.foreground,
    onSurfaceVariant: colors.muted,
    surfaceContainerLow: colors.panel,
    surfaceContainer: colors.panel,
    surfaceContainerHigh: colors.panel,
    surfaceContainerHighest: colors.raised,
    outline: colors.hairline,
    outlineVariant: colors.hairline,
    error: inherited.colorScheme.error,
  );
  final ink = colors.foreground;
  final pill = RoundedRectangleBorder(borderRadius: BorderRadius.circular(6));
  final buttonText = TextStyle(
    fontFamily: inherited.textTheme.labelLarge?.fontFamily ?? inherited.textTheme.bodyMedium?.fontFamily,
    fontSize: 15,
    fontWeight: FontWeight.w700,
  );
  final radius = BorderRadius.circular(8);
  return inherited.copyWith(
    extensions: [
      ...inherited.extensions.values.where((extension) => extension is! BetterPlayerPanelColors),
      colors,
    ],
    colorScheme: scheme,
    canvasColor: colors.panel,
    scaffoldBackgroundColor: colors.panel,
    textTheme: inherited.textTheme.apply(bodyColor: ink, displayColor: ink),
    iconTheme: IconThemeData(color: ink),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: accent,
      linearTrackColor: colors.track,
      circularTrackColor: Colors.transparent,
    ),
    textSelectionTheme: inherited.textSelectionTheme,
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: colors.pill,
        foregroundColor: colors.onPill,
        disabledBackgroundColor: colors.hairline,
        disabledForegroundColor: colors.muted,
        minimumSize: const Size(0, 44),
        shape: pill,
        textStyle: buttonText,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: colors.pill,
        foregroundColor: colors.onPill,
        minimumSize: const Size(0, 44),
        shape: pill,
        textStyle: buttonText,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: ink,
        side: BorderSide(color: ink.withValues(alpha: .32)),
        minimumSize: const Size(0, 44),
        shape: pill,
        textStyle: buttonText,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: ink, textStyle: buttonText),
    ),
    iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(foregroundColor: ink)),
    sliderTheme: SliderThemeData(
      activeTrackColor: accent,
      inactiveTrackColor: colors.track,
      thumbColor: accent,
      overlayColor: accent.withValues(alpha: .12),
      activeTickMarkColor: Colors.transparent,
      inactiveTickMarkColor: Colors.transparent,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? colors.onPill : colors.muted,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? colors.pill : colors.track,
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? colors.pill : Colors.transparent,
      ),
      checkColor: WidgetStatePropertyAll(colors.onPill),
      side: BorderSide(color: colors.muted, width: 1.5),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colors.raised,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      hintStyle: TextStyle(color: colors.muted),
      prefixIconColor: colors.muted,
      suffixIconColor: colors.muted,
      border: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: ink.withValues(alpha: .5)),
      ),
    ),
    dialogTheme: DialogThemeData(backgroundColor: colors.panel, surfaceTintColor: Colors.transparent),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: colors.panel,
      modalBackgroundColor: colors.panel,
      surfaceTintColor: Colors.transparent,
    ),
    dividerTheme: DividerThemeData(color: colors.hairline, space: 1),
    listTileTheme: ListTileThemeData(iconColor: colors.muted, textColor: ink),
  );
}

/// Beta108 item 4 (Aadil, Nov 26): the blur is gone from the player
/// controls entirely — the beta107 shape-matched blur (one
/// BackdropFilter per glass button, clipped to the button's own circle
/// or pill) still rendered as a rectangular blurred patch behind every
/// control on his phone, the clip not containing the blur over the
/// video texture, so the filters were deleted rather than reshaped
/// again. The only blur left in the fork is the ambient glow's
/// (untouched — a video effect in the letterbox gutters, gated off by
/// default, not a control blur). Beta109 problem 8 deleted the painted
/// top sheen from the control buttons too: its clip did not follow the
/// button's circle either, so it rendered as a rectangular slab behind
/// every control — the layer he was still seeing in beta108. The glass
/// look is the fill and the hairline only.

/// A control over the picture: a black-glass circle with a white icon, or
/// with [glass] a liquid-glass circle — the translucent fill and
/// theme-primary hairline the app's LiquidGlass uses — for the centre
/// transport controls. With [showLabel] it is a pill naming itself
/// beside the icon, as the labelled actions under the timeline are.
///
/// Beta108 item 4 (Aadil, Nov 26, "remove the blur completely from
/// the player"): there is NO blur behind these controls — no
/// BackdropFilter anywhere in the player, per-button or shared. The
/// beta107 shape-matched blur (one filter per button, clipped to the
/// button's circle or pill) still showed a rectangular blurred patch
/// behind every control on his phone, so the filters were deleted
/// outright; the exact engine-level reason the clip did not contain
/// the blur is not established from code reading, and removal makes
/// it moot. Beta109 problem 8 deleted the painted top sheen from
/// these buttons for the same reason — its clip did not follow the
/// circle either, so the white wash rendered full-width past the
/// circle's top corners as the rectangular slab he was still seeing
/// in beta108. The glass look is the fill and the hairline only —
/// which is also why the player costs no blur passes over the video
/// anymore. The seek bar carries no blur either: a stadium clip
/// around a full-width bar would still read as a wide rectangle,
/// which is what he asked to lose.
///
/// A labelled pill's width is its label plus its fixed chrome: the
/// horizontal padding ([labelledPadding] each side), the icon
/// ([iconSize], 22 where the player uses the default), the
/// icon–label gap ([labelledGap]) and the glass hairline (1 each
/// side, measured: a glass pill renders 2dp wider than the same pill
/// flat). [labelledChromeWidth] is that chrome at the default icon
/// size, so the labelled gate in the material controls can compare
/// the pills' real width against the row instead of a guessed one.
///
/// The fill never follows the press: the old version drove the background
/// off a `_pressed` bool fed by `InkResponse.onHighlightChanged`, which
/// turned the control solid white while pressed — and the white STUCK.
/// Inside the player a tap shares the gesture arena with the video-area
/// double-tap-seek and hold-speed recognisers, so a held tap's highlight
/// can outlive the gesture (the arena never resolves the tap, so
/// `onHighlightChanged(false)` never fires and the function never runs
/// either). The pressed feedback is the InkResponse's own ink, transparent
/// here, so a tap leaves the glass exactly as it was.
class BetterPlayerControlButton extends StatelessWidget {
  const BetterPlayerControlButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.iconColor = Colors.white,
    this.selected = false,
    this.backgroundColor,
    this.glass = false,
    this.size = 44,
    this.iconSize = 22,
    this.showLabel = false,
    this.labelStyle,
    this.glyphBuilder,
    super.key,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final Color iconColor;

  /// Shown as though pressed, for a state that is on (the lock).
  final bool selected;

  /// The fill at rest; [BetterPlayerColors.idle] unless given.
  final Color? backgroundColor;

  /// A liquid-glass circle instead of the flat dark one.
  final bool glass;

  final double size;
  final double iconSize;
  final bool showLabel;
  final TextStyle? labelStyle;

  /// Draws the icon in the colour it is given, for a glyph an [IconData]
  /// can't carry (the seconds inside a skip arrow).
  final Widget Function(Color color)? glyphBuilder;

  /// Horizontal padding inside a labelled pill, each side (beta108:
  /// was 14 — tightened so the seven episode actions fit the row).
  static const double labelledPadding = 12;

  /// Gap between the icon and the label in a labelled pill (beta108:
  /// was 8, tightened with the padding above).
  static const double labelledGap = 6;

  /// The glass hairline's width, each side. A glass pill renders 2dp
  /// wider than its padding + icon + gap + label for it (measured).
  static const double glassHairlineWidth = 1;

  /// The fixed chrome of a labelled pill besides its label text, at
  /// the default 22dp icon size: padding both sides + icon + gap +
  /// hairline both sides = 54dp. The material controls' labelled gate
  /// adds this to each measured label width (see the class doc).
  static const double labelledChromeWidth =
      2 * labelledPadding + 22 + labelledGap + 2 * glassHairlineWidth;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    // Beta94 item 2: only a prop-driven state may turn the control white —
    // the lock, the retry and next-video buttons pass selected — never the
    // press, which sticks (see the class doc).
    final active = enabled && selected;
    final glassFill = glass && !active;
    final background = active
        ? BetterPlayerColors.pressed
        : backgroundColor ?? (glass ? BetterPlayerColors.glassFill : BetterPlayerColors.idle);
    final foreground = active ? Colors.black : iconColor;
    final glyph = glyphBuilder?.call(foreground) ?? Icon(icon, size: iconSize, color: foreground);
    final radius = BorderRadius.circular(size / 2);
    Widget button = AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
      height: size,
      constraints: BoxConstraints(minWidth: size),
      decoration: BoxDecoration(
        color: background,
        borderRadius: radius,
        border: glassFill
            ? Border.all(
                // Beta91 item 4a: the hairline follows the theme's
                // primary — gold in the brand theme, the dynamic colour
                // when Material 3 monochrome is on — instead of the
                // hardcoded brand gold, which survived on every glass
                // control (transport, Speed/Lock/Switch Provider/
                // Subtitles/Quality pills) while the timeline had
                // already gone dynamic. The panel theme keeps the app's
                // primary as its accent (betterPlayerPanelTheme), so
                // this is the dynamic colour over the video too.
                color: Theme.of(context)
                    .colorScheme
                    .primary
                    .withValues(alpha: 0.28),
              )
            : null,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkResponse(
          onTap: onPressed,
          containedInkWell: true,
          highlightShape: BoxShape.rectangle,
          borderRadius: radius,
          customBorder: RoundedRectangleBorder(borderRadius: radius),
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: showLabel ? labelledPadding : 0),
            child: showLabel
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      glyph,
                      SizedBox(width: labelledGap),
                      Flexible(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: (labelStyle ?? const TextStyle(fontSize: 14, fontWeight: FontWeight.w600))
                              .copyWith(color: foreground),
                        ),
                      ),
                    ],
                  )
                : Center(child: glyph),
          ),
        ),
      ),
    );
    // Beta109 problem 8 (Aadil, Nov 26, "remove that layer"): the
    // painted top sheen is GONE from the control buttons. It was the
    // rectangular slab still showing behind every control in beta108 —
    // not a blur (there was none left). The sheen's clip,
    // BorderRadius.circular(size/2) on an 18dp-tall box, did not follow
    // the button's circle: on the short box the radius clamps to a
    // stadium, so the white wash rendered full-width past the circle's
    // top corners, clearest above the centre transport buttons and
    // the bottom-row pills. Deleted, not reshaped — he asked for the
    // layer to go. The glass look is the fill and the hairline only.
    // (The modal sheet keeps its own top gloss: its clip matches the
    // panel it sits on, so it never overhangs.)
    if (!enabled) button = Opacity(opacity: .4, child: button);
    if (!showLabel) button = Tooltip(message: label, child: button);
    return Semantics(button: true, label: label, enabled: enabled, selected: selected, child: button);
  }
}

/// A circular arrow with the seconds it skips written inside it.
class BetterPlayerSkipGlyph extends StatelessWidget {
  const BetterPlayerSkipGlyph({
    required this.forward,
    required this.seconds,
    required this.color,
    this.size = 30,
    super.key,
  });

  final bool forward;
  final int seconds;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(
            forward ? PhosphorIconsRegular.arrowClockwise : PhosphorIconsRegular.arrowCounterClockwise,
            size: size,
            color: color,
          ),
          Padding(
            padding: EdgeInsets.only(top: size * .06),
            child: Text(
              '$seconds',
              style: TextStyle(
                color: color,
                fontSize: size * .3,
                fontWeight: FontWeight.w800,
                height: 1,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "LIVE", with a red dot, where a timeline would otherwise be.
class BetterPlayerLiveBadge extends StatelessWidget {
  const BetterPlayerLiveBadge({required this.label, this.dotColor = const Color(0xFFE50914), super.key});

  final String label;
  final Color dotColor;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(color: const Color(0x99000000), borderRadius: BorderRadius.circular(4)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
                height: 1.1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A glass panel rising from the bottom, for everything the player opens:
/// a title, a close button and whatever list it holds. The liquid-glass
/// look the app's sheets use — a solid dark panel, theme-primary
/// hairline, glossy top edge — restated here, since the package cannot
/// import the app's LiquidGlass; the values are kept identical. Beta108:
/// the sheet's sigma-3 blur is gone with the rest of the player blur
/// (Aadil, Nov 26 — no blur in the player at all); the panel keeps its
/// solid dark fill, drag handle and header. A dark panel whatever the
/// app's theme, as the panels it opens always sit over the video.
class BetterPlayerModalSheet extends StatelessWidget {
  const BetterPlayerModalSheet({required this.title, required this.child, this.subtitle, this.closeLabel, super.key});

  final String title;
  final String? subtitle;
  final String? closeLabel;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height;
    final reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    const radius = BorderRadius.vertical(top: Radius.circular(16));
    // Beta108: a solid dark panel — no blur behind the sheet anymore
    // (was a sigma-3 BackdropFilter over a 0.62-alpha fill).
    final Widget panel = Container(
      decoration: BoxDecoration(
        color: const Color(0xFF17181A),
        borderRadius: radius,
        // Beta91 item 4a: same as the glass control buttons — the
        // hairline follows the theme's primary (dynamic under
        // monochrome), not the hardcoded brand gold.
        border: Border.all(
          color:
              Theme.of(context).colorScheme.primary.withValues(alpha: 0.28),
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Glossy highlight along the top edge, as on the app's glass.
          if (!reduceMotion)
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: 18,
              child: _GlassSheen(borderRadius: radius),
            ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.24),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              BetterPlayerPanelHeader(title: title, subtitle: subtitle, closeLabel: closeLabel),
              Flexible(child: child),
            ],
          ),
        ],
      ),
    );
    return SafeArea(
      top: false,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 640, maxHeight: height * .9),
          child: panel,
        ),
      ),
    );
  }
}

/// A panel's heading: its title, a muted line under it, and a close button
/// at the end.
class BetterPlayerPanelHeader extends StatelessWidget {
  const BetterPlayerPanelHeader({required this.title, this.subtitle, this.closeLabel, super.key});

  final String title;
  final String? subtitle;
  final String? closeLabel;

  @override
  Widget build(BuildContext context) {
    final colors = BetterPlayerPanelColors.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(20, 10, 8, 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: colors.foreground, fontSize: 18, fontWeight: FontWeight.w700),
                ),
                if (subtitle?.isNotEmpty == true) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: colors.muted, fontSize: 13),
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            tooltip: closeLabel ?? MaterialLocalizations.of(context).closeButtonTooltip,
            color: colors.foreground,
            onPressed: () => Navigator.maybePop(context),
            icon: Icon(PhosphorIcons.x()),
          ),
        ],
      ),
    );
  }
}

/// A plain icon, muted, in a faint circle: for errors and empty lists.
class BetterPlayerIconSurface extends StatelessWidget {
  const BetterPlayerIconSurface({required this.icon, this.color, super.key});

  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final colors = BetterPlayerPanelColors.of(context);
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(color: colors.raised, shape: BoxShape.circle),
      child: Icon(icon, color: color ?? colors.secondary),
    );
  }
}

/// One option in a panel: a check at the start on the chosen one, the name,
/// and a muted detail. An async [onTap] shows a spinner until it is done.
class BetterPlayerSelectionTile extends StatefulWidget {
  const BetterPlayerSelectionTile({
    required this.title,
    required this.onTap,
    this.subtitle,
    this.selected = false,
    this.enabled = true,
    this.trailing,
    super.key,
  });

  final String title;
  final String? subtitle;
  final bool selected;
  final bool enabled;
  final FutureOr<void> Function()? onTap;
  final Widget? trailing;

  @override
  State<BetterPlayerSelectionTile> createState() => _BetterPlayerSelectionTileState();
}

class _BetterPlayerSelectionTileState extends State<BetterPlayerSelectionTile> {
  bool _loading = false;

  Future<void> _handleTap() async {
    final onTap = widget.onTap;
    if (_loading || onTap == null) return;
    setState(() => _loading = true);
    try {
      await onTap();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = BetterPlayerPanelColors.of(context);
    final titleColor = !widget.enabled
        ? colors.muted.withValues(alpha: .6)
        : widget.selected
        ? colors.foreground
        : colors.secondary;
    return Semantics(
      selected: widget.selected,
      button: true,
      child: Material(
        color: widget.selected ? colors.selectedFill : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.enabled && !_loading ? _handleTap : null,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(8, 8, 12, 8),
              child: Row(
                children: [
                  SizedBox(
                    width: 32,
                    child: widget.selected
                        ? Icon(PhosphorIcons.check(PhosphorIconsStyle.bold), size: 20, color: colors.foreground)
                        : null,
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          widget.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: titleColor,
                            fontSize: 15,
                            fontWeight: widget.selected ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                        if (widget.subtitle?.isNotEmpty == true) ...[
                          const SizedBox(height: 2),
                          Text(
                            widget.subtitle!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: colors.muted, fontSize: 12),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (_loading)
                    SizedBox.square(
                      key: const Key('better_player_selection_progress'),
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: colors.foreground),
                    )
                  else if (widget.trailing != null)
                    widget.trailing!,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A row in the player's More panel: a muted icon, the setting's name, its
/// current value and a chevron.
class BetterPlayerMenuRow extends StatelessWidget {
  const BetterPlayerMenuRow({required this.icon, required this.title, required this.onTap, this.value, super.key});

  final IconData icon;
  final String title;
  final String? value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = BetterPlayerPanelColors.of(context);
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 8, 8),
            child: Row(
              children: [
                Icon(icon, size: 22, color: colors.muted),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: colors.foreground, fontSize: 15, fontWeight: FontWeight.w500),
                  ),
                ),
                if (value?.isNotEmpty == true) ...[
                  const SizedBox(width: 12),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 180),
                    child: Text(
                      value!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: colors.muted, fontSize: 13),
                    ),
                  ),
                ],
                const SizedBox(width: 4),
                Icon(PhosphorIcons.caretRight(), size: 18, color: colors.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A heading over one column of a panel ("Audio", "Subtitles").
class BetterPlayerPanelSectionTitle extends StatelessWidget {
  const BetterPlayerPanelSectionTitle(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 12, 8),
      child: Text(
        title,
        style: TextStyle(
          color: BetterPlayerPanelColors.of(context).foreground,
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class BetterPlayerEmptyState extends StatelessWidget {
  const BetterPlayerEmptyState({required this.icon, required this.title, this.message, super.key});

  final IconData icon;
  final String title;
  final String? message;

  @override
  Widget build(BuildContext context) {
    final colors = BetterPlayerPanelColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          BetterPlayerIconSurface(icon: icon),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(color: colors.foreground, fontSize: 16, fontWeight: FontWeight.w600),
          ),
          if (message != null) ...[
            const SizedBox(height: 4),
            Text(
              message!,
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.muted, fontSize: 14),
            ),
          ],
        ],
      ),
    );
  }
}

/// Speeds as stops along a line, the chosen one a larger dot. Reads
/// left to right in every language, slowest first. Drag across the line to
/// move through the stops, or tap one.
class BetterPlayerSpeedSelector extends StatefulWidget {
  const BetterPlayerSpeedSelector({
    required this.speeds,
    required this.selected,
    required this.onSelected,
    required this.normalLabel,
    super.key,
  });

  final List<double> speeds;
  final double selected;
  final ValueChanged<double> onSelected;
  final String normalLabel;

  static String format(double speed) {
    final text = speed.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
    return '${text}x';
  }

  @override
  State<BetterPlayerSpeedSelector> createState() => _BetterPlayerSpeedSelectorState();
}

class _BetterPlayerSpeedSelectorState extends State<BetterPlayerSpeedSelector> {
  late double _selected = widget.selected;

  @override
  void didUpdateWidget(BetterPlayerSpeedSelector oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected) _selected = widget.selected;
  }

  void _select(double speed) {
    if (speed == _selected) return;
    setState(() => _selected = speed);
    widget.onSelected(speed);
  }

  void _selectAt(double dx, double width) {
    if (width <= 0 || widget.speeds.isEmpty) return;
    final index = (dx / width * widget.speeds.length).floor().clamp(0, widget.speeds.length - 1);
    _select(widget.speeds[index]);
  }

  @override
  Widget build(BuildContext context) {
    final colors = BetterPlayerPanelColors.of(context);
    return Directionality(
      textDirection: TextDirection.ltr,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final inset = constraints.maxWidth / (widget.speeds.length * 2);
          return SizedBox(
            height: 76,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (details) => _selectAt(details.localPosition.dx, constraints.maxWidth),
              onHorizontalDragStart: (details) => _selectAt(details.localPosition.dx, constraints.maxWidth),
              onHorizontalDragUpdate: (details) => _selectAt(details.localPosition.dx, constraints.maxWidth),
              child: Stack(
                children: [
                  Positioned(
                    left: inset,
                    right: inset,
                    top: 21,
                    height: 2,
                    child: ColoredBox(color: colors.track),
                  ),
                  Row(
                    children: [
                      for (final speed in widget.speeds)
                        Expanded(
                          child: Semantics(
                            button: true,
                            selected: speed == _selected,
                            label: speed == 1
                                ? '${BetterPlayerSpeedSelector.format(speed)} ${widget.normalLabel}'
                                : BetterPlayerSpeedSelector.format(speed),
                            onTap: () => _select(speed),
                            excludeSemantics: true,
                            child: KeyedSubtree(
                              key: ValueKey('better_player_speed_${BetterPlayerSpeedSelector.format(speed)}'),
                              child: Column(
                                children: [
                                  SizedBox(
                                    height: 44,
                                    child: Center(
                                      child: AnimatedContainer(
                                        duration: betterPlayerMotionDuration,
                                        width: speed == _selected ? 22 : 10,
                                        height: speed == _selected ? 22 : 10,
                                        decoration: BoxDecoration(
                                          color: speed == _selected ? colors.foreground : colors.muted,
                                          shape: BoxShape.circle,
                                          border: speed == _selected
                                              ? Border.all(color: colors.foreground.withValues(alpha: .35), width: 5)
                                              : null,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Text(
                                    speed == 1
                                        ? '${BetterPlayerSpeedSelector.format(speed)} (${widget.normalLabel})'
                                        : BetterPlayerSpeedSelector.format(speed),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: speed == _selected ? colors.foreground : colors.muted,
                                      fontSize: 13,
                                      fontWeight: speed == _selected ? FontWeight.w700 : FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// What a swipe or double tap just did: volume, brightness, or a seek.
class BetterPlayerGesturePill extends StatelessWidget {
  const BetterPlayerGesturePill({required this.icon, required this.label, this.value, super.key});

  final IconData icon;
  final String label;
  final double? value;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      label: label,
      child: DecoratedBox(
        // Beta110 item 6: the volume/brightness (and seek/hold-speed)
        // feedback pill is the app's glass pill now, not its own stock
        // black pill — the same near-clear fill and theme-accent
        // hairline every other player control uses (beta91 item 4a:
        // the hairline follows the theme primary — gold in the brand
        // theme, the dynamic colour when Material 3 theming is on).
        // The icon, label and slider stay white on it, as before.
        decoration: BoxDecoration(
          color: BetterPlayerColors.glassFill,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: Theme.of(context)
                .colorScheme
                .primary
                .withValues(alpha: 0.28),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: Colors.white, size: 22),
              const SizedBox(width: 10),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              if (value != null) ...[
                const SizedBox(width: 12),
                SizedBox(
                  width: 80,
                  child: LinearProgressIndicator(
                    value: value!.clamp(0, 1),
                    minHeight: 4,
                    borderRadius: BorderRadius.circular(99),
                    backgroundColor: Colors.white24,
                    color: Colors.white,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A small status pill across the top of the picture, the way streaming apps
/// say the connection dropped: out of the way of the centre controls, and
/// pushed down by [topOffset] so it clears the top bar while that is showing.
class BetterPlayerTopBanner extends StatelessWidget {
  const BetterPlayerTopBanner({
    required this.icon,
    required this.label,
    this.topOffset = 0,
    this.fontSize = 13,
    this.fontFamily,
    super.key,
  });

  final IconData icon;
  final String label;
  final double topOffset;
  final double fontSize;
  final String? fontFamily;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedPadding(
        duration: betterPlayerMotionDuration,
        curve: Curves.easeOut,
        padding: EdgeInsets.only(top: topOffset, left: 16, right: 16),
        child: Align(
          alignment: Alignment.topCenter,
          child: Semantics(
            liveRegion: true,
            label: label,
            excludeSemantics: true,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: fontSize * 36),
              child: DecoratedBox(
                decoration: BoxDecoration(color: const Color(0xD9000000), borderRadius: BorderRadius.circular(99)),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: fontSize * 1.1, vertical: fontSize * .55),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, color: Colors.white, size: fontSize * 1.35),
                      SizedBox(width: fontSize * .6),
                      Flexible(
                        child: Text(
                          label,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: fontSize,
                            fontFamily: fontFamily,
                            fontWeight: FontWeight.w600,
                            height: 1.25,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
