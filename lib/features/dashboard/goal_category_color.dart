import 'package:flutter/material.dart';
import 'package:zhixing_ai/core/data/models/dashboard_models.dart';
import 'package:zhixing_ai/core/ui/theme.dart';

/// 目标分类色的唯一来源（原 GoalCard 视觉体随 Today 改版下线）。
Color goalCategoryColor(GoalCategory category) {
  switch (category) {
    case GoalCategory.career:
      return AppTheme.primary;
    case GoalCategory.finance:
      return AppTheme.accent;
    case GoalCategory.relationship:
      return const Color(0xFFD4838A);
    case GoalCategory.health:
      return const Color(0xFF5EA3A0);
    case GoalCategory.growth:
      return AppTheme.secondary;
    case GoalCategory.other:
      return const Color(0xFF9E9E9E);
  }
}
