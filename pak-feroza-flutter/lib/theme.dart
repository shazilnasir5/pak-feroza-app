// Design tokens + shared widgets.
// Clean look: white cards, 1px light borders, navy headings,
// Excel-like tables with clear gridlines. Buttons, chips, search
// aur bottom navigation par premium Liquid Glass (2026-12-18 spec):
// real backdrop blur, translucent fill, delicate border, top sheen,
// soft shadow, pill shapes. Glass sirf buttons/nav par — cards aur
// tables saaf safed rehte hain. No red anywhere.
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import 'lang.dart';

class AppColors {
  static const pageBg = Color(0xFFF4F6F9);
  static const navy = Color(0xFF0A2A5E);
  static const navy2 = Color(0xFF123A7A);
  static const navyDeep = Color(0xFF07264E);
  static const heading = Color(0xFF0A2A5E);
  static const brand = Color(0xFF1E6FB8);

  /// Home reference dashboard ke neelay rang (bars/icons/tints).
  static const refBlue = Color(0xFF2F6BFF);
  static const refBlueLight = Color(0xFF7FB0FF);
  static const refTintBlue = Color(0xFFEEF4FF);
  static const refTintPeach = Color(0xFFFFF3E8);
  static const brand1 = Color(0xFF3089D3);
  static const brand2 = Color(0xFF1E6FB8);
  static const brand3 = Color(0xFF082E71);

  /// Bill cart mein abhi add hui line ki halki neeli highlight.
  static const newHighlight = Color(0xFFE8F0F9);
  static const accent = Color(0xFFF26A1B);
  static const accent2 = Color(0xFFF26A1B);
  static const teal = Color(0xFF29ABE2);
  static const ink = Color(0xFF1F2A3A);
  static const ink2 = Color(0xFF52637A);
  static const muted = Color(0xFF6B7A90);
  static const line = Color(0xFFD9E1EC);
  static const surface = Color(0xFFFFFFFF);
  static const wash = Color(0xFFF0F3F7);
  static const tableHead = Color(0xFFE8EEF5);
  // Legacy names kept for API compatibility — values are plain
  // neutral tones now (no peach/pastel anywhere).
  static const peachBg = Color(0xFFF0F3F7);
  static const peachPanel = Color(0xFFF7F9FC);
  static const zebra = Color(0xFFF7F9FC);
  static const blueBg = Color(0xFFE8EEF5);
  static const greenBg = Color(0xFFE6F2E9);
  static const ok = Color(0xFF1E8E3E);
  static const chipOrangeText = Color(0xFF9A6A00);
  static const chipBlueText = Color(0xFF123A7A);
  // Red kabhi nahi — baqaya/due/kharcha sab amber, mila hua green.
  static const bad = Color(0xFF9A6A00);
  static const warn = Color(0xFF9A6A00);

  // Flat "gradients" (same colour both stops) — legacy gradient
  // call sites render as plain solid fills.
  static const orangeGradient = LinearGradient(colors: [accent, accent]);
  static const navyGradient = LinearGradient(colors: [navy, navy]);
  static const frostGradient = LinearGradient(
    colors: [Colors.white, Colors.white],
  );

  static List<BoxShadow> get cardShadow => const [];
  static List<BoxShadow> get orangeGlow => const [];

  static BoxDecoration card({double radius = 10}) => BoxDecoration(
    color: surface,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: line),
  );
}

/// Heading style — build #10 Oswald, navy, saaf aur bara.
TextStyle oswaldStyle({
  double size = 18,
  Color color = AppColors.heading,
  FontWeight weight = FontWeight.w600,
}) {
  return TextStyle(
    fontFamily: 'Oswald',
    fontSize: size,
    fontWeight: weight,
    color: color,
    letterSpacing: 0.2,
  );
}

InputDecoration fieldDecoration({String? hint, IconData? icon}) {
  // Frosted glass field: translucent safed fill, gol konay, halki
  // border. Text field ke peeche live blur nahi (likhai saaf rahe).
  return InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(color: Color(0xFF8FA0B5), fontSize: 14.5),
    prefixIcon: icon == null
        ? null
        : Icon(icon, size: 20, color: AppColors.muted),
    filled: true,
    fillColor: Colors.white.withValues(alpha: 0.82),
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AppColors.line),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AppColors.line),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AppColors.navy2, width: 1.5),
    ),
  );
}

