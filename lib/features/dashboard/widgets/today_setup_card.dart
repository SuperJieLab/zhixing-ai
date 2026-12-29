import 'package:material_ui/material_ui.dart';
import 'package:zhixing_ai/core/ui/app_tokens.dart';

/// 当前模式不可用时的引导卡；模式判定由 `engine/today_setup.dart` 负责。
class TodaySetupCard extends StatelessWidget {
  const TodaySetupCard({
    super.key,
    required this.localSetup,
    this.onOpenModelManager,
    this.onOpenSettings,
  });

  /// true = 本地模式缺模型；false = 云端模式配置不完整。
  final bool localSetup;
  final VoidCallback? onOpenModelManager;
  final VoidCallback? onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    final isLocal = localSetup;
    final title = isLocal ? '本地模型还没准备好' : '云端 API 还没配置完整';
    final body = isLocal
        ? '下载 Qwen3.5-2B 后，就能离线开始对话。'
        : '补全 API 地址、Key 和模型名后，就能继续云端对话。';
    final buttonText = isLocal ? '去模型管理' : '去设置';
    final icon = isLocal ? Icons.download_outlined : Icons.cloud_outlined;
    final action = isLocal ? onOpenModelManager : onOpenSettings;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: tokens.card,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: tokens.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: tokens.sageWash,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Icon(icon, size: 18, color: tokens.sage),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTypography.label.copyWith(color: tokens.ink),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      body,
                      style: AppTypography.body.copyWith(color: tokens.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          OutlinedButton(
            onPressed: action,
            style: OutlinedButton.styleFrom(
              foregroundColor: tokens.sage,
              minimumSize: const Size(0, 48),
            ),
            child: Text(buttonText),
          ),
        ],
      ),
    );
  }
}
