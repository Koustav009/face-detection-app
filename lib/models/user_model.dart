class User {
  final int? id;
  final String name;
  final String email;
  final String faceEmbedding; // JSON string of face embedding vector
  final String imagePath;
  final DateTime createdAt;

  User({
    this.id,
    required this.name,
    required this.email,
    required this.faceEmbedding,
    required this.imagePath,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'face_embedding': faceEmbedding,
      'image_path': imagePath,
      'created_at': createdAt.millisecondsSinceEpoch,
    };
  }

  factory User.fromMap(Map<String, dynamic> map) {
    return User(
      id: map['id'],
      name: map['name'],
      email: map['email'],
      faceEmbedding: map['face_embedding'],
      imagePath: map['image_path'],
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at']),
    );
  }
}