class AppTheme {
  static ThemeData light() {
    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: AppColors.pageBg,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.navy,
        brightness: Brightness.light,
      ),
      fontFamily: 'Roboto',
      canvasColor: Colors.white,
      dialogTheme: const DialogThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(20)),
          side: BorderSide(color: AppColors.line),
        ),
      ),
      // Popup menus: halka frosted safed (near-solid taake table ke
      // upar bhi text saaf rahe), gol konay, nazuk glass border
      // (1px halka navy — shared glass border jaisa).
      popupMenuTheme: PopupMenuThemeData(
        color: Colors.white.withValues(alpha: 0.96),
        surfaceTintColor: Colors.transparent,
        elevation: 10,
        shadowColor: const Color(0x260A2A5E),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: AppColors.navy.withValues(alpha: 0.14),
            width: 1,
          ),
        ),
        textStyle: const TextStyle(fontSize: 14, color: AppColors.ink),
      ),
      // Text buttons: frosted pill (glass look, bina live blur).
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.navy2,
          backgroundColor: Colors.white.withValues(alpha: 0.72),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.78)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
      ),
      // Elevated/Filled/Icon/Outlined buttons: shared frosted treatment.
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.white.withValues(alpha: 0.78),
          foregroundColor: AppColors.navy,
          elevation: 0,
          side: BorderSide(color: Colors.white.withValues(alpha: 0.82)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
          textStyle: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.navy.withValues(alpha: 0.88),
          foregroundColor: Colors.white,
          side: BorderSide(color: Colors.white.withValues(alpha: 0.30)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
          textStyle: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.navy,
          backgroundColor: Colors.white.withValues(alpha: 0.68),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.80)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
          textStyle: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: AppColors.navy2,
          backgroundColor: Colors.white.withValues(alpha: 0.72),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.82)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.navy,
        foregroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      dividerTheme: const DividerThemeData(color: AppColors.line, thickness: 1),
      textTheme: const TextTheme(
        bodyMedium: TextStyle(color: AppColors.ink),
        bodyLarge: TextStyle(color: AppColors.ink),
      ),
    );
  }
}

/// Desktop/laptop page wrapper: chaudi screen par content 1600px
/// tak mehdood kar ke center karta hai. Mobile par kuch nahi badalta.
class DesktopCenter extends StatelessWidget {
  final Widget child;
  const DesktopCenter({super.key, required this.child});

  static const double maxWidth = 1600;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 900) return child;
        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: maxWidth),
            child: child,
          ),
        );
      },
    );
  }
}

/// Customer ke naam ke pehle harf wala circle (khata list).
/// Naam se tay hota hai, is liye har customer ka rang hamesha same rehta hai.
Color avatarColorFor(String name) {
  const palette = [
    Color(0xFF123A7A),
    Color(0xFF1E6FB8),
    Color(0xFF2E7D32),
    Color(0xFF455A75),
    Color(0xFF0A2A5E),
    Color(0xFF00838F),
    Color(0xFF5D4037),
    Color(0xFF37474F),
  ];
  var h = 0;
  for (final c in name.codeUnits) {
    h = (h * 31 + c) % 997;
  }
  return palette[h % palette.length];
}

class CustomerAvatar extends StatelessWidget {
  final String name;
  final double size;
  const CustomerAvatar(this.name, {super.key, this.size = 42});

  @override
  Widget build(BuildContext context) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    final initials = parts.isEmpty
        ? '?'
        : (parts.length == 1 ? parts[0][0] : '${parts[0][0]}${parts[1][0]}')
              .toUpperCase();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: avatarColorFor(name),
        shape: BoxShape.circle,
      ),
      child: Text(
        initials,
        style: TextStyle(
          color: Colors.white,
          fontSize: size * 0.36,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class PageTitle extends StatelessWidget {
  final String text;
  final String? subtitle;
  const PageTitle(this.text, {super.key, this.subtitle});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(text, style: oswaldStyle(size: 24, weight: FontWeight.w600)),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(
              subtitle!,
              style: const TextStyle(fontSize: 13.5, color: AppColors.muted),
            ),
          ],
        ],
      ),
    );
  }
}

