import 'package:zhixing_ai/core/data/models/chat_models.dart';
import 'package:zhixing_ai/core/context/context_budget.dart';
import 'package:zhixing_ai/core/context/context_state.dart';
import 'package:zhixing_ai/core/context/summary_prompt.dart';

/// 转换段（context 域）：对话历史 + 会话压缩状态 → 本次请求实际要发送的上下文。
///
/// 从 `features/chat/engine/context/context_policy.dart` 上移 + **状态外置**
/// （2026-09-12 设计 §10.1 #4 拍定 A）：装配算法无状态，会话态由调用方持有的
/// [ContextState] 实例承载——v2 起**实例由 ModelGateway 私有持有**。
///
/// 本域红线：不得出现任何后端专属概念（nCtx / llama / BYOK）；双端差异
/// 全部经构造参数注入（度量 / 预算 / 摘要器 / 保底 / 溢出收缩）。

/// [ContextState] 独立成文件；此处再导出保持单一 import 面。
export 'package:zhixing_ai/core/context/context_state.dart';

/// 摘要卡的标记前缀（双端一致；交付实现以一条 system 消息注入到人设之后）。
const String kSummaryCardPrefix = '【此前对话摘要】';

/// 入口截断标记前缀（业界通行做法，如 Claude Code 的 `[... truncated]`）：
/// 当前问题本身超预算被截断时，加在保留内容头部，显式告知模型「看到的不是全部」，
/// 防止把残缺内容当完整事实作答。
const String kInputTruncatedPrefix = '……[前文过长已截断]\n';

/// 装配结果：本次请求要发送的历史 + 可选的摘要卡。
///
/// 交付实现恒以「清空 + 按 [messages] 全量重放」消费（端侧）或现拼请求体
/// （云端），故无需标记本次是否发生窗口收缩。
class AssembledContext {
  /// 已过滤 + 装窗后的历史（保持原顺序，尾部为最近消息）。
  final List<ChatMessage> messages;

  /// 此前对话的滚动摘要卡（含 [kSummaryCardPrefix] 前缀，可直接作为
  /// system 消息注入）；null 表示本会话尚无摘要。
  final String? summaryCard;

  /// 本次装配的总估算代价（人设 + 摘要卡 + 窗口消息），单位随策略度量。
  ///
  /// **诊断量**（不参与交付逻辑）：与 [budget] 一起构成「离爆窗多远」的
  /// 唯一指标——只知道窗口条数无法判断余量，排查上下文类问题必须先有这个数。
  final int estimatedCost;

  /// 本次装配使用的输入预算（与 [estimatedCost] 同度量单位）。
  final int budget;

  /// 本轮未进入返回窗口的消息条数（>0 即本轮触发了压缩或临时收缩）。
  ///
  /// 摘要成功提交时它等于本轮 `k` 的增量；失败后的临时收缩也算在这里。
  /// 与 `state.k`（累计）不同，它是**本轮增量**。
  final int evictedCount;

  /// 本轮压缩前的总预估（人设 + 摘要卡 + 窗口消息）；未压缩时等于 [estimatedCost]。
  final int costBefore;

  /// 本轮的触发线（`budget × triggerRatio` 向下取整）；未压缩时也可用于排查。
  final int triggerLine;

  /// 本次装配成功提交的压缩轮数（0 = 未触发或摘要失败）。
  final int compactionRounds;

  /// 本轮是否发生过摘要失败（抛错 / 空结果）。失败不提交，旧摘要保留。
  final bool summaryFailed;

  /// 本轮未提交（`k` 未前移）的临时收缩条数；没有则 0。
  final int temporaryOmitted;

  const AssembledContext({
    required this.messages,
    this.summaryCard,
    this.estimatedCost = 0,
    this.budget = 0,
    this.evictedCount = 0,
    this.costBefore = 0,
    this.triggerLine = 0,
    this.compactionRounds = 0,
    this.summaryFailed = false,
    this.temporaryOmitted = 0,
  });

