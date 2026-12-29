import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:zhixing_ai/core/llm/engine/active_model_manager.dart';
import 'package:zhixing_ai/core/data/models/available_model.dart';
import 'package:zhixing_ai/core/ui/app_tokens.dart';
import 'package:zhixing_ai/features/model_manager/engine/model_download_service.dart';
import 'package:zhixing_ai/features/model_manager/providers/model_download_provider.dart';

/// 模型管理页
///
/// 展示可用模型列表 + 下载交互。
/// 页面内部通过 ChangeNotifierProvider 管理 DownloadProvider 生命周期。
/// 模型就绪状态从全局 ActiveModelManager 读取。
class ModelManagePage extends StatelessWidget {
  /// 测试注入缝；不传时保持真实 [ModelDownloadService] 生产路径。
  final ModelDownloadService? downloadService;

  const ModelManagePage({super.key, this.downloadService});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => ModelDownloadProvider(
        manager: context.read<ActiveModelManager>(),
        service: downloadService,
      ),
      child: const _ModelManageContent(),
    );
  }
}

class _ModelManageContent extends StatelessWidget {
  const _ModelManageContent();

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('模型管理'),
        backgroundColor: tokens.paper,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
      ),
      backgroundColor: tokens.paper,
      body: ListView.builder(
        padding: const EdgeInsets.all(AppSpacing.lg),
        itemCount: AvailableModel.available.length,
        itemBuilder: (context, index) {
          final model = AvailableModel.available[index];
          return _ModelCard(model: model);
        },
      ),
    );
  }
}

class _ModelCard extends StatelessWidget {
  final AvailableModel model;

  const _ModelCard({required this.model});

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    final downloadProvider = context.watch<ModelDownloadProvider>();
    final downloadState = downloadProvider.stateOf(model.id);
    final manager = context.watch<ActiveModelManager>();
    final isActive = manager.activeModelId == model.id;
    final isDownloaded = manager.isDownloaded(model.id);

    // 优先显示全局就绪状态；其次看下载状态
    final state = (isActive || isDownloaded)
        ? const ModelDownloadState(
            status: DownloadStatus.completed,
            progress: 1.0,
          )
        : downloadState;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(color: tokens.line),
      ),
      color: tokens.card,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 标题行
            Row(
              children: [
                Icon(Icons.memory, size: 28, color: tokens.sage),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        model.name,
                        style: AppTypography.bodyLarge.copyWith(
                          color: tokens.ink,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        model.description,
                        style: AppTypography.body.copyWith(color: tokens.muted),
                      ),
                    ],
                  ),
                ),
                _buildAction(
                  context,
                  downloadProvider,
                  state,
                  isActive,
                  isDownloaded,
                ),
              ],
            ),

            const SizedBox(height: AppSpacing.md),

            // 模型详情
            Text(
              '${model.quant} 量化 · ${ModelDownloadProvider.formatBytes(model.sizeBytes)}',
              style: AppTypography.meta.copyWith(color: tokens.muted),
            ),

            // 下载进度条
            if (state.status == DownloadStatus.downloading) ...[
              const SizedBox(height: AppSpacing.md),
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.sm),
                child: LinearProgressIndicator(
                  value: state.progress > 0 ? state.progress : null,
                  minHeight: 6,
                  backgroundColor: tokens.sageWash,
                  valueColor: AlwaysStoppedAnimation<Color>(tokens.sage),
                  semanticsLabel: '${model.name} 下载进度',
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${(state.progress * 100).toInt()}%',
                    style: AppTypography.label.copyWith(color: tokens.ink),
                  ),
                  Text(
                    state.speedText,
                    style: AppTypography.meta.copyWith(color: tokens.muted),
                  ),
                  Text(
                    state.etaText,
                    style: AppTypography.meta.copyWith(color: tokens.muted),
                  ),
                ],
              ),
            ],

            // 失败消息
            if (state.status == DownloadStatus.failed && state.error != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                state.error!,
                style: AppTypography.meta.copyWith(color: tokens.danger),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],

            // 完成提示
            if (state.status == DownloadStatus.completed) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                '模型已就绪，可以开始对话了',
                style: AppTypography.meta.copyWith(color: tokens.sage),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildAction(
    BuildContext context,
    ModelDownloadProvider provider,
    ModelDownloadState state,
    bool isActive,
    bool isDownloaded,
  ) {
    final tokens = AppTokens.of(context);
    final manager = context.read<ActiveModelManager>();

    // 正在下载
    if (state.status == DownloadStatus.downloading) {
      return TextButton(
        onPressed: () => provider.cancelDownload(model.id),
        child: Text('取消', style: AppTypography.label.copyWith(color: tokens.muted)),
      );
    }

    // 已下载但非当前活跃 → 显示"切换使用"
    if (isDownloaded && !isActive) {
      return OutlinedButton.icon(
        onPressed: () => manager.switchToModel(model.id),
        icon: const Icon(Icons.swap_horiz, size: 18),
        label: const Text('使用'),
        style: OutlinedButton.styleFrom(
          foregroundColor: tokens.sage,
          side: BorderSide(color: tokens.sage),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
        ),
      );
    }

    // 当前活跃模型
    if (isActive) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.check_circle, color: tokens.sage, size: 22),
          const SizedBox(width: AppSpacing.xs),
          Text(
            '已就绪',
            style: AppTypography.label.copyWith(color: tokens.sage),
          ),
        ],
      );
    }

    // 未下载
    return OutlinedButton.icon(
      onPressed: () => provider.startDownload(model),
      icon: const Icon(Icons.download, size: 18),
      label: const Text('下载'),
      style: OutlinedButton.styleFrom(
        foregroundColor: tokens.sage,
        side: BorderSide(color: tokens.sage),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
      ),
    );
  }
}
