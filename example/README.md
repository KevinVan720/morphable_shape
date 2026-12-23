# morphable_shape example

Shows what [morphable_shape](https://pub.dev/packages/morphable_shape) can do, and
has an editor for your own shapes. Run it with:

```sh
flutter run
```

You can also [try the editor in your browser](https://flutter-shape-2b19e.web.app).

| Page | Shows | Code |
| --- | --- | --- |
| Home | An `AnimatedContainer` that morphs when you tap it | [lib/main.dart](lib/main.dart) |
| Shapes | All kinds of shapes, and how they morph into each other | [lib/shapes_page.dart](lib/shapes_page.dart) |
| Widgets | A card, chips, buttons, a picture and chat bubbles with these shapes | [lib/widgets_page.dart](lib/widgets_page.dart) |
| Borders and shadows | A gradient that runs around a card, a progress ring, four different sides and inset shadows | [lib/borders_page.dart](lib/borders_page.dart) |
| Editor | A shape that you can change with your finger or the mouse | [lib/editor/editor_page.dart](lib/editor/editor_page.dart) |

## The editor

1. Pick a shape in the first tab, and drag the squares to change the size of its box.
2. Drag the round handles on the shape, or change its values and its border in the
   next two tabs. You can also turn it into a free path, and then move, add and
   delete its points.
3. Copy the Dart code or the JSON from the last tab.

"Morph" shows how your shape morphs into others and back.

[lib/editor/shape_fields.dart](lib/editor/shape_fields.dart) describes once for
each shape what can be changed about it. The handles, the panel and the Dart code
are all made from that.
