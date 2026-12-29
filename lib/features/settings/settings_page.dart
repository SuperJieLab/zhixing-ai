import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:zhixing_ai/core/ui/app_tokens.dart';
import 'package:zhixing_ai/features/settings/providers/settings_provider.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<SettingsProvider>(
      create: (_) => SettingsProvider(),
      child: const _SettingsBody(),
    );
  }
}

class _SettingsBody extends StatefulWidget {
  const _SettingsBody();

  @override
  State<_SettingsBody> createState() => _SettingsBodyState();
}

class _SettingsBodyState extends State<_SettingsBody> {
  final _baseUrl = TextEditingController();
  final _apiKey = TextEditingController();
  final _modelName = TextEditingController();
  final _baseUrlFocus = FocusNode();
  final _apiKeyFocus = FocusNode();
  final _modelNameFocus = FocusNode();
  final _baseUrlKey = GlobalKey();
  final _apiKeyKey = GlobalKey();
  final _modelNameKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    final provider = context.read<SettingsProvider>();
    _baseUrl.text = provider.cloudApiBaseUrl;
    _apiKey.text = provider.cloudApiKey;
    _modelName.text = provider.cloudModelName;
  }

  @override
  void dispose() {
    _baseUrl.dispose();
    _apiKey.dispose();
    _modelName.dispose();
    _baseUrlFocus.dispose();
    _apiKeyFocus.dispose();
    _modelNameFocus.dispose();
    super.dispose();
  }

  List<String> _missingCloudFields(SettingsProvider provider) => [
        if (provider.cloudApiBaseUrl.trim().isEmpty) 'API 地址',
        if (provider.cloudApiKey.trim().isEmpty) 'API Key',
        if (provider.cloudModelName.trim().isEmpty) '模型名',
      ];

  Future<void> _goToMissingField(List<String> missing) async {
    if (missing.isEmpty) return;
    final target = switch (missing.first) {
      'API 地址' => (_baseUrlKey, _baseUrlFocus),
      'API Key' => (_apiKeyKey, _apiKeyFocus),
      _ => (_modelNameKey, _modelNameFocus),
    };
    final fieldContext = target.$1.currentContext;
    if (fieldContext == null) return;
    await Scrollable.ensureVisible(
      fieldContext,
      alignment: 0.15,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 250),
    );
    if (mounted) target.$2.requestFocus();
  }

  Future<void> _onCloudModeChanged(bool value) async {
    final provider = context.read<SettingsProvider>();
    // 门禁：三件套未配齐不允许开启。
    if (value && !provider.isCloudApiConfigured) {
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('请先配置云端 API'),
          content: const Text(
            '开启云端对话前，请在「云端模型 API」中填写 API 地址、API Key 和模型名。',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('知道了'),
            ),
          ],
        ),
      );
      return;
    }
    if (value && !provider.chatCloudConsented) {
      final agreed = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('云端对话说明'),
          content: const Text(
            '开启云端对话后，你的对话内容将离开设备：直连发送至'
            '你配置的模型服务商标识的服务器处理，本应用服务端'
            '不经手。本地模式则全程在设备内完成，不出设备。'
            '请确认你是否接受将对话内容上传至该服务商。',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('同意并开启'),
            ),
          ],
        ),
      );
      if (agreed != true) return;
      await provider.setChatCloudConsented(true);
    }
    await provider.setChatCloudMode(value);
  }

  Future<void> _onAiPushChanged(bool value) async {
    final provider = context.read<SettingsProvider>();
    if (value && !provider.aiPushConsented) {
      final agreed = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('AI 优化推送说明'),
          content: const Text(
            '开启后将上传目标标题、分类、截止日期和策略描述到服务端，'
            '用于 AI 分析推送时机。对话原文不会被上传。数据在服务端'
            '处理完成后即丢弃，不会持久化存储。',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('同意并开启'),
            ),
          ],
        ),
      );
      if (agreed != true) return;
      await provider.setAiPushConsented(true);
    }
    await provider.setUseAiOptimizedPush(value);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SettingsProvider>();
    final tokens = AppTokens.of(context);
    final missing = _missingCloudFields(provider);

    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _section(
              tokens,
              title: '设备与模型',
              children: [
                SwitchListTile(
                  title: const Text('GPU 加速'),
                  subtitle: const Text(
                    '开启后模型全量卸载到 GPU（Metal），真机推理更快；'
                    '模拟器上 Metal 后端可能初始化失败，可关闭改用纯 CPU。',
                  ),
                  value: provider.useGpuAcceleration,
                  onChanged: (value) => provider.setUseGpuAcceleration(value),
                ),
              ],
              timing: '修改后下次加载模型时生效，当前对话不受影响。',
            ),
            _section(
              tokens,
              title: '云端对话',
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.xl,
                    AppSpacing.lg,
                    AppSpacing.md,
                  ),
                  child: _buildCloudConfig(tokens),
                ),
                if (missing.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.xs,
                      AppSpacing.lg,
                      AppSpacing.sm,
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.info_outline,
                            size: 18, color: tokens.clayInk),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            '还缺：${missing.join('、')}',
                            style:
                                AppTypography.body.copyWith(color: tokens.clayInk),
                          ),
                        ),
                        TextButton(
                          onPressed: () => _goToMissingField(missing),
                          child: const Text('去补全'),
                        ),
                      ],
                    ),
                  ),
                SwitchListTile(
                  title: const Text('云端对话模式'),
                  subtitle: const Text(
                    '开启后，对话内容直连你配置的模型 API（OpenAI 兼容），'
                    '不经过本应用服务端。\n默认关闭，本地模式全程不出设备。',
                  ),
                  value: provider.chatCloudMode,
                  onChanged: _onCloudModeChanged,
                ),
              ],
              timing: '云端配置即时保存；切换后下一次新对话生效。',
            ),
            _section(
              tokens,
              title: '提醒',
              children: [
                SwitchListTile(
                  title: const Text('AI 优化推送'),
                  subtitle: const Text(
                    '开启后，服务端使用 AI 分析你的目标数据，生成更智能的推送提醒。\n'
                    '对话原文不会被上传。',
                  ),
                  value: provider.useAiOptimizedPush,
                  onChanged: _onAiPushChanged,
                ),
              ],
              timing: '修改后下次同步即生效。',
            ),
          ],
        ),
      ),
    );
  }

  Widget _section(
    AppTokens tokens, {
    required String title,
    required List<Widget> children,
    required String timing,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.xl,
        AppSpacing.lg,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: AppTypography.sectionTitle.copyWith(color: tokens.ink),
          ),
          const SizedBox(height: AppSpacing.sm),
          Material(
            color: tokens.card,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
              side: BorderSide(color: tokens.line),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(children: children),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            timing,
            style: AppTypography.meta.copyWith(color: tokens.muted),
          ),
        ],
      ),
    );
  }

  Widget _buildCloudConfig(AppTokens tokens) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '云端模型 API',
          style: AppTypography.bodyLarge.copyWith(color: tokens.ink),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'OpenAI 兼容端点；三项填写完整后才能开启云端对话模式。',
          style: AppTypography.meta.copyWith(color: tokens.muted),
        ),
        const SizedBox(height: AppSpacing.xs),
        TextField(
          key: _baseUrlKey,
          controller: _baseUrl,
          focusNode: _baseUrlFocus,
          keyboardType: TextInputType.url,
          decoration: const InputDecoration(
            labelText: 'API 地址',
            hintText: 'https://api.deepseek.com',
          ),
          onChanged: (v) =>
              context.read<SettingsProvider>().setCloudApiBaseUrl(v),
        ),
        TextField(
          key: _apiKeyKey,
          controller: _apiKey,
          focusNode: _apiKeyFocus,
          obscureText: true,
          autocorrect: false,
          enableSuggestions: false,
          decoration: const InputDecoration(
            labelText: 'API Key',
            hintText: 'sk-...',
          ),
          onChanged: (v) => context.read<SettingsProvider>().setCloudApiKey(v),
        ),
        TextField(
          key: _modelNameKey,
          controller: _modelName,
          focusNode: _modelNameFocus,
          decoration: const InputDecoration(
            labelText: '模型名',
            hintText: 'deepseek-chat',
          ),
          onChanged: (v) =>
              context.read<SettingsProvider>().setCloudModelName(v),
        ),
      ],
    );
  }
}
