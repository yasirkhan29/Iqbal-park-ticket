/// A cash denomination in the local currency.
class Denomination {
  const Denomination({required this.value, required this.label});

  final int value;
  final String label;
}

/// A counted denomination (value + count) captured at closing time.
class DenominationCount {
  const DenominationCount({required this.value, required this.count});

  final int value;
  final int count;

  double get total => (value * count).toDouble();
}
