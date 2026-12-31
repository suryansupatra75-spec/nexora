import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/supabase_config.dart';
import '../../../core/supabase/supabase_profile_sync.dart';
import '../../../core/theme/nexora_colors.dart';
import '../../../core/widgets/micro_motion.dart';
import 'profile_photo_view.dart';

const frames = ['plain', 'fire', 'orbit', 'aurora', 'gold'];
const milestones = [0, 1, 5, 25, 100, 500];
const titles = [
  'Newcomer',
  'First Link',
  'Connector',
  'Builder',
  'Catalyst',
  'Luminary',
];
int levelFor(int count) =>
    math.max(0, milestones.lastIndexWhere((n) => count >= n));

class ConnectionBadge extends StatefulWidget {
  const ConnectionBadge({
    super.key,
    required this.id,
    this.localCount,
    this.direct = false,
  });
  final String id;
  final int? localCount;
  final bool direct;
  @override
  State<ConnectionBadge> createState() => _ConnectionBadgeState();
}

class _ConnectionBadgeState extends State<ConnectionBadge> {
  int? total;
  int revision = 0;
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void didUpdateWidget(covariant ConnectionBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.id != oldWidget.id ||
        widget.localCount != oldWidget.localCount) {
      total = null;
      load();
    }
  }

  Future<void> load() async {
    final request = ++revision;
    if (!SupabaseConfig.isInitialized || !isValidUuid(widget.id)) return;
    try {
      final result = await Supabase.instance.client
          .rpc('connection_total', params: {'target': widget.id});
      if (mounted && request == revision && result is int) {
        setState(() => total = result);
      }
    } catch (_) {/* Keep the saved count for the owner while offline. */}
  }

  @override
  Widget build(BuildContext context) {
    final count = total ?? widget.localCount;
    if (count == null) {
      return widget.direct
          ? const Text('1st · Direct connection')
          : const SizedBox.shrink();
    }
    final level = levelFor(count);
    final next = level + 1 < milestones.length ? milestones[level + 1] : null;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 5,
        children: [
          PressFeedback(
            child: ActionChip(
              backgroundColor: level >= 4
                  ? context.palette.accent
                  : context.palette.primarySoft,
              avatar: Icon(
                [
                  Icons.person_outline,
                  Icons.link,
                  Icons.hub_outlined,
                  Icons.layers_outlined,
                  Icons.bolt,
                  Icons.auto_awesome,
                ][level],
                color: context.palette.primary,
                size: 18,
              ),
              label: AnimatedSwitcher(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 230),
                child: Text(
                  'Lv $level · ${titles[level]}',
                  key: ValueKey(level),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: context.palette.primary,
                  ),
                ),
              ),
              onPressed: () {
                load();
                showModalBottomSheet<void>(
                  context: context,
                  showDragHandle: true,
                  builder: (_) => SafeArea(
                    child: ListView(
                      shrinkWrap: true,
                      padding: const EdgeInsets.fromLTRB(22, 0, 22, 20),
                      children: [
                        Text(
                          'Connection levels',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          next == null
                              ? 'Highest level reached.'
                              : '${next - count} more to reach ${titles[level + 1]}.',
                        ),
                        const SizedBox(height: 12),
                        TweenAnimationBuilder<double>(
                          tween: Tween(
                            begin: 0.0,
                            end: next == null ? 1.0 : count / next,
                          ),
                          duration: MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 500),
                          builder: (_, v, __) => LinearProgressIndicator(
                            value: v,
                            color: context.palette.primary,
                            backgroundColor: context.palette.bgSurfaceElevated,
                          ),
                        ),
                        for (var i = 0; i < titles.length; i++)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              i <= level
                                  ? Icons.check_circle
                                  : Icons.lock_outline,
                              color: i <= level
                                  ? context.palette.primary
                                  : context.palette.textMuted,
                            ),
                            title: Text(titles[i]),
                            trailing: Text('${milestones[i]}+'),
                            selected: i == level,
                          ),
                        const Text(
                          'Levels reflect accepted connections. Pending requests and blocked accounts do not count.',
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          Text(
            '${widget.direct ? "1st · " : ""}$count ${count == 1 ? "connection" : "connections"}',
            style: TextStyle(
              color: context.palette.textSecondary,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}

Future<String?> chooseFrame(
  BuildContext context,
  String current,
  String name,
  String? source,
) {
  var selected = frames.contains(current) ? current : 'plain';
  return showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheet) => StatefulBuilder(
      builder: (_, update) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Photo frame',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 32),
              FramedPortrait(
                style: selected,
                name: name,
                source: source,
                size: 112,
                preview: true,
              ),
              const SizedBox(height: 25),
              Wrap(
                spacing: 8,
                children: [
                  for (final frame in frames)
                    ChoiceChip(
                      label: Text(frame[0].toUpperCase() + frame.substring(1)),
                      selected: selected == frame,
                      onSelected: (_) => update(() => selected = frame),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.pop(sheet, selected),
                  child: const Text('Apply frame'),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class FramedPortrait extends StatefulWidget {
  const FramedPortrait({
    super.key,
    required this.style,
    required this.name,
    this.source,
    this.thumbnail,
    this.size = 80,
    this.preview = false,
    this.onManage,
  });
  final String style;
  final String name;
  final String? source;
  final String? thumbnail;
  final double size;
  final bool preview;
  final VoidCallback? onManage;
  @override
  State<FramedPortrait> createState() => _FramedPortraitState();
}

class _FramedPortraitState extends State<FramedPortrait>
    with SingleTickerProviderStateMixin {
  late final _loop =
      AnimationController(vsync: this, duration: const Duration(seconds: 4));
  void sync() {
    final animate = frames.contains(widget.style) &&
        widget.style != 'plain' &&
        !MediaQuery.disableAnimationsOf(context);
    if (animate && !_loop.isAnimating) {
      _loop.repeat();
    }
    if (!animate) _loop.stop();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    sync();
  }

  @override
  void didUpdateWidget(covariant FramedPortrait oldWidget) {
    super.didUpdateWidget(oldWidget);
    sync();
  }

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  Future<void> expand() async {
    final image = widget.source ?? widget.thumbnail;
    if (image == null || image.isEmpty) {
      widget.onManage?.call();
      return;
    }
    final reduced = MediaQuery.disableAnimationsOf(context);
    final edit = await showGeneralDialog<bool>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close photo',
      barrierColor: Colors.black87,
      transitionDuration:
          reduced ? Duration.zero : const Duration(milliseconds: 290),
      transitionBuilder: (_, animation, __, child) {
        final eased = animation.drive(CurveTween(curve: Curves.easeOutCubic));
        return FadeTransition(
          opacity: eased,
          child: ScaleTransition(
            scale: eased.drive(Tween<double>(begin: .72, end: 1)),
            child: child,
          ),
        );
      },
      pageBuilder: (ctx, _, __) => SafeArea(
        child: Material(
          color: Colors.transparent,
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: IconButton(
                  tooltip: 'Close photo',
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ),
              Expanded(
                child: InteractiveViewer(
                  maxScale: 4,
                  child: Center(
                    child: ProfilePhotoView(
                      source: image,
                      fit: BoxFit.contain,
                      cacheWidth: 1400,
                      fallback: ProfilePhotoView(
                        source: widget.thumbnail,
                        fit: BoxFit.contain,
                        fallback: const Icon(
                          Icons.broken_image_outlined,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (widget.onManage != null)
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Manage photos'),
                ),
            ],
          ),
        ),
      ),
    );
    if (mounted && edit == true) widget.onManage?.call();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: CustomPaint(
          foregroundPainter: _FramePainter(widget.style, _loop),
          child: GestureDetector(
            onTap: widget.preview ? null : expand,
            child: ProfileAvatar(
              name: widget.name,
              source: widget.source,
              thumbnail: widget.thumbnail,
              size: widget.size,
              fontSize: 28,
            ),
          ),
        ),
      );
}

class _FramePainter extends CustomPainter {
  _FramePainter(this.style, this.loop) : super(repaint: loop);
  final String style;
  final Animation<double> loop;
  static const tau = math.pi * 2;
  @override
  void paint(Canvas canvas, Size size) {
    if (style == 'plain' || !frames.contains(style)) return;
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 + 2;
    final t = loop.value * tau;
    Offset at(double a, double radius) => c + Offset.fromDirection(a, radius);
    final colors = switch (style) {
      'fire' => const [
          Color(0xFFF44416),
          Color(0xFFFFB500),
          Color(0xFFB6250A),
          Color(0xFFF44416),
        ],
      'aurora' => const [
          Color(0xFF08785F),
          Color(0xFF55DDCD),
          Color(0xFF765BE8),
          Color(0xFF08785F),
        ],
      'orbit' => const [
          NexoraColors.primary,
          NexoraColors.sage,
          NexoraColors.primary,
        ],
      _ => const [
          Color(0xFF966113),
          Color(0xFFFFE6A0),
          Color(0xFFCC8618),
          Color(0xFF966113),
        ],
    };
    final brush = Paint()
      ..shader = SweepGradient(colors: colors, transform: GradientRotation(t))
          .createShader(Rect.fromCircle(center: c, radius: r));
    if (style == 'fire') {
      final edge = Path();
      for (var i = 0; i < 32; i++) {
        final a = tau * i / 32;
        final h = 4 + (.5 + .5 * math.sin(5 * t + 13 * a)) * 9;
        if (i == 0) edge.moveTo(at(0, r).dx, at(0, r).dy);
        final tip = at(a + .12 + .03 * math.sin(3 * t + a * 7), r + h);
        final end = at(a + tau / 32, r);
        final left = at(a + .06, r + 2);
        final right = at(a + .11, r + 3);
        edge.quadraticBezierTo(left.dx, left.dy, tip.dx, tip.dy);
        edge.quadraticBezierTo(right.dx, right.dy, end.dx, end.dy);
      }
      edge.close();
      edge.addOval(Rect.fromCircle(center: c, radius: r - 1));
      edge.fillType = PathFillType.evenOdd;
      canvas.drawPath(edge, brush);
    }
    brush
      ..style = PaintingStyle.stroke
      ..strokeWidth = style == 'orbit' ? 1.7 : 3.6;
    canvas.drawCircle(c, r, brush);
    if (style == 'orbit' || style == 'gold') {
      final dot = Paint()
        ..color = style == 'gold' ? NexoraColors.accent : NexoraColors.primary;
      for (var i = 0; i < 3; i++) {
        final p = at(t + i * tau / 3, r);
        canvas.drawCircle(p, 4 - i * .7, dot);
        canvas.drawCircle(p, 1.3, Paint()..color = Colors.white);
      }
    }
    if (style == 'aurora') {
      final path = Path();
      for (var i = 0; i <= 96; i++) {
        final a = tau * i / 96;
        final p = at(a, r + 5 + 2.7 * math.sin(a * 5 - 2 * t));
        if (i == 0) {
          path.moveTo(p.dx, p.dy);
        } else {
          path.lineTo(p.dx, p.dy);
        }
      }
      brush.strokeWidth = 1.6;
      canvas.drawPath(path, brush);
    }
  }

  @override
  bool shouldRepaint(_FramePainter old) =>
      old.style != style || old.loop != loop;
}
