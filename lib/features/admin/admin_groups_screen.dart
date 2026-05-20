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
  final _searchCtrl = TextEditingController();
  List<BolaoGroup>? _groups;
  String? _erro;
  String _query = '';

  List<BolaoGroup> get _filtered {
    if (_groups == null) return [];
    if (_query.isEmpty) return _groups!;
    final q = _query.toLowerCase();
    return _groups!.where((g) => g.name.toLowerCase().contains(q)).toList();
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

  Future<void> _deleteGroup(BolaoGroup g) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Deletar bolão'),
        content: Text('Tem certeza que deseja deletar "${g.name}"? Esta ação não pode ser desfeita.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Deletar'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _repo.deleteGroup(g.id);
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
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: 'Buscar bolão...',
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
          if (_groups != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '${_filtered.length} bolão(ões)',
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ),
            ),
          Expanded(
            child: _erro != null
                ? Center(child: Text(_erro!))
                : _groups == null
                    ? const Center(child: CircularProgressIndicator())
                    : _filtered.isEmpty
                        ? const Center(child: Text('Nenhum grupo encontrado.'))
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                            itemCount: _filtered.length,
                            itemBuilder: (_, i) => _GroupCard(
                              group: _filtered[i],
                              onToggle: () => _toggleAccepting(_filtered[i]),
                              onChangeLimit: () => _changeLimit(_filtered[i]),
                              onDelete: () => _deleteGroup(_filtered[i]),
                            ),
                          ),
          ),
        ],
      ),
    );
  }
}

class _GroupCard extends StatelessWidget {
  final BolaoGroup group;
  final VoidCallback onToggle;
  final VoidCallback onChangeLimit;
  final VoidCallback onDelete;

  const _GroupCard({
    required this.group,
    required this.onToggle,
    required this.onChangeLimit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final aberto = group.acceptingMembers;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    group.name,
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(
                        aberto ? Icons.lock_open : Icons.lock,
                        size: 13,
                        color: aberto ? Colors.green : Colors.red,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        aberto ? 'Aberto' : 'Fechado',
                        style: TextStyle(
                          color: aberto ? Colors.green : Colors.red,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Icon(Icons.people, size: 13, color: Colors.grey),
                      const SizedBox(width: 4),
                      Text(
                        group.maxMembers != null
                            ? '${group.memberCount}/${group.maxMembers}'
                            : '${group.memberCount}',
                        style:
                            const TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                      if (group.maxMembers != null) ...[
                        const SizedBox(width: 6),
                        GestureDetector(
                          onTap: onChangeLimit,
                          child: const Icon(Icons.edit,
                              size: 13, color: Colors.blue),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            Switch(
              value: aberto,
              activeColor: const Color(0xFF1A6B3C),
              onChanged: (_) => onToggle(),
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.red),
              tooltip: 'Deletar',
              onPressed: onDelete,
            ),
          ],
        ),
      ),
    );
  }
}