class CardTitle extends StatelessWidget {
  final String text;
  final IconData? icon;
  const CardTitle(this.text, {super.key, this.icon});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 20, color: AppColors.navy2),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(
              text,
              style: oswaldStyle(size: 17, weight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class FieldLabel extends StatelessWidget {
  final String text;
  const FieldLabel(this.text, {super.key});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 13,
          color: AppColors.ink2,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class Muted extends StatelessWidget {
  final String text;
  final double size;
  const Muted(this.text, {super.key, this.size = 13});
  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(fontSize: size, color: AppColors.ink2),
    );
  }
}

class EmptyText extends StatelessWidget {
  final String text;
  const EmptyText(this.text, {super.key});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Text(text, style: const TextStyle(color: AppColors.ink2)),
    );
  }
}

class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: padding,
      decoration: AppColors.card(),
      child: child,
    );
  }
}

/// Upar wali chhoti summary patti: sirf main numbers, chhota label
/// + bara saaf number. Table hamesha is ke neeche poori width par
/// aati hai — right side panel ya graph kabhi nahi.
class SummaryStrip extends StatelessWidget {
  final List<({String label, String value, Color? color})> items;

  /// false = bina card ke (kisi card ke andar use karne ke liye).
  final bool card;
  const SummaryStrip({super.key, required this.items, this.card = true});

  @override
  Widget build(BuildContext context) {
    Widget item(({String label, String value, Color? color}) it) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          it.label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: AppColors.muted,
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            it.value,
            maxLines: 1,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: it.color ?? AppColors.heading,
            ),
          ),
        ),
      ],
    );
    final body = LayoutBuilder(
      builder: (ctx, constraints) {
        final perRow = constraints.maxWidth >= 640
            ? items.length
            : (items.length <= 2 ? items.length : 2);
        final rows = <Widget>[];
        for (var i = 0; i < items.length; i += perRow) {
          final slice = items.sublist(i, (i + perRow).clamp(0, items.length));
          rows.add(
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var j = 0; j < slice.length; j++) ...[
                  if (j > 0)
                    Container(
                      width: 1,
                      height: 38,
                      margin: const EdgeInsets.symmetric(horizontal: 14),
                      color: AppColors.line,
                    ),
                  Expanded(child: item(slice[j])),
                ],
                // Aakhri row mein khaali jagah barabar rakho.
                for (var j = slice.length; j < perRow; j++) ...[
                  Container(
                    width: 1,
                    height: 38,
                    margin: const EdgeInsets.symmetric(horizontal: 14),
                    color: Colors.transparent,
                  ),
                  const Expanded(child: SizedBox()),
                ],
              ],
            ),
          );
          if (i + perRow < items.length) {
            rows.add(const SizedBox(height: 12));
          }
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: rows,
        );
      },
    );
    if (card) return AppCard(child: body);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.wash,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.line),
      ),
      child: body,
    );
  }
}

/// Saada empty state: halka icon + title + helper line + optional action.
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: const BoxDecoration(
              color: AppColors.wash,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 30, color: AppColors.navy2),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: oswaldStyle(size: 16, weight: FontWeight.w600),
          ),
          if (message != null) ...[
            const SizedBox(height: 4),
            Text(
              message!,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: AppColors.muted),
            ),
          ],
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 14),
            FrostButton(
              actionLabel!,
              kind: BtnKind.primary,
              icon: Icons.add,
              onPressed: onAction,
            ),
          ],
        ],
      ),
    );
  }
}

enum BtnKind { primary, danger, ghost }

// ---------- Liquid Glass ----------

