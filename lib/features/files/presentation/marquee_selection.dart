import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../../app/theme/tokens.dart';
import '../../../core/platform/app_platform.dart';
import '../../../core/platform/desktop_input.dart';

/// Pure geometry helper: returns every key in [itemBounds] whose rectangle
/// overlaps [marquee], optionally unioned with [baseSelection].
@visibleForTesting
Set<String> computeMarqueeSelection({
  required Rect marquee,
  required Map<String, Rect> itemBounds,
  Set<String> baseSelection = const {},
}) {
  final selected = <String>{...baseSelection};
  for (final entry in itemBounds.entries) {
    if (entry.value.overlaps(marquee)) {
      selected.add(entry.key);
    }
  }
  return selected;
}

/// Desktop click-and-drag marquee (rubber-band) box selection and drag-out
/// disambiguation around a scrollable file/folder list or grid.
///
/// Matches Windows File Explorer conventions:
/// - Left-click drag starting on empty space, grid gaps, margins, or the blank
///   columns to the right of an unselected list row draws a selection rectangle
///   and selects every item it touches (Ctrl/Cmd adds to the existing selection).
/// - Left-click drag starting on an already-selected item or on an item's
///   primary icon/name region invokes [onDragOut] so the item(s) can be dragged
///   out to File Explorer.
class MarqueeSelectionArea extends StatefulWidget {
  const MarqueeSelectionArea({
    super.key,
    required this.scrollController,
    required this.currentSelection,
    required this.onSelectionChanged,
    this.onDragOut,
    this.onBackgroundTap,
    this.dragOutEnabled = false,
    required this.child,
  });

  final ScrollController scrollController;
  final Set<String> Function() currentSelection;
  final ValueChanged<Set<String>> onSelectionChanged;
  final Future<void> Function(String itemKey)? onDragOut;

  /// A plain left-click on empty space, with no modifier and no drag.
  final VoidCallback? onBackgroundTap;
  final bool dragOutEnabled;
  final Widget child;

  @override
  State<MarqueeSelectionArea> createState() => _MarqueeSelectionAreaState();
}

enum _DragMode { idle, pendingMarquee, marquee, pendingDragOut, draggingOut }

class _ItemRegistration {
  _ItemRegistration({
    required this.context,
    required this.selected,
    required this.isListRow,
  });

  final BuildContext context;
  bool selected;
  bool isListRow;
}

class _MarqueeSelectionAreaState extends State<MarqueeSelectionArea> {
  static const double _dragThreshold = 8.0;
  static const double _autoScrollMargin = 44.0;
  static const double _autoScrollMaxStep = 18.0;

  final Map<String, _ItemRegistration> _items = {};
  final Map<String, Rect> _seenContentBounds = {};

  _DragMode _mode = _DragMode.idle;
  int? _activePointer;
  String? _dragItemKey;
  bool _downOnItem = false;
  Offset _downLocal = Offset.zero;
  Offset _downContent = Offset.zero;
  Offset _currentLocal = Offset.zero;
  Rect? _marqueeContentRect;
  Set<String> _baseSelection = const {};
  Set<String> _lastEmitted = const {};
  Timer? _autoScrollTimer;

  double get _scrollOffset =>
      widget.scrollController.hasClients ? widget.scrollController.offset : 0.0;

  void _register(String id, BuildContext itemContext, bool selected, bool isListRow) {
    _items[id] = _ItemRegistration(
      context: itemContext,
      selected: selected,
      isListRow: isListRow,
    );
  }

  void _unregister(String id, BuildContext itemContext) {
    if (identical(_items[id]?.context, itemContext)) {
      _items.remove(id);
    }
  }

  Rect? _itemRectInArea(BuildContext itemContext) {
    final areaBox = context.findRenderObject();
    final itemBox = itemContext.findRenderObject();
    if (areaBox is! RenderBox || itemBox is! RenderBox || !areaBox.hasSize || !itemBox.hasSize) {
      return null;
    }
    if (!itemBox.attached || !areaBox.attached) return null;
    final topLeft = itemBox.localToGlobal(Offset.zero, ancestor: areaBox);
    return topLeft & itemBox.size;
  }

