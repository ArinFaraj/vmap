import 'package:material_ui/material_ui.dart';

import 'looks.dart';
import 'places.dart';
import 'quakes.dart';

/// What the controls lie on. It is opaque: a blur of the map under it would
/// be drawn again with every frame.
class Surface extends StatelessWidget {
  const Surface({required this.child, this.radius = 24, super.key});

  final Widget child;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final ink = Tones.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: ink.shadow,
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: ink.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: BorderSide(color: ink.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: child,
      ),
    );
  }
}

class RoundButton extends StatelessWidget {
  const RoundButton({
    required this.label,
    required this.onTap,
    this.icon,
    this.text,
    super.key,
  });

  final String label;
  final IconData? icon;
  final String? text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ink = Tones.of(context);
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Surface(
        radius: 24,
        child: InkWell(
          onTap: onTap,
          child: SizedBox.square(
            dimension: 46,
            child: Center(
              child: icon != null
                  ? Icon(icon, size: 21, color: ink.text)
                  : Text(
                      text!,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: ink.text,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class Pill extends StatelessWidget {
  const Pill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    super.key,
  });

  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ink = Tones.of(context);
    final color = selected ? ink.onAccent : ink.text;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? ink.accent : ink.fill,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 44,
            child: Padding(
              padding: EdgeInsets.only(left: icon == null ? 16 : 12, right: 16),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon case final icon?) ...[
                    Icon(icon, size: 18, color: color),
                    const SizedBox(width: 7),
                  ],
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: color,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class PlacesCard extends StatefulWidget {
  const PlacesCard({required this.at, required this.onPick, super.key});

  final Place at;
  final ValueChanged<Place> onPick;

  @override
  State<PlacesCard> createState() => _PlacesCardState();
}

class _PlacesCardState extends State<PlacesCard> {
  final _keys = {for (final place in places) place: GlobalKey()};

  @override
  void initState() {
    super.initState();
    _show(Duration.zero);
  }

  @override
  void didUpdateWidget(PlacesCard old) {
    super.didUpdateWidget(old);
    if (old.at != widget.at) _show(const Duration(milliseconds: 250));
  }

  void _show(Duration duration) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final pill = _keys[widget.at]?.currentContext;
        if (pill == null) return;
        Scrollable.ensureVisible(pill, alignment: 0.5, duration: duration);
      });

  @override
  Widget build(BuildContext context) {
    final ink = Tones.of(context);
    return Surface(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.at.title,
                  style: TextStyle(
                    fontSize: 18,
                    height: 1.2,
                    letterSpacing: -0.3,
                    fontWeight: FontWeight.w700,
                    color: ink.text,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  widget.at.line,
                  style: TextStyle(fontSize: 14, height: 1.35, color: ink.soft),
                ),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Row(
              children: [
                for (final (i, place) in places.indexed) ...[
                  if (i > 0) const SizedBox(width: 6),
                  Pill(
                    key: _keys[place],
                    label: place.name,
                    icon: place.icon,
                    selected: place == widget.at,
                    onTap: () => widget.onPick(place),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class MapPanel extends StatelessWidget {
  const MapPanel({
    required this.look,
    required this.language,
    required this.quakes,
    required this.onLook,
    required this.onLanguage,
    required this.onQuakes,
    required this.onOpen,
    required this.onClose,
    super.key,
  });

  final Look look;
  final String language;
  final Quakes quakes;
  final ValueChanged<Look> onLook;
  final ValueChanged<String> onLanguage;
  final ValueChanged<Quakes> onQuakes;
  final ValueChanged<String> onOpen;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final ink = Tones.of(context);
    return Surface(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Map',
                    style: TextStyle(
                      fontSize: 18,
                      letterSpacing: -0.3,
                      fontWeight: FontWeight.w700,
                      color: ink.text,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: onClose,
                  tooltip: 'Close',
                  icon: Icon(Icons.close_rounded, size: 22, color: ink.soft),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                for (final (i, l) in Look.values.indexed) ...[
                  if (i > 0) const SizedBox(width: 10),
                  Expanded(
                    child: _Swatch(
                      look: l,
                      selected: l == look,
                      onTap: () => onLook(l),
                    ),
                  ),
                ],
              ],
            ),
            const _Heading('Names'),
            _Choices(
              values: languages.keys.toList(),
              selected: language,
              label: (l) => l,
              onPick: onLanguage,
            ),
            const _Heading('Earthquakes'),
            _Choices(
              values: Quakes.values,
              selected: quakes,
              label: (q) => switch (q) {
                Quakes.none => 'Off',
                Quakes.heat => 'Heat',
                Quakes.clusters => 'Clusters',
              },
              onPick: onQuakes,
            ),
            const SizedBox(height: 18),
            Divider(height: 1, color: ink.line),
            const SizedBox(height: 8),
            for (final (label, address) in links)
              InkWell(
                onTap: () => onOpen(address),
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  height: 44,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          label,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: ink.text,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.arrow_outward_rounded,
                        size: 18,
                        color: ink.soft,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

const links = [
  ('Side by side with MapLibre', 'compare/compare.html'),
  ('Source on GitHub', 'https://github.com/ArinFaraj/vmap'),
  ('Package on pub.dev', 'https://pub.dev/packages/vmap'),
];

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.look,
    required this.selected,
    required this.onTap,
  });

  final Look look;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ink = Tones.of(context);
    final [ground, mark] = look.swatch;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Column(
          children: [
            Container(
              height: 52,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: selected ? ink.accent : ink.line,
                  width: selected ? 2 : 1,
                ),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [ground, ground, mark, mark],
                  stops: const [0, 0.58, 0.58, 1],
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              look.label,
              maxLines: 1,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? ink.text : ink.soft,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 8),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: Tones.of(context).soft,
      ),
    ),
  );
}

class _Choices<T> extends StatelessWidget {
  const _Choices({
    required this.values,
    required this.selected,
    required this.label,
    required this.onPick,
  });

  final List<T> values;
  final T selected;
  final String Function(T) label;
  final ValueChanged<T> onPick;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      for (final v in values)
        Pill(label: label(v), selected: v == selected, onTap: () => onPick(v)),
    ],
  );
}
