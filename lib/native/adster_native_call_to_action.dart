import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Marks the bounds of the publisher's Flutter button for native ad clicks.
/// On Android and on ads with Flutter-managed clicks, the child handles taps.
class AdsterNativeCallToAction extends StatelessWidget {
  const AdsterNativeCallToAction({
    super.key,
    required this.child,
    this.enabled = true,
  });

  final Widget child;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final card = context.dependOnInheritedWidgetOfExactType<_CardScope>()?.card;
    if (card == null || !enabled) return child;
    return _Asset(
      key: card.ctaKey,
      platformKey: card.platformKey,
      child: ExcludeSemantics(child: child),
    );
  }
}

/// Positions a single registered iOS ad view behind the publisher's layout.
class AdsterIOSNativeCard extends StatefulWidget {
  const AdsterIOSNativeCard({
    super.key,
    required this.viewType,
    required this.widgetId,
    required this.builder,
    this.legacyCallToAction,
  });

  final String viewType;
  final String widgetId;
  final String? legacyCallToAction;
  final Widget Function(Widget media) builder;

  @override
  State<AdsterIOSNativeCard> createState() => _NativeCardState();
}

class _NativeCardState extends State<AdsterIOSNativeCard> {
  final platformKey = GlobalKey();
  final mediaKey = GlobalKey();
  final ctaKey = GlobalKey();
  final legacyKey = GlobalKey();
  bool hasCustomCTA = false;
  MethodChannel? channel;
  List<double>? lastLayout;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(_afterFrame);
  }

  Rect _bounds(GlobalKey key, RenderBox card) {
    final asset = key.currentContext?.findRenderObject();
    if (asset is! RenderBox || !asset.attached || !asset.hasSize) {
      return Rect.zero;
    }
    RenderObject node = asset;
    while (node != card) {
      final parent = node.parent;
      if (parent == null || !parent.paintsChild(node)) return Rect.zero;
      node = parent;
    }
    final rect = MatrixUtils.transformRect(
      asset.getTransformTo(card),
      Offset.zero & asset.size,
    );
    return rect.isFinite && !rect.isEmpty ? rect : Rect.zero;
  }

  void _syncLayout() {
    final card = context.findRenderObject();
    final target = channel;
    if (card is! RenderBox || !card.hasSize || target == null) return;
    final customCTA = _bounds(ctaKey, card);
    final customVisible = !customCTA.isEmpty;
    if (widget.legacyCallToAction != null && hasCustomCTA != customVisible) {
      setState(() => hasCustomCTA = customVisible);
    }
    final cta = customCTA.isEmpty ? _bounds(legacyKey, card) : customCTA;
    final layout = <double>[
      ..._coordinates(_bounds(mediaKey, card)),
      ..._coordinates(cta),
    ];
    if (listEquals(layout, lastLayout)) return;
    lastLayout = layout;
    target.invokeMethod<void>('layout', layout);
  }

  List<double> _coordinates(Rect rect) => [
    rect.left,
    rect.top,
    rect.width,
    rect.height,
  ];

  void _afterFrame(Duration _) {
    if (!mounted) return;
    _syncLayout();
    // Observe frames produced by Flutter, including animated PIP transitions.
    // Registering a post-frame callback does not request another frame.
    WidgetsBinding.instance.addPostFrameCallback(_afterFrame);
  }

  @override
  Widget build(BuildContext context) {
    final media = _Asset(
      key: mediaKey,
      platformKey: platformKey,
      media: true,
      child: const SizedBox.expand(),
    );
    // Preserve the explicitly enabled 1.3.0 footer until the host supplies
    // its own CTA. Both use the same native registration.
    final legacyTitle = widget.legacyCallToAction;
    final Widget slot;
    if (!hasCustomCTA && legacyTitle != null && legacyTitle.trim().isNotEmpty) {
      slot = LayoutBuilder(
        builder: (context, constraints) {
          return Column(
            children: [
              Expanded(child: media),
              SizedBox(
                height: math.min(44.0, constraints.maxHeight * 0.4),
                child: _Asset(
                  key: legacyKey,
                  platformKey: platformKey,
                  child: ExcludeSemantics(
                    child: ColoredBox(
                      color: const Color(0xff007aff),
                      child: Center(
                        child: Text(
                          legacyTitle,
                          style: const TextStyle(color: Color(0xffffffff)),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      );
    } else {
      slot = media;
    }
    return _CardScope(
      card: this,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: UiKitView(
                key: platformKey,
                viewType: widget.viewType,
                creationParamsCodec: const StandardMessageCodec(),
                creationParams: {
                  'widgetId': widget.widgetId,
                  'flutterLayout': true,
                },
                onPlatformViewCreated: (id) {
                  if (!mounted) return;
                  channel = MethodChannel('adster.channel:native_layout/$id');
                  lastLayout = null;
                  _syncLayout();
                },
              ),
            ),
          ),
          widget.builder(slot),
        ],
      ),
    );
  }
}

class _CardScope extends InheritedWidget {
  const _CardScope({required this.card, required super.child});
  final _NativeCardState card;
  @override
  bool updateShouldNotify(_CardScope oldWidget) => oldWidget.card != card;
}

class _Asset extends SingleChildRenderObjectWidget {
  const _Asset({
    required super.key,
    required this.platformKey,
    this.media = false,
    required super.child,
  });
  final GlobalKey platformKey;
  final bool media;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderAsset(platformKey, media);
}

class _RenderAsset extends RenderProxyBox {
  _RenderAsset(this.platformKey, this.media);
  final GlobalKey platformKey;
  final bool media;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (media) {
      // Reveal the registered media through opaque Flutter card backgrounds.
      context.canvas.drawRect(
        offset & size,
        Paint()..blendMode = BlendMode.clear,
      );
    } else {
      super.paint(context, offset);
    }
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!size.contains(position)) return false;
    final host = platformKey.currentContext?.findRenderObject();
    if (host is! RenderBox || !host.attached || !host.hasSize) return false;
    return result.addWithPaintTransform(
      transform: host.getTransformTo(this),
      position: position,
      hitTest: (result, local) => host.hitTest(result, position: local),
    );
  }
}
