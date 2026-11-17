import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_colors.dart';
import '../../providers/announcement_provider.dart';

/// Faixa no topo com o aviso do administrador (manutenção / atualização).
/// Some sozinha quando não há aviso. O "X" fecha até o aviso mudar.
class AnnouncementBanner extends ConsumerWidget {
  const AnnouncementBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(announcementProvider);
    final a = s.current;
    if (a == null || !s.visible) return const SizedBox.shrink();

    final Color color;
    final IconData icon;
    switch (a.type) {
      case 'maintenance':
        color = AppColors.gold;
        icon = Icons.build_circle_outlined;
        break;
      case 'update':
        color = AppColors.green;
        icon = Icons.system_update_alt_rounded;
        break;
      default:
        color = AppColors.lavender;
        icon = Icons.info_outline_rounded;
    }

    return Container(
      width: double.infinity,
      color: color.withValues(alpha: 0.18),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 4, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(icon, color: color, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  a.message,
                  style: TextStyle(
                    color: AppColors.text,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    height: 1.3,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Fechar aviso',
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.close_rounded, color: AppColors.textMuted, size: 18),
                onPressed: () => ref.read(announcementProvider.notifier).dismiss(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Coloca a faixa de aviso acima de [child]. Quando a faixa está visível ela
/// já respeita a barra de status do celular, então o conteúdo de baixo
/// não repete esse espaço.
class AnnouncementScope extends ConsumerWidget {
  final Widget child;
  const AnnouncementScope({super.key, required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final visible = ref.watch(announcementProvider).visible;
    return Column(
      children: [
        const AnnouncementBanner(),
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeTop: visible,
            child: child,
          ),
        ),
      ],
    );
  }
}
