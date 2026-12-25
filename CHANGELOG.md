## [3.0.3] - 12.25.2026

- Morphs need about half as much time. This is about finding out how two shapes fit together, and about every frame on the way.
- Several widgets that morph between the same two shapes at the same time share more of the work, and so do a shape and its border.
- A shape that only gets another `side`, for example a new color, is much faster in a `MorphShapeBorder`.
- A `StarBorder` that is resized, or that is used several times, is only read once.

## [3.0.2] - 12.24.2026

- Colors count as much as they can be seen, as in CSS. A white border or shadow that appears from `Colors.transparent` is no longer gray on the way.
- If a morph got another `side`, and moves on to a shape that draws its own lines, like a `LinearBorder`, both fade. Before, the `side` disappeared all of a sudden at the end.
- It also works with newer versions of animated_box_decoration than 0.0.9.

## [3.0.1] - 12.23.2026

- Widgets that morph between the same two shapes no longer disturb each other. If they were resized at the same time, the outline of one of them could jump.

## [3.0.0] - 12.23.2026

Sizes are plain numbers, shapes fit into all widgets of Flutter, and morphs are
smoother. What you have written in pixels still compiles, and `dart fix --apply`
changes the names of borders and corners for you. The README tells you
[how to move from version 2](https://github.com/KevinVan720/morphable_shape#moving-from-version-2).

```dart
// Version 2
RectangleShapeBorder(
  borderRadius: DynamicBorderRadius.all(DynamicRadius.circular(12.toPXLength)),
  border: const DynamicBorderSide(width: 2),
)
BubbleShapeBorder(side: ShapeSide.left, arrowCenterPosition: 25.toPercentLength)
StarShapeBorder(corners: 5, inset: 40.toPercentLength)

// Version 3
RectangleShapeBorder(
  borderRadius: BorderRadius.circular(12),
  side: const DynamicBorderSide(width: 2),
)
const BubbleShapeBorder(edge: ShapeSide.left, arrowCenterFraction: 0.25)
const StarShapeBorder(corners: 5, insetFraction: 0.4)
```

**Shapes in the widgets of Flutter**

- Every shape is an `OutlinedBorder`. So it fits into buttons, chips, checkboxes, menus and everything else that takes a shape, and gets the border that these widgets give it.
- Shapes morph in the widgets of Flutter, such as `AnimatedContainer`, `Card`, `Material` and buttons. They used to snap to the new shape.
- Every shape can morph from and to those of Flutter, such as `StadiumBorder`. `MorphShapeBorder.lerp` also morphs between two shapes of Flutter.
- `side` takes any `BorderSide`, also with a `strokeAlign`.
- `borderRadius` also takes a `BorderRadiusDirectional`, and shapes follow the text direction.
- `scale` works. It used to return the same shape.
- `shadows` and `insetShadows` take every `BoxShadow`, and `DecoratedShadowedShape` takes every `ShapeBorder`.
- Rounded boxes and ovals are drawn as fast as those of Flutter. With shadows, they used to take more than twice as long.
- `BubbleShapeBorder` has an `arrowOffset`, which moves its arrow by pixels. So the arrow of a chat bubble can stay where it is while the text gets longer.

**Morphing**

- What belongs together in two shapes is now calculated instead of tried out at random. The way back looks like the way there, outlines hardly ever cross themselves, and what is symmetric almost always stays symmetric.
- Shapes that an app has written itself morph as well, also if they have holes or several parts. A border that only its shape can draw, such as that of a `LinearBorder`, fades out or in.
- An animation that is interrupted goes on from what you see.
- A morph doesn't jump if its size changes at the same time.
- The first frame of a morph usually takes less than a millisecond, it used to take up to nine.
- Borders morph as well if their sides differ, if they have gradients, or if only a part of them is drawn. A border that wasn't there before fades in with its own color instead of starting black.

**Fixes**

- `RoundedRectangleShapeBorder`: no more black wedges in the round corners between a side with a border and one without.
- `StarShapeBorder`: the same number of nodes on every platform. Rounding errors could remove some of them.
- `DecoratedShadowedShape`: an inner shadow with a `spreadRadius` is as wide at the top and on the left as on the other sides. It used to be missing there.
- `DecoratedShadowedShape`: on the web, an inner shadow no longer covers the whole shape. It also no longer throws if an outline is too complicated for Flutter to cut it out.
- `DecoratedShadowedShape`: taps outside of the shape, such as at the corners of a circle, go to what is behind it. With shadows, the whole box used to take them.
- `DecoratedShadowedShape`: the border follows if only the text direction changes, and the child keeps its state if a decoration comes or goes.
- `AnimatedDecoratedShadowedShape`: shadows, shapes and decorations that are removed fade out instead of vanishing.
- Reading JSON with impossible values, or with values of a wrong type, uses the default values. It used to throw.

**Breaking**

- No more `dimension`: sizes in pixels are plain numbers, and there are no percentages, screen units, `min`, `max` and `clamp`. Calculate them where you know the size.
- What goes from 0 to 1 has a name that ends in `Fraction`: `insetFraction`, `arrowHeightFraction`, `tailWidthFraction`, `arrowCenterFraction`, `arrowHeadFraction`, `beginFraction`, `endFraction` and `shiftFraction`.
- `side` is the border. The direction of a bubble, an arrow, an arc or a trapezoid is its `edge`.
- Borders are inside of the shape, like those of Flutter. With `strokeAlign: BorderSide.strokeAlignCenter` they are half outside, as before.
- The points of a `TriangleShapeBorder` are an `Alignment` instead of a `DynamicOffset`.
- The arrow of a `BubbleShapeBorder` is 12 pixels high and 20 wide unless you change it. It used to grow with the bubble. Without an `arrowHeadFraction` it is straight, and no longer points at the middle.
- The `borderRadius` of a `BubbleShapeBorder` is called `cornerRadius`, like that of the other shapes.
- A shape of your own no longer has a `generateInnerDynamicPath`, and `generateOuterDynamicPath` gets the text direction. `OutlinedShapeBorder` and `FilledBorderShapeBorder` are gone, extend `MorphableShapeBorder`.
- `MorphShapeBorder` is made of `begin`, `end` and `t`. There is only one way to morph, so `MorphMethod` and every `method` have no effect.
- `DynamicPath.boxBoundingTolerance` and `defaultPointPrecision` can no longer be changed.
- Removed `presetShapeMap` and the other presets, and everything that was only meant for this package: `DynamicPathMorph`, `MorphShapeData`, `BorderPaths`, the clippers, the functions that parse a part of a shape, and the extensions and functions for numbers, offsets and arcs.

## [2.0.1] - 10.16.2026

Support the latest Flutter stable (requires Flutter 3.27 / Dart 3.6 or newer).
No longer depends on the Material library: works in apps that use package:flutter/material.dart as well as the standalone material_ui package.
Fix the "outer.nodes.length == fillColors.length" assertion (#16, #7) when a RoundedRectangleShapeBorder is painted by a ShapeDecoration/Container; the border is now painted at the position of the box.
Fix crashes (NaN, failed assertions) when shapes or morphing shapes are painted with an empty size, e.g. at the start of a size animation.
Fix AnimatedDecoratedShadowedShape throwing when no decoration is given.
All shape borders and their style classes now have value equality, so rebuilding an AnimatedDecoratedShadowedShape with an equal shape no longer restarts the animation, and morph data is reused instead of being recomputed.
Fix DynamicBorderSide.toJson writing the end value as shift.
Parsing JSON tolerates missing keys and whole numbers written as doubles (e.g. by Flutter web).
ShapeShadow now paints and serializes its blurStyle.
Measuring or painting a PathShapeBorder no longer modifies its path.
MorphShapeBorder is now exported.
Add tests.

## [2.0.0] - 12.12.2024

Breaking change: Fix: Migrate use of hashValues to Object.hash api which has been the latest standard since Dart 2.14.0

## [1.6.6] - 05.12.2023

Update dependency.

## [1.6.5] - 02.04.2023

Update dependency.

## [1.6.4] - 03.22.2022

Update dependency.

## [1.6.3] - 03.22.2022

Update dependency.

## [1.6.2] - 03.22.2022

Update dependency.

## [1.6.1] - 03.22.2022

Update dependency.

## [1.6.0] - 03.21.2022

Update dependency.

## [1.5.9] - 03.16.2022

Fix a bug when crossfade background gradient.

## [1.5.8] - 03.16.2022

Also crossfade gradient with different type.

## [1.5.7] - 03.16.2022

Fix a bug when crossfade background image.

## [1.5.6] - 03.16.2022

Support crossfade background image.

## [1.5.5] - 03.11.2022

Support BlurStyle in ShapeShadow.

## [1.5.4] - 02.22.2022

Now AnimatedDecoratedShadowedShape can tween between color and gradients.

## [1.5.3] - 02.22.2022

Now AnimatedDecoratedShadowedShape can tween between color and gradients.

## [1.5.2] - 02.20.2022

Update dependency.

## [1.5.1] - 05.09.2021

Update license.

## [1.5.0] - 04.22.2021

Update README, rename RectangleBorders to RectangleBorderSides

## [1.4.9] - 04.21.2021

Update dependence

## [1.4.8] - 04.18.2021

Remove shapecorner, update bubble shape

## [1.4.7] - 04.17.2021

Update comment

## [1.4.6] - 04.04.2021

Code restructure

## [1.4.5] - 04.03.2021

Simplify type name in parsing

## [1.4.4] - 04.03.2021

Update README

## [1.4.3] - 04.03.2021

Remove the Shape class, now you should use ShapeBorder directly

## [1.4.2] - 03.29.2021

Change default StrokeCap

## [1.4.1] - 03.29.2021

Round rect border fill update

## [1.4.0] - 03.29.2021

Fix a clamp offset issue

## [1.3.9] - 03.29.2021

Fix a border lerp bug

## [1.3.8] - 03.29.2021

Fix a clamp offset issue

## [1.3.7] - 03.29.2021

Fix a clamp offset issue

## [1.3.6] - 03.29.2021

Add support for stroke join, stroke cap
Round rect border fill update
Support ShapeDecoration

## [1.3.5] - 03.23.2021

Add support for trim border path

## [1.3.4] - 03.20.2021

Update the decorated shadowed shape class

## [1.3.3] - 03.16.2021

Support decoration for animated shadowed shape

## [1.3.2] - 03.16.2021

Support inset shadows

## [1.3.1] - 03.13.2021

Shadow blur radius not negative

## [1.3.0] - 03.12.2021

Update to the morphing algorithm.

## [1.2.9] - 03.12.2021

Update to the morphing algorithm.

## [1.2.8] - 03.12.2021

Update to the morphing algorithm.

## [1.2.7] - 03.11.2021

Update to the morphing algorithm, now the same shape class
should morph in a more controlled manner

## [1.2.6] - 03.11.2021

Update dependence

## [1.2.5] - 03.09.2021

fix int to double problem

## [1.2.4] - 03.09.2021

Update dependence

## [1.2.3] - 03.09.2021

PathShape parsing fixed

## [1.2.2] - 03.07.2021

Handle BorderStyle.none correctly now

## [1.2.1] - 02.28.2021

ShapeShadow class - supports spread radius

## [1.2.0] - 02.27.2021

ShapeShadow class - supports gradient shadow for shapes

## [1.1.9] - 02.25.2021

Update length_unit package to dimension

## [1.1.8] - 02.25.2021

Update length_unit package to dimension

## [1.1.7] - 02.25.2021

Update length_unit package to dimension

## [1.1.6] - 02.25.2021

Avoid morph shape nest into another morph shape

## [1.1.5] - 02.25.2021

Update drawBorder

## [1.1.4] - 02.24.2021

Border side go back to use double as width for constraint reasons

## [1.1.3] - 02.21.2021

Update morph algorithm

## [1.1.2] - 02.21.2021

code cleanup

## [1.1.1] - 02.20.2021

sdk version changed

## [1.1.0] - 02.20.2021

Null safety

## [1.1.0-nullsafety] - 02.20.2021

Performance boost on the morphing process.

Support for multi-colored border and gradient
filled border.

Update to the editing tool.

## [1.0.9-nullsafety] - 02.08.2021

Update the auto morph method.

## [1.0.8-nullsafety] - 02.08.2021

Null safety

## [1.0.6] - 02.08.2021

Bug fix for animated shadowed shape

## [1.0.5] - 02.08.2021

Add animated shadowed shape

## [1.0.4] - 02.07.2021

Rename DynamicMaterial to ShadowedShape

## [1.0.3] - 02.07.2021

Use type instead of name in toJson() methods.

## [1.0.2] - 02.07.2021

Update api due to length_unit update.

## [1.0.1] - 02.06.2021

Update the auto morph method. More intuitive.

## [1.0.0] - 02.06.2021

Update the auto morph method. First stable version ready.

## [0.0.9] - 02.06.2021

Update package structure

## [0.0.8] - 02.06.2021

Update package README

## [0.0.7] - 02.06.2021

Update package README

## [0.0.6] - 02.05.2021

Update package README

## [0.0.5] - 02.05.2021

Fixed some static code warnings

## [0.0.4] - 02.04.2021

Lets you select morph method

## [0.0.3] - 02.04.2021

Fix control point drag lag when editing freeform shapes

## [0.0.2] - 02.04.2021

Rewrite the morphing algorithm to be more accurate and efficient.
Update the shape editor.

## [0.0.1] - TODO: Add release date.

Add various shapes and the shape morph algorithm.
