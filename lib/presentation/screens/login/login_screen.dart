import 'package:flutter/material.dart';
import '../../widgets/announcement_banner.dart';
import '../../widgets/max_width.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../providers/auth_provider.dart';
import '../../../data/services/biometric_service.dart';
import '../../../data/services/passkey_service.dart';
import '../auth/register_screen.dart';
import '../auth/forgot_password_screen.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey  = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool  _obscure  = true;
  bool  _bioReady = false; // digital ativada neste aparelho → mostra o botão
  bool  _pkReady  = false; // digital do navegador ativada → mostra o botão

  @override
  void initState() {
    super.initState();
    // Voltou para o login (erro/saída): descarta o que foi digitado antes.
    BiometricService.instance.clearPending();
    PasskeyService.instance.clearJustTyped();
    _checkBio();
    _checkPasskey();
  }

  Future<void> _checkPasskey() async {
    final svc = PasskeyService.instance;
    if (!svc.isEnabledHere) return;
    final ok = await svc.isSupported();
    if (mounted && ok != _pkReady) setState(() => _pkReady = ok);
  }

  Future<void> _checkBio() async {
    final svc = BiometricService.instance;
    final ready = await svc.isAvailable() && await svc.isEnabled();
    if (mounted && ready != _bioReady) setState(() => _bioReady = ready);
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;
    // Guarda (só em memória) o que foi digitado: se o login der certo, a tela
    // principal oferece ativar a digital. Se falhar, esta tela é refeita e
    // descarta.
    BiometricService.instance.rememberPending(_emailCtrl.text.trim(), _passCtrl.text);
    PasskeyService.instance.markJustTyped(_emailCtrl.text.trim());
    await ref.read(authProvider.notifier).login(
      _emailCtrl.text.trim(),
      _passCtrl.text,
    );
  }

  /// Login com a digital do navegador (passkey): o servidor confere a digital
  /// e devolve o login; nenhuma senha é usada.
  Future<void> _loginPasskey() async {
    final container = ProviderScope.containerOf(context);
    final messenger = ScaffoldMessenger.of(context);
    final result = await PasskeyService.instance.login();
    switch (result) {
      case PasskeyLoginResult.ok:
        container.read(authProvider.notifier).completeExternalLogin();
        break;
      case PasskeyLoginResult.cancelled:
        break; // cancelou: nada acontece
      case PasskeyLoginResult.expired:
        if (mounted) setState(() => _pkReady = false);
        messenger.showSnackBar(SnackBar(
          content: const Text('Esta digital não vale mais. Entre com e-mail e senha para ativar de novo.'),
          backgroundColor: AppColors.rose,
        ));
        break;
      case PasskeyLoginResult.failed:
        messenger.showSnackBar(SnackBar(
          content: const Text('Não foi possível entrar com a digital. Tente com e-mail e senha.'),
          backgroundColor: AppColors.rose,
        ));
        break;
    }
  }

  /// Login com a digital: pede a digital e, se reconhecida, faz o mesmo login
  /// de sempre com o e-mail/senha guardados. Qualquer problema = a pessoa
  /// continua podendo entrar normalmente com e-mail e senha.
  Future<void> _loginBio() async {
    final svc       = BiometricService.instance;
    // Pegos ANTES de esperar: esta tela é desmontada durante o login.
    final container = ProviderScope.containerOf(context);
    final messenger = ScaffoldMessenger.of(context);

    if (!await svc.authenticate(reason: 'Confirme sua digital para entrar no BelaAgenda')) {
      return; // cancelou ou não reconheceu: nada acontece
    }
    final cred = await svc.readCredentials();
    if (cred == null) {
      if (mounted) setState(() => _bioReady = false);
      return;
    }

    await container.read(authProvider.notifier).login(cred.email, cred.password);

    final after = container.read(authProvider);
    if (after.status != AuthStatus.authenticated &&
        after.error == 'E-mail ou senha inválidos') {
      // A senha mudou desde que a digital foi ativada: apaga o que estava
      // guardado e orienta a entrar de novo (o app oferece ativar outra vez).
      await svc.disable();
      messenger.showSnackBar(SnackBar(
        content: const Text('Sua senha mudou. Entre com e-mail e senha para ativar a digital de novo.'),
        backgroundColor: AppColors.rose,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(authProvider);
    final loading = state.status == AuthStatus.checking;

    return MaxWidth(
      // PC/notebook: largura de cartão; no celular nada muda.
      maxWidth: 460,
      child: Scaffold(
      body: AnnouncementScope(child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Logo ────────────────────
                  const Center(
                    child: Text('🌸', style: TextStyle(fontSize: 56)),
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: Text(
                      'BelaAgenda',
                      style: TextStyle(
                        color:      AppColors.text,
                        fontSize:   26,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Center(
                    child: Text(
                      'Agenda para negócios de beleza',
                      style: TextStyle(color: AppColors.textMuted, fontSize: 13),
                    ),
                  ),
                  const SizedBox(height: 40),

                  // ── E-mail ─────────────────
                  Text('E-mail', style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller:  _emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    style: TextStyle(color: AppColors.text),
                    decoration:  InputDecoration(
                      hintText:    'seuemail@exemplo.com',
                      prefixIcon:  Icon(Icons.email_outlined, color: AppColors.textMuted),
                    ),
                    validator: (v) => (v == null || v.isEmpty) ? 'Informe o e-mail' : null,
                  ),
                  const SizedBox(height: 16),

                  // ── Senha ───────────────────
                  Text('Senha', style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller:   _passCtrl,
                    obscureText:  _obscure,
                    style: TextStyle(color: AppColors.text),
                    decoration:   InputDecoration(
                      hintText:    '••••••••',
                      prefixIcon:  Icon(Icons.lock_outline, color: AppColors.textMuted),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                          color: AppColors.textMuted,
                        ),
                        onPressed: () => setState(() => _obscure = !_obscure),
                      ),
                    ),
                    validator: (v) => (v == null || v.isEmpty) ? 'Informe a senha' : null,
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const ForgotPasswordScreen()),
                      ),
                      child: Text('Esqueci minha senha', style: TextStyle(color: AppColors.lavender, fontSize: 12)),
                    ),
                  ),

                  // ── Erro ────────────────────
                  if (state.error != null)
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color:        AppColors.rose.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                        border:       Border.all(color: AppColors.rose.withValues(alpha: 0.3)),
                      ),
                      child: Text(
                        state.error!,
                        style: TextStyle(color: AppColors.rose, fontSize: 12),
                      ),
                    ),
                  const SizedBox(height: 12),

                  // ── Botão ───────────────────
                  ElevatedButton(
                    onPressed: loading ? null : _login,
                    child: loading
                        ? const SizedBox(
                            height: 20, width: 20,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                          )
                        : const Text('ENTRAR'),
                  ),
                  if (_pkReady) ...[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: loading ? null : _loginPasskey,
                      icon: const Icon(Icons.fingerprint),
                      label: const Text('ENTRAR COM A DIGITAL'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.rose,
                        side: BorderSide(color: AppColors.rose.withValues(alpha: 0.6)),
                        minimumSize: const Size.fromHeight(48),
                      ),
                    ),
                  ],
                  if (_bioReady) ...[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: loading ? null : _loginBio,
                      icon: const Icon(Icons.fingerprint),
                      label: const Text('ENTRAR COM A DIGITAL'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.rose,
                        side: BorderSide(color: AppColors.rose.withValues(alpha: 0.6)),
                        minimumSize: const Size.fromHeight(48),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Center(
                    child: TextButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const RegisterScreen()),
                      ),
                      child: Text.rich(
                        TextSpan(
                          text: 'Não tem conta? ',
                          style: TextStyle(color: AppColors.textMuted, fontSize: 13),
                          children: [
                            TextSpan(
                              text: 'Criar conta grátis',
                              style: TextStyle(color: AppColors.lavender, fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      )),
    ));
  }
}
