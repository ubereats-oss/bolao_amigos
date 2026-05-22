import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/app_user.dart';
class UserRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  Future<List<AppUser>> fetchAllUsers({bool includeEmail = false}) async {
    final snapshot = await _db.collection('users').orderBy('name').get();
    return snapshot.docs.map((doc) {
      final data = doc.data();
      if (includeEmail) return AppUser.fromFirestore(doc.id, data);
      // Email não é exposto no ranking
      return AppUser(
        id: doc.id,
        name: data['name'] ?? '',
        email: '',
        isAdmin: data['is_admin'] ?? false,
        isActive: data['is_active'] ?? true,
        totalPoints: data['total_points'] ?? 0,
      );
    }).toList();
  }
}
