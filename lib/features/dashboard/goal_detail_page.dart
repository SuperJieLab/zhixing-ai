import 'package:flutter/material.dart';
import 'package:zhixing_ai/core/data/models/dashboard_models.dart';
import 'package:zhixing_ai/core/ui/app_tokens.dart';
import 'package:zhixing_ai/core/ui/theme.dart';
import 'package:zhixing_ai/features/dashboard/goal_category_color.dart';

class GoalDetailPage extends StatefulWidget {
  final Goal goal;
  final List<Strategy> strategies;
  final void Function(Strategy) onStrategyToggle;

  /// 把目标状态写库并重新加载由上层（AppShell → DashboardProvider）负责；
  /// 这里只做菜单/确认与 await 后返回。
  final Future<void> Function(GoalStatus status)? onGoalStatusChange;

  const GoalDetailPage({
    super.key,
    required this.goal,
    required this.strategies,
    required this.onStrategyToggle,
    this.onGoalStatusChange,
  });

  @override
  State<GoalDetailPage> createState() => _GoalDetailPageState();
}

class _GoalDetailPageState extends State<GoalDetailPage> {
  late List<Strategy> _strategies;

  @override
  void initState() {
    super.initState();
    _strategies = List.from(widget.strategies);
  }

  List<GoalStatus> get _availableStatuses {
    switch (widget.goal.status) {
      case GoalStatus.active:
        return const [GoalStatus.paused, GoalStatus.completed];
      case GoalStatus.paused:
        return const [GoalStatus.active];
      case GoalStatus.completed:
      case GoalStatus.proposed:
        return const [];
    }
  }

  String _statusActionLabel(GoalStatus status) {
    switch (status) {
      case GoalStatus.active:
        return '恢复';
      case GoalStatus.paused:
        return '暂停';
      case GoalStatus.completed:
        return '完成';
      case GoalStatus.proposed:
        return '开始';
    }
  }

  String _statusDescription(GoalStatus status) {
    switch (status) {
      case GoalStatus.active:
        return '进行中';
      case GoalStatus.paused:
        return '已暂停';
      case GoalStatus.completed:
        return '已完成';
      case GoalStatus.proposed:
        return '待确认';
    }
  }

  Future<void> _selectStatus(GoalStatus status) async {
    final tokens = AppTokens.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: tokens.card,
        title: Text(
          '${_statusActionLabel(status)}目标',
          style: AppTypography.sectionTitle.copyWith(color: tokens.ink),
        ),
        content: Text(
          '将「${widget.goal.title}」标记为${_statusDescription(status)}。',
          style: AppTypography.body.copyWith(color: tokens.muted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            style: TextButton.styleFrom(foregroundColor: tokens.muted),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: tokens.sage,
              foregroundColor: tokens.onDeepSage,
            ),
            child: const Text('确认'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final change = widget.onGoalStatusChange;
    if (change == null) return;
    await change(status);
    if (!mounted) return;
    if (Navigator.of(context).canPop()) Navigator.of(context).pop();
  }

  void _toggleStrategy(Strategy strategy) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(strategy.completed ? '取消完成' : '确认完成'),
        content: Text(strategy.description),
        actions: [
          TextButton(
            onPressed: () {
              widget.onStrategyToggle(strategy);
              setState(() {
                final idx = _strategies.indexOf(strategy);
                if (idx >= 0) {
                  _strategies[idx].completed = !strategy.completed;
                }
              });
              Navigator.pop(ctx);
            },
            child: const Text('确认'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final catColor = goalCategoryColor(widget.goal.category);
    final tokens = AppTokens.of(context);
    final completedCount = _strategies.where((s) => s.completed).length;
    final progress = _strategies.isEmpty
        ? 0.0
        : completedCount / _strategies.length;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.goal.title),
        actions: [
          if (_availableStatuses.isNotEmpty)
            PopupMenuButton<GoalStatus>(
              key: const ValueKey('goal-status-menu'),
              tooltip: '目标状态',
              color: tokens.card,
              icon: Icon(Icons.more_vert_rounded, color: tokens.sage),
              onSelected: _selectStatus,
              itemBuilder: (_) => [
                for (final status in _availableStatuses)
                  PopupMenuItem(
                    value: status,
                    child: Text(
                      _statusActionLabel(status),
                      style: AppTypography.bodyLarge.copyWith(color: tokens.ink),
                    ),
                  ),
              ],
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildHeader(catColor, completedCount, progress),
          if (_strategies.isEmpty) ...[
            const SizedBox(height: AppSpacing.xl),
            Text(
              '还没有可执行的策略',
              style: AppTypography.sectionTitle.copyWith(color: tokens.ink),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              '回到今天和助手聊聊，或先看看其他目标。',
              style: AppTypography.body.copyWith(color: tokens.muted),
            ),
            const SizedBox(height: AppSpacing.md),
            OutlinedButton(
              onPressed: () => Navigator.of(context).maybePop(),
              style: OutlinedButton.styleFrom(
                foregroundColor: tokens.sage,
                minimumSize: const Size(0, 44),
              ),
              child: const Text('返回上一页'),
            ),
          ],
          if (_strategies.isNotEmpty) ...[
            const SizedBox(height: 20),
            const Text('执行策略',
                style:
                    TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            ..._strategies
                .map((s) => _buildStrategyCard(s, catColor)),
          ],
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _buildHeader(
      Color catColor, int completedCount, double progress) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: catColor.withAlpha(12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: catColor.withAlpha(30), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: catColor.withAlpha(30),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(_categoryLabel(widget.goal.category),
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: catColor)),
              ),
              const SizedBox(width: 8),
              if (widget.goal.deadline != null)
                Text('截止: ${widget.goal.deadline}',
                    style: const TextStyle(
                        fontSize: 11, color: AppTheme.textSecondary)),
            ],
          ),
          if (widget.goal.notes != null &&
              widget.goal.notes!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(widget.goal.notes!,
                style: const TextStyle(
                    fontSize: 13,
                    color: AppTheme.textSecondary,
                    height: 1.4)),
          ],
          if (_strategies.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Text('$completedCount / ${_strategies.length} 已完成',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: catColor)),
                const SizedBox(width: 8),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: progress,
                      backgroundColor: catColor.withAlpha(25),
                      valueColor:
                          AlwaysStoppedAnimation<Color>(catColor),
                      minHeight: 4,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStrategyCard(Strategy strategy, Color catColor) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: () => _toggleStrategy(strategy),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                strategy.completed
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked,
                size: 20,
                color: strategy.completed
                    ? catColor.withAlpha(120)
                    : catColor,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(strategy.description,
                        style: TextStyle(
                            fontSize: 14,
                            height: 1.4,
                            color: strategy.completed
                                ? AppTheme.textSecondary.withAlpha(180)
                                : AppTheme.textPrimary,
                            decoration: strategy.completed
                                ? TextDecoration.lineThrough
                                : null)),
                    if (strategy.nextStep != null &&
                        strategy.nextStep!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text('下一步: ${strategy.nextStep}',
                          style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.textSecondary)),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _categoryLabel(GoalCategory category) {
    switch (category) {
      case GoalCategory.career:
        return '职业';
      case GoalCategory.finance:
        return '财务';
      case GoalCategory.relationship:
        return '人际';
      case GoalCategory.health:
        return '健康';
      case GoalCategory.growth:
        return '成长';
      case GoalCategory.other:
        return '其他';
    }
  }
}
