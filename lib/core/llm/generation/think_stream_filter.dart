import 'package:zhixing_ai/core/llm/generation/generation.dart';
import 'package:zhixing_ai/core/llm/single_shot/think_tag_stripper.dart';

/// 流式 think **分段器**（[LocalGeneration] 专用，与非流式 [stripThinkTags]
/// 同标签口径）。
///
/// 把模型输出切成 **思考段 / 正文段** 两路上抛（[ChatDelta]），由展示层分区
/// 标注。**不再丢弃思考**——它是「模型到底吐了什么」的唯一现场证据。
///
/// 三相位状态机：
///
/// | 相位 | 何时处于此相位 | 产出 |
/// |---|---|---|
/// | `undecided` | 尚未见到 `<think>` 开标签 | 缓冲探测；一旦确定「不是标签」→ 整段转正文 |
/// | `think` | 已见开标签、未见闭合标签 | `kind: think` |
/// | `body` | 已见闭合标签 | `kind: body` |
///
/// **`undecided` 相位是必须的**：不少模型（非思考模式的 Qwen、多数非推理
/// 模型）根本不吐标签，此时全部输出都是正文。若像旧实现那样「没有闭合标签
/// 就当作思考」，这些模型的整段回答都会被误标成思考段。
///
/// 思考相位会**保留至多 7 个字符的尾巴**不立即上抛——那段可能正是闭合标签
/// 的前缀（如 `</thi`），提前发出会把标签泄漏给用户。代价是思考段比底层
/// token 流滞后几个字符，正文段不受影响。
class ThinkStreamFilter {
  _Phase _phase = _Phase.undecided;

  /// 已收到但尚未判定的尾部文本（相位切换 / 标签探测的缓冲区）。
  final StringBuffer _pending = StringBuffer();

  /// 已上抛的思考段字符数（**仅观测用**，不含标签本身）。
  int _thinkChars = 0;

  /// 正文相位是否已开启（即真的见过闭合标签）。
  bool _passedThink = false;

  /// 正文段是否已开始产出（用于只吸收一次开头的前导空白）。
  bool _bodyStarted = false;

  /// 已上抛的思考段字符数。与 [passedThink] 合看区分三种收尾：无思考
  /// （0 字）、思考正常结束（N 字 + 已闭合）、思考**未走完就结束**（N 字 +
  /// 未闭合，残段归思考区，正文区可能因此为空）。
  ///
  /// ⚠️ **「未闭合」不等于「被上限截断」**：它有两种成因，判据在调用方——
  /// 实际生成 token 数贴着上限才是截断（额度问题），个位数就是模型自行吐
  /// EOG（模型 / 引导问题）。本类看不到生成量，故不在此表达归因。
  int get thinkChars => _thinkChars;

  /// 正文相位是否已开启（见 [thinkChars] 的说明）。
  bool get passedThink => _passedThink;

  /// 喂入一个 token，返回需要对外上抛的段（可能为空）。
  ///
  /// 同一个 token 可能被拆成两段（如 `…</think>好的` → 思考尾 + 正文头），
  /// 保证任何一段都不跨语义边界。
  List<ChatDelta> push(String token) {
    if (token.isEmpty) return const [];

    // 正文相位是终态：闭合标签已消耗，后续一律原样透传。
    if (_phase == _Phase.body) {
      final out = <ChatDelta>[];
      _emitBody(token, out);
      return out;
    }

    _pending.write(token);
    final out = <ChatDelta>[];

    if (_phase == _Phase.undecided) {
      _resolveOpenTag();
      if (_phase == _Phase.body) {
        // 判定「不是思考块」→ 缓冲整段即正文
        _emitBody(_takePending(), out);
        return out;
      }
    }
    if (_phase == _Phase.think) {
      _drainThink(out);
    }
    return out;
  }

