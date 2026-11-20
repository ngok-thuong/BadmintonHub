// Session cost estimate (ERD §12): per-person = ceil((total − subsidy) / n) to a multiple of 1.000 ₫.

class SessionCost {
  const SessionCost({required this.courts, required this.hours, required this.rate, required this.slots, required this.subsidy, this.shuttle = 150000, this.water = 40000});
  final int courts, hours, rate, slots, subsidy, shuttle, water;

  int get courtCost => courts * hours * rate;
  int get total => courtCost + shuttle + water;

  /// Subsidy can never exceed the total.
  int get appliedSubsidy => subsidy > total ? total : subsidy;

  int get perHead => slots <= 0 ? 0 : (((total - appliedSubsidy) / slots) / 1000).ceil() * 1000;

  /// Without any fund subsidy (not rounded, as in the prototype: 670.000 / 8 = 83.750).
  double get perHeadNoSubsidy => slots <= 0 ? 0 : total / slots;
}