  @override
  String toString() => 'AssembledContext(messages: ${messages.length}, '
      'summaryCard: ${summaryCard == null ? 'none' : '${summaryCard!.length}字'}, '
      'cost: $estimatedCost/$budget, evicted: $evictedCount, '
      'costBefore: $costBefore, triggerLine: $triggerLine, '
      'rounds: $compactionRounds, summaryFailed: $summaryFailed, '
      'temporaryOmitted: $temporaryOmitted)';
}

/// 上下文策略：对话历史 → 实际发送的消息。
///
/// 承载「上下文管理」职责（过滤 / 度量 / 装窗 / 压缩 / 溢出自愈契约），
/// 与「传输 / 推理后端」正交。**实现不得引用任何后端专属概念**。
abstract class ContextPolicy {
  /// 装配本次请求上下文。超预算时内部执行压缩（可能触发 [ConversationSummarizer]）。
  ///
  /// [state] 为会话压缩状态（业务持有并传入，方法内就地更新）。
  /// [systemPrompt] 仅参与**预算核算**（人设与摘要卡占用同一预算），
  /// 不由本策略注入——人设的唯一出处是业务侧的人设构建器，
  /// 由交付实现排列在消息列表最前。
  Future<AssembledContext> assemble(
    List<ChatMessage> history, {
    required ContextState state,
    String systemPrompt = '',
  });

  /// 传输层溢出自愈钩子（如端侧 context full）：请求强制收缩，下次装配生效。
  void handleOverflow(ContextState state);
}

/// 摘要能力（策略位）：把被移出的消息与旧摘要压成新的摘要正文。
abstract class ConversationSummarizer {
  /// [previousSummary] 为旧摘要正文（首次为空串）；[evicted] 为新移出窗口的消息。
  Future<String> summarize(String previousSummary, List<ChatMessage> evicted);
}

// ─── 共享算法（① 过滤：双端同一段代码）───

/// 过滤：剔除无资格进上下文的消息（第 0 轮欢迎语）。
///
/// 欢迎语是客户端展示用的开场白，不属于对话上下文；双端共享同一实现
/// （此前云端过滤、本地隐式全量，是同一逻辑的两处实现）。
List<ChatMessage> filterEligible(List<ChatMessage> history) =>
    history.where((m) => m.round != 0).toList();

/// 入口截断：当前问题（尾部用户消息）自身就超预算时的唯一出路。
///
/// 历史超预算可以挤旧消息，但**当前问题不能丢**（丢了模型无从回答），
/// 溢出自愈的收缩粒度是「条」、对它也无能为力——不截断就会陷入
/// 「每轮爆窗 → 自愈无效 → 永远兜底文案」的死循环。业界通行做法是
/// 摄入时截断 + 显式标记（Claude Code / Cline 均如此）：保留尾部
/// （用户最新意图在末尾，背景由摘要卡承载），头部加 [kInputTruncatedPrefix]。
extension _PackEntryTruncation on PackResult {
  PackResult truncateOversizeTail({
    required int budget,
    required ContextEstimator estimator,
    required int baseCost,
  }) {
    if (kept.isEmpty) return this;
    final tail = kept.last;
    if (tail.role != MessageRole.user) return this;

    final tailCost = estimator.estimateMessage(tail);
    final othersCost = estimator.estimateMessages(kept) - tailCost;
    final allowed = budget - baseCost - othersCost;
    if (tailCost <= allowed) return this;

    final contentBudget =
        allowed - (tailCost - estimator.estimateText(tail.content));
    final tailText = _tailWithinCost(
      tail.content,
      maxCost: contentBudget > 0 ? contentBudget : 0,
      estimator: estimator,
    );
    final replaced = ChatMessage(
      role: tail.role,
      content: '$kInputTruncatedPrefix$tailText',
      round: tail.round,
    );
    return PackResult(
      kept: [...kept.sublist(0, kept.length - 1), replaced],
      evicted: evicted,
      used: baseCost + othersCost + estimator.estimateMessage(replaced),
    );
  }

