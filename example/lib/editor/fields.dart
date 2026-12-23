import 'package:flutter/material.dart';

/// A value of a [T], such as the arc height of a shape. All of them can be
/// changed in the panel, and those with a [track] also with a handle.
class Field<T, V extends Object> {
  const Field(this.name, this.value, this._changeTo,
      {this.min = 0,
      this.max = 1,
      this.choices = const [],
      this.track,
      this.removed,
      this.isAutomatic = false});

  /// The name of the parameter in the code, if there is one.
  final String name;

  final V value;

  // This can't be read from a Field<T, Object>, so it is only called in here.
  final T Function(V value) _changeTo;

  /// The range of a number.
  final double min, max;

  /// All values of an enum, or some colors.
  final List<V> choices;

  /// Where the handle is for [min] and for [max]. In between, it is on the line
  /// from one to the other. A value with an x and a y moves it both ways.
  final (Offset, Offset)? track;

  /// The result of removing the value, if that is possible.
  final T? removed;

  /// Whether nobody has set the [value], and it depends on others. Then it isn't
  /// in the code.
  final bool isAutomatic;

  /// The [name] in words, such as "Arrow height" for `arrowHeightFraction`.
  String get label {
    final words = name
        .replaceAll('Fraction', '')
        .replaceAllMapped(RegExp('[A-Z0-9]'), (match) => ' ${match[0]}')
        .trim()
        .toLowerCase();
    return words[0].toUpperCase() + words.substring(1);
  }

  /// The number, or an x and a y.
  (double, double) get numbers => switch (value) {
        final double value => (value, value),
        Offset(:final dx, :final dy) => (dx, dy),
        Alignment(:final x, :final y) || Radius(:final x, :final y) => (x, y),
        _ => (0, 0),
      };

  T changeTo(V value) => _changeTo(value);

  /// The result of other [numbers], or of the closest ones in the range.
  T changeNumbersTo(double x, double y) {
    x = x.clamp(min, max);
    y = y.clamp(min, max);
    return _changeTo(switch (value) {
      Offset() => Offset(x, y),
      Alignment() => Alignment(x, y),
      Radius() => Radius.elliptical(x, y),
      _ => x,
    } as V);
  }

  /// Dragging changes a number in whole steps, or in small ones if it only goes
  /// to 1.
  double round(double number, {int decimals = 3}) =>
      double.parse(number.toStringAsFixed(max > 1 ? 0 : decimals));

  Handle<T>? get handle {
    final (start, end) = track ?? (Offset.zero, Offset.zero);
    final way = end - start, range = max - min;
    if (way == Offset.zero || range == 0) return null;
    double partOf(double number) => (number.clamp(min, max) - min) / range;
    final (x, y) = numbers;
    return Handle(start + way.scale(partOf(x), partOf(y)), (point) {
      final Offset(:dx, :dy) = point - start;
      final onLine = (dx * way.dx + dy * way.dy) / way.distanceSquared;
      return value is double
          ? changeNumbersTo(round(min + range * onLine), 0)
          : changeNumbersTo(round(min + range * dx / way.dx),
              round(min + range * dy / way.dy));
    });
  }
}

typedef NumberField<T> = Field<T, double>;
typedef SwitchField<T> = Field<T, bool>;

/// A point on a shape that can be dragged.
class Handle<T> {
  const Handle(this.position, this.moveTo,
      {this.kind = HandleKind.value, this.node, this.line});

  /// Where it is in the box of the shape.
  final Offset position;

  /// The result of dragging it to a point of the box.
  final T Function(Offset point) moveTo;

  final HandleKind kind;

  /// The node of a path that is selected with it.
  final int? node;

  /// Where the line to it starts, if there is one.
  final Offset? line;
}

enum HandleKind { value, node, selectedNode, control, newNode }

/// Shows all [fields] below each other.
class FieldList<T> extends StatelessWidget {
  const FieldList({super.key, required this.fields, required this.onChanged});

  final List<Field<T, Object>> fields;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyMedium;
    return Column(
      children: [
        for (final field in fields)
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(
              spacing: 8,
              children: [
                SizedBox(width: 104, child: Text(field.label, style: style)),
                Expanded(child: _buildInput(field, style)),
                if (field.removed case final removed?)
                  IconButton(
                    tooltip: 'Remove',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => onChanged(removed),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildInput(Field<T, Object> field, TextStyle? style) {
    void change(Object value) => onChanged(field.changeTo(value));
    void changeNumbers(double x, double y) =>
        onChanged(field.changeNumbersTo(x, y));
    final Field(:value, :min, :max, :choices, numbers: (x, y)) = field;
    return switch (value) {
      bool() => Align(
          alignment: Alignment.centerRight,
          child: Switch(value: value, onChanged: change),
        ),
      Enum() || Color() => DropdownButton<Object>(
          isExpanded: true,
          style: style,
          value: value,
          onChanged: (value) => change(value!),
          items: [
            for (final choice in {...choices, value})
              DropdownMenuItem(
                value: choice,
                child: choice is Color
                    ? Container(height: 24, color: choice)
                    : Text((choice as Enum).name),
              ),
          ],
        ),
      _ => Row(
          mainAxisAlignment: MainAxisAlignment.end,
          spacing: 8,
          children: [
            if (value is double)
              Expanded(
                child: Slider(
                  value: x.clamp(min, max),
                  min: min,
                  max: max,
                  semanticFormatterCallback: numberText,
                  // It is too short for more decimals.
                  onChanged: (x) =>
                      changeNumbers(field.round(x, decimals: 2), y),
                ),
              ),
            NumberInput(x, onChanged: (x) => changeNumbers(x, y)),
            if (value is! double)
              NumberInput(y, onChanged: (y) => changeNumbers(x, y)),
          ],
        ),
    };
  }
}

/// A text field for a number.
class NumberInput extends StatefulWidget {
  const NumberInput(this.value, {super.key, required this.onChanged});

  final double value;
  final ValueChanged<double> onChanged;

  @override
  State<NumberInput> createState() => _NumberInputState();
}

class _NumberInputState extends State<NumberInput> {
  final _controller = TextEditingController();
  bool _isEditing = false;

  void _onEdit(String text) {
    final value = double.tryParse(text.replaceAll(',', '.'));
    if (value != null && value.isFinite) widget.onChanged(value);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The number that is typed can be out of the range, or not complete yet.
    if (!_isEditing) _controller.text = numberText(widget.value);
    return SizedBox(
      width: 64,
      child: Focus(
        skipTraversal: true,
        onFocusChange: (hasFocus) => setState(() => _isEditing = hasFocus),
        child: TextField(
          controller: _controller,
          onChanged: _onEdit,
          onTapOutside: (_) => FocusScope.of(context).unfocus(),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium,
          keyboardType: const TextInputType.numberWithOptions(
              signed: true, decimal: true),
          decoration: const InputDecoration(
            isDense: true,
            contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            border: OutlineInputBorder(),
          ),
        ),
      ),
    );
  }
}

/// Up to three decimals, without zeros at the end.
String numberText(double value) => '${double.parse(value.toStringAsFixed(3))}'
    .replaceFirst(RegExp(r'\.0$'), '');
