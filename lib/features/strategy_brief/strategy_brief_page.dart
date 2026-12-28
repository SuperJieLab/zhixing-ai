import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:zhixing_ai/core/data/models/conversation.dart';
import 'package:zhixing_ai/core/model_gateway.dart';
import 'package:zhixing_ai/core/ui/app_tokens.dart';
import 'package:zhixing_ai/features/strategy_brief/providers/strategy_brief_provider.dart';
import 'package:zhixing_ai/features/strategy_brief/strategy_detail_page.dart';

/// 统计已处理（确认或忽略）的提取建议数；进度 UI 由此派生，不另存计数器。
int processedBriefCount(StrategyBriefState state) {
  return state.confirmedNewGoals.union(state.ignoredNewGoals).length +
      state.confirmedGoalUpdates.union(state.ignoredGoalUpdates).length +
      state.confirmedInsights.union(state.ignoredInsights).length;
}

class StrategyBriefPage extends StatefulWidget {
  final Conversation conversation;

  /// 测试可注入的 provider；不传时页面默认用 ModelGateway 构造。
  final StrategyBriefProvider? provider;

  /// 由 AppShell 沿调用链传入：先切到「今天」tab，再 popUntil(isFirst)。
  final VoidCallback? onReturnToday;

  const StrategyBriefPage({
    super.key,
    required this.conversation,
    this.provider,
    this.onReturnToday,
  });

  @override
  State<StrategyBriefPage> createState() => _StrategyBriefPageState();
}

class _StrategyBriefPageState extends State<StrategyBriefPage> {
  late final StrategyBriefProvider _provider;

  @override
  void initState() {
    super.initState();
    _provider = widget.provider ??
        StrategyBriefProvider(
          widget.conversation,
          gateway: context.read<ModelGateway>(),
        );
    _provider.addListener(_onStateChanged);
    _provider.extract();
  }

  @override
  void dispose() {
    _provider.removeListener(_onStateChanged);
    super.dispose();
  }

  void _onStateChanged(StrategyBriefState state) {
    if (mounted) setState(() {});
  }

  void _returnToToday() {
    widget.onReturnToday?.call();
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final state = _provider.state;

    return Scaffold(
      appBar: AppBar(
        title: Text('分析结果'),
        leading: IconButton(
          tooltip: '返回',
          icon: Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: _buildBody(state),
    );
  }

  Widget _buildBody(StrategyBriefState state) {
    final tokens = AppTokens.of(context);
    switch (state.status) {
      case BriefStatus.loading:
      case BriefStatus.extracting:
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: AppSpacing.lg),
              Text('助手正在分析本次对话...',
                  style: TextStyle(color: AppTokens.light.muted)),
            ],
          ),
        );

