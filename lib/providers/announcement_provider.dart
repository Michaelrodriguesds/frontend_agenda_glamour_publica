import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/models/announcement_model.dart';
import '../data/services/status_service.dart';

class AnnouncementState {
  final Announcement? current;
  final String? dismissedKey; // aviso que o usuário fechou nesta sessão

  const AnnouncementState({this.current, this.dismissedKey});

  bool get visible => current != null && current!.key != dismissedKey;
}

/// Consulta /api/status ao abrir, a cada 5 minutos e quando o app volta do
/// segundo plano. Falha de rede NÃO apaga o aviso que já está na tela.
class AnnouncementNotifier extends StateNotifier<AnnouncementState>
    with WidgetsBindingObserver {
  final StatusService _service;
  Timer? _timer;

  AnnouncementNotifier(this._service) : super(const AnnouncementState()) {
    WidgetsBinding.instance.addObserver(this);
    refresh();
    _timer = Timer.periodic(const Duration(minutes: 5), (_) => refresh());
  }

  Future<void> refresh() async {
    try {
      final a = await _service.getAnnouncement();
      if (!mounted) return;
      state = AnnouncementState(current: a, dismissedKey: state.dismissedKey);
    } catch (_) {
      // sem internet / servidor acordando: mantém o que estava
    }
  }

  /// Fecha a faixa até o aviso mudar.
  void dismiss() {
    final c = state.current;
    if (c == null) return;
    state = AnnouncementState(current: c, dismissedKey: c.key);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}

final announcementProvider =
    StateNotifierProvider<AnnouncementNotifier, AnnouncementState>((ref) {
  return AnnouncementNotifier(StatusService());
});