/// Ek hi glass treatment har jagah: ClipRRect + BackdropFilter
/// (real blur) + translucent gradient fill + delicate border +
/// upar wali soft sheen (reflection) + soft shadow. [blur] 0 ho
/// to sirf frosted look (table rows jaisi busy jagah ke liye).
class GlassSurface extends StatelessWidget {
  final Widget child;
  final double radius;
  final List<Color> fill;
  final Color borderColor;
  final double blur;
  final Color shadowColor;
  final double sheenAlpha;
  const GlassSurface({
    super.key,
    required this.child,
    this.radius = 999,
    required this.fill,
    required this.borderColor,
    this.blur = 16,
    this.shadowColor = const Color(0x1F0A2A5E),
    this.sheenAlpha = 0.30,
  });

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    final glass = Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: fill,
        ),
        borderRadius: r,
        border: Border.all(color: borderColor),
      ),
      child: Stack(
        children: [
          // Upar wali reflection sheen — glass ki chamak.
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: r,
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.center,
                    colors: [
                      Colors.white.withValues(alpha: sheenAlpha),
                      Colors.white.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          child,
        ],
      ),
    );
    return Container(
      decoration: BoxDecoration(
        borderRadius: r,
        boxShadow: [
          BoxShadow(
            color: shadowColor,
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: r,
        child: blur > 0
            ? BackdropFilter(
                filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
                child: glass,
              )
            : glass,
      ),
    );
  }
}

/// Glass button ke liye halka press feedback: dabane par zara sa
/// chhota (scale 0.97), 140ms smooth. Bouncy nahi, elegant.
class _GlassPress extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  const _GlassPress({required this.child, required this.onTap});

  @override
  State<_GlassPress> createState() => _GlassPressState();
}

class _GlassPressState extends State<_GlassPress> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      child: GestureDetector(
        onTap: widget.onTap,
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapUp: enabled ? (_) => setState(() => _down = false) : null,
        onTapCancel: enabled ? () => setState(() => _down = false) : null,
        child: AnimatedScale(
          scale: _down ? 0.97 : 1.0,
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOut,
          child: widget.child,
        ),
      ),
    );
  }
}

/// Liquid Glass button: primary = orange glass, danger = navy
/// glass (red kabhi nahi), ghost = safed glass. Pill shape, real
/// blur, text hamesha saaf.
class FrostButton extends StatelessWidget {
  final String label;
  final BtnKind kind;
  final bool small;
  final bool block;
  final IconData? icon;
  final VoidCallback? onPressed;
  const FrostButton(
    this.label, {
    super.key,
    this.kind = BtnKind.ghost,
    this.small = false,
    this.block = false,
    this.icon,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final List<Color> fill;
    final Color fg;
    final Color border;
    final Color shadow;
    switch (kind) {
      case BtnKind.primary:
        fill = const [Color(0xE61B3A6B), Color(0xE60A2A5E)];
        fg = Colors.white;
        border = const Color(0x59FFFFFF);
        shadow = const Color(0x400A2A5E);
        break;
      case BtnKind.danger:
        fill = const [Color(0xE61B3A6B), Color(0xE60A2A5E)];
        fg = Colors.white;
        border = const Color(0x47FFFFFF);
        shadow = const Color(0x400A2A5E);
        break;
      case BtnKind.ghost:
        fill = const [Color(0xC7FFFFFF), Color(0x99FFFFFF)];
        fg = AppColors.heading;
        border = const Color(0xB3FFFFFF);
        shadow = const Color(0x1A0A2A5E);
        break;
    }
    final btn = _GlassPress(
      onTap: onPressed,
      child: GlassSurface(
        radius: 999,
        fill: enabled ? fill : const [Color(0xB3EEF2F7), Color(0x99EEF2F7)],
        borderColor: enabled ? border : AppColors.line,
        blur: enabled ? 16 : 0,
        shadowColor: enabled ? shadow : const Color(0x00000000),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: small ? 12 : 16,
            vertical: small ? 8 : 12,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: small ? 16 : 18,
                  color: enabled ? fg : AppColors.muted,
                ),
                const SizedBox(width: 7),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: small ? 13 : 15,
                    fontWeight: FontWeight.w700,
                    color: enabled ? fg : AppColors.muted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (block) {
      final wide = MediaQuery.of(context).size.width >= 900;
      if (wide) {
        return Align(
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: SizedBox(width: double.infinity, child: btn),
          ),
        );
      }
      return SizedBox(width: double.infinity, child: btn);
    }
    return btn;
  }
}

class SegControl<T> extends StatelessWidget {
  final List<(T, String)> options;
  final T value;
  final ValueChanged<T> onChanged;
  const SegControl({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return GlassSurface(
      radius: 16,
      fill: const [Color(0xBFFFFFFF), Color(0x8CFFFFFF)],
      borderColor: const Color(0xB3FFFFFF),
      blur: 14,
      shadowColor: const Color(0x140A2A5E),
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: Row(
          children: options.map((o) {
            final selected = o.$1 == value;
            return Expanded(
              child: GestureDetector(
                onTap: () => onChanged(o.$1),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOut,
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  alignment: Alignment.center,
                  decoration: selected
                      ? BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0xF21B3A6B), Color(0xF20A2A5E)],
                          ),
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(color: const Color(0x47FFFFFF)),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x330A2A5E),
                              blurRadius: 8,
                              offset: Offset(0, 3),
                            ),
                          ],
                        )
                      : BoxDecoration(borderRadius: BorderRadius.circular(13)),
                  child: Text(
                    o.$2,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: selected ? Colors.white : AppColors.ink,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}

/// Saada number block: chhota icon + 1-2 lafzon ka label + bara number.
class StatCard extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;
  final IconData? icon;
  final String? sub;
  final String? chip;
  final Color? chipBg;
  final Color? chipFg;

  /// Legacy flag — ab sab icon ek jaise plain hain (API barqarar).
  final bool peachIcon;
  const StatCard({
    super.key,
    required this.label,
    required this.value,
    this.valueColor,
    this.icon,
    this.sub,
    this.chip,
    this.chipBg,
    this.chipFg,
    this.peachIcon = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: AppColors.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 20, color: AppColors.navy2),
                const SizedBox(width: 7),
              ],
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.muted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: valueColor ?? AppColors.heading,
              ),
            ),
          ),
          if (chip != null || sub != null) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 3,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (chip != null) PlainChip(chip!, bg: chipBg, fg: chipFg),
                if (sub != null)
                  Text(
                    sub!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.muted,
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Plain chip: halka grey/blue background, navy text, chhota radius.
class PlainChip extends StatelessWidget {
  final String text;
  final Color? bg;
  final Color? fg;
  const PlainChip(this.text, {super.key, this.bg, this.fg});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: bg ?? AppColors.wash,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: AppColors.line),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: fg ?? AppColors.navy2,
        ),
      ),
    );
  }
}

