// Slot picking rules of the booking grid (F07 UC-07-03 step 2, BR-07-07): tap a free cell, then the adjacent cells
// of the same court to extend; at least 30 minutes, at most 3 hours (6 cells). Pure logic, unit tested.
import '../data/booking_models.dart';

const maxSlots = 6;

/// Selected range on one court: slot indexes [a]…[b] inclusive.
class SlotPick {
  const SlotPick(this.court, this.a, this.b);
  final int court, a, b;
  int get length => b - a + 1;
  bool contains(int c, int i) => c == court && i >= a && i <= b;
  @override
  bool operator ==(Object other) => other is SlotPick && other.court == court && other.a == a && other.b == b;
  @override
  int get hashCode => Object.hash(court, a, b);
}

enum PickResult { ok, capped, notFree }

/// Next selection after tapping cell [i] of court [c]. Returns (selection, result).
(SlotPick?, PickResult) tapSlot(SlotPick? s, int c, int i, List<SlotDto> row) {
  if (row[i].status != SlotStatus.free) {
    // Tapping my own pick again is handled below; anything else not free cannot be picked.
    if (s == null || !s.contains(c, i)) return (s, PickResult.notFree);
  }
  if (s != null && s.court == c) {
    if (i == s.b + 1 || i == s.a - 1) {
      if (s.length >= maxSlots) return (s, PickResult.capped);
      return (i > s.b ? SlotPick(c, s.a, i) : SlotPick(c, i, s.b), PickResult.ok);
    }
    if (s.contains(c, i)) {
      if (s.length == 1) return (null, PickResult.ok);
      if (i == s.a) return (SlotPick(c, s.a + 1, s.b), PickResult.ok);
      if (i == s.b) return (SlotPick(c, s.a, s.b - 1), PickResult.ok);
      return (SlotPick(c, i, i), PickResult.ok);
    }
  }
  return (SlotPick(c, i, i), PickResult.ok);
}

/// Σ cell prices and the peak minutes of a pick (the server quote is the truth; this is the live estimate).
({int total, int peakMinutes, DateTime start, DateTime end}) pickSummary(SlotPick p, List<SlotDto> row) {
  var total = 0, peak = 0;
  for (var i = p.a; i <= p.b; i++) {
    total += row[i].price;
    if (row[i].isPeak) peak += 30;
  }
  return (total: total, peakMinutes: peak, start: row[p.a].start, end: row[p.b].end);
}
