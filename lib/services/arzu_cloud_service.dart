import 'dart:convert';
import 'package:http/http.dart' as http;

class CloudChunk {
  final String? text;
  final List<dynamic>? toolCalls;
  final int? inputTokens;
  final int? outputTokens;

  CloudChunk({this.text, this.toolCalls, this.inputTokens, this.outputTokens});
}

class ArzuCloudService {
  final String baseUrl;
  final String apiKey;

  ArzuCloudService({required this.baseUrl, required this.apiKey});

  Uri get _chatUri {
    final root = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    return Uri.parse('$root/api/v1/arzuai/chat');
  }

  Stream<CloudChunk> streamChat({
    required String model,
    required List<Map<String, dynamic>> messages,
    List<Map<String, dynamic>> tools = const [],
    double? temperature,
    bool Function()? isCancelled,
  }) async* {
    if (apiKey.trim().isEmpty) {
      throw Exception('Arzu Cloud kaliti yo‘q. Sozlamalardan kiriting.');
    }

    final request = http.Request('POST', _chatUri);
    request.headers['Content-Type'] = 'application/json';
    request.headers['X-Arzu-Key'] = apiKey;
    request.body = jsonEncode({
      'model': model,
      'messages': messages,
      if (tools.isNotEmpty) 'tools': tools,
      if (temperature != null) 'options': {'temperature': temperature},
      'stream': true,
    });

    final client = http.Client();
    try {
      final response = await client.send(request);
      if (response.statusCode != 200) {
        final errorBody = await response.stream.bytesToString();
        throw Exception('Arzu Cloud xatosi (${response.statusCode}): $errorBody');
      }

      await for (final line in response.stream
          .transform(utf8.decoder)
          .transform(const LineSplitter())) {
        if (isCancelled?.call() ?? false) break;
        if (line.trim().isEmpty) continue;

        final data = jsonDecode(line);
        if (data is Map && data['error'] != null) {
          throw Exception(data['error'].toString());
        }
        final message = data['message'];
        yield CloudChunk(
          text: message != null
              ? (message['content'] as String?)
              : (data['response'] as String?),
          toolCalls: message != null
              ? (message['tool_calls'] as List<dynamic>?)
              : null,
          inputTokens: data['prompt_eval_count'] as int?,
          outputTokens: data['eval_count'] as int?,
        );
        if (data['done'] == true) break;
      }
    } catch (e) {
      throw Exception('Arzu Cloud ulanishi uzildi: $e');
    } finally {
      client.close();
    }
  }
}
