import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:zhixing_ai/core/data/models/available_model.dart';
import 'package:zhixing_ai/core/llm/engine/active_model_manager.dart';
import 'package:zhixing_ai/core/ui/theme.dart';
import 'package:zhixing_ai/features/model_manager/engine/model_download_service.dart';
import 'package:zhixing_ai/features/model_manager/model_manage_page.dart';

class _FakeManager extends ActiveModelManager {
  String? _active;
  final Set<String> _downloaded = {};

  void seedDownloaded(String id) => _downloaded.add(id);

  @override
  String? get activeModelId => _active;

  @override
  bool isDownloaded(String modelId) => _downloaded.contains(modelId);

  @override
  Future<String> savePath(AvailableModel model) async =>
      '/tmp/${model.fileName}';

  @override
  void setModelReady(String modelId, String savePath) {
    _downloaded.add(modelId);
    _active = modelId;
    notifyListeners();
  }

  @override
  void switchToModel(String modelId) {
    if (!_downloaded.contains(modelId)) return;
    _active = modelId;
    notifyListeners();
  }
}

class _FakeDownloadService extends ModelDownloadService {
  int downloadCalls = 0;
  int cancelCalls = 0;
  DownloadProgress? onProgress;
  Completer<bool>? _completer;
  Object? failure;

  @override
  Future<bool> download({
    required String url,
    required String savePath,
    DownloadProgress? onProgress,
  }) {
    downloadCalls++;
    this.onProgress = onProgress;
    if (failure != null) return Future<bool>.error(failure!);
    _completer = Completer<bool>();
    return _completer!.future;
  }

  void progress(int received, int total) =>
      onProgress?.call(received: received, total: total);

  void complete(bool success) => _completer?.complete(success);

  @override
  void cancel() => cancelCalls++;
}

Widget _host(_FakeManager manager, _FakeDownloadService service) =>
    ChangeNotifierProvider<ActiveModelManager>.value(
      value: manager,
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: ModelManagePage(downloadService: service),
      ),
    );

const _firstModelId = 'qwen3.5-2b-q4km';

void main() {
  testWidgets('下载→进度 50%→完成，模型进入已就绪', (tester) async {
    final manager = _FakeManager();
    final service = _FakeDownloadService();
    await tester.pumpWidget(_host(manager, service));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(OutlinedButton, '下载').first);
    await tester.pump();
    expect(service.downloadCalls, 1);
    expect(find.text('取消'), findsWidgets);

    service.progress(50, 100);
    await tester.pump();
    expect(find.text('50%'), findsOneWidget);

    service.complete(true);
    await tester.pumpAndSettle();
    expect(manager.isDownloaded(_firstModelId), isTrue);
    expect(manager.activeModelId, _firstModelId);
    expect(find.text('模型已就绪，可以开始对话了'), findsWidgets);
  });

  testWidgets('取消下载调用 service.cancel 并回到可下载状态', (tester) async {
    final manager = _FakeManager();
    final service = _FakeDownloadService();
    await tester.pumpWidget(_host(manager, service));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(OutlinedButton, '下载').first);
    await tester.pump();
    await tester.tap(find.widgetWithText(TextButton, '取消').first);
    await tester.pump();
    expect(service.cancelCalls, 1);
    expect(find.widgetWithText(OutlinedButton, '下载'), findsWidgets);
    service.complete(false);
    await tester.pump();
  });

  testWidgets('下载失败渲染错误信息', (tester) async {
    final manager = _FakeManager();
    final service = _FakeDownloadService()
      ..failure = StateError('网络下载失败');
    await tester.pumpWidget(_host(manager, service));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(OutlinedButton, '下载').first);
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('网络下载失败'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, '下载'), findsWidgets);
  });

  testWidgets('已下载但非当前活跃模型可切换使用', (tester) async {
    final manager = _FakeManager()..seedDownloaded('qwen2.5-1.5b-q4km');
    manager.setModelReady(_firstModelId, '/tmp/first.gguf');
    final service = _FakeDownloadService();
    await tester.pumpWidget(_host(manager, service));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(OutlinedButton, '使用'), findsOneWidget);
    await tester.tap(find.widgetWithText(OutlinedButton, '使用'));
    await tester.pumpAndSettle();
    expect(manager.activeModelId, 'qwen2.5-1.5b-q4km');
  });
}
