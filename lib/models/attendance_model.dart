class Attendance {
  final int? id;
  final int userId;
  final DateTime timestamp;
  final double confidenceScore;

  Attendance({
    this.id,
    required this.userId,
    required this.timestamp,
    required this.confidenceScore,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'user_id': userId,
      'timestamp': timestamp.millisecondsSinceEpoch,
      'confidence_score': confidenceScore,
    };
  }

  factory Attendance.fromMap(Map<String, dynamic> map) {
    return Attendance(
      id: map['id'],
      userId: map['user_id'],
      timestamp: DateTime.fromMillisecondsSinceEpoch(map['timestamp']),
      confidenceScore: map['confidence_score'],
    );
  }
}

