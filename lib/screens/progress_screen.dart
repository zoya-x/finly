import 'dart:math';
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:finly/models/category_model.dart';
import 'package:finly/screens/spending_analytics_screen.dart';
import 'package:finly/screens/over_all_analytic.dart';
 
// ─── Palette (matches HomeScreen exactly) ────────────────────────────────────
const _bg        = Color(0xFFF7F4FF);
const _surface   = Color(0xFFFFFFFF);
const _raspberry = Color(0xFFF2619C);
const _lilac     = Color(0xFFE7BEF8);
const _blueberry = Color(0xFF93ABD9);
const _lemon     = Color(0xFFEDE986);
const _mint      = Color(0xFF56CFB2);
const _textPri   = Color(0xFF2D2235);
const _textSec   = Color(0xFF9A8FAA);
const _border    = Color(0xFFEDE8F5);
const _orange    = Color(0xFFFFB347);
 
class ProgressScreen extends StatelessWidget {
  const ProgressScreen({super.key});
 
  // ── Helpers ────────────────────────────────────────────────────────────────
 
  /// What day of the month are we? (1-based). Used for burn-rate prediction.
  int get _dayOfMonth => DateTime.now().day;
  int get _daysInMonth {
    final now = DateTime.now();
    return DateTime(now.year, now.month + 1, 0).day;
  }
 
  String _fmt(double v) =>
      v >= 1000 ? "₹${(v / 1000).toStringAsFixed(1)}k" : "₹${v.toStringAsFixed(0)}";
 
  /// Traffic-light colour based on budget utilisation.
  Color _statusColor(double percent) {
    if (percent >= 1.0) return _raspberry;
    if (percent >= 0.75) return _orange;
    return _mint;
  }
 
