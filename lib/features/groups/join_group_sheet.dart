import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_functions/cloud_functions.dart';
import '../../data/repositories/group_repository.dart';

class JoinGroupSheet extends StatefulWidget {
  const JoinGroupSheet({super.key});

  @override
  State<JoinGroupSheet> createState() => _JoinGroupSheetState();
}

class _JoinGroupSheetState extends State<JoinGroupSheet> {
  final _codeCtrl = TextEditingController();
  final _repo = GroupRepository();
  bool _loading = false;
  String? _erro;
  bool _fechado = false;
  bool _enviando = false;
  bool _enviado = false;
  GroupClosedException? _closedInfo;
  String? _adminEmail;

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _entrar() async {
    final code = _codeCtrl.text.trim().toUpperCase();
    if (code.isEmpty) {
      setState(() => _erro = 'Informe o código de convite.');
      return;
    }

    setState(() {
      _loading = true;
      _erro = null;
      _fechado = false;
      _closedInfo = null;
      _adminEmail = null;
    });

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        setState(() {
          _loading = false;
          _erro = 'Usuário não autenticado.';
        });
        return;
      }

      final group = await _repo.joinByCode(code, user.uid);

      if (!mounted) return;

      if (group == null) {
        setState(() {
          _loading = false;
          _erro = 'Código inválido';
        });
        return;
      }

      Navigator.pop(context, group);
    } on GroupClosedException catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _fechado = true;
          _closedInfo = e;
        });
        _fetchAdminEmail(e.adminUid);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _erro = 'Erro ao entrar no bolão. Tente novamente.';
        });
      }
    }
  }

  Future<void> _fetchAdminEmail(String adminUid) async {
    if (adminUid.isEmpty) return;
    try {
      final email = await _repo.fetchUserEmail(adminUid);
      if (mounted) setState(() => _adminEmail = email);
    } catch (_) {}
  }

  Future<void> _enviarEmail() async {
    final info = _closedInfo;
    if (info == null) return;

    setState(() => _enviando = true);

    try {
      final fn = FirebaseFunctions.instanceFor(region: 'southamerica-east1')
          .httpsCallable('solicitarAcesso');

      await fn.call({
        'groupName': info.groupName,
        'inviteCode': info.inviteCode,
        'adminEmail': _adminEmail,
        'requesterEmail': FirebaseAuth.instance.currentUser?.email,
      });

      if (mounted) {
        setState(() => _enviado = true);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Erro ao enviar solicitação. Tente novamente.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        top: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom + 32,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Entrar em um bolão',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          if (_fechado) ...[
            const SizedBox(height: 20),
            _AvisoFechado(
              groupName: _closedInfo?.groupName,
              loadingEmail: _adminEmail == null && !(_enviado),
              enviando: _enviando,
              enviado: _enviado,
              onEnviarEmail: _enviarEmail,
            ),
            const SizedBox(height: 8),
          ] else ...[
            const Text(
              'Cole o código de convite que você recebeu.',
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 24),
            TextField(
              controller: _codeCtrl,
              textCapitalization: TextCapitalization.characters,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                letterSpacing: 4,
              ),
              decoration: const InputDecoration(
                labelText: 'Código (ex: A3B7C9)',
                prefixIcon: Icon(Icons.tag),
                border: OutlineInputBorder(),
              ),
            ),
            if (_erro != null) ...[
              const SizedBox(height: 12),
              Text(_erro!,
                  style: const TextStyle(color: Colors.red, fontSize: 13)),
            ],
            const SizedBox(height: 24),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF1A6B3C),
                minimumSize: const Size.fromHeight(48),
              ),
              onPressed: _loading ? null : _entrar,
              child: _loading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Entrar no bolão'),
            ),
          ],
        ],
      ),
    );
  }
}

class _AvisoFechado extends StatelessWidget {
  final String? groupName;
  final bool loadingEmail;
  final bool enviando;
  final bool enviado;
  final VoidCallback onEnviarEmail;

  const _AvisoFechado({
    required this.groupName,
    required this.loadingEmail,
    required this.enviando,
    required this.enviado,
    required this.onEnviarEmail,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.orange.shade50,
        border: Border.all(color: Colors.orange.shade300),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(Icons.lock_outline, color: Colors.orange.shade700, size: 18),
              const SizedBox(width: 8),
              Text(
                'Bolão fechado',
                style: TextStyle(
                    fontWeight: FontWeight.bold, color: Colors.orange.shade700),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            groupName != null
                ? 'O bolão "$groupName" não está aceitando novos participantes no momento.'
                : 'Este bolão não está aceitando novos participantes no momento.',
            style: const TextStyle(fontSize: 13),
          ),
          const SizedBox(height: 4),
          const Text(
            'Peça ao admin do bolão que solicite a liberação do acesso via e-mail:',
            style: TextStyle(fontSize: 13),
          ),
          const SizedBox(height: 4),
          const SelectableText(
            'sallesconsultant@gmail.com',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          ),
          const SizedBox(height: 16),
          if (enviado)
            Row(
              children: [
                Icon(Icons.check_circle, color: Colors.green.shade600, size: 18),
                const SizedBox(width: 8),
                Text(
                  'Solicitação enviada!',
                  style: TextStyle(
                    color: Colors.green.shade700,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            )
          else
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: (loadingEmail || enviando) ? null : onEnviarEmail,
                icon: (loadingEmail || enviando)
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.email_outlined, size: 18),
                label: const Text('Solicitar acesso'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.orange.shade700,
                  side: BorderSide(color: Colors.orange.shade400),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