      case BriefStatus.noContent:
        return Center(
          child: Padding(
            padding: EdgeInsets.all(AppSpacing.xxl),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.chat_bubble_outline,
                    size: 48, color: AppTokens.light.muted),
                SizedBox(height: AppSpacing.lg),
                Text('本次对话未发现新的建议',
                    style: TextStyle(fontSize: AppTypography.sectionTitle.fontSize, color: AppTokens.light.ink)),
                SizedBox(height: AppSpacing.sm),
                Text(
                  '这次聊的内容比较轻松，助手没有提取到新的目标或策略。',
                  style: TextStyle(color: AppTokens.light.muted),
                  textAlign: TextAlign.center,
                ),
                SizedBox(height: AppSpacing.xl),
                OutlinedButton(
                  onPressed: _returnToToday,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: tokens.sage,
                    minimumSize: Size(0, 48),
                  ),
                  child: Text('回到今天'),
                ),
              ],
            ),
          ),
        );

      case BriefStatus.hasContent:
        return _buildContent(state);

      case BriefStatus.error:
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.error_outline,
                  size: 48, color: AppTokens.light.muted),
              SizedBox(height: AppSpacing.lg),
              Text(state.errorMessage ?? '分析失败',
                  style: TextStyle(color: AppTokens.light.muted)),
              SizedBox(height: AppSpacing.xl),
              FilledButton.icon(
                onPressed: () => _provider.extract(),
                style: FilledButton.styleFrom(
                  backgroundColor: tokens.sage,
                  foregroundColor: tokens.onDeepSage,
                  minimumSize: Size(0, 48),
                ),
                icon: Icon(Icons.refresh),
                label: Text('重试'),
              ),
              SizedBox(height: AppSpacing.sm),
              OutlinedButton(
                onPressed: _returnToToday,
                style: OutlinedButton.styleFrom(
                  foregroundColor: tokens.sage,
                  minimumSize: Size(0, 48),
                ),
                child: Text('回到今天'),
              ),
            ],
          ),
        );
    }
  }

  Widget _buildContent(StrategyBriefState state) {
    final tokens = AppTokens.of(context);
    final extraction = state.extraction!;
    final totalItems = extraction.newGoals.length +
        extraction.goalUpdates.length +
        extraction.crossPatterns.length;

    return ListView(
      padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('助手从本次对话中发现了 $totalItems 条建议',
                  style: TextStyle(
                      fontSize: AppTypography.body.fontSize,
                      color: AppTokens.light.muted,
                      fontWeight: FontWeight.w500)),
              SizedBox(height: AppSpacing.xs),
              Text('已处理 ${processedBriefCount(state)} / $totalItems',
                  style: AppTypography.meta.copyWith(color: tokens.muted)),
            ],
          ),
        ),
        SizedBox(height: AppSpacing.xl),

        // Zone 1: 新目标
        if (extraction.newGoals.isNotEmpty) ...[
          _buildSectionHeader('新目标', Icons.flag_rounded,
              count: extraction.newGoals.length),
          SizedBox(height: AppSpacing.sm),
          ...extraction.newGoals.asMap().entries.map((entry) {
            final goal = entry.value;
            final strategiesForGoal = extraction.strategies
                .where((s) => s.goalId == entry.key)
                .toList();

            return Padding(
              padding:
                  EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xs),
              child: Card(
                child: Padding(
                  padding: EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(goal.title,
                                style: TextStyle(
                                    fontSize: AppTypography.bodyLarge.fontSize,
                                    fontWeight: FontWeight.w600)),
                          ),
                        ],
                      ),
                      if (goal.notes != null && goal.notes!.isNotEmpty) ...[
                        SizedBox(height: AppSpacing.xs),
                        Text(goal.notes!,
                            style: TextStyle(
                                fontSize: AppTypography.body.fontSize,
                                color: AppTokens.light.muted)),
                      ],
                      if (strategiesForGoal.isNotEmpty) ...[
                        SizedBox(height: AppSpacing.sm),
                        ...strategiesForGoal.map((s) => Padding(
                              padding:
                                  EdgeInsets.only(bottom: AppSpacing.xs),
                              child: Row(
                                children: [
                                  Icon(Icons.task_alt,
                                      size: 14,
                                      color: AppTokens.light.sage),
                                  SizedBox(width: AppSpacing.sm),
                                  Expanded(
                                    child: Text(s.description,
                                        style: TextStyle(
                                            fontSize: AppTypography.body.fontSize)),
                                  ),
                                ],
                              ),
                            )),
                      ],
                      SizedBox(height: AppSpacing.md),
                      if (state.confirmedNewGoals.contains(entry.key))
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Container(
                              padding: EdgeInsets.symmetric(
                                  horizontal: AppSpacing.md, vertical: AppSpacing.xs),
                              decoration: BoxDecoration(
                                color: AppTokens.light.sage.withAlpha(15),
                                borderRadius: BorderRadius.circular(AppRadius.sm),
                              ),
                              child: Text('已添加',
                                  style: TextStyle(
                                      fontSize: AppTypography.meta.fontSize,
                                      fontWeight: FontWeight.w500,
                                      color: AppTokens.light.sage)),
                            ),
                          ],
                        )
                      else if (state.ignoredNewGoals.contains(entry.key))
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Container(
                              padding: EdgeInsets.symmetric(
                                  horizontal: AppSpacing.md, vertical: AppSpacing.xs),
                              decoration: BoxDecoration(
                                color: AppTokens.light.muted.withAlpha(15),
                                borderRadius: BorderRadius.circular(AppRadius.sm),
                              ),
                              child: Text('已忽略',
                                  style: TextStyle(
                                      fontSize: AppTypography.meta.fontSize,
                                      fontWeight: FontWeight.w500,
                                      color: AppTokens.light.muted)),
                            ),
                          ],
                        )
                      else
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton(
                              onPressed: () =>
                                  _provider.ignoreNewGoal(entry.key),
                              child: Text('忽略',
                                  style: TextStyle(
                                      color: AppTokens.light.muted)),
                            ),
                            SizedBox(width: AppSpacing.sm),
                            FilledButton(
                              onPressed: () =>
                                  _provider.confirmNewGoal(entry.key),
                              child: Text('确认'),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            );
          }),
          SizedBox(height: AppSpacing.lg),
        ],

        // Zone 2: 已有目标变更
        if (extraction.goalUpdates.isNotEmpty) ...[
          _buildSectionHeader('已有目标变更', Icons.update_rounded,
              count: extraction.goalUpdates.length,
              chipColor: AppTokens.light.clayInk),
          SizedBox(height: AppSpacing.sm),
          ...extraction.goalUpdates.asMap().entries.map((entry) {
            final update = entry.value;
            final relatedGoal = matchGoal(state.existingGoals,
                goalId: update.goalId, goalTitle: update.goalTitle);

            return Padding(
              padding:
                  EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xs),
              child: Card(
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  onTap: relatedGoal != null
                      ? () async {
                          // 详情页展示该目标在库中的真实策略（原为恒空死表达式，
                          // 详情页永远「暂无策略」）。
                          final strategies =
                              await _provider.strategiesForGoal(relatedGoal);
                          if (!mounted) return;
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => StrategyDetailPage(
                                goal: relatedGoal,
                                strategies: strategies,
                              ),
                            ),
                          );
                        }
                      : null,
                  child: Padding(
                    padding: EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(update.goalTitle,
                                  style: TextStyle(
                                      fontSize: AppTypography.bodyLarge.fontSize,
                                      fontWeight: FontWeight.w600)),
                            ),
                            if (relatedGoal != null)
                              Icon(Icons.chevron_right,
                                  size: 18,
                                  color: AppTokens.light.muted),
                          ],
                        ),
                        SizedBox(height: AppSpacing.xs),
                        if (update.newStatus != null)
                          Container(
                            padding: EdgeInsets.symmetric(
                                horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
                            decoration: BoxDecoration(
                              color: AppTokens.light.clayInk.withAlpha(25),
                              borderRadius:
                                  BorderRadius.circular(AppRadius.sm),
                            ),
                            child: Text(
                                '建议 → ${update.newStatus!.name}',
                                style: TextStyle(
                                    fontSize: AppTypography.meta.fontSize,
                                    color: AppTokens.light.clayInk)),
                          ),
                        if (update.reason.isNotEmpty) ...[
                          SizedBox(height: AppSpacing.sm),
                          Text(update.reason,
                              style: TextStyle(
                                  fontSize: AppTypography.body.fontSize,
                                  color: AppTokens.light.muted)),
                        ],
                        SizedBox(height: AppSpacing.md),
                        if (state.confirmedGoalUpdates.contains(entry.key))
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Container(
                                padding: EdgeInsets.symmetric(
                                    horizontal: AppSpacing.md, vertical: AppSpacing.xs),
                                decoration: BoxDecoration(
                                  color: AppTokens.light.sage.withAlpha(15),
                                  borderRadius: BorderRadius.circular(AppRadius.sm),
                                ),
                                child: Text('已应用',
                                    style: TextStyle(
                                        fontSize: AppTypography.meta.fontSize,
                                        fontWeight: FontWeight.w500,
                                        color: AppTokens.light.sage)),
                              ),
                            ],
                          )
                        else if (state.ignoredGoalUpdates.contains(entry.key))
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Container(
                                padding: EdgeInsets.symmetric(
                                    horizontal: AppSpacing.md, vertical: AppSpacing.xs),
                                decoration: BoxDecoration(
                                  color: AppTokens.light.muted.withAlpha(15),
                                  borderRadius: BorderRadius.circular(AppRadius.sm),
                                ),
                                child: Text('已忽略',
                                    style: TextStyle(
                                        fontSize: AppTypography.meta.fontSize,
                                        fontWeight: FontWeight.w500,
                                        color: AppTokens.light.muted)),
                              ),
                            ],
                          )
                        else
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              TextButton(
                                onPressed: () =>
                                    _provider.ignoreGoalUpdate(entry.key),
                                child: Text('忽略',
                                    style: TextStyle(
                                        color: AppTokens.light.muted)),
                              ),
                              SizedBox(width: AppSpacing.sm),
                              FilledButton(
                                onPressed: () =>
                                    _provider.confirmGoalUpdate(entry.key),
                                child: Text('确认'),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
          SizedBox(height: AppSpacing.lg),
        ],

        // Zone 3: 洞察
        if (extraction.crossPatterns.isNotEmpty) ...[
          _buildSectionHeader('洞察', Icons.lightbulb_rounded,
              count: extraction.crossPatterns.length,
              chipColor: AppTokens.light.clayInk),
          SizedBox(height: AppSpacing.sm),
          ...extraction.crossPatterns.asMap().entries.map((entry) {
            final pattern = entry.value;
            return Padding(
              padding:
                  EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xs),
              child: Container(
                decoration: BoxDecoration(
                  color: AppTokens.light.paper,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  border:
                      Border.all(color: AppTokens.light.line, width: 1),
                ),
                padding: EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: AppTokens.light.clayInk.withAlpha(30),
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                          ),
                          child: Icon(Icons.lightbulb_rounded,
                              size: 18, color: AppTokens.light.clayInk),
                        ),
                        SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(pattern.label,
                                  style: TextStyle(
                                      fontSize: AppTypography.body.fontSize,
                                      fontWeight: FontWeight.w600)),
                              SizedBox(height: AppSpacing.xs),
                              Text(pattern.description,
                                  style: TextStyle(
                                      fontSize: AppTypography.body.fontSize,
                                      color: AppTokens.light.muted)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: AppSpacing.md),
                    if (state.confirmedInsights.contains(entry.key))
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Container(
                            padding: EdgeInsets.symmetric(
                                horizontal: AppSpacing.md, vertical: AppSpacing.xs),
                            decoration: BoxDecoration(
                              color: AppTokens.light.sage.withAlpha(15),
                              borderRadius: BorderRadius.circular(AppRadius.sm),
                            ),
                            child: Text('已添加',
                                style: TextStyle(
                                    fontSize: AppTypography.meta.fontSize,
                                    fontWeight: FontWeight.w500,
                                    color: AppTokens.light.sage)),
                          ),
                        ],
                      )
                    else if (state.ignoredInsights.contains(entry.key))
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Container(
                            padding: EdgeInsets.symmetric(
                                horizontal: AppSpacing.md, vertical: AppSpacing.xs),
                            decoration: BoxDecoration(
                              color: AppTokens.light.muted.withAlpha(15),
                              borderRadius: BorderRadius.circular(AppRadius.sm),
                            ),
                            child: Text('已忽略',
                                style: TextStyle(
                                    fontSize: AppTypography.meta.fontSize,
                                    fontWeight: FontWeight.w500,
                                    color: AppTokens.light.muted)),
                          ),
                        ],
                      )
                    else
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: () =>
                                _provider.ignoreInsight(entry.key),
                            child: Text('忽略',
                                style: TextStyle(
                                    color: AppTokens.light.muted)),
                          ),
                          SizedBox(width: AppSpacing.sm),
                          FilledButton(
                            onPressed: () =>
                                _provider.confirmInsight(entry.key),
                            child: Text('保留'),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            );
          }),
          SizedBox(height: AppSpacing.lg),
        ],

        SizedBox(height: AppSpacing.sm),
        Center(
          child: OutlinedButton.icon(
            onPressed: _returnToToday,
            style: OutlinedButton.styleFrom(
              foregroundColor: tokens.sage,
              minimumSize: Size(0, 48),
            ),
            icon: Icon(Icons.wb_sunny_outlined),
            label: Text('回到今天'),
          ),
        ),
        SizedBox(height: AppSpacing.xxl),
      ],
    );
  }

  Widget _buildSectionHeader(String title, IconData icon,
      {int count = 0, Color? chipColor}) {
    final color = chipColor ?? AppTokens.light.sage;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          SizedBox(width: AppSpacing.sm),
          Text(title,
              style: AppTypography.sectionTitle
                  .copyWith(color: AppTokens.light.ink)),
          SizedBox(width: AppSpacing.sm),
          Container(
            padding: EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
            decoration: BoxDecoration(
              color: color.withAlpha(20),
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Text('$count',
                style: TextStyle(
                    fontSize: AppTypography.meta.fontSize,
                    fontWeight: FontWeight.w600,
                    color: color)),
          ),
        ],
      ),
    );
  }
}