  /// Projected spend at month-end based on pace so far.
  double _projected(double spent) {
    final day = _dayOfMonth;
    if (day == 0) return spent;
    return (spent / day) * _daysInMonth;
  }
 
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: ValueListenableBuilder(
          valueListenable: Hive.box<CategoryModel>('categories').listenable(),
          builder: (_, Box<CategoryModel> box, __) {
            final cats = box.values.toList();
 
            final totalBudget  = cats.fold(0.0, (s, c) => s + c.budget);
            final totalSpent   = cats.fold(0.0, (s, c) => s + c.totalSpent);
            final remaining    = totalBudget - totalSpent;
            final overallPct   = totalBudget > 0
                ? (totalSpent / totalBudget).clamp(0.0, 1.0)
                : 0.0;
            final projected    = _projected(totalSpent);
            final onTrack      = projected <= totalBudget;
 
            // Sort: most over-budget first (danger on top)
            final sorted = [...cats]..sort((a, b) {
                final pa = a.budget > 0 ? a.totalSpent / a.budget : 0.0;
                final pb = b.budget > 0 ? b.totalSpent / b.budget : 0.0;
                return pb.compareTo(pa);
              });
 
            // "Needs attention" = any category over 75 %
            final danger = sorted
                .where((c) =>
                    c.budget > 0 && c.totalSpent / c.budget >= 0.75)
                .toList();
 
            // "Doing well" = under 50 %
            final healthy = sorted
                .where((c) =>
                    c.budget > 0 && c.totalSpent / c.budget < 0.50)
                .toList();
 
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 20),
 
                  // ── HEADER ──────────────────────────────────────────────
                  _Header(
                    totalSpent: totalSpent,
                    totalBudget: totalBudget,
                    remaining: remaining,
                    overallPct: overallPct,
                    fmt: _fmt,
                    statusColor: _statusColor(overallPct),
                  ),
 
                  const SizedBox(height: 14),
 
                  // ── BURN RATE CARD ───────────────────────────────────────
                  _BurnRateCard(
                    projected: projected,
                    totalBudget: totalBudget,
                    onTrack: onTrack,
                    dayOfMonth: _dayOfMonth,
                    daysInMonth: _daysInMonth,
                    fmt: _fmt,
                  ),
 
                  const SizedBox(height: 14),
 
                  // ── ANALYTICS BANNER ─────────────────────────────────────
                  _AnalyticsBanner(context: context),
 
                  const SizedBox(height: 22),
 
                  // ── DANGER ZONE ──────────────────────────────────────────
                  if (danger.isNotEmpty) ...[
                    _SectionHeader(
                      icon: Icons.warning_amber_rounded,
                      iconColor: _raspberry,
                      title: "Needs Attention",
                      subtitle: "${danger.length} categor${danger.length == 1 ? 'y' : 'ies'} over 75%",
                    ),
                    const SizedBox(height: 10),
                    ...danger.map((cat) => _CategoryRow(
                          cat: cat,
                          statusColor: _statusColor(
                              cat.budget > 0 ? cat.totalSpent / cat.budget : 0),
                          fmt: _fmt,
                          projected: _projected(cat.totalSpent),
                        )),
                    const SizedBox(height: 18),
                  ],
 
                  // ── ALL CATEGORIES ───────────────────────────────────────
                  _SectionHeader(
                    icon: Icons.pie_chart_outline_rounded,
                    iconColor: _blueberry,
                    title: "All Categories",
                    subtitle: "Budget vs spent this month",
                  ),
                  const SizedBox(height: 10),
                  if (cats.isEmpty)
                    _EmptyCategories()
                  else
                    ...sorted.map((cat) => _CategoryRow(
                          cat: cat,
                          statusColor: _statusColor(
                              cat.budget > 0 ? cat.totalSpent / cat.budget : 0),
                          fmt: _fmt,
                          projected: _projected(cat.totalSpent),
                        )),
 
                  const SizedBox(height: 18),
 
                  // ── HEALTHY SHOUTOUT ─────────────────────────────────────
                  if (healthy.isNotEmpty)
                    _HealthyShoutout(cats: healthy),
 
                  const SizedBox(height: 100),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
 
// =============================================================================
// HEADER — gradient, overall budget ring + key numbers
// =============================================================================
class _Header extends StatelessWidget {
  final double totalSpent, totalBudget, remaining, overallPct;
  final Color statusColor;
  final String Function(double) fmt;
 
  const _Header({
    required this.totalSpent,
    required this.totalBudget,
    required this.remaining,
    required this.overallPct,
    required this.statusColor,
    required this.fmt,
  });
 
  @override
  Widget build(BuildContext context) {
    final pctInt = (overallPct * 100).round();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFF2619C), Color(0xFF93ABD9)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: _raspberry.withOpacity(0.28),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          // Ring chart
          SizedBox(
            width: 80, height: 80,
            child: CustomPaint(
              painter: _RingPainter(
                progress: overallPct,
                color: Colors.white,
                trackColor: Colors.white.withOpacity(0.25),
              ),
              child: Center(
                child: Text("$pctInt%",
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 16)),
              ),
            ),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text("Your Progress",
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.3)),
                const SizedBox(height: 8),
                _InfoRow(
                  label: "Spent",
                  value: fmt(totalSpent),
                  valueColor: Colors.white,
                ),
                const SizedBox(height: 4),
                _InfoRow(
                  label: "Budget",
                  value: fmt(totalBudget),
                  valueColor: Colors.white70,
                ),
                const SizedBox(height: 4),
                _InfoRow(
                  label: "Remaining",
                  value: fmt(remaining < 0 ? 0 : remaining),
                  valueColor: remaining < 0
                      ? const Color(0xFFFFCDD2)
                      : const Color(0xFFB9F6CA),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
 
class _InfoRow extends StatelessWidget {
  final String label, value;
  final Color valueColor;
  const _InfoRow({required this.label, required this.value, required this.valueColor});
 
  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label,
            style: TextStyle(
                color: Colors.white.withOpacity(0.75),
                fontSize: 12,
                fontWeight: FontWeight.w500)),
        Text(value,
            style: TextStyle(
                color: valueColor,
                fontSize: 13,
                fontWeight: FontWeight.w700)),
      ],
    );
  }
}
 
// ── Donut ring painter ────────────────────────────────────────────────────────
class _RingPainter extends CustomPainter {
  final double progress;
  final Color color, trackColor;
  _RingPainter({required this.progress, required this.color, required this.trackColor});
 
  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 8.0;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (min(size.width, size.height) - stroke) / 2;
 
    final track = Paint()
      ..color = trackColor
      ..strokeWidth = stroke
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
 
    final fill = Paint()
      ..color = color
      ..strokeWidth = stroke
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
 
    canvas.drawCircle(center, radius, track);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -pi / 2,
      2 * pi * progress.clamp(0.0, 1.0),
      false,
      fill,
    );
  }
 
  @override
  bool shouldRepaint(_RingPainter old) => old.progress != progress;
}
 
// =============================================================================
// BURN RATE CARD — "You're on track / overspending"
// =============================================================================
class _BurnRateCard extends StatelessWidget {
  final double projected, totalBudget;
  final bool onTrack;
  final int dayOfMonth, daysInMonth;
  final String Function(double) fmt;
 
  const _BurnRateCard({
    required this.projected,
    required this.totalBudget,
    required this.onTrack,
    required this.dayOfMonth,
    required this.daysInMonth,
    required this.fmt,
  });
 
