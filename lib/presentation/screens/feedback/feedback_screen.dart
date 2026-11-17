import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../data/services/feedback_service.dart';
import '../../widgets/max_width.dart';

/// Tela para o usuário relatar um erro ou sugerir uma melhoria.
/// A mensagem chega no painel do administrador.
class FeedbackScreen extends StatefulWidget {
  const FeedbackScreen({super.key});

  @override
  State<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends State<FeedbackScreen> {
  static const _typeValues = ['bug', 'melhoria', 'outro'];
  static const _typeLabels = ['🐞 Erro', '💡 Melhoria', '💬 Outro'];

  final _ctrl = TextEditingController();
  final _service = FeedbackService();
  String _type = 'bug';
  bool _sending = false;
  bool _sent = false;
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _ctrl.text.trim();
    if (text.length < 5) {
      setState(() => _error = 'Escreva pelo menos 5 caracteres.');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await _service.send(type: _type, message: text);
      if (!mounted) return;
      setState(() {
        _sending = false;
        _sent = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaxWidth(
      maxWidth: 560,
      child: Scaffold(
        appBar: AppBar(title: const Text('Enviar relato')),
        body: SafeArea(
          child: _sent ? _buildThanks() : _buildForm(),
        ),
      ),
    );
  }

  Widget _buildThanks() => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('✅', style: TextStyle(fontSize: 56)),
              const SizedBox(height: 16),
              Text('Recebemos seu relato!',
                  style: TextStyle(color: AppColors.text, fontSize: 20, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Text('Obrigado por ajudar a melhorar o app.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textMuted, fontSize: 14)),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('VOLTAR'),
              ),
            ],
          ),
        ),
      );

  Widget _buildForm() => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('O que você quer nos contar?',
              style: TextStyle(color: AppColors.text, fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text('Encontrou um erro ou tem uma ideia? Sua mensagem vai direto para quem cuida do app.',
              style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: List.generate(_typeValues.length, (i) {
              final selected = _type == _typeValues[i];
              return ChoiceChip(
                label: Text(_typeLabels[i]),
                selected: selected,
                selectedColor: AppColors.rose.withValues(alpha: 0.25),
                labelStyle: TextStyle(
                  color: selected ? AppColors.text : AppColors.textMuted,
                  fontWeight: FontWeight.w600,
                ),
                onSelected: (_) => setState(() => _type = _typeValues[i]),
              );
            }),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _ctrl,
            maxLines: 7,
            minLines: 5,
            maxLength: 1000,
            textCapitalization: TextCapitalization.sentences,
            style: TextStyle(color: AppColors.text),
            decoration: const InputDecoration(
              hintText: 'Descreva o erro (o que você fez e o que aconteceu) ou a melhoria que gostaria...',
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 4),
            Text(_error!, style: TextStyle(color: AppColors.rose, fontSize: 13)),
          ],
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: _sending ? null : _send,
            icon: _sending
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.send_rounded, size: 18),
            label: Text(_sending ? 'ENVIANDO...' : 'ENVIAR'),
          ),
        ],
      );
}
