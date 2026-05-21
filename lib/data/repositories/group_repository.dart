import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/bolao_group.dart';
import '../models/prediction.dart';
import '../models/extra_prediction.dart';

class GroupClosedException implements Exception {
  final String groupName;
  final String adminUid;
  final String inviteCode;
  const GroupClosedException({
    required this.groupName,
    required this.adminUid,
    required this.inviteCode,
  });
}

class GroupRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  CollectionReference get _groups => _db.collection('bolao_groups');

  String _generateCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rnd = Random.secure();
    return List.generate(6, (_) => chars[rnd.nextInt(chars.length)]).join();
  }

  Future<String> _generateUniqueCode() async {
    for (var i = 0; i < 20; i++) {
      final code = _generateCode();
      final doc = await _db.collection('invite_codes').doc(code).get();
      if (!doc.exists) return code;
    }
    throw Exception('Não foi possível gerar um código de convite único.');
  }

  // ── Criar grupo ──────────────────────────────────────────────────────────
  Future<BolaoGroup> createGroup({
    required String name,
    required String cupId,
    required String adminUid,
  }) async {
    final inviteCode = await _generateUniqueCode();
    final now = FieldValue.serverTimestamp();

    final ref = await _groups.add({
      'name': name.trim(),
      'admin_uid': adminUid,
      'invite_code': inviteCode,
      'cup_id': cupId,
      'created_at': now,
      'accepting_members': false,
      'member_count': 1,
    });

    await ref.collection('members').doc(adminUid).set({
      'role': 'admin',
      'points': 0,
      'joined_at': now,
    });

    await _db.collection('invite_codes').doc(inviteCode).set({
      'group_id': ref.id,
      'created_by': adminUid,
      'created_at': now,
    });

    await _db.collection('users').doc(adminUid).set({
      'group_ids': FieldValue.arrayUnion([ref.id]),
    }, SetOptions(merge: true));

    final doc = await ref.get();
    return BolaoGroup.fromFirestore(doc.id, doc.data() as Map<String, dynamic>);
  }

  // ── Entrar por código de convite ─────────────────────────────────────────
  Future<BolaoGroup?> joinByCode(String code, String userId) async {
    final normalized = code.trim().toUpperCase();

    final inviteDoc =
        await _db.collection('invite_codes').doc(normalized).get();
    if (!inviteDoc.exists) return null;

    final inviteData = inviteDoc.data() ?? {};
    final groupId = inviteData['group_id'] as String?;
    if (groupId == null || groupId.isEmpty) return null;

    final groupRef = _groups.doc(groupId);
    bool closed = false;
    String closedGroupName = '';
    String closedAdminUid = '';
    BolaoGroup? result;

    await _db.runTransaction<void>((txn) async {
      closed = false;
      result = null;

      final groupSnap = await txn.get(groupRef);
      if (!groupSnap.exists) return;

      final data = groupSnap.data()! as Map<String, dynamic>;

      if (data['accepting_members'] != true) {
        closed = true;
        closedGroupName = data['name'] as String? ?? '';
        closedAdminUid = data['admin_uid'] as String? ?? '';
        return;
      }

      final maxMembers = data['max_members'] as int?;
      final memberCount = (data['member_count'] as int?) ?? 0;

      if (maxMembers != null && memberCount >= maxMembers) {
        txn.update(groupRef, {'accepting_members': false});
        closed = true;
        closedGroupName = data['name'] as String? ?? '';
        closedAdminUid = data['admin_uid'] as String? ?? '';
        return;
      }

      final memberRef = groupRef.collection('members').doc(userId);
      final memberSnap = await txn.get(memberRef);

      if (!memberSnap.exists) {
        txn.set(memberRef, {
          'role': 'member',
          'points': 0,
          'invite_code': normalized,
          'joined_at': FieldValue.serverTimestamp(),
        });

        final newCount = memberCount + 1;
        final groupUpdates = <String, dynamic>{'member_count': newCount};
        if (maxMembers != null && newCount >= maxMembers) {
          groupUpdates['accepting_members'] = false;
        }
        txn.update(groupRef, groupUpdates);
      }

      result = BolaoGroup.fromFirestore(groupSnap.id, data);
    });

    if (closed) throw GroupClosedException(
      groupName: closedGroupName,
      adminUid: closedAdminUid,
      inviteCode: normalized,
    );
    if (result == null) return null;

    await _db.collection('users').doc(userId).set({
      'group_ids': FieldValue.arrayUnion([groupId]),
    }, SetOptions(merge: true));

    return result;
  }

  // ── Listar todos os grupos (admin) ───────────────────────────────────────
  Future<List<BolaoGroup>> fetchAllGroups() async {
    final snap = await _groups.get();
    final groups = snap.docs
        .map((d) => BolaoGroup.fromFirestore(d.id, d.data() as Map<String, dynamic>))
        .toList();
    groups.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return groups;
  }

  // ── Abrir / fechar grupo para novos membros (admin) ──────────────────────
  Future<void> setGroupAccepting(
    String groupId, {
    required bool accepting,
    int? maxMembers,
  }) async {
    if (accepting) {
      // Conta membros atuais para inicializar member_count corretamente
      final countSnap =
          await _groups.doc(groupId).collection('members').count().get();
      final currentCount = countSnap.count ?? 0;
      await _groups.doc(groupId).update({
        'accepting_members': true,
        'max_members': maxMembers,
        'member_count': currentCount,
      });
    } else {
      await _groups.doc(groupId).update({'accepting_members': false});
    }
  }

  // ── Atualizar limite de vagas (admin) ────────────────────────────────────
  Future<void> updateGroupMaxMembers(String groupId, int maxMembers) async {
    final doc = await _groups.doc(groupId).get();
    final data = doc.data() as Map<String, dynamic>? ?? {};
    final memberCount = (data['member_count'] as int?) ?? 0;
    final updates = <String, dynamic>{'max_members': maxMembers};
    if (memberCount >= maxMembers) updates['accepting_members'] = false;
    await _groups.doc(groupId).update(updates);
  }

  // ── Buscar grupos do usuário ─────────────────────────────────────────────
  Future<List<BolaoGroup>> fetchUserGroups(String userId) async {
    final userDoc = await _db.collection('users').doc(userId).get();
    final data = userDoc.data() ?? {};
    final ids = List<String>.from(data['group_ids'] ?? []);
    if (ids.isEmpty) return [];

    final docs = await Future.wait(ids.map((id) => _groups.doc(id).get()));
    return docs
        .where((d) => d.exists)
        .map((d) =>
            BolaoGroup.fromFirestore(d.id, d.data() as Map<String, dynamic>))
        .toList();
  }

  // ── Buscar membros de um grupo ───────────────────────────────────────────
  Future<List<BolaoMember>> fetchMembers(String groupId) async {
    final snap = await _groups.doc(groupId).collection('members').get();
    return snap.docs
        .map((d) => BolaoMember.fromFirestore(d.id, d.data()))
        .toList();
  }

  // ── Palpite de jogo por grupo ────────────────────────────────────────────
  CollectionReference _predictions(String groupId, String userId) => _groups
      .doc(groupId)
      .collection('members')
      .doc(userId)
      .collection('predictions');

  Future<Prediction?> fetchPrediction(
      String groupId, String userId, String matchId) async {
    final doc = await _predictions(groupId, userId).doc(matchId).get();
    if (!doc.exists) return null;
    return Prediction.fromFirestore(matchId, doc.data() as Map<String, dynamic>);
  }

  Future<Map<String, Prediction>> fetchAllPredictions(
      String groupId, String userId) async {
    final snap = await _predictions(groupId, userId).get();
    return {
      for (final d in snap.docs)
        d.id: Prediction.fromFirestore(d.id, d.data() as Map<String, dynamic>)
    };
  }

  Future<void> savePrediction(String groupId, Prediction p) async {
    await _predictions(groupId, p.userId).doc(p.matchId).set({
      ...p.toFirestore(),
      'saved_at': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteAllPredictions(String groupId, String userId) async {
    final snap = await _predictions(groupId, userId).get();
    final batch = _db.batch();
    for (final doc in snap.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
  }

  Future<void> deleteAllKnockoutPredictions(
      String groupId, String userId) async {
    final ref = _groups
        .doc(groupId)
        .collection('members')
        .doc(userId)
        .collection('knockout_predictions');
    final snap = await ref.get();
    final batch = _db.batch();
    for (final doc in snap.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
  }

  Future<void> deleteKnockoutPredictionsForSlots(
      String groupId, String userId, List<String> slotIds) async {
    if (slotIds.isEmpty) return;
    final ref = _groups
        .doc(groupId)
        .collection('members')
        .doc(userId)
        .collection('knockout_predictions');
    final batch = _db.batch();
    for (final slotId in slotIds) {
      batch.delete(ref.doc(slotId));
    }
    await batch.commit();
  }

  // ── Palpite extra por grupo ──────────────────────────────────────────────
  CollectionReference _extraPredictions(String groupId, String userId) =>
      _groups
          .doc(groupId)
          .collection('members')
          .doc(userId)
          .collection('extra_predictions');

  Future<Map<String, ExtraPrediction>> fetchAllExtraPredictions(
      String groupId, String userId) async {
    final snap = await _extraPredictions(groupId, userId).get();
    return {
      for (final d in snap.docs)
        d.id: ExtraPrediction.fromFirestore(
            d.id, d.data() as Map<String, dynamic>)
    };
  }

  Future<void> saveExtraPrediction(
      String groupId, ExtraPrediction p) async {
    await _extraPredictions(groupId, p.userId)
        .doc(p.questionId)
        .set({
      ...p.toFirestore(),
      'saved_at': FieldValue.serverTimestamp(),
    });
  }

  // ── Buscar e-mail de um usuário ─────────────────────────────────────────
  Future<String?> fetchUserEmail(String uid) async {
    final doc = await _db.collection('users').doc(uid).get();
    return doc.data()?['email'] as String?;
  }

  // ── Registrar último acesso ao grupo ────────────────────────────────────
  Future<void> updateLastAccessed(String groupId) async {
    await _groups.doc(groupId).update({
      'last_accessed_at': FieldValue.serverTimestamp(),
    });
  }

  // ── Verificar se usuário é membro ────────────────────────────────────────
  Future<BolaoMember?> fetchMember(String groupId, String userId) async {
    final doc =
        await _groups.doc(groupId).collection('members').doc(userId).get();
    if (!doc.exists) return null;
    return BolaoMember.fromFirestore(doc.id, doc.data()!);
  }

  // ── Sair do grupo ────────────────────────────────────────────────────────
  Future<void> leaveGroup(String groupId, String userId) async {
    await _groups.doc(groupId).collection('members').doc(userId).delete();
    await _db.collection('users').doc(userId).update({
      'group_ids': FieldValue.arrayRemove([groupId]),
    });
  }

  // ── Deletar grupo (apenas admin) ─────────────────────────────────────────
  Future<void> deleteGroup(String groupId) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    await _groups.doc(groupId).delete();
    await _db.collection('users').doc(uid).update({
      'group_ids': FieldValue.arrayRemove([groupId]),
    });
  }
}
