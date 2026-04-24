class HealthIndicator {
  final int id;
  final int patientId;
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
      painLevel: json['pain_level'] as int?,
      temperature: (json['temperature'] as num?)?.toDouble(),
      dressingStatus: json['dressing_status'] as String?,
      recordedAt: json['recorded_at'] as String? ?? '',
      imagePath: json['image_path'] as String?,
      imageUrl: json['image_url'] as String?,
    );
  }
}
