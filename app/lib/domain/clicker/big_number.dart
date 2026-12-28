/// The most fats the game counts to. Keeps sums from overflowing to infinity, which can't be saved.
const maxFats = 1e300;

const _suffixes = ['', 'K', 'M', 'B', 'T', 'Qa', 'Qi', 'Sx', 'Sp', 'Oc', 'No', 'Dc'];

/// Short text for a big number: 7, 950, 1.23K, 45.6M, … and 1.23e45 once the names run out.
String formatFats(double n) {
  if (n < 1000) return n < 10 && n != n.floorToDouble() ? n.toStringAsFixed(1) : n.floor().toString();
  var value = n;
  var i = 0;
  while (value >= 1000 && i < _suffixes.length) {
    value /= 1000;
    i++;
  }
  if (i >= _suffixes.length) return n.toStringAsExponential(2).replaceFirst('e+', 'e');
  // Cut off rather than round, so 999.99K never shows as 1000K and a price never looks affordable early.
  final decimals = value < 10 ? 2 : (value < 100 ? 1 : 0);
  final scale = [1, 10, 100][decimals];
  // The tiny extra keeps 2e33 from coming out as 1.99 after all that dividing.
  return '${((value * scale + 1e-9).floorToDouble() / scale).toStringAsFixed(decimals)}${_suffixes[i]}';
}