  /// 取文本的尾部片段，使估算代价 ≤ [maxCost]（二分起点 + 前向校准兜底
  /// 估算的类间非线性）。[maxCost] ≤ 0 返回空串（至少不塞爆窗口）。
  static String _tailWithinCost(
    String content, {
    required int maxCost,
    required ContextEstimator estimator,
  }) {
    if (maxCost <= 0) return '';
    if (estimator.estimateText(content) <= maxCost) return content;
    var lo = 0;
    var hi = content.length;
    while (lo < hi) {
      final mid = (lo + hi) ~/ 2;
      if (estimator.estimateText(content.substring(mid)) > maxCost) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    while (lo > 0 &&
        lo < content.length &&
        estimator.estimateText(content.substring(lo)) > maxCost) {
      lo++;
    }
    return content.substring(lo);
  }
}

/// 共享装配骨架（无状态）：过滤 → 量总账 → 阈值触发 → 保留线选段 →
/// 预算内分批摘要 → 成功才提交 → 重算再压 → 预算内兜底。
///
/// 双端差异**全部**通过构造注入，本类内部不含任何分支化的后端概念：
/// - 度量单位 → [estimator]（策略位②）
/// - 预算大小 → [budget]（本地为物理硬上限，云端可设得远大于需求）
/// - 摘要实现 → [summarizer]（策略位④；null = 无摘要能力，退回旧装窗行为）
/// - 触发线 / 保留线 → [triggerRatio] / [retainRatio]（预算的比例）
/// - 摘要输入预算 → [summaryInputBudget]（默认 = [budget]）
///
/// **窗口是派生量**：不持有保留列表，只用 `state.k` 记住窗口起点。
/// 压缩是否发生由**装配前总账**决定（不是「装窗装不下」才触发）。
abstract class BaseContextPolicy implements ContextPolicy {
  BaseContextPolicy({
    required ContextEstimator estimator,
    required this.budget,
    ConversationSummarizer? summarizer,
    this.minKeep = 2,
    this.overflowKeep,
    this.triggerRatio = 0.8,
    this.retainRatio = 0.3,
    this.maxCompactionRounds = 2,
    int? summaryInputBudget,
  })  : _estimator = estimator, // ignore: prefer_initializing_formals
        _summarizer = summarizer, // ignore: prefer_initializing_formals
        summaryInputBudget = summaryInputBudget ?? budget {
    assert(triggerRatio > 0 && triggerRatio <= 1,
        'triggerRatio 必须在 (0, 1] 内');
    assert(retainRatio > 0 && retainRatio < triggerRatio,
        'retainRatio 必须在 (0, triggerRatio) 内');
    assert(maxCompactionRounds >= 1, 'maxCompactionRounds 至少为 1');
    assert(minKeep >= 0, 'minKeep 不能为负');
    assert((summaryInputBudget ?? budget) > 0, 'summaryInputBudget 必须为正');
  }

  final ContextEstimator _estimator;
  final ConversationSummarizer? _summarizer;

  /// 输入预算（度量单位由 [estimator] 决定）：历史 + 摘要卡 + 人设都不得超出。
  final int budget;

  /// 装窗保底条数（最近消息，不因预算不足被移出）。
  final int minKeep;

  /// 溢出自愈时强制保留的条数；null = 不收缩（仅保留契约对称）。
  final int? overflowKeep;

  /// 触发线占 [budget] 的比例（默认 0.8）；总账达到它就压缩，即使还装得下。
  final double triggerRatio;

  /// 压缩后保留部分的目标占 [budget] 的比例（默认 0.3）。
  final double retainRatio;

  /// 一次装配最多成功压缩的轮数；用尽即停（诊断可见）。
  final int maxCompactionRounds;

  /// 单次摘要请求的输入预算（与补全输入守门同源，默认 = [budget]）。
  final int summaryInputBudget;

  /// 摘要正文长度上限（超出截断，与端侧摘要口径一致）。
  static const summaryCharLimit = 200;

  /// 单次补全的两条消息包装开销（与 `input_guard.dart` 的 `2 × 16` 同式）。
  static const _singleShotOverhead = 32;

  /// 摘要补全的固定 user 文本（与 [AskSummarizer] 一致）。
  static const _summaryAskUser = '请输出摘要。';