  @override
  Widget build(BuildContext context) {
    final diff = (projected - totalBudget).abs();
    final color = onTrack ? _mint : _raspberry;
    final icon  = onTrack ? Icons.trending_down_rounded : Icons.trending_up_rounded;
    final msg   = onTrack
        ? "You'll end the month ${fmt(diff)} under budget 🎉"
        : "At this pace you'll overspend by ${fmt(diff)} ⚠️";
 
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.35), width: 1.3),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.1),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(children: [
        Container(
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color: color.withOpacity(0.13),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: color, size: 22),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text("Burn Rate  ", style: const TextStyle(
                      color: _textPri, fontWeight: FontWeight.w800, fontSize: 14)),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.13),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text("Day $dayOfMonth/$daysInMonth",
                        style: TextStyle(
                            color: color, fontSize: 10, fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(msg, style: const TextStyle(color: _textSec, fontSize: 12)),
              const SizedBox(height: 6),
              Row(children: [
                Text("Projected: ", style: const TextStyle(
                    color: _textSec, fontSize: 12)),
                Text(fmt(projected), style: TextStyle(
                    color: color, fontWeight: FontWeight.w800, fontSize: 13)),
                Text("  /  Budget: ", style: const TextStyle(
                    color: _textSec, fontSize: 12)),
                Text(fmt(totalBudget), style: const TextStyle(
                    color: _textPri, fontWeight: FontWeight.w700, fontSize: 13)),
              ]),
            ],
          ),
        ),
      ]),
    );
  }
}
 
// =============================================================================
// ANALYTICS BANNER (coloured, not plain white)
// =============================================================================
class _AnalyticsBanner extends StatelessWidget {
  final BuildContext context;
  const _AnalyticsBanner({required this.context});
 
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.push(context,
          MaterialPageRoute(builder: (_) => OverallAnalyticsScreen())),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF93ABD9), Color(0xFF6C8FCA)],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ),
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: _blueberry.withOpacity(0.35),
              blurRadius: 16,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Row(children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.auto_graph, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("Spending Analytics",
                    style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 14)),
                SizedBox(height: 2),
                Text("Charts, trends & date-range explorer",
                    style: TextStyle(color: Colors.white70, fontSize: 12)),
              ],
            ),
          ),
          const Icon(Icons.arrow_forward_ios_rounded,
              color: Colors.white70, size: 16),
        ]),
      ),
    );
  }
}
 
// =============================================================================
// SECTION HEADER
// =============================================================================
class _SectionHeader extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title, subtitle;
  const _SectionHeader({
    required this.icon, required this.iconColor,
    required this.title, required this.subtitle,
  });
 
  @override
  Widget build(BuildContext context) {
    return Row(children: [
      Icon(icon, color: iconColor, size: 18),
      const SizedBox(width: 8),
      Text(title, style: const TextStyle(
          color: _textPri, fontSize: 16, fontWeight: FontWeight.w800)),
      const SizedBox(width: 8),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: iconColor.withOpacity(0.12),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(subtitle,
            style: TextStyle(
                color: iconColor, fontSize: 11, fontWeight: FontWeight.w600)),
      ),
    ]);
  }
}
 
// =============================================================================
// CATEGORY ROW — the workhorse widget
// Shows: emoji + name, animated goal bar, spent/budget, projected end-of-month
// =============================================================================
class _CategoryRow extends StatelessWidget {
  final CategoryModel cat;
  final Color statusColor;
  final String Function(double) fmt;
  final double projected;
 
  const _CategoryRow({
    required this.cat,
    required this.statusColor,
    required this.fmt,
    required this.projected,
  });
 
