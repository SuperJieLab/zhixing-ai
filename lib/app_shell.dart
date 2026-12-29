import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:zhixing_ai/core/data/models/dashboard_models.dart';
import 'package:zhixing_ai/core/data/repository/settings_repository.dart';
import 'package:zhixing_ai/core/llm/engine/active_model_manager.dart';
import 'package:zhixing_ai/core/model_gateway.dart' show LlmReadiness, ModelGateway;
import 'package:zhixing_ai/core/platform/sync_service.dart';
import 'package:zhixing_ai/core/ui/app_tokens.dart';
import 'package:zhixing_ai/core/ui/route_observer.dart';
import 'package:zhixing_ai/features/chat/chat_page.dart';
import 'package:zhixing_ai/features/dashboard/engine/today_setup.dart';
import 'package:zhixing_ai/features/dashboard/goal_detail_page.dart';
import 'package:zhixing_ai/features/dashboard/goals_page.dart';
import 'package:zhixing_ai/features/dashboard/providers/dashboard_provider.dart';
import 'package:zhixing_ai/features/dashboard/review_page.dart';
import 'package:zhixing_ai/features/dashboard/today_page.dart';
import 'package:zhixing_ai/features/dashboard/widgets/today_setup_card.dart';
import 'package:zhixing_ai/features/model_manager/model_manage_page.dart';
import 'package:zhixing_ai/features/settings/me_page.dart';
import 'package:zhixing_ai/features/settings/settings_page.dart';

/// 应用根页壳：四项一级入口与共享的 DashboardProvider。
///
/// 数据 owner 从原 DashboardPage 上移到这里：今天 / 目标 / 回看展示同一份
/// `DashboardState`，返回时由壳统一 `load()`，页面不各自创建 provider。
class AppShell extends StatefulWidget {
  const AppShell({super.key, this.provider});

  /// 测试注入缝；生产由 AppShell 在 initState 用 SyncService 构造唯一实例。
  final DashboardProvider? provider;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with RouteAware {
  late final DashboardProvider _provider;
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    _provider = widget.provider ??
        DashboardProvider(syncService: context.read<SyncService>());
    _provider.addListener(_onStateChanged);
    _provider.load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    routeObserver.subscribe(this, ModalRoute.of(context)!);
  }

  @override
  void didPopNext() {
    _provider.load();
  }

  @override
  void dispose() {
    routeObserver.unsubscribe(this);
    _provider.removeListener(_onStateChanged);
    super.dispose();
  }

  void _onStateChanged(DashboardState _) {
    if (mounted) setState(() {});
  }

  void _select(int index) {
    if (index == _selectedIndex) return;
    setState(() => _selectedIndex = index);
  }

  void _openGoal(Goal goal) {
    final strategies = _provider.state.strategies
        .where((s) => s.goalId == goal.id)
        .toList();
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => GoalDetailPage(
          goal: goal,
          strategies: strategies,
          onStrategyToggle: (s) =>
              _provider.toggleStrategy(s.id!, !s.completed),
          onGoalStatusChange: (status) =>
              _provider.toggleGoalStatus(goal.id!, status),
        ),
      ),
    );
  }

  void _returnToToday() => _select(0);

  void _startNewConversation() {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ChatPage(
          topic: '',
          onReturnToday: _returnToToday,
        ),
      ),
    );
  }

  void _openGoals() => _select(1);

  void _openModelManager() {
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => const ModelManagePage()),
    );
  }

  void _openSettings() {
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => const SettingsPage()),
    );
  }

  Widget _buildTodayPage(BuildContext context) {
    final gateway = context.read<ModelGateway>();
    // 本地模型下载/切换后 ActiveModelManager 会 notify；readiness 再驱动文案。
    context.watch<ActiveModelManager>();
    return ValueListenableBuilder<LlmReadiness>(
      valueListenable: gateway.readiness,
      builder: (context, readiness, _) {
        final setupKind = todaySetupKindFor(
          readiness: readiness,
          chatCloudMode: SettingsRepository.instance.chatCloudMode,
        );
        final setupCard = switch (setupKind) {
          TodaySetupKind.none => null,
          TodaySetupKind.localModel => TodaySetupCard(
              localSetup: true,
              onOpenModelManager: _openModelManager,
              onOpenSettings: _openSettings,
            ),
          TodaySetupKind.cloudConfig => TodaySetupCard(
              localSetup: false,
              onOpenModelManager: _openModelManager,
              onOpenSettings: _openSettings,
            ),
        };
        final focus = _provider.todayFocus;
        return TodayPage(
          state: _provider.state,
          focusGoal: focus?.goal,
          focusStrategy: focus?.strategy,
          todayTasks: _provider.todayTasks,
          todayCompletedTasks: _provider.todayCompletedTasks,
          onToggleStrategy: (s) =>
              _provider.toggleStrategy(s.id!, !s.completed),
          onOpenGoal: _openGoal,
          onStartConversation: _startNewConversation,
          onOpenGoals: _openGoals,
          onRetry: () {
            _provider.load();
          },
          setupCard: setupCard,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);

    return Scaffold(
      backgroundColor: tokens.paper,
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          KeyedSubtree(
            key: const ValueKey('shell-page-today'),
            child: _buildTodayPage(context),
          ),
          KeyedSubtree(
            key: const ValueKey('shell-page-goals'),
            child: GoalsPage(
              state: _provider.state,
              onOpenGoal: _openGoal,
              onStartConversation: _startNewConversation,
              onRetry: () => _provider.load(),
            ),
          ),
          KeyedSubtree(
            key: const ValueKey('shell-page-review'),
            child: ReviewPage(
              state: _provider.state,
              onStartConversation: _startNewConversation,
              onReturnToday: _returnToToday,
              onRetry: () => _provider.load(),
            ),
          ),
          KeyedSubtree(
            key: const ValueKey('shell-page-me'),
            child: const MePage(),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: _select,
        backgroundColor: tokens.paper,
        indicatorColor: tokens.sageWash,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: const [
          NavigationDestination(
            key: ValueKey('nav-today'),
            icon: Icon(Icons.wb_sunny_outlined),
            selectedIcon: Icon(Icons.wb_sunny_rounded),
            label: '今天',
          ),
          NavigationDestination(
            key: ValueKey('nav-goals'),
            icon: Icon(Icons.flag_outlined),
            selectedIcon: Icon(Icons.flag_rounded),
            label: '目标',
          ),
          NavigationDestination(
            key: ValueKey('nav-review'),
            icon: Icon(Icons.history_rounded),
            label: '回看',
          ),
          NavigationDestination(
            key: ValueKey('nav-me'),
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: '我的',
          ),
        ],
      ),
    );
  }
}
