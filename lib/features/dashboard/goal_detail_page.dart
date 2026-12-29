import 'package:material_ui/material_ui.dart';
import 'package:zhixing_ai/core/data/models/dashboard_models.dart';
import 'package:zhixing_ai/core/ui/app_tokens.dart';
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
        backgroundColor: AppTokens.of(context).card,
        title: Text(
          strategy.completed ? '取消完成' : '确认完成',
          style: AppTypography.sectionTitle
              .copyWith(color: AppTokens.of(context).ink),
        ),
        content: Text(
          strategy.description,
          style: AppTypography.body.copyWith(color: AppTokens.of(context).muted),
        ),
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
            style: TextButton.styleFrom(
              foregroundColor: AppTokens.of(context).muted,
            ),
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
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          _buildHeader(tokens, completedCount, progress),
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
                minimumSize: const Size(0, 48),
              ),
              child: const Text('返回上一页'),
            ),
          ],
          if (_strategies.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xl),
            Text(
              '执行策略',
              style: AppTypography.sectionTitle.copyWith(color: tokens.ink),
            ),
            const SizedBox(height: AppSpacing.sm),
            ..._strategies
                .map((s) => _buildStrategyCard(s, catColor, tokens)),
          ],
          const SizedBox(height: AppSpacing.xxxl),
        ],
      ),
    );
  }

  Widget _buildHeader(AppTokens tokens, int completedCount, double progress) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: tokens.card,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: tokens.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.xs,
                ),
                decoration: BoxDecoration(
                  color: tokens.sageWash,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Text(
                  _categoryLabel(widget.goal.category),
                  style: AppTypography.label.copyWith(color: tokens.ink),
                ),
              ),
              if (widget.goal.deadline != null)
                Text(
                  '截止: ${widget.goal.deadline}',
                  style: AppTypography.meta.copyWith(color: tokens.muted),
                ),
            ],
          ),
          if (widget.goal.notes != null &&
              widget.goal.notes!.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              widget.goal.notes!,
              style: AppTypography.body.copyWith(color: tokens.muted),
            ),
          ],
          if (_strategies.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Text(
                  '$completedCount / ${_strategies.length} 已完成',
                  style: AppTypography.meta.copyWith(color: tokens.muted),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    child: LinearProgressIndicator(
                      value: progress,
                      backgroundColor: tokens.sageWash,
                      valueColor: AlwaysStoppedAnimation<Color>(tokens.sage),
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

  Widget _buildStrategyCard(
    Strategy strategy,
    Color catColor,
    AppTokens tokens,
  ) {
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: InkWell(
        onTap: () => _toggleStrategy(strategy),
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                strategy.completed
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked,
                size: 20,
                color: strategy.completed ? tokens.muted : catColor,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strategy.description,
                      style: AppTypography.body.copyWith(
                        color: strategy.completed ? tokens.muted : tokens.ink,
                        decoration: strategy.completed
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                    if (strategy.nextStep != null &&
                        strategy.nextStep!.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        '下一步: ${strategy.nextStep}',
                        style: AppTypography.meta.copyWith(color: tokens.muted),
                      ),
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
