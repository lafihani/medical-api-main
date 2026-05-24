class HealthIndicator {
  final int id;
  final int patientId;
  final int? heartRate;
  final double? bloodGlucose;
  final int? bloodPressureSystolic;
  final int? bloodPressureDiastolic;
  final int? painLevel;
  final double? temperature;
  final String? dressingStatus;
  final String recordedAt;
  final String? imagePath;
  /// URL complète de la photo de suivi (rempli par l'API)
  final String? imageUrl;

  HealthIndicator({
    required this.id,
    required this.patientId,
    this.heartRate,
    this.bloodGlucose,
    this.bloodPressureSystolic,
    this.bloodPressureDiastolic,
    this.painLevel,
    this.temperature,
    this.dressingStatus,
    required this.recordedAt,
    this.imagePath,
    this.imageUrl,
  });

  factory HealthIndicator.fromJson(Map<String, dynamic> json) {
    return HealthIndicator(
      id: json['id'] as int,
      patientId: json['patient_id'] as int,
      heartRate: json['heart_rate'] as int?,
      bloodGlucose: (json['blood_glucose'] as num?)?.toDouble(),
      bloodPressureSystolic: json['blood_pressure_systolic'] as int?,
      bloodPressureDiastolic: json['blood_pressure_diastolic'] as int?,
      painLevel: json['pain_level'] as int?,
      temperature: (json['temperature'] as num?)?.toDouble(),
      dressingStatus: json['dressing_status'] as String?,
      recordedAt: json['recorded_at'] as String? ?? '',
      imagePath: json['image_path'] as String?,
      imageUrl: json['image_url'] as String?,
    );
  }
}