class Pill extends StatelessWidget {
  final String text;
  final bool grey;
  final Color? bg;
  final Color? fg;
  const Pill(this.text, {super.key, this.bg, this.fg}) : grey = false;
  const Pill.grey(this.text, {super.key}) : grey = true, bg = null, fg = null;
  const Pill.green(this.text, {super.key})
    : grey = false,
      bg = AppColors.greenBg,
      fg = AppColors.ok;
  const Pill.orange(this.text, {super.key})
    : grey = false,
      bg = AppColors.wash,
      fg = AppColors.warn;
  const Pill.blue(this.text, {super.key})
    : grey = false,
      bg = AppColors.blueBg,
      fg = AppColors.chipBlueText;

  @override
  Widget build(BuildContext context) {
    return PlainChip(
      text,
      bg: bg ?? (grey ? AppColors.wash : AppColors.blueBg),
      fg: fg ?? (grey ? AppColors.ink2 : AppColors.chipBlueText),
    );
  }
}

/// Saada bottom sheet: safed surface, halki border.
Future<T?> showAppModal<T>(BuildContext context, Widget child) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    barrierColor: Colors.black.withValues(alpha: 0.25),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
      side: BorderSide(color: AppColors.line),
    ),
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(child: child),
    ),
  );
}

Future<bool> askConfirm(BuildContext context, String title, String body) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title, style: oswaldStyle(size: 18)),
      content: Text(body),
      actions: [
        FrostButton(
          trc('common_cancel'),
          small: true,
          onPressed: () => Navigator.of(ctx).pop(false),
        ),
        FrostButton(
          trc('common_confirm'),
          small: true,
          kind: BtnKind.danger,
          onPressed: () => Navigator.of(ctx).pop(true),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// Chrome/Excel jaisi tabs ki patti: har tab upar se gol (rounded
/// top), active tab navy, baqi safed border ke saath. Aakhir mein
/// "+" button (nayi tab = naya customer/product/banda).
class ChromeTabs extends StatelessWidget {
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelect;
  final VoidCallback? onAdd;
  final String addTooltip;
  const ChromeTabs({
    super.key,
    required this.labels,
    required this.selected,
    required this.onSelect,
    this.onAdd,
    this.addTooltip = 'Add',
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < labels.length; i++)
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: _ChromeTab(
                  label: labels[i],
                  active: i == selected,
                  onTap: () => onSelect(i),
                ),
              ),
            if (onAdd != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 4, left: 4),
                child: Tooltip(
                  message: addTooltip,
                  child: InkWell(
                    onTap: onAdd,
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.white.withValues(alpha: 0.85),
                            Colors.white.withValues(alpha: 0.6),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: AppColors.line),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.add, size: 16, color: AppColors.navy),
                          SizedBox(width: 4),
                          Text(
                            'New',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.navy,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ChromeTab extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;
  const _ChromeTab({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // Active: navy glass (gradient + sheen border). Baqi: safed glass.
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 200),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            gradient: active
                ? const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xF21B3A6B), Color(0xF20A2A5E)],
                  )
                : LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.white.withValues(alpha: 0.85),
                      Colors.white.withValues(alpha: 0.6),
                    ],
                  ),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
            border: Border.all(
              color: active
                  ? Colors.white.withValues(alpha: 0.25)
                  : AppColors.line,
            ),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: active ? FontWeight.w700 : FontWeight.w600,
              color: active ? Colors.white : AppColors.ink,
            ),
          ),
        ),
      ),
    );
  }
}

