import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../data/services/biometric_service.dart';
import '../../data/services/passkey_service.dart';

/// Convite para ativar o login com a digital.
///
/// Chamado uma vez quando a tela principal abre. Só faz algo se a pessoa
/// acabou de entrar digitando e-mail e senha (senão não há o que oferecer),
/// o aparelho tem digital cadastrada e ela ainda não ativou nem pediu
/// "não perguntar mais". Em qualquer outro caso, não faz nada.
enum _Choice { later, never, enable }

class BiometricOffer {
  BiometricOffer._();

  static Future<void> maybeOffer(BuildContext context) async {
    // No site / app instalado pelo navegador a digital é a do navegador (passkey).
    if (kIsWeb) return _offerPasskey(context);

    final svc     = BiometricService.instance;
    final pending = svc.takePending();
    if (pending == null) return;
    final messenger = ScaffoldMessenger.of(context);

    try {
      if (!await svc.isAvailable()) return;

      final stored = await svc.storedEmail();
      final sameAccount =
          stored != null && stored.toLowerCase() == pending.email.toLowerCase();

      // Já ativada para esta conta: só mantém a senha guardada em dia
      // (ex.: se ela foi trocada e a pessoa entrou digitando a nova).
      if (sameAccount) {
        await svc.enable(pending.email, pending.password);
        return;
      }
      // Ativada para OUTRA conta → pergunta se quer trocar; nunca ativada
      // e com "não perguntar mais" → respeita.
      if (stored == null && await svc.neverAsk()) return;
      if (!context.mounted) return;

      final choice = await showDialog<_Choice>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppColors.card,
          title: Row(children: [
            Icon(Icons.fingerprint, color: AppColors.rose),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                stored == null ? 'Entrar com a digital?' : 'Trocar a conta da digital?',
                style: TextStyle(color: AppColors.text, fontSize: 16),
              ),
            ),
          ]),
          content: Text(
            stored == null
                ? 'Nas próximas vezes você poderá entrar só com a sua digital, '
                  'sem digitar e-mail e senha. Seus dados ficam guardados com '
                  'segurança neste aparelho, e você pode desativar quando quiser.'
                : 'A digital está ativada para outra conta. Quer passar a usar '
                  'a digital para esta conta?',
            style: TextStyle(color: AppColors.textMuted, fontSize: 13),
          ),
          actions: [
            if (stored == null)
              TextButton(
                onPressed: () => Navigator.pop(ctx, _Choice.never),
                child: Text('Não perguntar mais',
                    style: TextStyle(color: AppColors.textMuted)),
              ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, _Choice.later),
              child: Text('Agora não', style: TextStyle(color: AppColors.textMuted)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, _Choice.enable),
              child: Text('Ativar',
                  style: TextStyle(color: AppColors.rose, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      );

      if (choice == _Choice.never) {
        await svc.setNeverAsk(true);
        return;
      }
      if (choice != _Choice.enable) return;

      // Confirma que a digital funciona ANTES de guardar qualquer coisa.
      final ok = await svc.authenticate(
        reason: 'Confirme sua digital para ativar o login com a digital',
      );
      if (ok) {
        await svc.enable(pending.email, pending.password);
        messenger.showSnackBar(SnackBar(
          content: const Text('✅ Login com digital ativado'),
          backgroundColor: AppColors.green,
        ));
      } else {
        messenger.showSnackBar(SnackBar(
          content: const Text('Não consegui confirmar a digital. Nada foi ativado.'),
          backgroundColor: AppColors.textMuted,
        ));
      }
    } catch (_) {
      // Qualquer falha aqui nunca pode atrapalhar o uso do app.
    }
  }

  // ── Versão para o navegador (passkey): não guarda senha nenhuma ──
  static Future<void> _offerPasskey(BuildContext context) async {
    final svc   = PasskeyService.instance;
    final email = svc.takeJustTyped();
    if (email == null) return; // não acabou de digitar e-mail e senha
    final messenger = ScaffoldMessenger.of(context);

    try {
      if (!await svc.isSupported()) return;

      final enabled = svc.isEnabledHere;
      final sameAccount = enabled &&
          (svc.savedEmail ?? '').toLowerCase() == email.toLowerCase();
      if (sameAccount) return;                // já ativada para esta conta
      if (!enabled && svc.neverAsk) return;   // pediu para não perguntar
      if (!context.mounted) return;

      final choice = await showDialog<_Choice>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppColors.card,
          title: Row(children: [
            Icon(Icons.fingerprint, color: AppColors.rose),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                enabled ? 'Trocar a conta da digital?' : 'Entrar com a digital?',
                style: TextStyle(color: AppColors.text, fontSize: 16),
              ),
            ),
          ]),
          content: Text(
            enabled
                ? 'A digital deste aparelho está ativada para outra conta. Quer '
                  'passar a usar a digital para esta conta?'
                : 'Nas próximas vezes você poderá entrar só com a sua digital, '
                  'sem digitar e-mail e senha. Nenhuma senha fica guardada no '
                  'aparelho, e você pode desativar quando quiser.',
            style: TextStyle(color: AppColors.textMuted, fontSize: 13),
          ),
          actions: [
            if (!enabled)
              TextButton(
                onPressed: () => Navigator.pop(ctx, _Choice.never),
                child: Text('Não perguntar mais',
                    style: TextStyle(color: AppColors.textMuted)),
              ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, _Choice.later),
              child: Text('Agora não', style: TextStyle(color: AppColors.textMuted)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, _Choice.enable),
              child: Text('Ativar',
                  style: TextStyle(color: AppColors.rose, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      );

      if (choice == _Choice.never) {
        svc.setNeverAsk(true);
        return;
      }
      if (choice != _Choice.enable) return;

      final ok = await svc.enable(email);
      messenger.showSnackBar(SnackBar(
        content: Text(ok
            ? '✅ Login com digital ativado'
            : 'Não consegui confirmar a digital. Nada foi ativado.'),
        backgroundColor: ok ? AppColors.green : AppColors.textMuted,
      ));
    } catch (_) {
      // Qualquer falha aqui nunca pode atrapalhar o uso do app.
    }
  }
}
