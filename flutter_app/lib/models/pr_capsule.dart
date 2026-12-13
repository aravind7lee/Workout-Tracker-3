class PrCapsule {
  const PrCapsule({
    required this.id,
    required this.exercise,
    required this.targetKg,
    this.unlocked = false,
    this.revealed = false,
  });

  factory PrCapsule.fromRow(Map<String, Object?> row) => PrCapsule(
        id: row['id'] as String,
        exercise: row['exercise'] as String,
        targetKg: (row['target_kg'] as num).toDouble(),
        unlocked: row['unlocked'] == 1,
        revealed: row['revealed'] == 1,
      );

  final String id;
  final String exercise;
  final double targetKg;
  final bool unlocked;
  final bool revealed;
}