/// Excel jaisi table: halki header patti (navy text), saaf
/// gridlines (har cell ki border), aakhir mein total wali footer
/// row. Chaudi table mobile par horizontal scroll hoti hai taake
/// headers hamesha dikhen.
class ExcelTable extends StatelessWidget {
  final List<String> headers;
  final List<List<String>> rows;
  final List<String>? footer;
  final List<int>? flexes;
  final Set<int> numericCols;
  final ValueChanged<int>? onRowTap;
  const ExcelTable({
    super.key,
    required this.headers,
    required this.rows,
    this.footer,
    this.flexes,
    this.numericCols = const {},
    this.onRowTap,
  });

  int _flex(int i) => (flexes != null && i < flexes!.length) ? flexes![i] : 1;

  Widget _cell(
    String text,
    int col, {
    bool header = false,
    bool bold = false,
    bool last = false,
  }) {
    return Expanded(
      flex: _flex(col),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          border: Border(
            right: last
                ? BorderSide.none
                : const BorderSide(color: AppColors.line),
          ),
        ),
        child: Text(
          text,
          textAlign: header
              ? TextAlign.center
              : (numericCols.contains(col) ? TextAlign.right : TextAlign.left),
          style: TextStyle(
            fontSize: header ? 13 : 13.5,
            fontWeight: header
                ? FontWeight.w700
                : (bold ? FontWeight.w700 : FontWeight.w500),
            color: header
                ? AppColors.heading
                : (bold ? AppColors.heading : AppColors.ink),
          ),
        ),
      ),
    );
  }

  Widget _table() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            decoration: const BoxDecoration(
              color: AppColors.tableHead,
              border: Border(bottom: BorderSide(color: AppColors.line)),
            ),
            child: Row(
              children: [
                for (var c = 0; c < headers.length; c++)
                  _cell(
                    headers[c],
                    c,
                    header: true,
                    last: c == headers.length - 1,
                  ),
              ],
            ),
          ),
          for (var r = 0; r < rows.length; r++)
            InkWell(
              onTap: onRowTap == null ? null : () => onRowTap!(r),
              child: Container(
                decoration: BoxDecoration(
                  color: r.isOdd ? AppColors.zebra : Colors.white,
                  border: Border(
                    top: BorderSide(
                      color: r == 0 ? Colors.transparent : AppColors.line,
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    for (var c = 0; c < headers.length; c++)
                      _cell(
                        c < rows[r].length ? rows[r][c] : '',
                        c,
                        last: c == headers.length - 1,
                      ),
                  ],
                ),
              ),
            ),
          if (footer != null)
            Container(
              decoration: const BoxDecoration(
                color: AppColors.wash,
                border: Border(
                  top: BorderSide(color: AppColors.navy2, width: 1.2),
                ),
              ),
              child: Row(
                children: [
                  for (var c = 0; c < headers.length; c++)
                    _cell(
                      c < footer!.length ? footer![c] : '',
                      c,
                      bold: true,
                      last: c == headers.length - 1,
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final minWidth = headers.length * 105.0;
        if (constraints.maxWidth.isFinite && constraints.maxWidth < minWidth) {
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(width: minWidth, child: _table()),
          );
        }
        return _table();
      },
    );
  }
}