  /// 本轮触发的总账线（按 [budget] 向下取整）。
  int get triggerLine => (budget * triggerRatio).floor();

  /// 压缩后保留部分的目标线（按 [budget] 向下取整）。
  int get retainLine => (budget * retainRatio).floor();

  /// 新摘要卡的预留上限（按最长摘要估）；选段时先扣掉它，保证压完 ≤ 保留线。
  int get _maxSummaryCardCost => _estimator.estimateText(
      '$kSummaryCardPrefix\n${'字' * (summaryCharLimit + 1)}');

  /// 旧摘要卡的当前成本。
  int _cardCost(String summary) {
    final card = _card(summary);
    return card == null ? 0 : _estimator.estimateText(card);
  }

  @override
  void handleOverflow(ContextState state) {
    // null → 无收缩（契约对称，云端策略如此）；非 null → 下次装配硬收缩
    state.pendingForceKeep = overflowKeep;
  }

  @override
  Future<AssembledContext> assemble(
    List<ChatMessage> history, {
    required ContextState state,
    String systemPrompt = '',
  }) async {
    final eligible = filterEligible(history);

    // 两条防御（方案 A 与「存完整窗口」等价的必要条件）：
    // ① 历史变短（换会话 / 异常 / 中间删消息）→ 重置；
    // ② 游标越界 → 重置。
    if (state.k > eligible.length ||
        eligible.length < state.lastEligibleLength) {
      state.reset();
    }
    state.lastEligibleLength = eligible.length;

    final systemCost =
        systemPrompt.isEmpty ? 0 : _estimator.estimateText(systemPrompt);

    // 溢出强制收缩优先：真实上下文已撑爆，估算不可信，硬丢不摘要。
    final forceKeep = state.pendingForceKeep;
    if (forceKeep != null) {
      state.pendingForceKeep = null;
      return _assembleForced(eligible, state, systemCost, forceKeep);
    }

    final initialK = state.k;
    final initialWindowCount = eligible.length - initialK;
    final costBefore = systemCost +
        _cardCost(state.summary) +
        _estimator.estimateMessages(eligible.sublist(initialK));

    // 无摘要能力：保持旧语义（只在装不下时丢最老，不做阈值触发）。
    if (_summarizer == null) {
      return _assembleWithoutSummarizer(
          eligible, state, systemCost, costBefore, initialWindowCount);
    }

    final revisionAtStart = state.revision;
    var rounds = 0;
    var summaryFailed = false;

    while (rounds < maxCompactionRounds) {
      final window = eligible.sublist(state.k);
      final total = systemCost +
          _cardCost(state.summary) +
          _estimator.estimateMessages(window);
      if (total < triggerLine) break;

      // 最老的非空前缀挤出到保留线以内；预留最长摘要卡，保底优先。
      // 预留取「最长摘要卡成本」与「当前实际摘要卡成本」的较大者：
      // 若估算器偏差让旧摘要比上限假设还贵，下一轮能按实际成本继续缩。
      final summaryAllowance = _cardCost(state.summary) > _maxSummaryCardCost
          ? _cardCost(state.summary)
          : _maxSummaryCardCost;
      final target = packTailWithinBudget(
        window,
        budget: retainLine,
        estimator: _estimator,
        baseCost: systemCost + summaryAllowance,
        minKeep: minKeep,
      );
      if (target.evicted.isEmpty) break;

      final newSummary = await _summarizeInBatches(
          state.summary, target.evicted, state, revisionAtStart);

      // await 期间状态被 reset（会话切换 / 历史变短）：丢弃旧结果，不写 state。
      if (state.revision != revisionAtStart) break;
      if (newSummary == null) {
        summaryFailed = true;
        break;
      }

      state.summary = _capSummary(newSummary);
      state.k += target.evicted.length;
      rounds += 1;
    }

    final window = eligible.sublist(state.k);
    final baseCost = systemCost + _cardCost(state.summary);
    var total = baseCost + _estimator.estimateMessages(window);
    var messages = window;

    // 预算内兜底：只可能来自摘要失败、minKeep 保底或轮数用尽。
    // 不提交 state（k / summary 不动）——下一轮仍从原状态重试。
    if (total > budget) {
      final packed = packTailWithinBudget(
        window,
        budget: budget,
        estimator: _estimator,
        baseCost: baseCost,
        minKeep: minKeep,
      ).truncateOversizeTail(
          budget: budget, estimator: _estimator, baseCost: baseCost);
      messages = packed.kept;
      total = packed.used;
    }

    final temporaryOmitted = window.length - messages.length;
    // 提交进摘要的条数 = k 的净增量；临时收缩的条数单记。
    // （reset 后 state.k 归零时，旧公式 initialWindowCount - messages.length 会失真。）
    final committed = state.k > initialK ? state.k - initialK : 0;
    final evicted = committed + temporaryOmitted;

    return AssembledContext(
      messages: List.unmodifiable(messages),
      summaryCard: _card(state.summary),
      estimatedCost: total,
      budget: budget,
      evictedCount: evicted < 0 ? 0 : evicted,
      costBefore: costBefore,
      triggerLine: triggerLine,
      compactionRounds: rounds,
      summaryFailed: summaryFailed,
      temporaryOmitted: temporaryOmitted,
    );
  }

