import 'package:llama_cpp_dart/llama_cpp_dart.dart' hide ChatMessage;
import 'package:zhixing_ai/core/constants.dart';
import 'package:zhixing_ai/core/data/models/chat_models.dart';
import 'package:zhixing_ai/core/context/context_assembly.dart';
import 'package:zhixing_ai/core/llm/generation/generation.dart';
import 'package:zhixing_ai/core/llm/generation/tail_dedup.dart';
import 'package:zhixing_ai/core/llm/generation/think_stream_filter.dart';
import 'package:zhixing_ai/core/llm/single_shot/local_inference.dart';
import 'package:zhixing_ai/core/logger.dart';

/// 端侧推理会话窄接口：一份多轮消息列表 + 每轮全量渲染生成。
///
/// 它是 [LocalGeneration] 唯一的 SDK 依赖点，也是**测试接缝**——单测注入 fake
/// 即可覆盖重放、think 剥离等路径，无需加载真实模型。生产实现见
/// [LlamaChatSession]（`EngineChat` 的薄适配）。
///
/// 名字里的 Session 指「一次对话会话」，**与 KV 缓存无关**：底层每轮 generate
/// 都清空 KV 并全量 re-prefill，跨轮复用不存在。勿再改回 `Kv*` 命名。
abstract class ChatSession {
  /// 清空会话侧消息列表（转发 `EngineChat.clearHistory()`，零 RPC）。
  /// 无状态重放的起点。
  void clear();

  void addSystem(String content);

  void addUser(String content);

  void addAssistant(String content);

  Stream<String> generate({int maxTokens});

  void dispose();
}

/// [EngineChat] → [ChatSession] 适配器：事件流收敛为纯 token 文本流
/// （收敛原语见 `core/llm/single_shot/local_inference.dart` 的 `eventsToText`）。
class LlamaChatSession implements ChatSession {
  final EngineChat _inner;

  LlamaChatSession(this._inner);

  @override
  void clear() => _inner.clearHistory();

  @override
  void addSystem(String content) => _inner.addSystem(content);

  @override
  void addUser(String content) => _inner.addUser(content);

  @override
  void addAssistant(String content) => _inner.addAssistant(content);

  @override
  Stream<String> generate({int maxTokens = AppConstants.localMaxTokens}) =>
      eventsToText(_inner.generate(
        sampler: const SamplerParams(
          temperature: 0.7,
          topP: 0.9,
          repeatPenalty: 1.1,
        ),
        maxTokens: maxTokens,
      ));

  @override
  void dispose() => _inner.dispose();
}

/// 生产包 [LlamaEngine.createChat]，测试注入 fake。
typedef ChatSessionFactory = Future<ChatSession> Function();

/// 端侧交付实现（llama.cpp 会话）。
///
/// 职责：① 把服务装配好的上下文「清空 + 全量重放」到 [ChatSession]
/// （见 [_syncSession]）；② think **分段**——思考段与正文段都上抛（[ChatDelta]），
/// 由展示层分区标注；③ `context full` 抛类型化信号（自愈编排在服务层）。
///
/// ⚠️ **思考段只用于展示，永不参与重放**：下一轮重放走的是业务侧
/// `ChatMessage.content`（正文），思考留在 `ChatMessage.thinking` 里不喂回模型。
/// 若把它也喂回去，上下文 token 会随对话翻倍（思考通常比正文长数倍），
/// 在 prefill 约 180 tok/s 的端侧直接放大首字延迟，且模型会模仿自己的思考
/// 过程越滚越乱。
///
/// **为何每轮重放而非增量补差**：`EngineChat` 收尾会把回复（含 think 原文）自动
/// 登记进自己的列表，增量喂法会有两份必然漂移的列表，只能靠游标 + 位置型补丁
/// 对齐。重放后引擎不再持有权威副本——唯一真相源是业务的 `_messages`，
/// 与云端（每轮现拼现发）同构。成本仅 N 次本地 `List.add`（零 RPC）。
/// 设计见 `docs/plans/2026-09-11-local-stateless-replay-design.md`。
class LocalGeneration implements ChatGeneration {
  final ChatSessionFactory _createSession;

  /// 尾部去重（交付内部状态）。
  final TailDeduplicator _dedup = TailDeduplicator();

  /// 当前推理会话。全生命周期只有**一个**（[ensureReady] 创建），此后只 clear + 重放。
  ChatSession? _session;

  LocalGeneration({required ChatSessionFactory sessionFactory})
      : _createSession = sessionFactory;

  @override
  bool get isReady => _session != null;

