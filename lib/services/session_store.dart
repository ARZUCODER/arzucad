import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/chat_message.dart';

class Session {
  final String id;
  final String title;
  final DateTime createdAt;
  final int tokens;
  final List<Map<String, dynamic>> messages;
  final Map<String, dynamic> drawing;

  Session({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.tokens,
    required this.messages,
    required this.drawing,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'createdAt': createdAt.toIso8601String(),
        'tokens': tokens,
        'messages': messages,
        'drawing': drawing,
      };

  factory Session.fromJson(Map<String, dynamic> j) => Session(
        id: j['id'] as String,
        title: j['title'] as String? ?? 'Chizma',
        createdAt:
            DateTime.tryParse(j['createdAt'] as String? ?? '') ?? DateTime.now(),
        tokens: (j['tokens'] as num?)?.toInt() ?? 0,
        messages: (j['messages'] as List?)
                ?.map((m) => Map<String, dynamic>.from(m as Map))
                .toList() ??
            [],
        drawing: Map<String, dynamic>.from(j['drawing'] as Map? ?? {}),
      );

  static String titleFrom(List<ChatMessage> messages) {
    for (final m in messages) {
      if (m.role == MessageRole.user && m.text.trim().isNotEmpty) {
        final t = m.text.trim();
        return t.length > 40 ? '${t.substring(0, 40)}…' : t;
      }
    }
    return 'Chizma';
  }
}

class SessionStore {
  static const _key = 'arzucad_sessions';
  static const _max = 40;

  static Future<List<Session>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list
          .map((e) => Session.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> _saveAll(List<Session> sessions) async {
    final prefs = await SharedPreferences.getInstance();
    final trimmed = sessions.take(_max).toList();
    await prefs.setString(
        _key, jsonEncode(trimmed.map((s) => s.toJson()).toList()));
  }

  static Future<void> upsert(Session session) async {
    final all = await load();
    all.removeWhere((s) => s.id == session.id);
    all.insert(0, session);
    await _saveAll(all);
  }

  static Future<void> delete(String id) async {
    final all = await load();
    all.removeWhere((s) => s.id == id);
    await _saveAll(all);
  }
}
