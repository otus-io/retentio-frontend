final _chunk = RegExp(r'\d+|\D+');
final _number = RegExp(r'^\d');
final _leadingZeros = RegExp(r'^0+(?=\d)');
final _edgeSeparators = RegExp(r'^[\s_-]+|[\s_-]+$');
final _spaces = RegExp(r'\s+');
final _fullWidth = RegExp('[\uFF01-\uFF5E]');

/// [items] ordered by [text] the way people read it: numbers by value
/// ("Lesson 2" before "Lesson 10"), ignoring case, full-width forms and the
/// separators around numbers.
List<T> sortedNaturally<T>(Iterable<T> items, String Function(T item) text) {
  final keyed = [
    for (final item in items) (_chunks(text(item)), text(item), item),
  ];
  keyed.sort((a, b) {
    final natural = _compareChunks(a.$1, b.$1);
    return natural != 0 ? natural : a.$2.compareTo(b.$2);
  });
  return [for (final (_, _, item) in keyed) item];
}

List<String> _chunks(String text) {
  final normalized = text
      .replaceAllMapped(
        _fullWidth,
        (m) => String.fromCharCode(m[0]!.codeUnitAt(0) - 0xFEE0),
      )
      .toLowerCase();
  return [
    for (final match in _chunk.allMatches(normalized))
      if (_number.hasMatch(match[0]!))
        match[0]!.replaceFirst(_leadingZeros, '')
      else
        match[0]!.replaceAll(_edgeSeparators, '').replaceAll(_spaces, ' '),
  ].where((chunk) => chunk.isNotEmpty).toList();
}

int _compareChunks(List<String> a, List<String> b) {
  for (var i = 0; i < a.length && i < b.length; i++) {
    final bothNumbers = _number.hasMatch(a[i]) && _number.hasMatch(b[i]);
    // Without leading zeros, the longer number is the larger one.
    final byLength = bothNumbers ? a[i].length.compareTo(b[i].length) : 0;
    final order = byLength != 0 ? byLength : a[i].compareTo(b[i]);
    if (order != 0) return order;
  }
  return a.length.compareTo(b.length);
}
