class AppUser {
  final String id;
  final String name;
  final String email;
  final bool isAdmin;
  final bool isActive;
  final int totalPoints;
  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.isAdmin,
    required this.isActive,
    required this.totalPoints,
  });
  factory AppUser.fromFirestore(String id, Map<String, dynamic> data) {
    return AppUser(
      id: id,
      name: data['name'] ?? '',
      email: data['email'] ?? '',
      isAdmin: data['is_admin'] ?? false,
      isActive: data['is_active'] ?? true,
      totalPoints: data['total_points'] ?? 0,
    );
  }
  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      'email': email,
      'is_admin': isAdmin,
      'is_active': isActive,
      'total_points': totalPoints,
    };
  }
}
