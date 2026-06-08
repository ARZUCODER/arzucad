enum ToolStatus { pending, running, done, error }

class ToolResult {
  final bool ok;
  final String? output;
  final String? error;
  const ToolResult({required this.ok, this.output, this.error});
}

class ToolCall {
  final String id;
  final String name;
  final Map<String, Object?> args;
  ToolStatus status;
  ToolResult? result;
  final int textAnchor;

  ToolCall({
    required this.id,
    required this.name,
    required this.args,
    this.status = ToolStatus.running,
    this.textAnchor = 0,
    this.result,
  });

  String get summary {
    switch (name) {
      case 'draw_line':
        return 'Chiziq: ${args['x1']},${args['y1']} → ${args['x2']},${args['y2']}';
      case 'draw_circle':
        return 'Aylana r=${args['radius']}';
      case 'draw_rectangle':
        return 'To‘rtburchak ${args['width']}×${args['height']}';
      case 'draw_wall':
        return 'Devor';
      case 'draw_door':
        return 'Eshik';
      case 'add_text':
        return 'Matn: "${args['text']}"';
      case 'add_dimension':
        return 'O‘lcham';
      case 'set_layer':
        return 'Qatlam: ${args['name']}';
      case 'clear_drawing':
        return 'Chizmani tozalash';
      case 'web_search':
        return 'Qidiruv: ${args['query']}';
      case 'export_dxf':
        return 'DXF eksport';
      case 'push_to_autocad':
        return 'AutoCAD‘ga yuborish';
      case 'get_drawing_info':
        return 'Chizma ma‘lumoti';
      default:
        return name;
    }
  }
}
