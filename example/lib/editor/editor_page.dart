import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:morphable_shape/morphable_shape.dart';

import '../layout.dart';
import '../presets.dart';
import '../shapes_page.dart';
import 'border_fields.dart';
import 'dart_code.dart';
import 'fields.dart';
import 'path_fields.dart';
import 'shape_canvas.dart';
import 'shape_fields.dart';

/// Changes every detail of a shape, with handles on the shape or in a panel.
class EditorPage extends StatefulWidget {
  const EditorPage({super.key, this.shape});

  /// The shape at the start. If it is null, it is a bubble.
  final Shape? shape;

  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage> {
  Size _size = const Size(280, 280);
  late Shape _shape = widget.shape ??
      presets(_size)['Bubble']!
          .copyWith(side: const BorderSide(color: Color(0xFF3F51B5), width: 8));
  double _grid = 1;
  int? _selectedNode;

  void _change(Shape shape) => setState(() => _shape = shape);

  /// Changes to another kind of shape with the same border.
  void _replace(Shape shape) => setState(() {
        _shape = shape.copyWith(side: _shape.side);
        _selectedNode = null;
      });

  void _resize(Size size) => setState(() => _size = Size(
      size.width.clamp(20, 1000).roundToDouble(),
      size.height.clamp(20, 1000).roundToDouble()));

  @override
  Widget build(BuildContext context) {
    final (fields, handles) = switch (_shape) {
      final PathShapeBorder shape => fieldsOfPath(shape, _size, _selectedNode),
      final shape => (fieldsOf(shape, _size), const <Handle<Shape>>[]),
    };
    final tabs = {
      'Basic': _buildBasics(),
      'Shape': _buildFields(fields),
      'Border': FieldList(fields: fieldsOfBorder(_shape), onChanged: _change),
      'Code': _buildCode(),
    };
    return DefaultTabController(
      length: tabs.length,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Editor'),
          actions: [
            TextButton.icon(
              icon: const Icon(Icons.play_arrow),
              label: const Text('Morph'),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                    builder: (_) => ShapesPage(shape: _shape, size: _size)),
              ),
            ),
          ],
        ),
        body: PanelLayout(
          panel: Column(
            children: [
              TabBar(tabs: [for (final name in tabs.keys) Tab(text: name)]),
              Expanded(
                child: TabBarView(
                  physics: const NeverScrollableScrollPhysics(),
                  children: [
                    for (final tab in tabs.values)
                      SingleChildScrollView(
                          padding: const EdgeInsets.all(16), child: tab),
                  ],
                ),
              ),
            ],
          ),
          child: ShapeCanvas(
            shape: _shape,
            size: _size,
            grid: _grid,
            handles: [
              for (final field in fields)
                if (field.handle case final handle?) handle,
              ...handles,
            ],
            onChanged: _change,
            onResized: _resize,
            onNodeSelected: (node) => setState(() => _selectedNode = node),
          ),
        ),
      ),
    );
  }

  Widget _buildBasics() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FieldList<VoidCallback>(
          fields: [
            NumberField('width', _size.width,
                (value) => () => _size = Size(value, _size.height),
                min: 20, max: 1000),
            NumberField('height', _size.height,
                (value) => () => _size = Size(_size.width, value),
                min: 20, max: 1000),
            NumberField('grid', _grid, (value) => () => _grid = value,
                min: 1, max: 50),
          ],
          onChanged: setState,
        ),
        const SizedBox(height: 8),
        ShapeGrid(onSelected: (name) => _replace(presets(_size)[name]!)),
      ],
    );
  }

  Widget _buildFields(ShapeFields fields) {
    final shape = _shape;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FieldList(fields: fields, onChanged: _change),
        const SizedBox(height: 8),
        if (shape is PathShapeBorder)
          const Text('Drag the points, or tap one to see its values.')
        else
          OutlinedButton(
            onPressed: () => _replace(PathShapeBorder(
                path: shape.generateOuterDynamicPath(Offset.zero & _size)
                  ..removeOverlappingNodes())),
            child: const Text('Turn into a path'),
          ),
      ],
    );
  }

  Widget _buildCode() {
    const json = JsonEncoder.withIndent('  ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (title, code) in [
          ('Dart', dartCodeOf(_shape)),
          ('JSON', json.convert(_shape.toJson())),
        ]) ...[
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(title),
            trailing: IconButton(
              tooltip: 'Copy',
              icon: const Icon(Icons.copy),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: code));
                ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('$title code copied')));
              },
            ),
          ),
          SelectableText(
            code,
            style: const TextStyle(
                fontFamily: 'monospace',
                fontFamilyFallback: ['Menlo', 'Consolas'],
                fontSize: 12),
          ),
        ],
      ],
    );
  }
}