  @override
  Future<void> ensureReady() async {
    if (_session != null) return;
    final session = await _createSession();
    _session = session;
    // 就绪即预热：把首次 decode 的一次性开销从用户第一问前移（见 [_warmup]）。
    await _warmup(session);
  }

  /// 首轮预热：就绪后立刻跑一次极小推理
  /// （最短 prompt + [AppConstants.localWarmupTokens] 个 token）。
  ///
  /// **为什么需要**：Metal 后端在**首次 decode 时**才按需编译各算子的 pipeline
  /// （日志里那串 `ggml_metal_library_compile_pipeline`），并完成计算图构建与
  /// 内存池首配。预热把这批一次性开销从用户第一问移走。
  ///
  /// **实测边界（2026-09-17，M1 Pro / Bonsai-27B-Q1_0）**：预热耗时仅 **0.5s**
  /// （含 25 个 kernel 编译）——首次编译**不是**「首字延迟」的主体，此前把
  /// 「首字 9.7s」归因于它是错的。真正的主体是 **prefill**：与上下文长度成
  /// 正比（1856 token ≈ 10s），从 `本轮生成` 的「首token」字段可读出。prefill
  /// 无法靠预热消除（要多喂一遍真实长度的 prompt，纯亏）。
  ///
  /// 因此预热只有两个作用：① 覆盖 decode 形状的编译；② **自检**——它 0.5s
  /// 就出 token，反证「零输出」属模型行为而非加载/编译问题。
  ///
  /// **为什么 1 个 token**：只需触发一次 decode；不加长以覆盖 prefill 变体的
  /// 理由见 [AppConstants.localWarmupTokens]。
  ///
  /// 不走 [_syncSession]（与装配结果、判重窗口无关），结束后 clear 复位；
  /// 失败只 warn：预热是加速手段，不是就绪前提——真实故障应在首轮如实暴露，
  /// 不该被这里吞成「就绪失败」。
  Future<void> _warmup(ChatSession session) async {
    final clock = Stopwatch()..start();
    int? firstTokenMs;
    var tokens = 0;
    try {
      session.clear();
      session.addSystem(_warmupSystem);
      session.addUser(_warmupUser);
      await for (final _
          in session.generate(maxTokens: AppConstants.localWarmupTokens)) {
        firstTokenMs ??= clock.elapsedMilliseconds;
        tokens++;
      }
      AppLogger.info('LocalGeneration',
          '首轮预热完成: 首 token ${firstTokenMs == null ? '未出字' : _sec(firstTokenMs.toDouble())}'
          ' · $tokens token · 共 ${_sec(clock.elapsedMilliseconds.toDouble())}'
          '（首次编译 / 分配开销已前移）');
      if (tokens == 0) {
        AppLogger.warn('LocalGeneration',
            '预热零 token：模型在该 prompt 下即收口，首轮若同样空输出属模型/引导问题，与加载开销无关');
      }
    } catch (e) {
      AppLogger.warn('LocalGeneration', '首轮预热失败（不影响就绪）: $e');
    } finally {
      session.clear();
    }
  }

  /// 预热用的固定极短 prompt（内容无关紧要，只为驱动一次 prefill + decode）。
  static const String _warmupSystem = '你是 AI 助手。';
  static const String _warmupUser = '你好';

