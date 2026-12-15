import 'package:flutter/material.dart';

/// مدة وحركة موحّدة لكل انتقالات التطبيق.
class AppMotion {
  static const Duration fast = Duration(milliseconds: 180);
  static const Duration normal = Duration(milliseconds: 320);
  static const Duration slow = Duration(milliseconds: 520);
  static const Curve curve = Curves.easeOutCubic;
  static const Curve emphasized = Curves.easeOutBack;

  /// يحترم إعداد تقليل الحركة (disableAnimations) في النظام.
  static bool reduce(BuildContext context) =>
      MediaQuery.maybeOf(context)?.disableAnimations ?? false;

  /// تأخير متدرّج للعنصر رقم [index] في قائمة/شبكة — بحدّ أقصى كي لا
  /// يتأخّر آخر عنصر طويلاً.
  static Duration stagger(int index, {int stepMs = 55, int maxMs = 330}) {
    final ms = (index * stepMs).clamp(0, maxMs);
    return Duration(milliseconds: ms);
  }
}

/// ظهور تدريجي مع انزلاق خفيف — يُستخدم لدخول عناصر الشاشة.
///
/// تعمل مرة واحدة عند أول تركيب للعنصر، وتُبقيه مخفياً (لا يومض) قبل
/// انتهاء [delay]. ومع تقليل الحركة في النظام ترجع الابن كما هو بلا أيّ حركة.
class AppEntrance extends StatefulWidget {
  const AppEntrance({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = AppMotion.normal,
    this.slide = const Offset(0, 14),
    this.scale = 1,
    this.curve = AppMotion.curve,
  });

  final Widget child;
  final Duration delay;
  final Duration duration;

  /// إزاحة البداية بالبكسل (تتحرّك إلى صفر مع التقدّم).
  final Offset slide;

  /// مقياس البداية (1 = بلا تكبير/تصغير).
  final double scale;
  final Curve curve;

  @override
  State<AppEntrance> createState() => _AppEntranceState();
}

class _AppEntranceState extends State<AppEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late final Animation<double> _t;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: widget.duration);
    _t = CurvedAnimation(parent: _c, curve: widget.curve);
    if (widget.delay == Duration.zero) {
      _started = true;
      _c.forward();
    } else {
      Future<void>.delayed(widget.delay, () {
        if (!mounted) return;
        setState(() => _started = true);
        _c.forward();
      });
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (AppMotion.reduce(context)) return widget.child;
    return AnimatedBuilder(
      animation: _t,
      builder: (context, child) {
        final v = _started ? _t.value : 0.0;
        return Opacity(
          opacity: v.clamp(0, 1),
          child: Transform.translate(
            offset: widget.slide * (1 - v),
            child: Transform.scale(
              scale: widget.scale + (1 - widget.scale) * v,
              alignment: Alignment.topCenter,
              child: child,
            ),
          ),
        );
      },
      child: widget.child,
    );
  }
}

/// تغذية راجعة للضغط عبر `Listener` (أحداث مؤشّر لا مُعرِّفات إيماءات)،
/// فلا تُنافس `InkWell` في ساحة الإيماءات وتصلح حولها.
class PressFeedback extends StatefulWidget {
  const PressFeedback({
    super.key,
    required this.child,
    this.enabled = true,
    this.downScale = 0.97,
  });

  final Widget child;
  final bool enabled;
  final double downScale;

  @override
  State<PressFeedback> createState() => _PressFeedbackState();
}

class _PressFeedbackState extends State<PressFeedback> {
  bool _down = false;

  void _set(bool v) {
    if (!widget.enabled || _down == v) return;
    setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    if (AppMotion.reduce(context) || !widget.enabled) return widget.child;
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _down ? widget.downScale : 1,
        duration: AppMotion.fast,
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// تأثير ضغط خفيف (scale down) للعناصر القابلة للنقر المُبنية بـ
/// `GestureDetector` (لا تستعملها حول `InkWell` — للأزرار تأثيرها الخاص).
class PressScale extends StatefulWidget {
  const PressScale({
    super.key,
    required this.child,
    this.onTap,
    this.downScale = 0.97,
    this.enabled = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final double downScale;
  final bool enabled;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  void _set(bool v) {
    if (!widget.enabled || widget.onTap == null || _down == v) return;
    setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.enabled && widget.onTap != null;
    if (AppMotion.reduce(context) || !enabled) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? widget.onTap : null,
        child: widget.child,
      );
    }
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _set(true),
      onTapUp: (_) => _set(false),
      onTapCancel: () => _set(false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? widget.downScale : 1,
        duration: AppMotion.fast,
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}
