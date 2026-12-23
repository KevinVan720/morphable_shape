import 'package:flutter/material.dart';
import 'package:morphable_shape/morphable_shape.dart';

import 'layout.dart';

const _picture = AssetImage('assets/images/Icon-512.png');

/// Widgets of Flutter with the shapes of this package.
class WidgetsPage extends StatelessWidget {
  const WidgetsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const DemoPage(
      title: 'Widgets',
      demos: {
        'A card with chips and buttons': StickerCard(),
        'Bubbles in a chat': Column(
          spacing: 12,
          children: [
            Message(child: Text('My stickers have arrived!')),
            Message(child: Image(image: _picture, height: 120)),
            Message(isMine: true, child: Text('Great! Which shape is it?')),
            Message(child: Text('The wavy one. It was not easy to decide.')),
          ],
        ),
      },
    );
  }
}

/// A picture that is cut out in the shape of the selected chip.
class StickerCard extends StatefulWidget {
  const StickerCard({super.key});

  @override
  State<StickerCard> createState() => _StickerCardState();
}

class _StickerCardState extends State<StickerCard> {
  static const _shapes = <String, OutlinedBorder>{
    'Wavy': StarShapeBorder(
        corners: 10, insetFraction: 0.12, cornerRadius: 20, insetRadius: 20),
    'Hexagon': PolygonShapeBorder(sides: 6, cornerRadius: 24),
    'Ticket': RectangleShapeBorder(
        borderRadius: BorderRadius.all(Radius.circular(32)),
        cornerStyles: RectangleCornerStyles.all(CornerStyle.concave)),
  };

  /// Round, but with cut corners while a button is pressed or hovered.
  static final _buttonShape = WidgetStateProperty<OutlinedBorder>.fromMap({
    WidgetState.pressed | WidgetState.hovered: const RectangleShapeBorder(
        borderRadius: BorderRadius.all(Radius.circular(10)),
        cornerStyles: RectangleCornerStyles.all(CornerStyle.straight)),
    WidgetState.any: const StadiumBorder(),
  });

  String _selected = 'Wavy';

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      shape: const RectangleShapeBorder(
          borderRadius: BorderRadius.all(Radius.circular(20)),
          cornerStyles: RectangleCornerStyles.only(
              topRight: CornerStyle.concave, bottomLeft: CornerStyle.concave)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          spacing: 16,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeInOut,
              width: 200,
              height: 200,
              decoration: ShapeDecoration(
                color: Colors.white,
                image: const DecorationImage(image: _picture),
                shadows: kElevationToShadow[4],
                shape: _shapes[_selected]!.copyWith(
                    side: const BorderSide(color: Colors.white, width: 8)),
              ),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final MapEntry(key: name, value: shape) in _shapes.entries)
                  ChoiceChip(
                    label: Text(name),
                    selected: name == _selected,
                    onSelected: (_) => setState(() => _selected = name),
                    shape: name == _selected
                        ? shape
                        : const RoundedRectangleShapeBorder(
                            borderRadius: BorderRadius.all(Radius.circular(8))),
                  ),
              ],
            ),
            Wrap(
              spacing: 16,
              runSpacing: 8,
              children: [
                OutlinedButton(
                  onPressed: () {},
                  style: ButtonStyle(shape: _buttonShape),
                  child: const Text('Share'),
                ),
                FilledButton(
                  onPressed: () {},
                  style: ButtonStyle(shape: _buttonShape),
                  child: const Text('Add to cart'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A message of a chat. The arrow of its bubble points at the one who wrote it,
/// no matter how long the message is.
class Message extends StatelessWidget {
  const Message({super.key, this.isMine = false, required this.child});

  final bool isMine;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      textDirection: isMine ? TextDirection.rtl : TextDirection.ltr,
      crossAxisAlignment: CrossAxisAlignment.end,
      spacing: 4,
      children: [
        CircleAvatar(child: Text(isMine ? 'Me' : 'Jo')),
        Flexible(
          child: ClipPath.shape(
            shape: BubbleShapeBorder(
                edge: isMine ? ShapeSide.right : ShapeSide.left,
                cornerRadius: 14,
                arrowHeight: 10,
                arrowWidth: 12,
                // This is where the middle of the avatar is.
                arrowCenterFraction: 1,
                arrowOffset: -20),
            child: Container(
              color: isMine
                  ? colors.primaryContainer
                  : colors.surfaceContainerHighest,
              // The arrow takes some of the space.
              padding: EdgeInsets.fromLTRB(
                  isMine ? 14 : 24, 10, isMine ? 24 : 14, 10),
              child: child,
            ),
          ),
        ),
        const SizedBox(width: 40),
      ],
    );
  }
}
