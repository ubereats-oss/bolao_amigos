import 'package:flutter/material.dart';
import '../../data/models/app_user.dart';
import '../../data/repositories/user_repository.dart';
import '../../services/auth_service.dart';

class AdminUsersScreen extends StatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  final _userRepo = UserRepository();
  final _authService = AuthService();
  final _searchCtrl = TextEditingController();

  List<AppUser>? _users;
  String? _erro;
  String _query = '';

  List<AppUser> get _filtered {
    if (_users == null) return [];
    if (_query.isEmpty) return _users!;
    final q = _query.toLowerCase();
    return _users!
        .where((u) =>
            u.name.toLowerCase().contains(q) ||
            u.email.toLowerCase().contains(q))
        .toList();
  }

  @override
  void initState() {
    super.initState();
    _searchCtrl.addListener(() => setState(() => _query = _searchCtrl.text));
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _erro = null);
    try {
      final users = await _userRepo.fetchAllUsers(includeEmail: true);
      if (mounted) setState(() => _users = users);
    } catch (_) {
      if (mounted) setState(() => _erro = 'Erro ao carregar usuários.');
    }
  }

  Future<void> _toggleActive(AppUser user) async {
    final novoEstado = !user.isActive;
    final label = novoEstado ? 'ativar' : 'desativar';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${novoEstado ? 'Ativar' : 'Desativar'} usuário'),
        content: Text(
            'Deseja $label a conta de "${user.name}"?\n\n'
            '${novoEstado ? 'O usuário poderá salvar palpites novamente.' : 'O usuário poderá ver tudo, mas não poderá salvar palpites.'}'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: novoEstado ? const Color(0xFF1A6B3C) : Colors.orange,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(novoEstado ? 'Ativar' : 'Desativar'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await _authService.setUserActive(user.id, novoEstado);
      setState(() {
        final idx = _users!.indexWhere((u) => u.id == user.id);
        if (idx != -1) {
          _users![idx] = AppUser(
            id: user.id,
            name: user.name,
            email: user.email,
            isAdmin: user.isAdmin,
            isActive: novoEstado,
            totalPoints: user.totalPoints,
          );
        }
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Erro ao atualizar usuário.'),
            backgroundColor: Colors.red,
          ),
        );
      }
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
            onPressed: _load,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: 'Buscar por nome ou e-mail...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () => _searchCtrl.clear(),
                      )
                    : null,
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
          if (_users != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '${_filtered.length} usuário(s)',
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ),
            ),
          Expanded(
            child: _erro != null
                ? Center(child: Text(_erro!))
                : _users == null
                    ? const Center(child: CircularProgressIndicator())
                    : _filtered.isEmpty
                        ? const Center(
                            child: Text('Nenhum usuário encontrado.'))
                        : ListView.builder(
                            padding:
                                const EdgeInsets.fromLTRB(12, 4, 12, 12),
                            itemCount: _filtered.length,
                            itemBuilder: (_, i) {
                              final u = _filtered[i];
                              return _UserCard(
                                user: u,
                                onToggle: () => _toggleActive(u),
                              );
                            },
                          ),
          ),
        ],
      ),
    );
  }
}

class _UserCard extends StatelessWidget {
  final AppUser user;
  final VoidCallback onToggle;

  const _UserCard({required this.user, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    final active = user.isActive;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        user.name,
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.bold),
                      ),
                      if (user.isAdmin) ...[
                        const SizedBox(width: 6),
                        const Icon(Icons.admin_panel_settings,
                            size: 14, color: Color(0xFF1A6B3C)),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    user.email,
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(
                        active ? Icons.check_circle : Icons.block,
                        size: 13,
                        color: active ? Colors.green : Colors.red,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        active ? 'Ativo' : 'Inativo',
                        style: TextStyle(
                          fontSize: 12,
                          color: active ? Colors.green : Colors.red,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Switch(
              value: active,
              activeThumbColor: const Color(0xFF1A6B3C),
              activeTrackColor: const Color(0xFF1A6B3C).withValues(alpha: 0.4),
              inactiveThumbColor: Colors.red,
              inactiveTrackColor: Colors.red.shade100,
              onChanged: (_) => onToggle(),
            ),
          ],
        ),
      ),
    );
  }
}
