enum FitDay {
  monday,
  tuesday,
  wednesday,
  thursday,
  friday,
  saturday,
  sunday;

  String get label => switch (this) {
        FitDay.monday => 'Segunda',
        FitDay.tuesday => 'Terca',
        FitDay.wednesday => 'Quarta',
        FitDay.thursday => 'Quinta',
        FitDay.friday => 'Sexta',
        FitDay.saturday => 'Sabado',
        FitDay.sunday => 'Domingo',
      };

  String get shortLabel => switch (this) {
        FitDay.monday => 'SEG',
        FitDay.tuesday => 'TER',
        FitDay.wednesday => 'QUA',
        FitDay.thursday => 'QUI',
        FitDay.friday => 'SEX',
        FitDay.saturday => 'SAB',
        FitDay.sunday => 'DOM',
      };
}