  @override
  Widget build(BuildContext context) {
    final color   = Color(cat.color);
    final spent   = cat.totalSpent;
    final budget  = cat.budget;
    final pct     = budget > 0 ? (spent / budget).clamp(0.0, 1.0) : 0.0;
    final pctInt  = (pct * 100).round();
    final projPct = budget > 0 ? (projected / budget).clamp(0.0, 1.5) : 0.0;
    final isOver  = spent >= budget && budget > 0;
 
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GestureDetector(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => SpendingAnalyticsScreen(categoryName: cat.title)),
        ),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
                color: isOver
                    ? _raspberry.withOpacity(0.35)
                    : color.withOpacity(0.22),
                width: 1.3),
            boxShadow: [
              BoxShadow(
                color: color.withOpacity(0.07),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            children: [
              // Top row: emoji, name, spent, percentage badge
              Row(children: [
                Container(
                  width: 42, height: 42,
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.13),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: color.withOpacity(0.22)),
                  ),
                  child: Center(
                      child: Text(cat.emoji,
                          style: const TextStyle(fontSize: 19))),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(cat.title,
                          style: const TextStyle(
                              color: _textPri,
                              fontWeight: FontWeight.w700,
                              fontSize: 14)),
                      const SizedBox(height: 2),
                      Text(
                        isOver
                            ? "Over budget by ${fmt(spent - budget)}"
                            : "${fmt(budget - spent)} left",
                        style: TextStyle(
                            color: isOver ? _raspberry : _textSec,
                            fontSize: 11.5,
                            fontWeight: isOver
                                ? FontWeight.w700
                                : FontWeight.w500),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(fmt(spent),
                        style: const TextStyle(
                            color: _textPri,
                            fontWeight: FontWeight.w800,
                            fontSize: 15)),
                    const SizedBox(height: 2),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: statusColor.withOpacity(0.13),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text("$pctInt%",
                          style: TextStyle(
                              color: statusColor,
                              fontSize: 11,
                              fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
              ]),
 
              const SizedBox(height: 12),
 
              // Animated budget bar with projected ghost bar
              _GoalBar(
                pct: pct,
                projectedPct: projPct,
                color: statusColor,
              ),
 
              const SizedBox(height: 8),
 
              // Bottom row: budget label + projected end-of-month
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text("Budget: ${fmt(budget)}",
                      style: const TextStyle(
                          color: _textSec,
                          fontSize: 11,
                          fontWeight: FontWeight.w500)),
                  Row(children: [
                    const Icon(Icons.arrow_forward_rounded,
                        color: _textSec, size: 11),
                    const SizedBox(width: 3),
                    Text("Projected: ${fmt(projected)}",
                        style: TextStyle(
                            color: projected > budget && budget > 0
                                ? _raspberry
                                : _textSec,
                            fontSize: 11,
                            fontWeight: FontWeight.w600)),
                  ]),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
 
// ── Goal bar: solid fill + ghost projection ───────────────────────────────────
class _GoalBar extends StatelessWidget {
  final double pct, projectedPct;
  final Color color;
  const _GoalBar(
      {required this.pct, required this.projectedPct, required this.color});
 
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (_, constraints) {
      final w = constraints.maxWidth;
      return SizedBox(
        height: 8,
        child: Stack(children: [
          // Track
          Container(
            width: w,
            height: 8,
            decoration: BoxDecoration(
              color: _border,
              borderRadius: BorderRadius.circular(6),
            ),
          ),
          // Ghost projected bar (behind)
          if (projectedPct > pct)
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: projectedPct.clamp(0.0, 1.0)),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOutCubic,
              builder: (_, v, __) => Container(
                width: w * v,
                height: 8,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.22),
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
            ),
          // Actual spent bar (on top)
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: pct),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOutCubic,
            builder: (_, v, __) => Container(
              width: w * v,
              height: 8,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(6),
                boxShadow: [
                  BoxShadow(
                    color: color.withOpacity(0.4),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
            ),
          ),
        ]),
      );
    });
  }
}
 
// =============================================================================
// HEALTHY SHOUTOUT — positive reinforcement
// =============================================================================
class _HealthyShoutout extends StatelessWidget {
  final List<CategoryModel> cats;
  const _HealthyShoutout({required this.cats});
 
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _mint.withOpacity(0.09),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _mint.withOpacity(0.35), width: 1.3),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: _mint.withOpacity(0.18),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.thumb_up_alt_rounded,
                color: _mint, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text("Doing great! 🎉",
                    style: TextStyle(
                        color: Color(0xFF2A8C78),
                        fontWeight: FontWeight.w800,
                        fontSize: 14)),
                const SizedBox(height: 4),
                Text(
                  cats.map((c) => c.title).join(", ") +
                      (cats.length == 1
                          ? " is well under budget."
                          : " are all well under budget."),
                  style:
                      const TextStyle(color: _textSec, fontSize: 12.5),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  children: cats
                      .map((c) => Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 9, vertical: 4),
                            decoration: BoxDecoration(
                              color: Color(c.color).withOpacity(0.13),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                  color:
                                      Color(c.color).withOpacity(0.35)),
                            ),
                            child: Text("${c.emoji} ${c.title}",
                                style: TextStyle(
                                    color: Color(c.color),
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700)),
                          ))
                      .toList(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
 
// =============================================================================
// EMPTY STATE
// =============================================================================
class _EmptyCategories extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Center(
        child: Column(children: [
          Container(
            width: 72, height: 72,
            decoration: BoxDecoration(
              color: _lilac.withOpacity(0.3),
              shape: BoxShape.circle,
            ),
            child: const Center(
                child: Text("📊", style: TextStyle(fontSize: 32))),
          ),
          const SizedBox(height: 16),
          const Text("No categories yet",
              style: TextStyle(
                  color: _textPri,
                  fontSize: 16,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          const Text("Add categories from the Home tab",
              style: TextStyle(color: _textSec, fontSize: 13)),
        ]),
      ),
    );
  }
}
 