import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Use the same unobscured boundary when hidden to avoid visibility oscillation.
bool shouldDockEasyPreview(
        {required bool edited,
        required Rect configuration,
        required Rect viewport,
        required double previewHeight}) =>
    edited &&
    configuration.width > 0 &&
    configuration.height > 0 &&
    configuration.right > viewport.left &&
    configuration.left < viewport.right &&
    configuration.bottom > viewport.top + previewHeight + 1 &&
    configuration.top < viewport.bottom - 1;

/// A single preview moves above a constant gallery placeholder, preserving its
/// WebView and the page's scroll extent while the reveal animates independently.
class EasyPreviewDock extends StatefulWidget {
  const EasyPreviewDock(
      {super.key,
      required this.previewBuilder,
      required this.previewHeight,
      required this.beforeConfiguration,
      required this.configuration,
      required this.afterConfiguration,
      required this.edited});
  final Widget Function(bool compact) previewBuilder;
  final double previewHeight;
  final Widget beforeConfiguration, configuration, afterConfiguration;
  final bool edited;
  @override
  State<EasyPreviewDock> createState() => _EasyPreviewDockState();
}

class _EasyPreviewDockState extends State<EasyPreviewDock>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final _rootKey = GlobalKey(), _configurationKey = GlobalKey();
  late final _reveal = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
      reverseDuration: const Duration(milliseconds: 220))
    ..addStatusListener(_animationStatus);
  ScrollPosition? _position;
  Rect? _viewport;
  double _rootY = 0, _configurationY = 0, _configurationHeight = 0;
  double _configurationX = 0, _configurationWidth = 0, _keyboardHeight = 0;
  bool _measuring = false, _target = false, _docked = false;
  bool _routeCurrent = true, _reducedMotion = false, _revealFocus = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final position = Scrollable.maybeOf(context)?.position;
    if (position != _position) {
      _position?.removeListener(_scrollChanged);
      _position = position;
      _position?.addListener(_scrollChanged);
    }
    _routeCurrent = ModalRoute.of(context)?.isCurrent ?? true;
    _reducedMotion = MediaQuery.disableAnimationsOf(context);
    _updateKeyboard();
    _scheduleMeasure();
  }

  void _updateKeyboard() {
    // Scaffold removes viewInsets from its resized body MediaQuery.
    final view = View.of(context);
    final keyboard = view.viewInsets.bottom / view.devicePixelRatio;
    if (keyboard > 0 && _keyboardHeight == 0 && widget.edited)
      _revealFocus = true;
    _keyboardHeight = keyboard;
  }

  @override
  void didUpdateWidget(covariant EasyPreviewDock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.edited && !oldWidget.edited) _revealFocus = true;
    _scheduleMeasure();
  }

  @override
  void didChangeMetrics() {
    if (!mounted) return;
    _updateKeyboard();
    _scheduleMeasure();
  }

  double get _compactHeight => math.min(
      240, (_viewport?.height ?? 0) * (_keyboardHeight > 0 ? .28 : .33));

  void _scheduleMeasure() {
    if (_measuring) return;
    _measuring = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _measuring = false;
      if (!mounted) return;
      final root = _rootKey.currentContext?.findRenderObject();
      final configuration =
          _configurationKey.currentContext?.findRenderObject();
      final viewport = Scrollable.maybeOf(context)?.context.findRenderObject();
      if (root is! RenderBox ||
          configuration is! RenderBox ||
          viewport is! RenderBox ||
          !root.hasSize ||
          !configuration.hasSize ||
          !viewport.hasSize) return;
      final pixels = _position?.pixels ?? 0;
      final origin = configuration.localToGlobal(Offset.zero);
      final rect = viewport.localToGlobal(Offset.zero) & viewport.size;
      final rootY = root.localToGlobal(Offset.zero).dy + pixels;
      final changed = _viewport != rect || _rootY != rootY;
      _viewport = rect;
      _rootY = rootY;
      _configurationY = origin.dy + pixels;
      _configurationX = origin.dx;
      _configurationHeight = configuration.size.height;
      _configurationWidth = configuration.size.width;
      _updateDock();
      if (changed && mounted) setState(() {});
      if (_target && _revealFocus) {
        _revealFocus = false;
        _keepFocusedFieldVisible();
      }
    });
  }

  void _scrollChanged() {
    _updateDock();
    // Scroll notifications precede layout. Reconcile the measured bounds after
    // sliver corrections, keyboard resizing and asynchronously loaded controls.
    _scheduleMeasure();
  }

  void _updateDock() {
    final viewport = _viewport;
    final show = viewport != null &&
        _routeCurrent &&
        // Restore the full gallery as soon as its original slot enters view.
        // Configuration can also be visible on tall screens or short products.
        _rootY + widget.previewHeight - (_position?.pixels ?? 0) <=
            viewport.top + 1 &&
        shouldDockEasyPreview(
          edited: widget.edited,
          configuration: Rect.fromLTWH(
              _configurationX,
              _configurationY - (_position?.pixels ?? 0),
              _configurationWidth,
              _configurationHeight),
          viewport: viewport,
          previewHeight: _compactHeight,
        );
    if (show == _target) return;
    setState(() {
      _target = show;
      if (show) _docked = true;
    });
    if (_reducedMotion) {
      _reveal.value = show ? 1 : 0;
    } else if (show) {
      _reveal.forward();
    } else {
      _reveal.reverse();
    }
    // Reversing before the first animation tick can already be dismissed and
    // will not produce another status notification.
    if (!show && _reveal.isDismissed && _docked)
      setState(() => _docked = false);
  }

  void _animationStatus(AnimationStatus status) {
    if (status == AnimationStatus.dismissed && _docked && !_target && mounted)
      setState(() => _docked = false);
  }

  void _keepFocusedFieldVisible() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_target || _viewport == null || _position == null)
        return;
      final focused = FocusManager.instance.primaryFocus?.context;
      if (focused == null ||
          (focused.widget is! EditableText &&
              focused.findAncestorWidgetOfExactType<EditableText>() == null))
        return;
      final focus = focused.findRenderObject();
      if (focus is! RenderBox || !focus.hasSize) return;
      final field = focus.localToGlobal(Offset.zero) & focus.size;
      final configuration = Rect.fromLTWH(
          _configurationX,
          _configurationY - _position!.pixels,
          _configurationWidth,
          _configurationHeight);
      if (!field.overlaps(configuration)) return;
      final visibleTop = _viewport!.top + _compactHeight + 12;
      if (field.top >= visibleTop) return;
      final target = (_position!.pixels + field.top - visibleTop)
          .clamp(_position!.minScrollExtent, _position!.maxScrollExtent);
      _position!.animateTo(target,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic);
    });
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<SizeChangedLayoutNotification>(
        onNotification: (_) {
          _scheduleMeasure();
          return false;
        },
        child: SizeChangedLayoutNotifier(
            child: Stack(
          key: _rootKey,
          clipBehavior: Clip.none,
          children: [
            Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(height: widget.previewHeight),
                  widget.beforeConfiguration,
                  SizedBox(key: _configurationKey, child: widget.configuration),
                  widget.afterConfiguration
                ]),
            AnimatedBuilder(
              animation: Listenable.merge(
                  [_reveal, if (_position != null) _position!]),
              builder: (_, __) => Positioned(
                left: 0,
                right: 0,
                top: _docked
                    ? (_viewport?.top ?? 0) - _rootY + (_position?.pixels ?? 0)
                    : 0,
                child: IgnorePointer(
                  ignoring: _docked && !_target,
                  child: ClipRect(
                    key: const ValueKey('easy-preview-reveal'),
                    child: Align(
                      alignment: Alignment.topCenter,
                      heightFactor: _docked
                          ? Curves.easeOutCubic.transform(_reveal.value)
                          : 1,
                      child: SizedBox(
                          key: const ValueKey('easy-preview-frame'),
                          width: double.infinity,
                          height:
                              _docked ? _compactHeight : widget.previewHeight,
                          child: ColoredBox(
                              color: _docked
                                  ? const Color(0xFFFAF8F4)
                                  : Colors.transparent,
                              child: widget.previewBuilder(_docked))),
                    ),
                  ),
                ),
              ),
            ),
          ],
        )),
      );
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _position?.removeListener(_scrollChanged);
    _reveal.dispose();
    super.dispose();
  }
}
