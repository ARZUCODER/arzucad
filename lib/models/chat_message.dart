import 'tool_call.dart';

enum MessageRole { user, model }

class ChatMessage {
  final String id;
  final MessageRole role;
  String text;
  String? thinking;
  String? error;
  final List<ToolCall> toolCalls;
  final List<String> attachments;
  int inputTokens;
  int outputTokens;
  int totalTokens;
  final DateTime startedAt;

  ChatMessage({
    required this.id,
    required this.role,
    this.text = '',
    this.thinking,
    this.error,
    List<ToolCall>? toolCalls,
    List<String>? attachments,
    this.inputTokens = 0,
    this.outputTokens = 0,
    this.totalTokens = 0,
    DateTime? startedAt,
  })  : toolCalls = toolCalls ?? [],
        attachments = attachments ?? [],
        startedAt = startedAt ?? DateTime.now();

  Map<String, dynamic> toJson() => {
        'role': role.name,
        'text': text,
        'attachments': attachments,
        'totalTokens': totalTokens,
        'tools': toolCalls.map((t) => t.name).toList(),
      };

  factory ChatMessage.fromJson(String id, Map<String, dynamic> j) => ChatMessage(
        id: id,
        role: j['role'] == 'user' ? MessageRole.user : MessageRole.model,
        text: j['text'] as String? ?? '',
        attachments: (j['attachments'] as List?)?.cast<String>() ?? const [],
        totalTokens: (j['totalTokens'] as num?)?.toInt() ?? 0,
      );
}
