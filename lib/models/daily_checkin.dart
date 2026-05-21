import 'fit_day.dart';

class DailyCheckin {
  DailyCheckin({
    required this.day,
    required this.waterLiters,
    required this.sleepHours,
    this.dateKey,
    this.waterChecked = false,
    this.sleepChecked = false,
    this.waterCheckedAt,
    this.sleepCheckedAt,
  });

  final FitDay day;
  final double waterLiters;
  final double sleepHours;
  final String? dateKey;
  final bool waterChecked;
  final bool sleepChecked;
  final DateTime? waterCheckedAt;
  final DateTime? sleepCheckedAt;

  DailyCheckin copyWith({
    double? waterLiters,
    double? sleepHours,
    String? dateKey,
    bool? waterChecked,
    bool? sleepChecked,
    DateTime? waterCheckedAt,
    DateTime? sleepCheckedAt,
    bool clearWaterCheckedAt = false,
    bool clearSleepCheckedAt = false,
  }) {
    return DailyCheckin(
      day: day,
      waterLiters: waterLiters ?? this.waterLiters,
      sleepHours: sleepHours ?? this.sleepHours,
      dateKey: dateKey ?? this.dateKey,
      waterChecked: waterChecked ?? this.waterChecked,
      sleepChecked: sleepChecked ?? this.sleepChecked,
      waterCheckedAt: clearWaterCheckedAt
          ? null
          : waterCheckedAt ?? this.waterCheckedAt,
      sleepCheckedAt: clearSleepCheckedAt
          ? null
          : sleepCheckedAt ?? this.sleepCheckedAt,
    );
  }
}
