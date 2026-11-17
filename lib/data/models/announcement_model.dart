/// Aviso global do administrador (manutenção / atualização / informativo).
class Announcement {
  final String type;    // 'maintenance' | 'update' | 'info'
  final String message;

  const Announcement({required this.type, required this.message});

  factory Announcement.fromJson(Map<String, dynamic> json) => Announcement(
        type: (json['type'] ?? 'info').toString(),
        message: (json['message'] ?? '').toString(),
      );

  /// Identifica "este aviso" — se o texto mudar, o aviso volta a aparecer
  /// mesmo para quem já tinha fechado o anterior.
  String get key => '$type|$message';
}