  /// 溢出自愈路径（强制保留最后 [keep] 条后按预算硬减，不摘要）。
  AssembledContext _assembleForced(
    List<ChatMessage> eligible,
    ContextState state,
    int systemCost,
    int keep,
  ) {
    final window = eligible.sublist(state.k);
    final baseCost = systemCost + _cardCost(state.summary);
    final costBefore = baseCost + _estimator.estimateMessages(window);

    final packed = _packOverflowHeal(window,
            keep: keep, budget: budget, estimator: _estimator, baseCost: baseCost)
        .truncateOversizeTail(
            budget: budget, estimator: _estimator, baseCost: baseCost);
    state.k += packed.evicted.length;

    return AssembledContext(
      messages: List.unmodifiable(packed.kept),
      summaryCard: _card(state.summary),
      estimatedCost: packed.used,
      budget: budget,
      evictedCount: window.length - packed.kept.length,
      costBefore: costBefore,
      triggerLine: triggerLine,
      compactionRounds: 0,
      summaryFailed: false,
      temporaryOmitted: 0,
    );
  }

  /// 无摘要器：沿用旧语义——只在装不下时挤，被挤出的消息直接丢弃。
  AssembledContext _assembleWithoutSummarizer(
    List<ChatMessage> eligible,
    ContextState state,
    int systemCost,
    int costBefore,
    int initialWindowCount,
  ) {
    final window = eligible.sublist(state.k);
    final baseCost = systemCost + _cardCost(state.summary);
    var total = baseCost + _estimator.estimateMessages(window);
    var messages = window;

    if (total > budget) {
      final packed = packTailWithinBudget(
        window,
        budget: budget,
        estimator: _estimator,
        baseCost: baseCost,
        minKeep: minKeep,
      ).truncateOversizeTail(
          budget: budget, estimator: _estimator, baseCost: baseCost);
      messages = packed.kept;
      total = packed.used;
      state.k += packed.evicted.length;
    }

    return AssembledContext(
      messages: List.unmodifiable(messages),
      summaryCard: _card(state.summary),
      estimatedCost: total,
      budget: budget,
      evictedCount: initialWindowCount - messages.length,
      costBefore: costBefore,
      triggerLine: triggerLine,
      compactionRounds: 0,
      summaryFailed: false,
      temporaryOmitted: 0,
    );
  }

  /// 摘要输入 + 用户指令 + 包装开销（与 `input_guard.dart:61-64` 同一公式）。
  int _summaryRequestCost(String previousSummary, List<ChatMessage> batch) {
    final prompt = buildSummaryPrompt(
      previousSummary: previousSummary,
      dropped: batch
          .map((m) => (role: m.role.name, content: m.content))
          .toList(),
    );
    return _estimator.estimateText(prompt) +
        _estimator.estimateText(_summaryAskUser) +
        _singleShotOverhead;
  }

