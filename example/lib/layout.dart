import 'package:flutter/material.dart';

import 'presets.dart';

/// Shows a [panel] next to its [child] in a wide window, or below it on a phone
/// that is held upright.
class PanelLayout extends StatelessWidget {
  const PanelLayout({super.key, required this.panel, required this.child});

  final Widget panel;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // This doesn't change when the keyboard opens.
    final isWide = MediaQuery.orientationOf(context) == Orientation.landscape;
    return Flex(
      direction: isWide ? Axis.horizontal : Axis.vertical,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: child),
        Expanded(
          flex: isWide ? 0 : 1,
          child: SizedBox(
            width: 380,
            child: Material(
              color: Theme.of(context).colorScheme.surfaceContainerLow,
              child: SafeArea(top: false, left: false, child: panel),
            ),
          ),
        ),
      ],
    );
  }
}

/// A page with several demos by title, next to each other if there is space.
class DemoPage extends StatelessWidget {
  const DemoPage({super.key, required this.title, required this.demos});

  final String title;
  final Map<String, Widget> demos;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: Wrap(
            spacing: 40,
            runSpacing: 16,
            children: [
              for (final MapEntry(key: title, value: demo) in demos.entries)
                SizedBox(
                  width: 380,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Text(title,
                            style: Theme.of(context).textTheme.titleMedium),
                      ),
                      demo,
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

/// All [presets] to choose from.
class ShapeGrid extends StatelessWidget {
  const ShapeGrid({super.key, this.selected, required this.onSelected});

  final String? selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    const size = Size(40, 40);
    return Center(
      child: Wrap(
        children: [
          for (final MapEntry(key: name, value: shape) in presets(size).entries)
            IconButton(
              tooltip: name,
              onPressed: () => onSelected(name),
              icon: Container(
                width: size.width,
                height: size.height,
                decoration: ShapeDecoration(
                  color:
                      name == selected ? colors.primary : colors.inversePrimary,
                  shape: shape,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