  @override
  Stream<ChatDelta> deliver(
    AssembledContext assembled, {
    required String systemPrompt,
    bool nudgeTail = true,
  }) async* {
    final session = _session;
    if (session == null) {
      AppLogger.warn('LocalGeneration', '引擎未就绪');
      yield ChatDelta.body(kLlmNotReadyReply);
      return;
    }

    _syncSession(session, assembled,
        systemPrompt: systemPrompt, nudgeTail: nudgeTail);

    _replayTrace(assembled, systemPrompt);

    // think 分段（状态机在 [ThinkStreamFilter]，本方法只做编排）：思考段与正文
    // 段都上抛，由展示层分区标注——思考是「模型到底吐了什么」的唯一现场证据。
    final filter = ThinkStreamFilter();
    final clock = Stopwatch()..start();
    // 首 token = 原始 token（含 think 标记）到达时刻 ≈ prefill + 编译 + 首个 decode；
    // 首字 = 首个**正文段**时刻。两者之差即思考段耗掉的时间——必须分开记，
    // 否则「半天不出字」无法判定是 prefill 慢还是思考太久（曾据此误判过一次）。
    int? firstTokenMs;
    int? firstVisibleMs;
    var bodyChars = 0;
    // 实际生成的原始 token 数（含 think 段与所有标记）：判定「是否触顶」的唯一
    // 依据。只看「think 未闭合」会把两种截然不同的收尾混为一谈——上限吃满，
    // 与模型自己吐出 EOG（生成极少 token 就停），前者是额度问题，后者是模型问题。
    var rawTokens = 0;

    // 统一记账出口：正文段记首字延迟与正文量，思考段只观测放行。
    // 不用 `yield*` 委托——按项目红线，async* 里一律走显式循环。
    ChatDelta track(ChatDelta d) {
      if (!d.isThink) {
        firstVisibleMs ??= clock.elapsedMilliseconds;
        bodyChars += d.text.length;
      }
      return d;
    }

    try {
      await for (final token
          in session.generate(maxTokens: AppConstants.localMaxTokens)) {
        rawTokens++;
        firstTokenMs ??= clock.elapsedMilliseconds;
        for (final d in filter.push(token)) {
          yield track(d);
        }
      }
      for (final d in filter.flush()) {
        yield track(d);
      }
      AppLogger.info('LocalGeneration',
          _generationTrace(filter, bodyChars, rawTokens, firstTokenMs,
              firstVisibleMs, clock));
      // 思考未闭合即结束：残段已归入思考区展示（正文区为空是**如实**的）。
      // **归因必须靠 rawTokens 区分**，两种成因的处置方向相反：
      //  · 触顶（rawTokens ≥ 上限）→ 额度真的被吃满，属参数问题；
      //  · 远未触顶 → 模型自己吐了 EOG，属模型 / 引导问题，加额度无用。
      if (filter.thinkChars > 0 && !filter.passedThink) {
        final hitCap = rawTokens >= AppConstants.localMaxTokens;
        AppLogger.warn('LocalGeneration',
            '思考段未闭合即结束（${filter.thinkChars} 字归入思考区）: '
            '${hitCap ? '生成 $rawTokens token 已触上限，思考吃满额度' : '仅生成 $rawTokens token 即收口，属模型提前吐 EOG，与额度无关'}');
      }
      // 空正文收口：思考区可有内容，但正文段一个字都没有时静默比报错更伤体验。
      if (bodyChars == 0) {
        AppLogger.warn('LocalGeneration',
            '本轮生成结束但无正文段（生成 $rawTokens token / 上限 ${AppConstants.localMaxTokens}，'
            '思考 ${filter.thinkChars} 字），输出空回复兜底');
        yield ChatDelta.body(kLlmEmptyReply);
      }
    } catch (e) {
      // context full = 真实上下文先于估算撑爆 → 交服务强制收缩自愈
      if (_isContextFullError(e)) {
        AppLogger.warn('LocalGeneration', '上下文撑爆，交服务自愈: $e');
        throw const LlmContextOverflowException();
      }
      AppLogger.error('LocalGeneration', '生成回复失败', e);
      yield ChatDelta.body(kLlmFailureReply);
    }
  }

  @override
  void prime(
    AssembledContext assembled, {
    required String systemPrompt,
    bool nudgeTail = true,
  }) {
    final session = _session;
    if (session == null) return;
    _syncSession(session, assembled,
        systemPrompt: systemPrompt, nudgeTail: nudgeTail);
  }

  @override
  void stop() {
    // 本地流中断由消费方取消订阅完成，无遗留状态需清理：下一轮会 clear 重放。
  }

  @override
  void dispose() {
    _session?.dispose();
    _session = null;
  }

  /// 生成诊断行：五个指标合看即可定位「出字慢 / 被截断」的归属。
  ///
  /// - **首 token**：prefill（+ 首次编译）耗时——上下文越长越慢，与模型大小成正比；
  /// - **首字**：首 token + 思考段耗时，是「等半天没反应」的直接观感值；
  /// - **token 数 / 上限**：实际生成了多少。**与上限的比值是「触顶 vs 提前收口」
  ///   的分水岭**——贴着上限 = 额度问题；个位数 = 模型自己吐 EOG，加额度无用；
  /// - **think 字数 + 是否闭合**：额度被思考侵占的程度（字数已改为**上抛的
  ///   思考段字符数**，不含 `<think>` 标签本身）；
  /// - **正文字数**：用户实际得到的量；
  /// - **总耗时**。
  ///
  /// **首 token 与首字必须分开**：前者主要归因于上下文规模（可优化），后者主要
  /// 归因于模型行为（思考停不下来 / 直接收口），两者混在一个数字里无法定责。
  static String _generationTrace(
    ThinkStreamFilter filter,
    int bodyChars,
    int rawTokens,
    int? firstTokenMs,
    int? firstVisibleMs,
    Stopwatch clock,
  ) {
    return '本轮生成: 首token ${_ms(firstTokenMs)}'
        ' · 首字 ${_ms(firstVisibleMs)}'
        ' · think ${filter.thinkChars} 字(${filter.passedThink ? '闭合' : '未闭合'})'
        ' / 正文 $bodyChars 字'
        ' · 共 ${_sec(clock.elapsedMilliseconds.toDouble())}'
        ' · $rawTokens/${AppConstants.localMaxTokens} token';
  }

