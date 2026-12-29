import 'package:material_ui/material_ui.dart';
import 'package:zhixing_ai/core/data/models/dashboard_models.dart';
import 'package:zhixing_ai/core/ui/app_tokens.dart';

/// 目标分类色的唯一来源；仅用于图标/色块，不作为小字号文字颜色。
Color goalCategoryColor(GoalCategory category) {
  switch (category) {
    case GoalCategory.career:
      return AppTokens.light.sage;
    case GoalCategory.finance:
      return AppTokens.light.clayInk;
    case GoalCategory.relationship:
      return AppTokens.light.clayInk;
    case GoalCategory.health:
      return AppTokens.light.sage;
    case GoalCategory.growth:
      return AppTokens.light.deepSage;
    case GoalCategory.other:
      return AppTokens.light.muted;
  }
}