  ({String id, bool isDragSource})? _hitTestItem(Offset localPoint) {
    for (final entry in _items.entries) {
      final rect = _itemRectInArea(entry.value.context);
      if (rect == null || !rect.contains(localPoint)) continue;
      final reg = entry.value;
      if (reg.selected) {
        return (id: entry.key, isDragSource: true);
      }
      if (!reg.isListRow) {
        // In grid view, dragging directly on a card starts drag-out; dragging
        // in gaps/margins starts marquee selection.
        return (id: entry.key, isDragSource: true);
      }
      // In list view, dragging the icon + filename zone of an unselected row
      // starts drag-out; dragging the blank columns on the right starts marquee.
      final handleWidth = math.min(rect.width * 0.48, 340.0);
      final inHandle = (localPoint.dx - rect.left) <= handleWidth;
      return (id: entry.key, isDragSource: inHandle);
    }
    return null;
  }

  void _captureVisibleBounds() {
    final scrollY = _scrollOffset;
    for (final entry in _items.entries) {
      final rect = _itemRectInArea(entry.value.context);
      if (rect != null) {
        _seenContentBounds[entry.key] = rect.shift(Offset(0, scrollY));
      }
    }
  }

  void _onPointerDown(PointerDownEvent event) {
    if (!AppPlatform.isDesktop) return;
    if (event.kind != PointerDeviceKind.mouse || event.buttons != kPrimaryMouseButton) {
      return;
    }
    if (_mode == _DragMode.draggingOut) return;

    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final local = box.globalToLocal(event.position);
    // Ignore pointer downs on the right-edge scrollbar gutter.
    if (local.dx >= box.size.width - 14) return;

    _activePointer = event.pointer;
    _downLocal = local;
    _currentLocal = local;
    _downContent = Offset(local.dx, local.dy + _scrollOffset);
    _seenContentBounds.clear();
    _baseSelection = DesktopInput.addingClick ? {...widget.currentSelection()} : const {};
    _lastEmitted = {...widget.currentSelection()};

    final hit = _hitTestItem(local);
    _downOnItem = hit != null;
    if (hit != null && hit.isDragSource && widget.dragOutEnabled && widget.onDragOut != null) {
      _mode = _DragMode.pendingDragOut;
      _dragItemKey = hit.id;
    } else {
      _mode = _DragMode.pendingMarquee;
      _dragItemKey = null;
    }
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (event.pointer != _activePointer) return;
    if (_mode == _DragMode.idle || _mode == _DragMode.draggingOut) return;

    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final local = box.globalToLocal(event.position);
    _currentLocal = local;

    if (_mode == _DragMode.pendingDragOut) {
      if ((local - _downLocal).distance < _dragThreshold) return;
      final itemKey = _dragItemKey;
      if (itemKey == null || widget.onDragOut == null) {
        _reset();
        return;
      }
      _mode = _DragMode.draggingOut;
      _activePointer = null;
      _dragItemKey = null;
      unawaited(
        widget.onDragOut!(itemKey).whenComplete(() {
          if (mounted && _mode == _DragMode.draggingOut) {
            _reset();
          }
        }),
      );
      return;
    }

    if (_mode == _DragMode.pendingMarquee) {
      if ((local - _downLocal).distance < _dragThreshold) return;
      setState(() => _mode = _DragMode.marquee);
    }

    if (_mode == _DragMode.marquee) {
      _updateMarquee(local);
      _updateAutoScroll(local, box.size.height);
    }
  }

  void _updateMarquee(Offset local) {
    final currentContent = Offset(local.dx, local.dy + _scrollOffset);
    final rect = Rect.fromPoints(_downContent, currentContent);
    _captureVisibleBounds();
    final next = computeMarqueeSelection(
      marquee: rect,
      itemBounds: _seenContentBounds,
      baseSelection: _baseSelection,
    );
    setState(() => _marqueeContentRect = rect);
    if (!_setsEqual(next, _lastEmitted)) {
      _lastEmitted = next;
      widget.onSelectionChanged(next);
    }
  }

  void _updateAutoScroll(Offset local, double viewportHeight) {
    final controller = widget.scrollController;
    if (!controller.hasClients) return;
    double delta = 0;
    if (local.dy < _autoScrollMargin) {
      final ratio = ((_autoScrollMargin - local.dy) / _autoScrollMargin).clamp(0.0, 1.0);
      delta = -_autoScrollMaxStep * ratio;
    } else if (local.dy > viewportHeight - _autoScrollMargin) {
      final ratio =
          ((local.dy - (viewportHeight - _autoScrollMargin)) / _autoScrollMargin).clamp(0.0, 1.0);
      delta = _autoScrollMaxStep * ratio;
    }
    if (delta == 0) {
      _stopAutoScroll();
      return;
    }
    _autoScrollTimer ??= Timer.periodic(const Duration(milliseconds: 16), (_) {
      if (!mounted || _mode != _DragMode.marquee || !controller.hasClients) {
        _stopAutoScroll();
        return;
      }
      final box = context.findRenderObject();
      if (box is! RenderBox || !box.hasSize) return;
      final h = box.size.height;
      double step = 0;
      if (_currentLocal.dy < _autoScrollMargin) {
        final r = ((_autoScrollMargin - _currentLocal.dy) / _autoScrollMargin).clamp(0.0, 1.0);
        step = -_autoScrollMaxStep * r;
      } else if (_currentLocal.dy > h - _autoScrollMargin) {
        final r =
            ((_currentLocal.dy - (h - _autoScrollMargin)) / _autoScrollMargin).clamp(0.0, 1.0);
        step = _autoScrollMaxStep * r;
      }
      if (step == 0) {
        _stopAutoScroll();
        return;
      }
      final pos = controller.position;
      final target = (pos.pixels + step).clamp(pos.minScrollExtent, pos.maxScrollExtent);
      if (target != pos.pixels) {
        controller.jumpTo(target);
        _updateMarquee(_currentLocal);
      }
    });
  }

