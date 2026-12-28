import 'dart:async';

import 'package:flutter/material.dart';

import 'app_tokens.dart';

/// 应用内推送横幅（顶部浮层）
///
/// 通过 [Overlay] 在屏幕顶部滑出一个独立卡片：盖在主视图之上、**不挤压**主视图
/// （区别于 SnackBar 从底部上滑、MaterialBanner 会把内容顶下去）。
/// 多个推送到达时排队依次展示；点击正文区域或关闭按钮都 dismiss，4s 后自动消失。
class InAppBanner {
  InAppBanner._();

  static final List<_BannerRequest> _queue = [];
  static bool _showing = false;

  /// [body] 空串即无正文行（[PushMessage.body] 已在解析层兜空）。
  static void show(OverlayState overlay,
      {required String title, String body = ''}) {
    _queue.add(_BannerRequest(overlay, title, body));
    if (!_showing) _showNext();
  }

  static void _showNext() {
    if (_queue.isEmpty) {
      _showing = false;
      return;
    }
    _showing = true;
    final req = _queue.removeAt(0);
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _TopBanner(
        title: req.title,
        body: req.body,
        onDismiss: () {
          entry.remove();
          _showNext();
        },
      ),
    );
    req.overlay.insert(entry);
  }
}

class _BannerRequest {
  final OverlayState overlay;
  final String title;
  final String body;
  _BannerRequest(this.overlay, this.title, this.body);
}

class _TopBanner extends StatefulWidget {
  final String title;
  final String body;
  final VoidCallback onDismiss;
  const _TopBanner({
    required this.title,
    required this.body,
    required this.onDismiss,
  });

  @override
  State<_TopBanner> createState() => _TopBannerState();
}

class _TopBannerState extends State<_TopBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
  );
  late final Animation<Offset> _slide = Tween<Offset>(
    begin: const Offset(0, -1.2),
    end: Offset.zero,
  ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic));
  Timer? _timer;
  bool _started = false;
  bool _reduceMotion = false;
  bool _dismissed = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(seconds: 4), dismiss);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_reduceMotion) {
      _ctrl.value = 1;
    } else {
      _ctrl.forward();
    }
  }

  void dismiss() {
    if (_dismissed) return;
    _dismissed = true;
    _timer?.cancel();
    if (_reduceMotion) {
      widget.onDismiss();
      return;
    }
    _ctrl.reverse().then((_) {
      if (mounted) widget.onDismiss();
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    final label =
        widget.body.isEmpty ? widget.title : '${widget.title}，${widget.body}';

    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        top: true,
        bottom: false,
        child: SlideTransition(
          position: _slide,
          child: Container(
            margin: const EdgeInsets.only(
              left: AppSpacing.sm,
              top: AppSpacing.xs,
              right: AppSpacing.sm,
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.md,
            ),
            decoration: BoxDecoration(
              color: tokens.card,
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(color: tokens.line),
              boxShadow: [
                BoxShadow(
                  color: tokens.ink.withValues(alpha: 0.12),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                  spreadRadius: -2,
                ),
              ],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Semantics(
                    button: true,
                    label: label,
                    excludeSemantics: true,
                    onTap: dismiss,
                    child: GestureDetector(
                      onTap: dismiss,
                      behavior: HitTestBehavior.opaque,
                      child: Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: tokens.sage,
                              borderRadius: BorderRadius.circular(AppRadius.sm),
                            ),
                            child: Icon(
                              Icons.notifications_none,
                              size: 20,
                              color: tokens.onDeepSage,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.body.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: tokens.ink,
                                    height: 1.25,
                                  ),
                                ),
                                if (widget.body.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      top: AppSpacing.xs,
                                    ),
                                    child: Text(
                                      widget.body,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.meta.copyWith(
                                        color: tokens.muted,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                IconButton(
                  tooltip: '关闭横幅',
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  style: IconButton.styleFrom(
                    backgroundColor: tokens.sageWash,
                  ),
                  color: tokens.muted,
                  iconSize: 18,
                  icon: const Icon(Icons.close),
                  onPressed: dismiss,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
