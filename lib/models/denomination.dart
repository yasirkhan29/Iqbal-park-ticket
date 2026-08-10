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

/// Free-form "Other" cash line at closing (amount + user description).
class OtherAmount {
  const OtherAmount({
    required this.amount,
    this.description = '',
  });

  final double amount;
  final String description;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'amount': amount,
        'description': description,
      };

  static OtherAmount? tryParse(dynamic raw) {
    if (raw is num) {
      final double amount = raw.toDouble();
      if (amount <= 0) return null;
      return OtherAmount(amount: amount);
    }
    if (raw is Map) {
      final double amount =
          double.tryParse((raw['amount'] ?? raw['value'] ?? '0').toString()) ??
              0;
      if (amount <= 0) return null;
      return OtherAmount(
        amount: amount,
        description: (raw['description'] ?? raw['label'] ?? raw['note'] ?? '')
            .toString()
            .trim(),
      );
    }
    final double? amount = double.tryParse(raw?.toString() ?? '');
    if (amount == null || amount <= 0) return null;
    return OtherAmount(amount: amount);
  }
}
