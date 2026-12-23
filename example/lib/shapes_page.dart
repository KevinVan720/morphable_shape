import 'package:flutter/material.dart';
import 'package:morphable_shape/morphable_shape.dart';

import 'editor/fields.dart';
import 'layout.dart';
import 'presets.dart';

/// Shows many shapes, and a large one that morphs into the one that was tapped
/// last, also if the morph before it isn't over yet.
class ShapesPage extends StatefulWidget {
  const ShapesPage({super.key, this.shape, this.size = const Size(300, 300)});

  /// A shape of the editor. It morphs into the others and back.
  final MorphableShapeBorder? shape;

  final Size size;

  @override
  State<ShapesPage> createState() => _ShapesPageState();
}

class _ShapesPageState extends State<ShapesPage> {
  String _selected = 'Star';

  /// The shape before it. Without a name, it is always the one of the editor.
  late String? _previous = widget.shape == null ? 'Circle' : null;

  late bool _repeat = widget.shape != null;
  bool _isGoingBack = false;
  bool _showPoints = false;
  double _seconds = 1;

  void _select(String name) => setState(() {
        if (_previous != null && name != _selected) _previous = _selected;
        _selected = name;
        _isGoingBack = false;
      });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final ShapesPage(:shape, :size) = widget;
    final name = _isGoingBack ? _previous : _selected;
    final side = shape?.side ?? BorderSide(color: colors.primary, width: 6);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Shapes'),
        // Only the panel scrolls, not what is right below the app bar.
        notificationPredicate: (_) => false,
      ),
      body: PanelLayout(
        panel: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            FieldList<VoidCallback>(
              fields: [
                NumberField(
                    'seconds', _seconds, (value) => () => _seconds = value,
                    min: 1, max: 10),
                SwitchField('repeat', _repeat,
                    (value) => () => _repeat = _isGoingBack = value),
                SwitchField('showPoints', _showPoints,
                    (value) => () => _showPoints = value),
              ],
              onChanged: setState,
            ),
            const SizedBox(height: 8),
            ShapeGrid(selected: _selected, onSelected: _select),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: FittedBox(
            child: TweenAnimationBuilder(
              tween: MorphableShapeBorderTween(
                  begin: shape,
                  end: name == null
                      ? shape
                      : presets(size)[name]!.copyWith(side: side)),
              duration: Duration(milliseconds: (_seconds * 1000).toInt()),
              curve: Curves.easeInOut,
              onEnd: () =>
                  setState(() => _isGoingBack = _repeat && !_isGoingBack),
              builder: (context, shape, _) => Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: size.width,
                    height: size.height,
                    decoration: ShapeDecoration(
                        color: colors.primaryContainer, shape: shape!),
                  ),
                  if (_showPoints) ..._buildPoints(shape, colors.tertiary),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildPoints(MorphableShapeBorder shape, Color color) {
    final path = shape.generateOuterDynamicPath(Offset.zero & widget.size);
    final radius = widget.size.longestSide / 80;
    return [
      for (final DynamicNode(:position, :prev, :next) in path.nodes)
        for (final point in [prev, next, position])
          if (point != null)
            Positioned.fromRect(
              rect: Rect.fromCircle(
                  center: point,
                  radius: point == position ? radius : radius / 2),
              child: CircleAvatar(backgroundColor: color),
            ),
    ];
  }
}
