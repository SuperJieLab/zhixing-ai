import 'package:material_ui/material_ui.dart';

/// 全局路由观察者
///
/// 供 RouteAware 组件监听路由变化。AppShell 用它在返回时刷新共享数据。
final routeObserver = RouteObserver<ModalRoute<void>>();
