# morphable_shape

Shapes for Flutter that morph into each other: stars, polygons, speech bubbles,
arrows and your own paths, with any border. They work wherever Flutter takes a
shape.

<img src="https://raw.githubusercontent.com/KevinVan720/morphable_shape/main/screenshots/morph.webp" width="760" alt="A circle turns into a star, a hexagon and a heart, a box into a speech bubble and an arrow, and a ring into a star and a triangle with a border.">

Do you come from version 2? See [Moving from version 2](#moving-from-version-2).

## Usage

Change the shape of a widget that animates it, such as Flutter's
`AnimatedContainer`:

```dart
import 'package:morphable_shape/morphable_shape.dart';

AnimatedContainer(
  duration: const Duration(milliseconds: 400),
  width: 120,
  height: 120,
  decoration: ShapeDecoration(
    color: Colors.indigo,
    shape: isFavorite
        ? const StarShapeBorder(corners: 5, cornerRadius: 8)
        : const CircleShapeBorder(),
  ),
)
```

If the shape changes again while it is still on its way, it goes on from what
you see.

### In Flutter's own widgets

All shapes fit into buttons, cards, chips, dialogs, menus, checkboxes and
everything else in Flutter that takes a shape. This button turns into a star
while it is pressed:

```dart
FilledButton(
  style: ButtonStyle(
    shape: WidgetStateProperty.resolveWith((states) =>
        states.contains(WidgetState.pressed)
            ? const StarShapeBorder(corners: 8, insetFraction: 0.2)
            : const StadiumBorder()),
  ),
  onPressed: save,
  child: const Text('Save'),
)
```

As you can see, they also morph from and to Flutter's own shapes.

To clip something, for example a picture:

```dart
ClipPath(
  clipper: const ShapeBorderClipper(shape: PolygonShapeBorder(sides: 6)),
  child: Image.asset('images/me.jpg'),
)
```

## Shapes

<img src="https://raw.githubusercontent.com/KevinVan720/morphable_shape/main/screenshots/shapes.webp" width="760" alt="All shapes: rectangle, rounded rectangle, circle, polygon, star, bubble, arrow, arc, trapezoid, triangle and path.">

| Shape | What you can change |
| --- | --- |
| `RectangleShapeBorder` | The size and the style of each corner: rounded, concave, straight or cutout |
| `RoundedRectangleShapeBorder` | The size of each corner, and the border of each side |
| `CircleShapeBorder` | Only its border. In a box that is not a square, it is an ellipse |
| `PolygonShapeBorder` | How many sides it has, and its corners |
| `StarShapeBorder` | How many corners it has, how deep it is cut in, and both kinds of corners |
| `BubbleShapeBorder` | Its corners, and where the arrow is, how large it is and where it points |
| `ArrowShapeBorder` | The direction, and the size of the head and the tail |
| `ArcShapeBorder` | Which edge is an arc, and whether it goes out or in |
| `TrapezoidShapeBorder` | Which edge is shorter, and by how much |
| `TriangleShapeBorder` | Its three points |
| `PathShapeBorder` | Everything: it follows a path of lines and Bézier curves |

### Pixels and fractions

The name of a parameter tells you what its number means:

- **Pixels:** all sizes with a plain name, such as `cornerRadius` and
  `arrowHeight`.
- **From 0 to 1:** everything that ends in `Fraction`. An `insetFraction` of 0.4
  cuts a star in by 40% of the way to its middle, no matter how large it is.

```dart
const StarShapeBorder(corners: 5, insetFraction: 0.4, cornerRadius: 8)

const BubbleShapeBorder(edge: ShapeSide.left, arrowCenterFraction: 0.25)

// The arrow stays 24 pixels from the left, no matter how wide the bubble is.
const BubbleShapeBorder(arrowCenterFraction: 0, arrowOffset: 24)

RectangleShapeBorder(
  borderRadius: BorderRadius.circular(16),
  cornerStyles: const RectangleCornerStyles.all(CornerStyle.concave),
)
```

If corners are too large for the box, they are scaled down until they fit. So a
radius of 999 always makes round ends.

## Borders

Every shape has a `side`, like the shapes of Flutter. With a
`DynamicBorderSide`, it can have a gradient, or go only a part of the way
around, for example to show some progress:

```dart
CircleShapeBorder(
  side: DynamicBorderSide(
    width: 10,
    gradient: const LinearGradient(colors: [Colors.blue, Colors.indigo]),
    endFraction: progress,
    strokeCap: StrokeCap.round,
  ),
)
```

<img src="https://raw.githubusercontent.com/KevinVan720/morphable_shape/main/screenshots/borders.webp" width="760" alt="A star with a gradient as its border, a circle with a border that ends after 70%, a box with one wide side, and borders inside, on and outside of a hexagon.">

In a `RoundedRectangleShapeBorder`, each side can have its own border, like in
CSS:

```dart
RoundedRectangleShapeBorder(
  borderRadius: BorderRadius.circular(16),
  borderSides: const RectangleBorderSides.only(
    left: DynamicBorderSide(width: 8, color: Colors.teal),
    bottom: DynamicBorderSide(width: 2, color: Colors.teal),
  ),
)
```

## Shadows

A `DecoratedShadowedShape` can have shadows on the inside, and a `ShapeShadow`
can have a gradient:

```dart
DecoratedShadowedShape(
  shape: const StarShapeBorder(corners: 5, cornerRadius: 10),
  decoration: const BoxDecoration(color: Colors.white),
  shadows: const [
    ShapeShadow(
      gradient: LinearGradient(colors: [Colors.pink, Colors.amber]),
      offset: Offset(0, 10),
      blurRadius: 18,
    ),
  ],
  insetShadows: const [
    BoxShadow(color: Colors.black26, blurRadius: 12),
  ],
  child: const SizedBox(width: 120, height: 120),
)
```

<img src="https://raw.githubusercontent.com/KevinVan720/morphable_shape/main/screenshots/shadows.webp" width="760" alt="A raised box, a box that is pressed in, a star with a colorful shadow, and a hexagon with a colorful shadow on the inside.">

`AnimatedDecoratedShadowedShape` animates all of it whenever something changes.

## Morphing

What belongs together in two shapes is calculated once. That usually takes less
than a millisecond. A corner turns into the corner that fits best, and what is
symmetric in both shapes almost always stays symmetric on the way. The border
morphs as well.

If you have your own animation, use a tween:

```dart
final tween = MorphableShapeBorderTween(
  begin: const CircleShapeBorder(),
  end: const StarShapeBorder(),
);
final shape = tween.lerp(controller.value);
```

Flutter can't morph all of its own shapes into each other.
`MorphShapeBorder.lerp` can:

```dart
final shape = MorphShapeBorder.lerp(
  BeveledRectangleBorder(borderRadius: BorderRadius.circular(20)),
  const StarBorder(),
  controller.value,
);
```

If a shape has holes or several parts, its longest outline turns into the other
shape. The rest shrinks into its middle, unless the other shape has the same
parts.

## Your own shapes

A `PathShapeBorder` stretches a path to the size of its box. `prev` and `next`
are the control points of the curves before and after a node:

```dart
PathShapeBorder(
  path: DynamicPath(size: const Size(100, 100), nodes: [
    DynamicNode(position: const Offset(0, 0)),
    DynamicNode(position: const Offset(100, 0), next: const Offset(100, 60)),
    DynamicNode(position: const Offset(50, 100), prev: const Offset(90, 100)),
  ]),
)
```

If it has to be more flexible, extend `MorphableShapeBorder` and describe the
outline for a given size:

```dart
class HouseShapeBorder extends MorphableShapeBorder {
  const HouseShapeBorder({super.side});

  @override
  DynamicPath generateOuterDynamicPath(Rect rect,
      {TextDirection? textDirection}) {
    return DynamicPath(size: rect.size, nodes: [
      DynamicNode(position: rect.topCenter),
      DynamicNode(position: rect.centerRight),
      DynamicNode(position: rect.bottomRight),
      DynamicNode(position: rect.bottomLeft),
      DynamicNode(position: rect.centerLeft),
    ]);
  }

  @override
  HouseShapeBorder copyWith({BorderSide? side}) =>
      HouseShapeBorder(side: side ?? this.side);

  @override
  Map<String, dynamic> toJson() => {'type': 'House'};
}
```

It morphs into every other shape, and can have every border.

## Saving shapes

```dart
final json = jsonEncode(shape.toJson());
final loaded = parseMorphableShapeBorder(jsonDecode(json));
```

## Shape editor

The example app has an editor for all shapes. It shows you the code and the JSON
of what you have made. You can also use it
[in your browser](https://flutter-shape-2b19e.web.app).

## Moving from version 2

Version 3 no longer needs the package `dimension`. Sizes are plain numbers and
the classes of Flutter, and what you have written in pixels still compiles.

1. Run `dart fix --apply`. This renames the border, the radius of a bubble and
   the classes for corners.
2. Remove every `.toPXLength`.
3. Change what is left:

| Version 2 | Version 3 |
| --- | --- |
| `Length(12)` | `12` |
| Bubble, arrow, arc, trapezoid: `side: ShapeSide.top` | `edge: ShapeSide.top` |
| Star, trapezoid: `inset: 40.toPercentLength` | `insetFraction: 0.4` |
| Arrow: `arrowHeight`, `tailWidth` | `arrowHeightFraction`, `tailWidthFraction` |
| Bubble: `arrowCenterPosition`, `arrowHeadPosition` | `arrowCenterFraction`, `arrowHeadFraction` |
| Bubble: `arrowCenterPosition: 24.toPXLength` | `arrowCenterFraction: 0, arrowOffset: 24` |
| Border: `begin`, `end`, `shift` | `beginFraction`, `endFraction`, `shiftFraction` |
| Triangle: `DynamicOffset(0.toPercentLength, 100.toPercentLength)` | `Alignment.bottomLeft` |
| A radius or another size in percent | Calculate it from the size of the box, for example in a `LayoutBuilder` |

**Borders are now inside of the shape**, like those of Flutter. They used to be
half outside. If you want that back, use
`strokeAlign: BorderSide.strokeAlignCenter`.

**The arrow of a bubble** is 12 pixels high and 20 wide if you don't change it. It
used to grow with the bubble. It is also straight now, unless you give it an
`arrowHeadFraction`.

Shapes that were saved by version 2 still load, and look the same. If one of them
has a radius in percent, tell `parseMorphableShapeBorder` the `size` of the box.
