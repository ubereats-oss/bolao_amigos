import 'package:flutter/material.dart';
import '../../data/models/app_user.dart';
import '../../data/repositories/group_repository.dart';

class AdminUsersScreen extends StatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  final _repo = GroupRepository();
  late Future<List<AppUser>> _usersFuture;
  final Set<String> _toggling = {};

  @override
  void initState() {
    super.initState();
    _usersFuture = _repo.fetchAllUsers();
  }

  void _reload() {
    setState(() => _usersFuture = _repo.fetchAllUsers());
  }

  Future<void> _toggle(AppUser user, bool value) async {
    setState(() => _toggling.add(user.id));
    try {
      await _repo.setUserAuthorized(user.id, authorized: value);
      _reload();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Erro ao atualizar. Tente novamente.')),
        );
      }
    } finally {
      if (mounted) setState(() => _toggling.remove(user.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Usuários'),
        backgroundColor: const Color(0xFF1A6B3C),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _reload,
            tooltip: 'Atualizar',
          ),
        ],
      ),
      body: FutureBuilder<List<AppUser>>(
        future: _usersFuture,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(child: Text('Erro: ${snap.error}'));
          }
          final users = snap.data ?? [];
          if (users.isEmpty) {
            return const Center(child: Text('Nenhum usuário cadastrado.'));
          }

          final pendentes = users.where((u) => !u.isAuthorized && !u.isAdmin).toList();
          final autorizados = users.where((u) => u.isAuthorized || u.isAdmin).toList();

          return ListView(
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: [
              if (pendentes.isNotEmpty) ...[
                _SectionHeader(
                  label: 'Pendentes (${pendentes.length})',
                  color: Colors.orange.shade700,
                ),
                ...pendentes.map((u) => _UserTile(
                      user: u,
                      toggling: _toggling.contains(u.id),
                      onToggle: (v) => _toggle(u, v),
                    )),
              ],
              if (autorizados.isNotEmpty) ...[
                _SectionHeader(
                  label: 'Autorizados (${autorizados.length})',
                  color: const Color(0xFF1A6B3C),
                ),
                ...autorizados.map((u) => _UserTile(
                      user: u,
                      toggling: _toggling.contains(u.id),
                      onToggle: u.isAdmin ? null : (v) => _toggle(u, v),
                    )),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String label;
  final Color color;

  const _SectionHeader({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: color,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

class _UserTile extends StatelessWidget {
  final AppUser user;
  final bool toggling;
  final ValueChanged<bool>? onToggle;

  const _UserTile({
    required this.user,
    required this.toggling,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: user.isAdmin
            ? const Color(0xFF1A6B3C)
            : user.isAuthorized
                ? Colors.green.shade100
                : Colors.orange.shade100,
        child: Icon(
          user.isAdmin ? Icons.shield_outlined : Icons.person_outline,
          color: user.isAdmin
              ? Colors.white
              : user.isAuthorized
                  ? Colors.green.shade700
                  : Colors.orange.shade700,
        ),
      ),
      title: Text(
        user.name.isEmpty ? '(sem nome)' : user.name,
        style: const TextStyle(fontWeight: FontWeight.w500),
      ),
      subtitle: Text(user.email, style: const TextStyle(fontSize: 12)),
      trailing: toggling
          ? const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : user.isAdmin
              ? const Chip(
                  label: Text('Admin', style: TextStyle(fontSize: 11)),
                  padding: EdgeInsets.zero,
                )
              : Switch(
                  value: user.isAuthorized,
                  onChanged: onToggle,
                  activeColor: const Color(0xFF1A6B3C),
                ),
    );
  }
}
