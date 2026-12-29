import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:zhixing_ai/core/data/models/chat_models.dart';
import 'package:zhixing_ai/core/context/context_assembly.dart';
import 'package:zhixing_ai/core/context/cloud_context_policy.dart';
import 'package:zhixing_ai/core/context/context_budget.dart';
import 'package:zhixing_ai/core/context/local_context_policy.dart';
import 'package:zhixing_ai/core/llm/engine/llama_template_estimator.dart';
import 'package:zhixing_ai/core/llm/single_shot/input_guard.dart';
import 'package:zhixing_ai/core/model_gateway.dart' show ChatMode;
import 'package:zhixing_ai/core/context/summary_prompt.dart';

/// F2 阈值触发与压缩事务的判据（预算单位 = 字符，可控可预测）。
ChatMessage _msg(String content,
        {MessageRole role = MessageRole.user, int round = 1}) =>
    ChatMessage(role: role, content: content, round: round);

class _CharEstimator extends ContextEstimator {
  @override
  int estimateMessage(ChatMessage message) => message.content.length;

  @override
  int estimateText(String text) => text.length;
}

/// 估算器异常：含 x 的文本额外加 560 —— 让「摘要后重算仍 ≥ 触发线」可构造。
class _XPenaltyEstimator extends _CharEstimator {
  _XPenaltyEstimator([this.penalty = 560]);
  final int penalty;

  @override
  int estimateText(String text) =>
      super.estimateText(text) + (text.contains('x') ? penalty : 0);
}

class _RecordingSummarizer implements ConversationSummarizer {
  final List<({String previous, List<ChatMessage> evicted})> calls = [];
  String Function(String previous, List<ChatMessage> evicted)? impl;
  Future<String> Function(String previous, List<ChatMessage> evicted)? asyncImpl;
  Object? throwError;

  @override
  Future<String> summarize(
      String previousSummary, List<ChatMessage> evicted) async {
    calls.add((previous: previousSummary, evicted: evicted));
    if (throwError != null) throw throwError!;
    if (asyncImpl != null) return asyncImpl!(previousSummary, evicted);
    return impl?.call(previousSummary, evicted) ?? '摘要(${evicted.length})';
  }
}

class _TestPolicy extends BaseContextPolicy {
  _TestPolicy({
    required super.estimator,
    required super.budget,
    super.summarizer,
    super.minKeep,
    super.overflowKeep,
    super.triggerRatio,
    super.retainRatio,
    super.maxCompactionRounds,
    super.summaryInputBudget,
  });
}

_TestPolicy _policy({
  required int budget,
  required _RecordingSummarizer summarizer,
  int? summaryInputBudget,
  int minKeep = 2,
}) =>
    _TestPolicy(
      estimator: _CharEstimator(),
      budget: budget,
      summarizer: summarizer,
      minKeep: minKeep,
      summaryInputBudget: summaryInputBudget ?? 10000,
    );