  /// 重放形状诊断行：装配结果的「结构指纹」，用于判断「上下文是不是不对」。
  ///
  /// 只回答三个问题，不做内容转储（日志不落用户对话原文）：
  /// ① 人设是否注入、长度是否正常；② 消息条数与角色计数（连续同角色 / 缺角色
  /// 一眼可见）；③ 首尾两条的角色与内容指纹（首条应为 user；首条是 ai 说明
  /// 新会话欢迎语被一并重放，尾条须是本轮提问）。
  void _replayTrace(AssembledContext assembled, String systemPrompt) {
    final messages = assembled.messages;
    var users = 0;
    for (final m in messages) {
      if (m.role == MessageRole.user) users++;
    }
    final first = messages.isEmpty ? null : messages.first;
    final last = messages.isEmpty ? null : messages.last;
    final card = assembled.summaryCard;
    AppLogger.info('LocalGeneration',
        '重放形状: 人设 ${systemPrompt.length} 字'
        ' · 摘要 ${card == null ? '无' : '${card.length}字'}'
        ' · 消息 ${messages.length} 条（user $users / ai ${messages.length - users}）'
        ' · 首 ${_fingerprint(first)} · 尾 ${_fingerprint(last)}');
  }

  /// 条目指纹：`角色(round):前 12 字`，空内容显式标出（空条目会被跳过）。
  static String _fingerprint(ChatMessage? m) {
    if (m == null) return '—';
    final role = m.role == MessageRole.user ? 'user' : 'ai';
    if (m.content.isEmpty) return '$role(r${m.round}):空';
    final head = m.content.length <= 12 ? m.content : m.content.substring(0, 12);
    return '$role(r${m.round}):「$head…」';
  }

  static String _ms(int? ms) =>
      ms == null ? '未出字' : _sec(ms.toDouble());

  static String _sec(double ms) => '${(ms / 1000).toStringAsFixed(1)}s';

  /// 无状态重放：清空消息列表，再按「人设 → 摘要卡 → 装配结果」全量重建，
  /// 使引擎内列表恒等于本轮装配结果。本类与 SDK 之间唯一的会话同步点。
  ///
  /// **只写 `msg.content`**：`msg.thinking` 是展示层数据，绝不进会话（见
  /// 类文档的思考不参与重放约束）。
  ///
  /// [nudgeTail] 为尾部用户消息的去重改写开关（上一问高度相似 → 提示换角度）。
  /// `isDuplicate` 有状态（会把问题记入滚动窗口），故同一轮交付内只允许施加
  /// 一次：溢出收缩后的二次重放（服务的 [prime]）须传 `false`。
  void _syncSession(
    ChatSession session,
    AssembledContext assembled, {
    required String systemPrompt,
    bool nudgeTail = true,
  }) {
    session.clear();
    session.addSystem(systemPrompt);
    final summaryCard = assembled.summaryCard;
    if (summaryCard != null) {
      session.addSystem(summaryCard);
    }
    final messages = assembled.messages;
    // 新会话首问（无摘要 + 仅一条窗口消息）→ 清空判重窗口：交付实现自
    // Task 3 起与 App 同寿命（不再随 ChatProvider 每会话新建），判重窗口
    // 若不重置，上一会话的最后一问会污染新会话首问的去重判定。
    if (summaryCard == null && messages.length <= 1) _dedup.reset();
    final last = messages.length - 1;
    for (var i = 0; i < messages.length; i++) {
      final msg = messages[i];
      if (msg.content.isEmpty) continue;
      if (msg.role == MessageRole.user) {
        final rewritten =
            nudgeTail && i == last && _dedup.isDuplicate(msg.content);
        session.addUser(rewritten
            ? '${msg.content}（请从不同的角度回答，不要重复之前的观点）'
            : msg.content);
      } else {
        session.addAssistant(msg.content);
      }
    }
  }

  /// llama 上下文撑爆的特征异常（插件 Generator 在 decode 前置检查抛出）。
  bool _isContextFullError(Object e) =>
      e is LlamaDecodeException || e.toString().contains('context full');
}