// ---------- Shared widgets (simple build #10 style) ----------

/// Liquid Glass chip — packaging selector, filter chips waghera.
/// Selected = navy glass, warna safed glass. Pill shape.
class FrostChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  const FrostChip({
    super.key,
    required this.label,
    this.selected = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return _GlassPress(
      onTap: onTap,
      child: GlassSurface(
        radius: 999,
        fill: selected
            ? const [Color(0xE61B3A6B), Color(0xE60A2A5E)]
            : const [Color(0xC7FFFFFF), Color(0x99FFFFFF)],
        borderColor: selected
            ? const Color(0x47FFFFFF)
            : const Color(0xB3FFFFFF),
        blur: 12,
        shadowColor: selected
            ? const Color(0x330A2A5E)
            : const Color(0x140A2A5E),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : AppColors.ink,
            ),
          ),
        ),
      ),
    );
  }
}

/// Chhota glass icon button (edit/delete waghera). Table rows mein
/// bohot saare hote hain, is liye yahan frosted look hai (live blur
/// nahi) — dikhne mein waisa hi, scroll smooth rehta hai.
class GlassIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final String? tooltip;
  final Color? color;
  const GlassIconButton(
    this.icon, {
    super.key,
    this.onTap,
    this.tooltip,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final btn = _GlassPress(
      onTap: onTap,
      child: GlassSurface(
        radius: 12,
        fill: const [Color(0xD9FFFFFF), Color(0xB3FFFFFF)],
        borderColor: const Color(0xCCFFFFFF),
        blur: 0,
        shadowColor: const Color(0x140A2A5E),
        child: SizedBox(
          width: 36,
          height: 36,
          child: Icon(icon, size: 18, color: color ?? AppColors.navy2),
        ),
      ),
    );
    if (tooltip == null) return btn;
    return Tooltip(message: tooltip!, child: btn);
  }
}

/// Chhota Rs format chart chips ke liye: 1500 -> 1.5k, 250000 -> 2.5L.
String compactRs(double v) {
  final a = v.abs();
  String trim(double x) =>
      x == x.roundToDouble() ? '${x.toInt()}' : x.toStringAsFixed(1);
  if (a >= 100000) return '${trim(v / 100000)}L';
  if (a >= 1000) return '${trim(v / 1000)}k';
  return '${v.round()}';
}

/// Bar chart: neelay bars, sab se bara navy, upar value text.
/// Fixed-height bars — koi OverflowBox nahi (layout safe).
class MiniBarChart extends StatelessWidget {
  final List<double> values;
  final double height;
  final List<String>? labels;
  final String Function(double)? formatValue;
  const MiniBarChart({
    super.key,
    required this.values,
    this.height = 90,
    this.labels,
    this.formatValue,
  });