  /// 流结束收尾。
  ///
  /// - `undecided`（全程无开标签）→ 缓冲内容即正文；
  /// - `think`（思考未闭合）→ 残段归入**思考区**。旧实现把它当正文兜底发出，
  ///   这正是「答非所问」的来源；归位后正文为空是**如实**的，调用方另有兜底文案。
  List<ChatDelta> flush() {
    final trimmed = _takePending().trim();
    if (trimmed.isEmpty) return const [];
    switch (_phase) {
      case _Phase.undecided:
        return [ChatDelta.body(trimmed)];
      case _Phase.think:
        _thinkChars += trimmed.length;
        return [ChatDelta(kind: ChatDeltaKind.think, text: trimmed)];
      case _Phase.body:
        return const [];
    }
  }

  /// `undecided` → `think`（命中开标签）或 `body`（判定无标签）；否则原地等待。
  void _resolveOpenTag() {
    final raw = _pending.toString();
    final text = raw.trimLeft();
    // 回复最前面的空白不参与标签匹配；只有空白时还看不出，继续等。
    if (text.isEmpty) return;
    if (text.length != raw.length) {
      _pending.clear();
      _pending.write(text);
    }

    for (final tag in kThinkOpenTags) {
      if (text.startsWith(tag)) {
        _pending.clear();
        _pending.write(text.substring(tag.length));
        _phase = _Phase.think;
        return;
      }
    }
    // 仍可能是某个开标签的前缀（如已收到 `<thi`）→ 继续等
    if (kThinkOpenTags.any((t) => t.startsWith(text))) return;
    // 已可判定：没有开标签，整段都是正文
    _phase = _Phase.body;
  }

  /// 思考相位：上抛除「可能是闭合标签前缀」的尾巴之外的全部内容。
  void _drainThink(List<ChatDelta> out) {
    final text = _pending.toString();

    final close = _firstCloseTag(text);
    if (close != null) {
      final think = text.substring(0, close.$1);
      final after = text.substring(close.$1 + close.$2);
      // 先清缓冲：思考部分已在此处理完，正文部分交给 [_emitBody]
      _pending.clear();
      if (think.isNotEmpty) {
        _thinkChars += think.length;
        out.add(ChatDelta(kind: ChatDeltaKind.think, text: think));
      }
      _passedThink = true;
      _phase = _Phase.body;
      _bodyStarted = false;
      _emitBody(after, out);
      return;
    }

    final hold = _partialCloseSuffixLength(text);
    if (hold >= text.length) return; // 整段都有可能是标签前缀，先压着
    final safe = text.substring(0, text.length - hold);
    _thinkChars += safe.length;
    out.add(ChatDelta(kind: ChatDeltaKind.think, text: safe));
    final tail = text.substring(text.length - hold);
    _pending.clear();
    _pending.write(tail);
  }

  /// 正文上抛（正文开头的前导空白只吸收一次）。
  ///
  /// 不进 [_pending]：正文相位是终态，缓冲区只服务于标签探测。
  void _emitBody(String text, List<ChatDelta> out) {
    if (text.isEmpty) return;
    var body = text;
    if (!_bodyStarted) {
      body = body.trimLeft();
      if (body.isEmpty) return; // 只有空白 → 等下一个 token 一起发
      _bodyStarted = true;
    }
    out.add(ChatDelta.body(body));
  }

  String _takePending() {
    final text = _pending.toString();
    _pending.clear();
    return text;
  }

  /// 首个闭合标签的（起点, 长度）；未找到返回 null。
  static (int, int)? _firstCloseTag(String text) {
    (int, int)? best;
    for (final tag in kThinkCloseTags) {
      final i = text.indexOf(tag);
      if (i < 0) continue;
      if (best == null || i < best.$1) best = (i, tag.length);
    }
    return best;
  }

  /// 文本尾部「可能是闭合标签前缀」的最长长度（完整标签情形另有分支）。
  static int _partialCloseSuffixLength(String text) {
    var maxLen = 0;
    for (final tag in kThinkCloseTags) {
      final limit = tag.length - 1;
      for (var len = 1; len <= limit && len <= text.length; len++) {
        if (len <= maxLen) continue;
        if (tag.startsWith(text.substring(text.length - len))) maxLen = len;
      }
    }
    return maxLen;
  }
}

enum _Phase { undecided, think, body }
