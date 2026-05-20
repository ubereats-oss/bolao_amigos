import 'package:flutter/material.dart';
import '../../data/models/bolao_group.dart';
import '../../data/repositories/group_repository.dart';

class AdminGroupsScreen extends StatefulWidget {
  const AdminGroupsScreen({super.key});

  @override
  State<AdminGroupsScreen> createState() => _AdminGroupsScreenState();
}

class _AdminGroupsScreenState extends State<AdminGroupsScreen> {
  final _repo = GroupRepository();
  List<BolaoGroup>? _groups;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _erro = null);
    try {
      final groups = await _repo.fetchAllGroups();
      if (mounted) setState(() => _groups = groups);
    } catch (_) {
      if (mounted) setState(() => _erro = 'Erro ao carregar grupos.');
    }
  }

  Future<void> _toggleAccepting(BolaoGroup g) async {
    if (g.acceptingMembers) {
      await _repo.setGroupAccepting(g.id, accepting: false);
      _load();
    } else {
      final max = await _showMaxMembersDialog(current: g.maxMembers);
      if (max == null) return;
      await _repo.setGroupAccepting(g.id, accepting: true, maxMembers: max);
      _load();
    }
  }

  Future<void> _changeLimit(BolaoGroup g) async {
    final max = await _showMaxMembersDialog(current: g.maxMembers);
    if (max == null) return;
    await _repo.updateGroupMaxMembers(g.id, max);
    _load();
  }

  Future<int?> _showMaxMembersDialog({int? current}) {
    final ctrl = TextEditingController(text: current?.toString() ?? '');
    return showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Limite de membros'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Número máximo de membros',
            hintText: 'Ex: 20',
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              final v = int.tryParse(ctrl.text.trim());
              if (v != null && v > 0) Navigator.pop(ctx, v);
            },
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Grupos'),
        backgroundColor: const Color(0xFF1A6B3C),
        foregroundColor: Colors.white,
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _load),
        ],
      ),
      body: _erro != null
          ? Center(child: Text(_erro!))
          : _groups == null
              ? const Center(child: CircularProgressIndicator())
              : _groups!.isEmpty
                  ? const Center(child: Text('Nenhum grupo criado.'))
                  : ListView.builder(
                      padding: const EdgeInsets.all(12),
                      itemCount: _groups!.length,
                      itemBuilder: (_, i) => _GroupCard(
                        group: _groups![i],
                        onToggle: () => _toggleAccepting(_groups![i]),
                        onChangeLimit: () => _changeLimit(_groups![i]),
                      ),
                    ),
    );
  }
}

class _GroupCard extends StatelessWidget {
  final BolaoGroup group;
  final VoidCallback onToggle;
  final VoidCallback onChangeLimit;

  const _GroupCard({
    required this.group,
    required this.onToggle,
    required this.onChangeLimit,
  });

  @override
  Widget build(BuildContext context) {
    final aberto = group.acceptingMembers;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    group.name,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
                Switch(
                  value: aberto,
                  activeColor: const Color(0xFF1A6B3C),
                  onChanged: (_) => onToggle(),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(
                  aberto ? Icons.lock_open : Icons.lock,
                  size: 14,
                  color: aberto ? Colors.green : Colors.red,
                ),
                const SizedBox(width: 4),
                Text(
                  aberto ? 'Aberto' : 'Fechado',
                  style: TextStyle(
                    color: aberto ? Colors.green : Colors.red,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(width: 16),
                const Icon(Icons.people, size: 14, color: Colors.grey),
                const SizedBox(width: 4),
                Text(
                  group.maxMembers != null
                      ? '${group.memberCount}/${group.maxMembers}'
                      : '${group.memberCount}',
                  style: const TextStyle(fontSize: 13, color: Colors.grey),
                ),
                if (group.maxMembers != null) ...[
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: onChangeLimit,
                    child: const Icon(Icons.edit, size: 14, color: Colors.blue),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
