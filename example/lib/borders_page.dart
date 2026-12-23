import 'package:flutter/material.dart';
import 'package:morphable_shape/morphable_shape.dart';

import 'layout.dart';

/// Borders and shadows that only the shapes of this package can have.
class BordersPage extends StatelessWidget {
  const BordersPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const DemoPage(
      title: 'Borders and shadows',
      demos: {
        'Borders that are only drawn partly': UploadCard(),
        'Four different sides': Column(
          spacing: 12,
          children: [
            Notice('Your changes are saved.', Icons.check, Colors.green),
            Notice('You are offline. Your changes are sent later.',
                Icons.cloud_off, Colors.orange),
          ],
        ),
        'Inset shadows': RoomControls(),
      },
    );
  }
}

/// The gradient runs around the card, and the ring fills up, until everything
/// is uploaded.
class UploadCard extends StatelessWidget {
  const UploadCard({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    ShapeDecoration ring(Color color, double end) => ShapeDecoration(
          shape: CircleShapeBorder(
              side: DynamicBorderSide(
                  color: color,
                  width: 10,
                  endFraction: end,
                  strokeCap: StrokeCap.round)),
        );
    return TweenAnimationBuilder(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(seconds: 30),
      builder: (context, progress, _) => Container(
        padding: const EdgeInsets.all(20),
        decoration: ShapeDecoration(
          color: colors.surfaceContainerHigh,
          shape: RoundedRectangleShapeBorder(
            borderRadius: BorderRadius.circular(28),
            side: DynamicBorderSide(
              width: 5,
              gradient: const SweepGradient(
                  colors: [Colors.blue, Colors.pink, Colors.blue]),
              endFraction: progress < 1 ? 0.4 : 1,
              shiftFraction: progress * 10 % 1,
              strokeCap: StrokeCap.round,
            ),
          ),
        ),
        child: Row(
          spacing: 20,
          children: [
            Container(
              width: 80,
              height: 80,
              alignment: Alignment.center,
              decoration: ring(colors.outlineVariant, 1),
              foregroundDecoration: ring(colors.primary, progress),
              child: Text('${(progress * 100).round()} %'),
            ),
            Expanded(
              child: Text(progress < 1
                  ? 'Your pictures are being uploaded.'
                  : 'All pictures are uploaded.'),
            ),
          ],
        ),
      ),
    );
  }
}

/// A message with a thick line on the left.
class Notice extends StatelessWidget {
  const Notice(this.text, this.icon, this.color, {super.key});

  final String text;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final side = BorderSide(color: color);
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 16, 16, 16),
      decoration: ShapeDecoration(
        color: color.withValues(alpha: 0.12),
        shape: RoundedRectangleShapeBorder(
          borderRadius: BorderRadius.circular(12),
          borderSides: RectangleBorderSides.all(side)
              .copyWith(left: side.copyWith(width: 8)),
        ),
      ),
      child: Row(
        spacing: 16,
        children: [Icon(icon, color: color), Expanded(child: Text(text))],
      ),
    );
  }
}

/// Buttons that look pressed while they are on.
class RoomControls extends StatefulWidget {
  const RoomControls({super.key});

  @override
  State<RoomControls> createState() => _RoomControlsState();
}

class _RoomControlsState extends State<RoomControls> {
  static const _controls = [
    ('Light', Icons.lightbulb, CircleShapeBorder()),
    ('Music', Icons.music_note, PolygonShapeBorder(sides: 6, cornerRadius: 16)),
    (
      'Cooling',
      Icons.ac_unit,
      StarShapeBorder(
          corners: 6, insetFraction: 0.2, cornerRadius: 16, insetRadius: 16)
    ),
  ];

  final _on = {'Light'};

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isLight = colors.brightness == Brightness.light;
    final shadows = [
      const BoxShadow(
          color: Colors.black38, offset: Offset(5, 5), blurRadius: 10),
      BoxShadow(
          color: isLight ? Colors.white : Colors.white12,
          offset: const Offset(-5, -5),
          blurRadius: 10),
    ];
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        for (final (name, icon, shape) in _controls)
          AnimatedDecoratedShadowedShape(
            duration: const Duration(milliseconds: 300),
            shape: shape,
            shadows: _on.contains(name) ? null : shadows,
            insetShadows: _on.contains(name) ? shadows : null,
            decoration: BoxDecoration(color: colors.surfaceContainer),
            child: SizedBox.square(
              dimension: 88,
              child: IconButton(
                tooltip: name,
                isSelected: _on.contains(name),
                onPressed: () => setState(() {
                  if (!_on.remove(name)) _on.add(name);
                }),
                icon: Icon(icon),
              ),
            ),
          ),
      ],
    );
  }
}