  void _stopAutoScroll() {
    _autoScrollTimer?.cancel();
    _autoScrollTimer = null;
  }

  void _onPointerEnd(PointerEvent event) {
    if (event.pointer != _activePointer) return;
    final plainBackgroundClick = _mode == _DragMode.pendingMarquee &&
        !_downOnItem &&
        !DesktopInput.addingClick &&
        !DesktopInput.runClick;
    _reset();
    if (plainBackgroundClick) widget.onBackgroundTap?.call();
  }

  void _reset() {
    _stopAutoScroll();
    final needsPaintClear = _mode == _DragMode.marquee || _marqueeContentRect != null;
    _mode = _DragMode.idle;
    _activePointer = null;
    _dragItemKey = null;
    _seenContentBounds.clear();
    if (needsPaintClear && mounted) {
      setState(() => _marqueeContentRect = null);
    } else {
      _marqueeContentRect = null;
    }
  }

  static bool _setsEqual(Set<String> a, Set<String> b) =>
      a.length == b.length && a.containsAll(b);

  @override
  void dispose() {
    _stopAutoScroll();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!AppPlatform.isDesktop) return widget.child;
    final rect = _marqueeContentRect?.shift(Offset(0, -_scrollOffset));
    final colors = context.colors;

    return _MarqueeScope(
      state: this,
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: _onPointerDown,
        onPointerMove: _onPointerMove,
        onPointerUp: _onPointerEnd,
        onPointerCancel: _onPointerEnd,
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            AbsorbPointer(
              absorbing: _mode == _DragMode.marquee,
              child: widget.child,
            ),
            if (rect != null)
              Positioned.fill(
                child: IgnorePointer(
                  child: ClipRect(
                    child: CustomPaint(
                      painter: _MarqueePainter(rect: rect, color: colors.accent),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MarqueeScope extends InheritedWidget {
  const _MarqueeScope({required this.state, required super.child});

  final _MarqueeSelectionAreaState state;

  @override
  bool updateShouldNotify(_MarqueeScope oldWidget) => false;
}

/// Registers a file or folder tile with its ancestor [MarqueeSelectionArea].
class MarqueeItem extends StatefulWidget {
  const MarqueeItem({
    super.key,
    required this.id,
    required this.selected,
    required this.isListRow,
    required this.child,
  });

  final String id;
  final bool selected;
  final bool isListRow;
  final Widget child;

  @override
  State<MarqueeItem> createState() => _MarqueeItemState();
}

class _MarqueeItemState extends State<MarqueeItem> {
  _MarqueeSelectionAreaState? _area;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = context.dependOnInheritedWidgetOfExactType<_MarqueeScope>()?.state;
    if (!identical(_area, next)) {
      _area?._unregister(widget.id, context);
      _area = next;
    }
    _area?._register(widget.id, context, widget.selected, widget.isListRow);
  }

  @override
  void didUpdateWidget(MarqueeItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id) {
      _area?._unregister(oldWidget.id, context);
    }
    _area?._register(widget.id, context, widget.selected, widget.isListRow);
  }

  @override
  void dispose() {
    _area?._unregister(widget.id, context);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _MarqueePainter extends CustomPainter {
  const _MarqueePainter({required this.rect, required this.color});

  final Rect rect;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()
      ..color = color.withValues(alpha: 0.14)
      ..style = PaintingStyle.fill;
    final stroke = Paint()
      ..color = color.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25;
    canvas.drawRect(rect, fill);
    canvas.drawRect(rect, stroke);
  }

  @override
  bool shouldRepaint(_MarqueePainter old) => old.rect != rect || old.color != color;
}