  @override
  Widget build(BuildContext context) {
    if (values.isEmpty) return SizedBox(height: height);
    var maxV = 0.0;
    var maxI = 0;
    for (var i = 0; i < values.length; i++) {
      if (values[i] > maxV) {
        maxV = values[i];
        maxI = i;
      }
    }
    final fmt = formatValue ?? (v) => 'Rs ${compactRs(v)}';
    final labelH = labels != null ? 20.0 : 0.0;
    final chartH = height - labelH;
    const valueH = 18.0;
    final barMax = chartH - valueH - 4;
    return SizedBox(
      height: height,
      child: Column(
        children: [
          SizedBox(
            height: chartH,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < values.length; i++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          SizedBox(
                            height: valueH,
                            child: i == maxI && maxV > 0
                                ? Text(
                                    fmt(maxV),
                                    maxLines: 1,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.heading,
                                    ),
                                  )
                                : null,
                          ),
                          Container(
                            height: maxV <= 0
                                ? 4
                                : (4 + (barMax - 4) * (values[i] / maxV)),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: i == maxI && maxV > 0
                                    ? const [
                                        Color(0xFF1B3A6B),
                                        Color(0xFF0A2A5E),
                                      ]
                                    : const [
                                        Color(0xFF7FB0FF),
                                        Color(0xFF2F6BFF),
                                      ],
                              ),
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(5),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (labels != null)
            SizedBox(
              height: labelH,
              child: Row(
                children: [
                  for (var i = 0; i < values.length; i++)
                    Expanded(
                      child: Text(
                        i < labels!.length ? labels![i] : '',
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.muted,
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class StatTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;
  final VoidCallback? onTap;
  final String? chip;
  final String? sub;
  final bool peachIcon;
  const StatTile({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
    this.onTap,
    this.chip,
    this.sub,
    this.peachIcon = false,
  });

  @override
  Widget build(BuildContext context) {
    final tile = GlassSurface(
      radius: 12,
      fill: const [Color(0xD9FFFFFF), Color(0xA6FFFFFF)],
      borderColor: const Color(0xCCFFFFFF),
      blur: 12,
      shadowColor: const Color(0x1A0A2A5E),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              children: [
                Icon(icon, size: 20, color: AppColors.navy2),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.muted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: valueColor ?? AppColors.heading,
                ),
              ),
            ),
            if (chip != null || sub != null) ...[
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 3,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (chip != null) PlainChip(chip!),
                  if (sub != null)
                    Text(
                      sub!,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.muted,
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: onTap == null ? tile : _GlassPress(onTap: onTap, child: tile),
      ),
    );
  }
}

/// Home ka section tile: saada icon, bold naam, chhoti subtitle.
class SectionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final String? subtitle;
  final bool peachIcon;
  const SectionTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.subtitle,
    this.peachIcon = false,
  });

  @override
  Widget build(BuildContext context) {
    final tile = GlassSurface(
      radius: 12,
      fill: const [Color(0xD9FFFFFF), Color(0xA6FFFFFF)],
      borderColor: const Color(0xCCFFFFFF),
      blur: 12,
      shadowColor: const Color(0x1A0A2A5E),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 32, color: AppColors.navy2),
            const SizedBox(height: 9),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.heading,
              ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 2),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: AppColors.muted),
              ),
            ],
          ],
        ),
      ),
    );
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: _GlassPress(onTap: onTap, child: tile),
      ),
    );
  }
}

/// Saada search field: safed, halki border, chhota radius.
class SearchField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String>? onChanged;
  const SearchField({
    super.key,
    required this.controller,
    required this.hint,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    // Liquid Glass search pill: gol, translucent, halki border.
    return TextField(
      controller: controller,
      onChanged: onChanged,
      style: const TextStyle(fontSize: 15, color: AppColors.ink),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: Color(0xFF8FA0B5), fontSize: 15),
        prefixIcon: const Icon(Icons.search, size: 20, color: AppColors.muted),
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.82),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(999),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.7)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(999),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.7)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(999),
          borderSide: const BorderSide(color: AppColors.navy2, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(vertical: 13),
      ),
    );
  }
}

/// Screen ke upar wali patti: bara title + subtitle + (optional)
/// back button.
class ScreenHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final bool showBack;
  final List<Widget> actions;
  const ScreenHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.showBack = false,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showBack)
            Padding(
              padding: const EdgeInsets.only(right: 10, top: 2),
              child: InkWell(
                onTap: () => Navigator.of(context).maybePop(),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.line),
                  ),
                  child: const Icon(
                    Icons.arrow_back,
                    size: 20,
                    color: AppColors.navy,
                  ),
                ),
              ),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: oswaldStyle(size: 24, weight: FontWeight.w600),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: const TextStyle(
                      fontSize: 13.5,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (actions.isNotEmpty)
            Flexible(
              child: Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: actions,
              ),
            ),
        ],
      ),
    );
  }
}
