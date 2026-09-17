import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:zhixing_ai/core/data/models/chat_models.dart';

/// [ChatMessage] 落库编解码测试。
///
/// 编解码是**成对**的（`toJson` / `fromJson` 同处一文件），本文件锁住两者的
/// 对称性与向后兼容——这是「思考段落库」唯一有风险的环节：老行没有
/// `thinking` key，解码必须回落空串，否则历史会话整段读不出来。
void main() {
  test('往返：思考段与正文各自保留', () {
    const original = ChatMessage(
      role: MessageRole.ai,
      content: '正文答案',
      round: 3,
      thinking: '模型自述推理',
    );

    final restored = ChatMessage.fromJson(
      jsonDecode(jsonEncode(original.toJson())) as Map<String, dynamic>,
    );

    expect(restored.role, MessageRole.ai);
    expect(restored.content, '正文答案');
    expect(restored.round, 3);
    expect(restored.thinking, '模型自述推理');
  });

  test('空思考段不落 key（老数据形态一致）', () {
    const user = ChatMessage(
      role: MessageRole.user,
      content: '提问',
      round: 1,
    );

    expect(user.toJson().containsKey('thinking'), isFalse);
  });

  test('缺 thinking key 的老数据解码为空串，不抛', () {
    final legacy = jsonDecode(
      '[{"role":"ai","content":"老回答","round":2}]',
    ) as List;

    final restored = legacy
        .map((e) => ChatMessage.fromJson(e as Map<String, dynamic>))
        .toList();

    expect(restored.single.content, '老回答');
    expect(restored.single.thinking, '');
  });

  test('拷贝替换：withContent 保留思考段，withThinking 保留正文', () {
    const msg = ChatMessage(
      role: MessageRole.ai,
      content: '正文',
      round: 1,
      thinking: '思考',
    );

    expect(msg.withContent('新正文').thinking, '思考');
    expect(msg.withThinking('新思考').content, '正文');
    expect(msg.withContent('新正文').round, 1);
  });
}
