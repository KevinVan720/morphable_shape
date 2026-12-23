import 'package:flutter/material.dart';
import 'package:morphable_shape/morphable_shape.dart';

import 'borders_page.dart';
import 'editor/editor_page.dart';
import 'shapes_page.dart';
import 'widgets_page.dart';

void main() => runApp(const ExampleApp());

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    const seed = Colors.indigo;
    return MaterialApp(
      title: 'morphable_shape',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: seed),
      darkTheme: ThemeData(colorSchemeSeed: seed, brightness: Brightness.dark),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static const _shapes = <ShapeBorder>[
    BubbleShapeBorder(cornerRadius: 40, arrowHeight: 24, arrowWidth: 40),
    StarShapeBorder(corners: 5, cornerRadius: 20, insetRadius: 10),
    // Shapes of Flutter can morph too.
    StadiumBorder(),
    ArrowShapeBorder(arrowHeightFraction: 0.5, tailWidthFraction: 0.5),
    PolygonShapeBorder(sides: 6, cornerRadius: 24),
  ];

  static const _pages = [
    ('Shapes', 'All kinds, and how they morph', ShapesPage()),
    ('Widgets', 'Buttons, a card, chips and bubbles', WidgetsPage()),
    ('Borders and shadows', 'Gradients, rings and more', BordersPage()),
    ('Editor', 'Make your own and copy the code', EditorPage()),
  ];

  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                children: [
                  GestureDetector(
                    onTap: () =>
                        setState(() => _index = (_index + 1) % _shapes.length),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 600),
                      curve: Curves.easeInOut,
                      width: 200,
                      height: 200,
                      alignment: Alignment.center,
                      decoration: ShapeDecoration(
                          color: colors.primary, shape: _shapes[_index]),
                      child: Text('Tap me',
                          style: TextStyle(color: colors.onPrimary)),
                    ),
                  ),
                  const SizedBox(height: 32),
                  for (final (title, subtitle, page) in _pages)
                    ListTile(
                      title: Text(title),
                      subtitle: Text(subtitle),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.push(context,
                          MaterialPageRoute<void>(builder: (_) => page)),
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
