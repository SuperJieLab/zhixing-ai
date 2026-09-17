/// 思考块的标签字面量（**唯一出处**）。
///
/// 流式分段器（`generation/think_stream_filter.dart`）与非流式剥离
/// （本文件的 [stripThinkTags]）必须认同一组标签，否则两条路径行为分叉。
const List<String> kThinkOpenTags = ['<think>', '<思考>'];
const List<String> kThinkCloseTags = ['</think>', '</思考>'];

/// 去除 LLM 模型的 think/思考 标签及推理内容
///
/// Qwen 和 Bonsai 等模型在输出 JSON 或其他内容时，可能会先输出
/// `<think>...</think>` 或 `<思考>...</思考>` 推理块。
/// 该工具函数用于在 JSON 解析等场景前剥离这些标签，
/// 只保留标签后的实际内容。
///
/// 处理逻辑：
/// 1. 查找 `</think>` 或 `</思考>` 闭合标签，取闭合标签之后的内容
/// 2. 如果以 `<think>` / `<思考>` 开头但无闭合标签，返回空字符串
/// 3. 其他情况原样返回
///
/// **注意**：本函数**丢弃**思考内容。需要保留思考的路径（对话展示）走流式
/// 分段器 `ThinkStreamFilter`，不要用这里。
String stripThinkTags(String text) {
  final trimmed = text.trim();

  final close = _firstCloseTag(trimmed);
  if (close != null) {
    final after = trimmed.substring(close.$1 + close.$2).trim();
    if (after.isNotEmpty) return after;
  }

  if (kThinkOpenTags.any(trimmed.startsWith)) {
    return '';
  }

  return trimmed;
}

/// 首个闭合标签的（起点下标, 长度）；未找到返回 null。
///
/// 长度必须取 `tag.length`——`</think>` 是 8 个字符、`</思考>` 是 **5** 个，
/// 早先硬编码成 6 会多切一个字（正文首字被吃掉，且只在 `<思考>` 形态下出现）。
(int, int)? _firstCloseTag(String text) {
  (int, int)? best;
  for (final tag in kThinkCloseTags) {
    final i = text.indexOf(tag);
    if (i < 0) continue;
    if (best == null || i < best.$1) best = (i, tag.length);
  }
  return best;
}