void main() {
  late ContextState state;
  setUp(() => state = ContextState());

  group('阈值触发', () {
    test('总账低于触发线：不调摘要器、全量返回', () async {
      final summarizer = _RecordingSummarizer();
      final policy = _policy(budget: 1000, summarizer: summarizer);
      final history = List.generate(7, (i) => _msg('a' * 100));

      final ctx = await policy.assemble(history, state: state);

      expect(summarizer.calls, isEmpty);
      expect(ctx.messages.length, 7);
      expect(ctx.estimatedCost, 700);
      expect(ctx.costBefore, 700);
      expect(ctx.triggerLine, 800);
      expect(ctx.compactionRounds, 0);
      expect(state.k, 0);
      expect(state.summary, isEmpty);
    });

    test('总账达到触发线：即使装得下也压到保留线以内并提交', () async {
      final summarizer = _RecordingSummarizer();
      final policy = _policy(budget: 1000, summarizer: summarizer);
      final history = List.generate(8, (i) => _msg('a' * 100));

      final ctx = await policy.assemble(history, state: state);

      expect(summarizer.calls.length, 1);
      expect(summarizer.calls.single.previous, '');
      expect(summarizer.calls.single.evicted.length, 6);
      expect(ctx.messages.length, 2);
      expect(ctx.estimatedCost, lessThanOrEqualTo(300));
      expect(ctx.costBefore, 800);
      expect(state.k, 6);
      expect(state.summary, '摘要(6)');
      expect(ctx.compactionRounds, 1);
      expect(ctx.evictedCount, 6);
      expect(ctx.temporaryOmitted, 0);
      // 按返回内容 + 摘要卡重算，等于 estimatedCost（字面量手算：前缀 8 + 换行 1 + 摘要 5 + 200）
      expect(ctx.estimatedCost, 214);
    });

    test('总账恰等于触发线也触发（≥ 不是 >）', () async {
      final summarizer = _RecordingSummarizer();
      final policy = _policy(budget: 1000, summarizer: summarizer);
      final history = List.generate(8, (i) => _msg('a' * 100));

      final ctx = await policy.assemble(history, state: state);

      expect(ctx.costBefore, 800);
      expect(ctx.triggerLine, 800);
      expect(summarizer.calls, isNotEmpty);
    });

    test('成功压缩后同一历史再装配：不再调摘要器、沿用摘要卡', () async {
      final summarizer = _RecordingSummarizer();
      final policy = _policy(budget: 1000, summarizer: summarizer);
      final history = List.generate(8, (i) => _msg('a' * 100));

      await policy.assemble(history, state: state);
      final ctx = await policy.assemble(history, state: state);

      expect(summarizer.calls.length, 1);
      expect(ctx.messages.length, 2);
      expect(ctx.summaryCard, contains('摘要(6)'));
      expect(ctx.compactionRounds, 0);
      expect(ctx.evictedCount, 0);
    });

    test('触发线与保留线可注入：.5/.2 时到 1000 线才压、压到 400 内', () async {
      final summarizer = _RecordingSummarizer();
      final policy = _TestPolicy(
        estimator: _CharEstimator(),
        budget: 2000,
        summarizer: summarizer,
        triggerRatio: 0.5,
        retainRatio: 0.2,
        summaryInputBudget: 10000,
      );
      final history = List.generate(12, (i) => _msg('a' * 100)); // 1200

      final ctx = await policy.assemble(history, state: state);

      expect(ctx.triggerLine, 1000);
      expect(ctx.costBefore, 1200);
      expect(summarizer.calls, isNotEmpty);
      expect(ctx.estimatedCost, lessThanOrEqualTo(400));
    });

    test('摘要后仍 ≥ 触发线：按新摘要重算再压（有界）', () async {
      final summarizer = _RecordingSummarizer()..impl = (_, _) => 'x' * 150;
      final policy = _TestPolicy(
        estimator: _XPenaltyEstimator(),
        budget: 1000,
        summarizer: summarizer,
        summaryInputBudget: 10000,
        maxCompactionRounds: 2,
      );
      final history = List.generate(40, (i) => _msg('a' * 30));

      final ctx = await policy.assemble(history, state: state);

      expect(summarizer.calls.length, 2);
      expect(ctx.compactionRounds, 2);
      expect(ctx.estimatedCost, lessThanOrEqualTo(1000));
      expect(ctx.summaryCard, isNotNull);
    });

    test('含人设 + 摘要卡时：estimatedCost == 同 estimator 三元重算', () async {
      final e = _CharEstimator();
      final summarizer = _RecordingSummarizer();
      final policy = _TestPolicy(
        estimator: e,
        budget: 1000,
        summarizer: summarizer,
        summaryInputBudget: 10000,
      );
      final history = List.generate(8, (i) => _msg('a' * 100));

      final ctx = await policy.assemble(history,
          state: state, systemPrompt: 's' * 50);

      final recomputed = e.estimateText('s' * 50) +
          e.estimateText(ctx.summaryCard!) +
          e.estimateMessages(ctx.messages);
      expect(ctx.estimatedCost, recomputed);
      expect(ctx.estimatedCost, lessThanOrEqualTo(1000));
    });

    test('轮数用尽后仍 ≥ 触发线但 ≤ 预算：停在中间不算失败', () async {
      final summarizer = _RecordingSummarizer()..impl = (_, _) => 'x' * 150;
      final policy = _TestPolicy(
        estimator: _XPenaltyEstimator(700),
        budget: 1000,
        summarizer: summarizer,
        summaryInputBudget: 10000,
        maxCompactionRounds: 1,
      );
      final history = List.generate(40, (i) => _msg('a' * 30));

      final ctx = await policy.assemble(history, state: state);

      expect(ctx.compactionRounds, 1);
      expect(summarizer.calls.length, 1);
      expect(ctx.estimatedCost, greaterThanOrEqualTo(ctx.triggerLine));
      expect(ctx.estimatedCost, lessThanOrEqualTo(1000));
      expect(ctx.summaryFailed, isFalse);
      expect(ctx.temporaryOmitted, 0);
    });

    test('轮数用尽后仍 > 预算：临时收缩不提交（temporaryOmitted）', () async {
      final summarizer = _RecordingSummarizer()..impl = (_, _) => 'x' * 150;
      final policy = _TestPolicy(
        estimator: _XPenaltyEstimator(900),
        budget: 1000,
        summarizer: summarizer,
        summaryInputBudget: 10000,
        maxCompactionRounds: 1,
      );
      final history = List.generate(40, (i) => _msg('a' * 30));

      final ctx = await policy.assemble(history, state: state);

      expect(ctx.compactionRounds, 1);
      expect(state.k, 37); // 第一轮提交后不再前移
      expect(ctx.messages.length, 2);
      expect(ctx.temporaryOmitted, 1);
      expect(ctx.evictedCount, 38);
      expect(ctx.estimatedCost, greaterThan(1000));
    });

    test('minKeep 保底且仍超预算：不挤条，只按既有入口截断当前问题', () async {
      final e = _CharEstimator();
      final policy = _TestPolicy(
        estimator: e,
        budget: 1000,
        summarizer: _RecordingSummarizer(),
        summaryInputBudget: 10000,
      );
      final history = [_msg('a' * 450), _msg('b' * 600)]; // 总账 1050 > 预算 1000

      final ctx = await policy.assemble(history, state: state);

      expect(ctx.costBefore, 1050);
      expect(ctx.messages.length, 2); // 保底条不丢
      expect(ctx.temporaryOmitted, 0);
      expect(ctx.messages.last.content, startsWith(kInputTruncatedPrefix));
      expect(ctx.estimatedCost, e.estimateMessages(ctx.messages));
      expect(ctx.estimatedCost, greaterThan(1000));
    });

    test('minKeep 两条自身超保留线：触发但停在两条，不挤掉、不调摘要器', () async {
      final summarizer = _RecordingSummarizer();
      final policy = _policy(budget: 1000, summarizer: summarizer, minKeep: 2);
      // 各 450，总账 900 ≥ 800：触发；但保留线 300 装不下任何保底消息。
      final history = [_msg('a' * 450), _msg('b' * 450)];

      final ctx = await policy.assemble(history, state: state);

      expect(ctx.costBefore, 900);
      expect(ctx.triggerLine, 800);
      expect(summarizer.calls, isEmpty);
      expect(ctx.messages.length, 2);
      expect(ctx.estimatedCost, 900);
      expect(ctx.compactionRounds, 0);
      expect(state.k, 0);
    });

  });

  group('摘要输入分批', () {
    int requestCost(
        _CharEstimator e, String prev, List<ChatMessage> batch) {
      final prompt = buildSummaryPrompt(
        previousSummary: prev,
        dropped: batch
            .map((m) => (role: m.role.name, content: m.content))
            .toList(),
      );
      return e.estimateText(prompt) +
          e.estimateText('请输出摘要。') +
          32;
    }

    test('40 条长历史：摘要输入分批，每批 ≤ summaryInputBudget，所有 evicted 都进批', () async {
      final summarizer = _RecordingSummarizer();
      final e = _CharEstimator();
      final policy = _TestPolicy(
        estimator: e,
        budget: 2000,
        summarizer: summarizer,
        summaryInputBudget: 400,
      );
      final history = List.generate(40, (i) => _msg('${i.toString().padLeft(2, '0')}:${'x' * 57}'));

      final ctx = await policy.assemble(history, state: state);

      expect(summarizer.calls.length, greaterThan(1));
      for (final call in summarizer.calls) {
        expect(requestCost(e, call.previous, call.evicted),
            lessThanOrEqualTo(400));
      }
      final batched = summarizer.calls
          .expand((c) => c.evicted)
          .map((m) => m.content)
          .toList();
      expect(batched.length, state.k);
      expect(batched, history.take(batched.length).map((m) => m.content).toList());
      expect(ctx.summaryCard, isNotNull);
      expect(ctx.estimatedCost, lessThanOrEqualTo(2000));
    });

    test('单条消息超摘要预算：内容切片进多批，不截掉内容', () async {
      final summarizer = _RecordingSummarizer();
      final e = _CharEstimator();
      final policy = _TestPolicy(
        estimator: e,
        budget: 1000,
        summarizer: summarizer,
        summaryInputBudget: 300,
      );
      final long = '字' * 2000;
      final history = [_msg(long), _msg('b' * 50), _msg('c' * 20), _msg('d' * 20)];

      final ctx = await policy.assemble(history, state: state);

      expect(summarizer.calls.length, greaterThan(1));
      for (final call in summarizer.calls) {
        expect(requestCost(e, call.previous, call.evicted),
            lessThanOrEqualTo(300));
      }
      final chunks = summarizer.calls.expand((c) => c.evicted).toList();
      expect(chunks.map((m) => m.content).join(), long);
      expect(state.k, 1);
      expect(ctx.estimatedCost, lessThanOrEqualTo(300));
    });

    test('真实本地 estimator：分批后每批摘要提示词过 input_guard', () async {
      final summarizer = _RecordingSummarizer();
      final estimator = LlamaTemplateEstimator();
      final policy = LocalContextPolicy(
        estimator: estimator,
        budget: 5760,
        summarizer: summarizer,
      );
      final history = List.generate(
          40, (i) => _msg('第$i条：${'这是一段比较长的对话内容。' * 40}'));

      final ctx = await policy.assemble(history, state: state);

      expect(summarizer.calls.length, greaterThan(1));
      for (final call in summarizer.calls) {
        final prompt = buildSummaryPrompt(
          previousSummary: call.previous,
          dropped: call.evicted
              .map((m) => (role: m.role.name, content: m.content))
              .toList(),
        );
        expect(
          () => ensureInputWithinBudget(
              mode: ChatMode.local, system: prompt, user: '请输出摘要。'),
          returnsNormally,
        );
      }
      expect(ctx.estimatedCost, lessThanOrEqualTo(5760));
    });

    test('空串 / 全空白摘要：等同失败，不提交', () async {
      final summarizer = _RecordingSummarizer()..impl = (_, _) => '   ';
      final policy = _policy(budget: 1000, summarizer: summarizer);
      final history = List.generate(8, (i) => _msg('a' * 100));

      final ctx = await policy.assemble(history, state: state);

      expect(ctx.summaryFailed, isTrue);
      expect(state.k, 0);
      expect(state.summary, isEmpty);
      expect(ctx.messages.length, 8);
    });
  });

  group('状态与计价', () {
    test('溢出自愈：estimatedCost 含人设与摘要卡（baseCost 不漏），evictedCount 记挤出条数', () async {
      final summarizer = _RecordingSummarizer();
      final policy = _TestPolicy(
        estimator: _CharEstimator(),
        budget: 1000,
        summarizer: summarizer,
        overflowKeep: 2,
      );
      policy.handleOverflow(state);
      final history = List.generate(4, (i) => _msg('m' * 20));

      final ctx = await policy.assemble(history,
          state: state, systemPrompt: 's' * 100);

      expect(summarizer.calls, isEmpty);
      expect(ctx.messages.length, 2);
      expect(ctx.estimatedCost, 140); // 人设 100 + 两条各 20
      expect(ctx.evictedCount, 2);
      expect(state.k, 2);
      expect(ctx.temporaryOmitted, 0);
      final est = _CharEstimator();
      expect(
          ctx.estimatedCost,
          est.estimateText('s' * 100) + est.estimateMessages(ctx.messages));
    });

    test('溢出自愈含摘要卡：estimatedCost == system + summaryCard + messages 三元重算', () async {
      final e = _CharEstimator();
      final policy = _TestPolicy(
        estimator: e,
        budget: 1000,
        summarizer: _RecordingSummarizer(),
        overflowKeep: 2,
      );
      state.summary = '摘要正文';
      policy.handleOverflow(state);
      final history = List.generate(4, (i) => _msg('m' * 20));

      final ctx = await policy.assemble(history,
          state: state, systemPrompt: 's' * 50);

      expect(ctx.summaryCard, isNotNull);
      final recomputed = e.estimateText('s' * 50) +
          e.estimateText(ctx.summaryCard!) +
          e.estimateMessages(ctx.messages);
      expect(ctx.estimatedCost, recomputed);
      expect(ctx.evictedCount, 2);
    });

    test('超预算 + 摘要抛错：临时收缩到预算内，k/summary 不变，下一轮仍尝试', () async {
      final summarizer = _RecordingSummarizer()..throwError = Exception('boom');
      final policy = _policy(budget: 1000, summarizer: summarizer);
      final history = List.generate(12, (i) => _msg('a' * 100));

      final ctx = await policy.assemble(history, state: state);

      expect(ctx.summaryFailed, isTrue);
      expect(state.k, 0);
      expect(state.summary, isEmpty);
      expect(ctx.messages.length, 10);
      expect(ctx.estimatedCost, 1000);
      expect(ctx.evictedCount, 2);
      expect(ctx.temporaryOmitted, 2);

      // 下一轮同一历史：仍从原状态尝试摘要
      await policy.assemble(history, state: state);
      expect(summarizer.calls.length, 2);
    });

    test('摘要 await 期间 state.reset：不写旧摘要、不推进 k', () async {
      final completer = Completer<String>();
      final summarizer = _RecordingSummarizer()
        ..asyncImpl = (_, _) => completer.future;
      final policy = _policy(budget: 1000, summarizer: summarizer);
      final history = List.generate(8, (i) => _msg('a' * 100));

      final pending = policy.assemble(history, state: state);
      await Future<void>.delayed(Duration.zero);
      expect(summarizer.calls.length, 1);

      state.reset();
      completer.complete('摘要(6)');
      final ctx = await pending;

      expect(state.k, 0);
      expect(state.summary, isEmpty);
      expect(ctx.messages.length, 8);
      expect(ctx.summaryFailed, isFalse);
    });

    test('多批摘要等待首批时 reset：不再调用余下摘要器', () async {
      final completers = <Completer<String>>[];
      final summarizer = _RecordingSummarizer()
        ..asyncImpl = (_, _) {
          final c = Completer<String>();
          completers.add(c);
          return c.future;
        };
      final policy = _policy(
          budget: 2000, summaryInputBudget: 400, summarizer: summarizer);
      final history = List.generate(
          40, (i) => _msg('${i.toString().padLeft(2, '0')}:${'x' * 57}'));

      final pending = policy.assemble(history, state: state);
      await Future<void>.delayed(Duration.zero);
      expect(summarizer.calls.length, 1);

      state.reset();
      completers[0].complete('部分摘要');
      final ctx = await pending;

      expect(summarizer.calls.length, 1);
      expect(state.k, 0);
      expect(state.summary, isEmpty);
      expect(ctx.evictedCount, ctx.temporaryOmitted);
    });

    test('已压过一轮后再在 await 期间 reset：evictedCount 与 temporaryOmitted 同口径', () async {
      final summarizer = _RecordingSummarizer();
      final policy = _policy(budget: 1000, summarizer: summarizer);
      await policy.assemble(List.generate(8, (i) => _msg('a' * 100)),
          state: state);
      expect(state.k, 6);

      final completer = Completer<String>();
      summarizer.asyncImpl = (_, _) => completer.future;
      final pending = policy.assemble(List.generate(20, (i) => _msg('a' * 100)),
          state: state);
      await Future<void>.delayed(Duration.zero);
      state.reset();
      completer.complete('新摘要');
      final ctx = await pending;

      expect(state.k, 0);
      expect(ctx.temporaryOmitted, greaterThan(0));
      expect(ctx.evictedCount, ctx.temporaryOmitted);
    });

    test('旧摘要非空时摘要失败：k 与旧摘要都不变', () async {
      final summarizer = _RecordingSummarizer()..throwError = Exception('boom');
      final policy = _policy(budget: 1000, summarizer: summarizer);
      state.summary = '旧摘要';
      state.k = 2;
      state.lastEligibleLength = 0;
      final history = List.generate(10, (i) => _msg('a' * 100));

      final ctx = await policy.assemble(history, state: state);

      expect(ctx.summaryFailed, isTrue);
      expect(state.k, 2);
      expect(state.summary, '旧摘要');
      expect(ctx.summaryCard, contains('旧摘要'));
    });

    test('换预算（模式切换的等价）：不重复摘要已覆盖消息；新预算达标才再压', () async {
      final summarizer = _RecordingSummarizer();
      final small = List.generate(40, (i) => _msg('a' * 30));
      final first = _TestPolicy(
        estimator: _CharEstimator(),
        budget: 1000,
        summarizer: summarizer,
        minKeep: 1,
        summaryInputBudget: 10000,
      );
      await first.assemble(small, state: state);
      final k1 = state.k;
      final calls1 = summarizer.calls.length;
      expect(k1, greaterThan(0));

      // 换一个预算更紧的策略（同一 state）：总账到线，继续压，但只压窗口内的新前缀
      final second = _TestPolicy(
        estimator: _CharEstimator(),
        budget: 120,
        summarizer: summarizer,
        minKeep: 1,
        summaryInputBudget: 10000,
      );
      final ctx = await second.assemble(small, state: state);
      expect(summarizer.calls.length, greaterThan(calls1));
      expect(summarizer.calls.last.previous, isNotEmpty);
      expect(state.k, greaterThan(k1));
      expect(ctx.estimatedCost, lessThanOrEqualTo(120));
    });
  });

  group('双端一致', () {
    test('原生度量：本地 token / 云端字符，各自按预算触发且压后保留一致', () async {
      // 12 条各 40 个汉字：本地每条 40×1.5+16=76 token，合计 912；云端每条 40+16=56 字符，合计 672。
      final history = List.generate(12, (i) => _msg('一' * 40, role: MessageRole.user));
      final localSummarizer = _RecordingSummarizer();
      final cloudSummarizer = _RecordingSummarizer();
      final local = LocalContextPolicy(
        estimator: LlamaTemplateEstimator(),
        budget: 1000, // 触发线 800 ≤ 912
        summarizer: localSummarizer,
        summaryInputBudget: 10000,
      );
      final cloud = CloudContextPolicy(
        budget: 800, // 触发线 640 ≤ 672
        summarizer: cloudSummarizer,
        summaryInputBudget: 10000,
      );
      final ls = ContextState();
      final cs = ContextState();

      final l = await local.assemble(history, state: ls);
      final c = await cloud.assemble(history, state: cs);

      expect(localSummarizer.calls.length, 1);
      expect(cloudSummarizer.calls.length, 1);
      expect(ls.k, cs.k); // 都压掉 10 条
      expect(ls.k, 10);
      expect(l.messages.length, c.messages.length);
      expect(l.compactionRounds, c.compactionRounds);
      expect(l.evictedCount, c.evictedCount);
      expect(l.triggerLine, 800); // 本地 token 线
      expect(c.triggerLine, 640); // 云端字符线
    });

    test('同一组消息在本地/云端策略下结果一致（同为字符度量、同预算）', () async {
      final history = List.generate(8, (i) => _msg('a' * 100));
      final cloudSummarizer = _RecordingSummarizer();
      final localSummarizer = _RecordingSummarizer();
      final cloud = CloudContextPolicy(
        budget: 1000,
        summarizer: cloudSummarizer,
        summaryInputBudget: 10000,
      );
      final local = LocalContextPolicy(
        estimator: CharCountEstimator(),
        budget: 1000,
        summarizer: localSummarizer,
        summaryInputBudget: 10000,
      );
      final cloudState = ContextState();
      final localState = ContextState();

      final c = await cloud.assemble(history, state: cloudState);
      final l = await local.assemble(history, state: localState);

      expect(cloudState.k, localState.k);
      expect(cloudSummarizer.calls.length, localSummarizer.calls.length);
      expect(c.estimatedCost, l.estimatedCost);
      expect(c.triggerLine, l.triggerLine);
      expect(c.messages.length, l.messages.length);
      expect(c.compactionRounds, l.compactionRounds);
      expect(c.temporaryOmitted, l.temporaryOmitted);
    });
  });
}
