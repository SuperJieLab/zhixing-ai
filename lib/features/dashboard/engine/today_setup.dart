import 'package:zhixing_ai/core/model_gateway.dart' show LlmPhase, LlmReadiness;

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