  bool _summaryFits(String previousSummary, List<ChatMessage> batch) =>
      _summaryRequestCost(previousSummary, batch) <= summaryInputBudget;

  /// 按摘要通道预算分批滚动摘要。全部成功才返回最终摘要；任一批失败/空 → null。
  ///
  /// 单条消息自身超预算时把它的 content 按预算切片（同 role），不丢内容。
  Future<String?> _summarizeInBatches(String previousSummary,
      List<ChatMessage> evicted, ContextState state, int revisionAtStart) async {
    final summarizer = _summarizer;
    if (summarizer == null || evicted.isEmpty) return previousSummary;

    var working = previousSummary;
    final pending = List<ChatMessage>.of(evicted);

    while (pending.isNotEmpty) {
      var n = 0;
      while (n < pending.length &&
          _summaryFits(working, pending.sublist(0, n + 1))) {
        n++;
      }

      List<ChatMessage> batch;
      if (n > 0) {
        batch = pending.sublist(0, n);
        pending.removeRange(0, n);
      } else {
        // 单条消息装不进一批：按预算切片（同 role），不截断丢内容。
        final first = pending.first;
        final cut = _largestFittingPrefix(first, working);
        if (cut <= 0) return null;
        batch = [
          ChatMessage(
            role: first.role,
            content: String.fromCharCodes(first.content.runes.take(cut)),
            round: first.round,
          )
        ];
        final rest = String.fromCharCodes(first.content.runes.skip(cut));
        if (rest.isEmpty) {
          pending.removeAt(0);
        } else {
          pending[0] = ChatMessage(
            role: first.role,
            content: rest,
            round: first.round,
          );
        }
      }

      final String out;
      try {
        out = await summarizer.summarize(working, batch);
      } catch (_) {
        // 任何一批失败：整体作废（working summary 丢弃，不写 state）。
        return null;
      }
      // 每一批 await 之后都比：reset 发生就不再调余下的批次。
      if (state.revision != revisionAtStart) return null;
      if (out.trim().isEmpty) return null;
      working = _capSummary(out);
    }

    return working;
  }

  /// 一条消息的 content 至多取多少个 rune 能放进一个摘要批次（≤0 = 装不下）。
  int _largestFittingPrefix(ChatMessage message, String previousSummary) {
    final runes = message.content.runes.toList();
    if (runes.isEmpty) return 0;
    var lo = 0;
    var hi = runes.length;
    while (lo < hi) {
      final mid = (lo + hi + 1) ~/ 2;
      final candidate = ChatMessage(
        role: message.role,
        content: String.fromCharCodes(runes.sublist(0, mid)),
        round: message.round,
      );
      if (_summaryFits(previousSummary, [candidate])) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    return lo;
  }

  /// 溢出自愈装箱：从 [keep] 条起硬收缩，**仍超预算则继续减条，保底 1 条**。
  ///
  /// 真实上下文已撑爆时估算不可信，收缩本身就是对估算的纠偏——但一条长
  /// 回复即可超过整个输入预算（如一条 2048 token 的回复 vs 1664 token 的
  /// 输入预算），固定条数会陷入「收缩后下轮再爆」的循环；预算内再收一层，
  /// 才能保证保留内容真的减到引擎能吃下。
  static PackResult _packOverflowHeal(
    List<ChatMessage> window, {
    required int keep,
    required int budget,
    required ContextEstimator estimator,
    required int baseCost,
  }) {
    var effective = window.length < keep ? window.length : keep;
    while (effective > 1) {
      final kept = window.sublist(window.length - effective);
      if (baseCost + estimator.estimateMessages(kept) <= budget) break;
      effective--;
    }
    return packKeepLast(window,
        keep: effective, estimator: estimator, baseCost: baseCost);
  }

  static String? _card(String summary) =>
      summary.isEmpty ? null : '$kSummaryCardPrefix\n$summary';

  static String _capSummary(String s) {
    final t = s.trim();
    return t.length > summaryCharLimit
        ? '${t.substring(0, summaryCharLimit)}…'
        : t;
  }
}
