import 'package:flutter/material.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';

/// Wide auth layout splits at tablet width. Phones stay a single column.
const authSplitWidth = 760.0;

class AuthScaffold extends StatelessWidget {
  const AuthScaffold({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return RepaintBoundary(
      key: const Key('auth-capture'),
      child: Scaffold(
        backgroundColor: scheme.surface,
        body: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= authSplitWidth;
            if (!wide) {
              return SafeArea(child: _NarrowColumn(child: child));
            }
            return Row(
              children: [
                const Expanded(flex: 5, child: AuthHeroPanel()),
                Expanded(
                  flex: 6,
                  child: ColoredBox(
                    color: scheme.surface,
                    child: SafeArea(
                      child: Center(
                        child: SingleChildScrollView(
                          padding: EdgeInsets.symmetric(
                            horizontal: constraints.maxWidth >= 1100
                                ? AppSpacing.x6
                                : AppSpacing.x3,
                            vertical: AppSpacing.x4,
                          ),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 440),
                            child: FadeSlideIn(child: _AuthCard(child: child)),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _NarrowColumn extends StatelessWidget {
  const _NarrowColumn({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.x3,
        vertical: AppSpacing.x4,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AuthBrandHeader(),
          const SizedBox(height: AppSpacing.x3),
          FadeSlideIn(child: _AuthCard(child: child)),
        ],
      ),
    );
  }
}

class _AuthCard extends StatelessWidget {
  const _AuthCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: scheme.outlineVariant),
        boxShadow: [
          BoxShadow(
            color: AppColors.forestInk.withValues(alpha: 0.06),
            blurRadius: 32,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.x3),
        child: child,
      ),
    );
  }
}

class AuthBrandHeader extends StatelessWidget {
  const AuthBrandHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      key: const Key('auth-brand-header'),
      children: [
        const FarmMark(onDark: false),
        const SizedBox(width: AppSpacing.x2),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(AppConstants.appName, style: theme.textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                'Field operations, in one place',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class AuthHeroPanel extends StatelessWidget {
  const AuthHeroPanel({super.key});

  static const _benefits = [
    'Tasks, crews, and proof in one workspace',
    'Keeps working when the signal drops',
    'Owners and the field see the same day',
  ];

  @override
  Widget build(BuildContext context) {
    return const Stack(
      key: Key('auth-hero'),
      fit: StackFit.expand,
      children: [
        CustomPaint(painter: _FarmHeroPainter()),
        _HeroCopy(benefits: _benefits),
      ],
    );
  }
}

class _HeroCopy extends StatelessWidget {
  const _HeroCopy({required this.benefits});

  final List<String> benefits;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final gutter = constraints.maxWidth < 480
            ? AppSpacing.x4
            : AppSpacing.x6;
        final titleSize = constraints.maxWidth < 480 ? 32.0 : 44.0;
        return SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(gutter),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _HeroWordmark(),
                const SizedBox(height: AppSpacing.x6),
                Semantics(
                  header: true,
                  child: Text(
                    'The calm command center for a working farm.',
                    style: theme.textTheme.displaySmall?.copyWith(
                      color: AppColors.cream,
                      fontSize: titleSize,
                      height: 1.12,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.x2),
                Text(
                  'Assign the day, collect proof from the field, and keep every crew aligned.',
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: const Color(0xFFE3EFE8),
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: AppSpacing.x4),
                for (final benefit in benefits) ...[
                  _Benefit(text: benefit),
                  const SizedBox(height: AppSpacing.x2),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _HeroWordmark extends StatelessWidget {
  const _HeroWordmark();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        const FarmMark(onDark: true),
        const SizedBox(width: AppSpacing.x2),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'FARM OPERATIONS',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: const Color(0xFFE6C48A),
                  letterSpacing: 1.4,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                AppConstants.appName,
                style: theme.textTheme.titleLarge?.copyWith(
                  color: AppColors.cream,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Benefit extends StatelessWidget {
  const _Benefit({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 16,
          height: 2,
          margin: const EdgeInsets.only(top: 10),
          color: const Color(0xFFE6C48A),
        ),
        const SizedBox(width: AppSpacing.x2),
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodyLarge
                ?.copyWith(color: AppColors.cream, height: 1.4),
          ),
        ),
      ],
    );
  }
}

class FarmMark extends StatelessWidget {
  const FarmMark({super.key, required this.onDark, this.size = 48});

  final bool onDark;
  final double size;

  @override
  Widget build(BuildContext context) {
    final background = onDark ? const Color(0xFFF4E4CF) : AppColors.forest;
    final foreground = onDark ? AppColors.forest : const Color(0xFFF4E4CF);
    return ExcludeSemantics(
      child: SizedBox(
        width: size,
        height: size,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(12),
          ),
          child: CustomPaint(painter: _LeafMarkPainter(foreground)),
        ),
      ),
    );
  }
}

class _LeafMarkPainter extends CustomPainter {
  const _LeafMarkPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.shortestSide * 0.07
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final w = size.width;
    final h = size.height;

    final stem = Path()
      ..moveTo(w * 0.50, h * 0.78)
      ..quadraticBezierTo(w * 0.46, h * 0.52, w * 0.58, h * 0.22);
    canvas.drawPath(stem, stroke);

    final left = Path()
      ..moveTo(w * 0.48, h * 0.60)
      ..quadraticBezierTo(w * 0.16, h * 0.52, w * 0.28, h * 0.32)
      ..quadraticBezierTo(w * 0.40, h * 0.46, w * 0.50, h * 0.52)
      ..close();
    canvas.drawPath(left, fill);

    final right = Path()
      ..moveTo(w * 0.54, h * 0.42)
      ..quadraticBezierTo(w * 0.84, h * 0.30, w * 0.72, h * 0.20)
      ..quadraticBezierTo(w * 0.64, h * 0.34, w * 0.54, h * 0.38)
      ..close();
    canvas.drawPath(right, fill);
  }

  @override
  bool shouldRepaint(covariant _LeafMarkPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}

class _FarmHeroPainter extends CustomPainter {
  const _FarmHeroPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF0C2419),
            Color(0xFF143528),
            Color(0xFF1B4332),
            Color(0xFF1A4A36),
          ],
          stops: [0, 0.38, 0.72, 1],
        ).createShader(rect),
    );

    canvas.drawRect(
      rect,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0.85, -0.75),
          radius: 0.95,
          colors: [Color(0x55C47B2B), Color(0x00C47B2B)],
        ).createShader(rect),
    );

    canvas.drawRect(
      rect,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.9, 1),
          radius: 1.05,
          colors: [Color(0x553D8B62), Color(0x003D8B62)],
        ).createShader(rect),
    );

    final contour = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25
      ..color = const Color(0x38F4E4CF);
    for (var i = 0; i < 5; i++) {
      final y = size.height * (0.58 + i * 0.07);
      final path = Path()
        ..moveTo(-24, y)
        ..cubicTo(
          size.width * 0.28,
          y - 36 - (i * 8),
          size.width * 0.62,
          y + 28 + (i * 6),
          size.width + 24,
          y - 8,
        );
      canvas.drawPath(path, contour);
    }

    final rows = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0x24E7F2EB);
    final vanish = Offset(size.width * 0.78, size.height * 0.62);
    for (var i = 0; i < 8; i++) {
      final y = size.height * (0.78 + i * 0.035);
      canvas.drawLine(Offset(size.width * 0.04, y), vanish, rows);
    }

    final sunCenter = Offset(size.width * 0.8, size.height * 0.18);
    canvas.drawCircle(sunCenter, 34, Paint()..color = const Color(0x24E6C48A));
    canvas.drawArc(
      Rect.fromCircle(center: sunCenter, radius: 46),
      -0.2,
      2.4,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = const Color(0xB3E6C48A),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class FadeSlideIn extends StatelessWidget {
  const FadeSlideIn({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (reduce) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) {
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, (1 - t) * 12),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}

class OrDivider extends StatelessWidget {
  const OrDivider({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(child: Divider(color: theme.colorScheme.outlineVariant)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x2),
          child: Text(
            'or',
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        Expanded(child: Divider(color: theme.colorScheme.outlineVariant)),
      ],
    );
  }
}

Duration authMotion(BuildContext context, Duration duration) {
  if (MediaQuery.disableAnimationsOf(context)) return Duration.zero;
  return duration;
}
