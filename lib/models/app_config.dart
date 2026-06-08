const kVertexModels = <String>[
  'gemini-3.1-pro-preview',
  'gemini-2.5-pro',
  'gemini-2.5-flash',
];

String vertexModelLabel(String id) {
  switch (id) {
    case 'gemini-3.1-pro-preview':
      return 'Gemini 3.1 Pro (Vertex)';
    case 'gemini-2.5-pro':
      return 'Gemini 2.5 Pro (Vertex)';
    case 'gemini-2.5-flash':
      return 'Gemini 2.5 Flash (Vertex)';
    default:
      return id;
  }
}

const kArzuCloudModels = <String>[
  'qwen3-coder:480b-cloud',
  'gemma4:31b-cloud',
];

bool cloudModelSupportsNativeTools(String model) {
  final m = model.toLowerCase();
  return m.contains('qwen') ||
      m.contains('coder') ||
      m.contains('llama3.1') ||
      m.contains('mistral');
}

class AppConfig {
  final String model;
  final bool useCloud;
  final String cloudModel;
  final String arzuCloudUrl;
  final String arzuCloudKey;
  final String outputDir;
  final double temperature;
  final bool autoRun;
  final int exteriorWall;
  final int interiorWall;
  final int wetWall;

  const AppConfig({
    this.model = 'gemini-3.1-pro-preview',
    this.useCloud = false,
    this.cloudModel = 'qwen3-coder:480b-cloud',
    this.arzuCloudUrl = 'https://core.arzucoder.uz',
    this.arzuCloudKey = '',
    this.outputDir = '',
    this.temperature = 0.4,
    this.autoRun = true,
    this.exteriorWall = 400,
    this.interiorWall = 200,
    this.wetWall = 100,
  });

  String get activeModel => useCloud ? cloudModel : model;

  AppConfig copyWith({
    String? model,
    bool? useCloud,
    String? cloudModel,
    String? arzuCloudUrl,
    String? arzuCloudKey,
    String? outputDir,
    double? temperature,
    bool? autoRun,
    int? exteriorWall,
    int? interiorWall,
    int? wetWall,
  }) {
    return AppConfig(
      model: model ?? this.model,
      useCloud: useCloud ?? this.useCloud,
      cloudModel: cloudModel ?? this.cloudModel,
      arzuCloudUrl: arzuCloudUrl ?? this.arzuCloudUrl,
      arzuCloudKey: arzuCloudKey ?? this.arzuCloudKey,
      outputDir: outputDir ?? this.outputDir,
      temperature: temperature ?? this.temperature,
      autoRun: autoRun ?? this.autoRun,
      exteriorWall: exteriorWall ?? this.exteriorWall,
      interiorWall: interiorWall ?? this.interiorWall,
      wetWall: wetWall ?? this.wetWall,
    );
  }

  Map<String, dynamic> toJson() => {
        'model': model,
        'useCloud': useCloud,
        'cloudModel': cloudModel,
        'arzuCloudUrl': arzuCloudUrl,
        'arzuCloudKey': arzuCloudKey,
        'outputDir': outputDir,
        'temperature': temperature,
        'autoRun': autoRun,
        'exteriorWall': exteriorWall,
        'interiorWall': interiorWall,
        'wetWall': wetWall,
      };

  factory AppConfig.fromJson(Map<String, dynamic> json) => AppConfig(
        model: json['model'] as String? ?? 'gemini-3.1-pro-preview',
        useCloud: json['useCloud'] as bool? ?? false,
        cloudModel: json['cloudModel'] as String? ?? 'qwen3-coder:480b-cloud',
        arzuCloudUrl:
            json['arzuCloudUrl'] as String? ?? 'https://core.arzucoder.uz',
        arzuCloudKey: json['arzuCloudKey'] as String? ?? '',
        outputDir: json['outputDir'] as String? ?? '',
        temperature: (json['temperature'] as num?)?.toDouble() ?? 0.4,
        autoRun: json['autoRun'] as bool? ?? true,
        exteriorWall: (json['exteriorWall'] as num?)?.toInt() ?? 400,
        interiorWall: (json['interiorWall'] as num?)?.toInt() ?? 200,
        wetWall: (json['wetWall'] as num?)?.toInt() ?? 100,
      );
}
