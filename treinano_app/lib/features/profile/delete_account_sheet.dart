import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/repositories/auth_repository.dart';
import '../../providers/app_providers.dart';

/// Exclusão de conta, exigida pela App Store em todo app com cadastro
/// (diretriz 5.1.1(v)): tem de dar para apagar a conta de dentro do app,
/// não só pedir por e-mail.
///
/// Pede a senha porque o Firebase só apaga a conta com login recente — e,
/// de quebra, é a confirmação de que é mesmo o dono da conta.
Future<bool> showDeleteAccountSheet(BuildContext context) async {
  final apagou = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    isDismissible: false,
    enableDrag: false,
    builder: (context) => const _DeleteAccountSheet(),
  );
  return apagou ?? false;
}

class _DeleteAccountSheet extends ConsumerStatefulWidget {
  const _DeleteAccountSheet();

  @override
  ConsumerState<_DeleteAccountSheet> createState() =>
      _DeleteAccountSheetState();
}

class _DeleteAccountSheetState extends ConsumerState<_DeleteAccountSheet> {
  final _senha = TextEditingController();
  bool _ocultarSenha = true;
  bool _apagando = false;
  String? _erro;

  @override
  void dispose() {
    _senha.dispose();
    super.dispose();
  }

  Future<void> _excluir() async {
    if (_senha.text.isEmpty) {
      setState(() => _erro = 'Digite sua senha para confirmar');
      return;
    }

    final confirmou = await confirmDialog(
      context,
      title: 'Excluir a conta?',
      message:
          'Seus treinos, exercícios e fotos serão apagados agora. '
          'Isso não pode ser desfeito.',
      confirmLabel: 'Excluir tudo',
      destructive: true,
    );
    if (!confirmou || !mounted) return;

    setState(() {
      _apagando = true;
      _erro = null;
    });

    // O Navigator é capturado antes do await: a folha some junto com a
    // sessão assim que a conta deixa de existir.
    final navigator = Navigator.of(context);
    try {
      await ref
          .read(authRepositoryProvider)
          .deleteAccount(password: _senha.text);
      navigator.pop(true);
    } on AuthFailure catch (e) {
      if (!mounted) return;
      setState(() {
        _apagando = false;
        _erro = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _apagando = false;
        _erro = 'Não foi possível excluir a conta. Tente de novo.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final email = ref.watch(currentUserProvider)?.email ?? '';

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.warning_amber_rounded,
                    color: AppColors.danger,
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Excluir conta',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  if (!_apagando)
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(context).pop(false),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Vai ser apagado para sempre:',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: colors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const _Item('Todo o seu histórico de treinos'),
                    const _Item('Seus exercícios e a evolução de cada um'),
                    const _Item('Seu perfil, suas fotos e suas preferências'),
                    const _Item('O acesso com este e-mail'),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Confirme a senha de $email',
                style: TextStyle(fontSize: 12.5, color: colors.textMuted),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _senha,
                obscureText: _ocultarSenha,
                enabled: !_apagando,
                autofillHints: const [AutofillHints.password],
                decoration: InputDecoration(
                  hintText: 'Sua senha',
                  errorText: _erro,
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _ocultarSenha
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                    onPressed:
                        () => setState(() => _ocultarSenha = !_ocultarSenha),
                  ),
                ),
                onSubmitted: (_) => _apagando ? null : _excluir(),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.danger,
                ),
                onPressed: _apagando ? null : _excluir,
                icon:
                    _apagando
                        ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                        : const Icon(Icons.delete_forever),
                label: Text(
                  _apagando ? 'Apagando seus dados...' : 'Excluir minha conta',
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Se você só quer parar de usar por um tempo, saia da conta '
                'em vez de excluir — seus treinos continuam aqui.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.4,
                  color: colors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(
              Icons.remove_circle_outline,
              size: 14,
              color: AppColors.danger,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(texto, style: const TextStyle(fontSize: 13))),
        ],
      ),
    );
  }
}
