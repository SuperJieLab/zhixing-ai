import 'package:flutter/material.dart';
import 'package:zhixing_ai/core/ui/app_tokens.dart';
import 'package:zhixing_ai/features/dashboard/engine/today_focus.dart';

/// 今天页的主卡片：显示今日焦点、所属目标、截止日期与下一步。
class TodayFocusCard extends StatelessWidget {
  const TodayFocusCard({super.key, required this.focus, this.onTap});

  final TodayFocus focus;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    final goal = focus.goal;
    final strategy = focus.strategy;
    final deadline = goal.deadline;
    final hasDeadline = deadline != null && deadline.isNotEmpty;
    final hasNextStep =
        strategy.nextStep != null && strategy.nextStep!.isNotEmpty;

    return Material(
      color: tokens.deepSage,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.wb_sunny_outlined,
                    size: 16,
                    color: tokens.onDeepSage,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    '今日焦点',
                    style: AppTypography.eyebrow.copyWith(
                      color: tokens.onDeepSage,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                strategy.description,
                style: AppTypography.pageTitle.copyWith(
                  fontSize: 22,
                  height: 1.36,
                  color: tokens.onDeepSage,
                ),
              ),
              if (hasNextStep) ...[
                const SizedBox(height: AppSpacing.md),
                Text(
                  '下一步 · ${strategy.nextStep}',
                  style: AppTypography.body.copyWith(
                    height: 1.5,
                    color: tokens.onDeepSage,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      hasDeadline
                          ? '${goal.title} · 截止 $deadline'
                          : goal.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.meta.copyWith(
                        color: tokens.onDeepSage,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: tokens.onDeepSage,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.arrow_forward_rounded,
                      size: 18,
                      color: tokens.deepSage,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
