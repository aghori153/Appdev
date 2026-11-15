class SlotSchedule {
  static const int slotMinutes = 30;
  static const int openHour = 9;
  static const int closeHour = 21;
  static const int bookableDays = 7;

  static Duration get slotLength => const Duration(minutes: slotMinutes);

  static int get slotsPerDay => (closeHour - openHour) * 60 ~/ slotMinutes;

  static List<DateTime> slotsFor(DateTime day) {
    final opening = DateTime(day.year, day.month, day.day, openHour);
    return List.generate(
      slotsPerDay,
      (i) => opening.add(Duration(minutes: i * slotMinutes)),
    );
  }

  static List<DateTime> bookableDates(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    return List.generate(
      bookableDays,
      (i) => DateTime(today.year, today.month, today.day + i),
    );
  }

  static String dateKey(DateTime d) =>
      '${d.year}-${_two(d.month)}-${_two(d.day)}';

  static String slotKey(DateTime slotStart) =>
      '${dateKey(slotStart)}_${_two(slotStart.hour)}${_two(slotStart.minute)}';

  static String timeLabel(DateTime t) => '${t.hour}:${_two(t.minute)}';

  static String _two(int n) => n.toString().padLeft(2, '0');
}
