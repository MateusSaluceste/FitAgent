class UserProfile {
  UserProfile({
    required this.name,
    required this.weightKg,
    required this.heightCm,
    required this.biotype,
    required this.goal,
    required this.medicalRestrictions,
    this.bodyType,
    this.preferredMethodology = 'geral',
    this.preferredDivision = 'FULLBODY',
  });

  final String name;
  final int weightKg;
  final int heightCm;
  final String biotype;
  final String goal;
  final String medicalRestrictions;
  final String? bodyType;
  final String preferredMethodology;
  final String preferredDivision;
}
