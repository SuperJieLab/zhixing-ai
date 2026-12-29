import 'package:material_ui/material_ui.dart';
import 'package:zhixing_ai/core/ui/app_tokens.dart';
import 'package:zhixing_ai/features/model_manager/model_manage_page.dart';
import 'package:zhixing_ai/features/settings/settings_page.dart';

/// 「我的」一级入口：设置与模型管理。
class MePage extends StatelessWidget {
  const MePage({super.key});

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    return Scaffold(
      backgroundColor: tokens.paper,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xl,
            AppSpacing.xl,
            AppSpacing.xl,
            AppSpacing.xxxl,
          ),
          children: [
            Text(
              '我的',
              style: AppTypography.pageTitle.copyWith(color: tokens.ink),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              '让这个助手更合你的习惯。',
              style: AppTypography.body.copyWith(color: tokens.muted),
            ),
            const SizedBox(height: AppSpacing.xxl),
            _MeEntry(
              icon: Icons.tune_rounded,
              title: '设置',
              subtitle: '偏好、云端 API 与提醒',
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const SettingsPage(),
                  ),
                );
              },
            ),
            const SizedBox(height: AppSpacing.sm),
            _MeEntry(
              icon: Icons.memory_rounded,
              title: '模型管理',
              subtitle: '下载与切换本地模型',
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const ModelManagePage(),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _MeEntry extends StatelessWidget {
  const _MeEntry({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    return Material(
      color: tokens.card,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: tokens.line),
          ),
          child: Row(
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
                      subtitle,
                      style: AppTypography.meta.copyWith(color: tokens.muted),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: tokens.muted),
            ],
          ),
        ),
      ),
    );
  }
}
