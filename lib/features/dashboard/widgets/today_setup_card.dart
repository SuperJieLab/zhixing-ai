import 'package:flutter/material.dart';
import 'package:zhixing_ai/core/model_gateway.dart'
    show LlmPhase, LlmReadiness;
import 'package:zhixing_ai/core/ui/app_tokens.dart';

/// 今天页的当前模式引导类型。
enum TodaySetupKind { none, localModel, cloudConfig }

/// 仅当「当前所选模式」就绪失败时给引导：
/// 本地模式缺模型 → 模型管理；云端模式未配齐 → 设置。
/// 云端 ready 时即使没有本地模型也返回 none（不误伤 BYOK 用户）。
TodaySetupKind todaySetupKindFor({
  required LlmReadiness readiness,
  required bool chatCloudMode,
}) {
  if (readiness.phase != LlmPhase.failed) return TodaySetupKind.none;
  return chatCloudMode ? TodaySetupKind.cloudConfig : TodaySetupKind.localModel;
}

class TodaySetupCard extends StatelessWidget {
  const TodaySetupCard({
    super.key,
    required this.kind,
    this.onOpenModelManager,
    this.onOpenSettings,
  });

  final TodaySetupKind kind;
  final VoidCallback? onOpenModelManager;
  final VoidCallback? onOpenSettings;

  @override
  Widget build(BuildContext context) {
    if (kind == TodaySetupKind.none) return const SizedBox.shrink();

    final tokens = AppTokens.of(context);
    final isLocal = kind == TodaySetupKind.localModel;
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
              minimumSize: const Size(0, 44),
            ),
            child: Text(buttonText),
          ),
        ],
      ),
    );
  }
}
