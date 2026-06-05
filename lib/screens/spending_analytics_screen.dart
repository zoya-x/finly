import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:finly/models/transaction_model.dart';
import 'package:finly/models/category_model.dart';
 
// ─── App-wide Palette (matches HomeScreen / ProgressScreen exactly) ───────────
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
 
class SpendingAnalyticsScreen extends StatefulWidget {
  final String categoryName;
 
  const SpendingAnalyticsScreen({
    super.key,
    required this.categoryName,
  });
 
  @override
  State<SpendingAnalyticsScreen> createState() =>
      _SpendingAnalyticsScreenState();
}
 
class _SpendingAnalyticsScreenState
    extends State<SpendingAnalyticsScreen> {
  // ── Week navigation ──────────────────────────────────────────────────────────
  int _weekOffset = 0; // 0 = this week, -1 = last week …
  late PageController _pageController;
 
  // ── Date range filter ────────────────────────────────────────────────────────
  DateTimeRange? _customRange;
 
  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: 50);
  }
 
  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }
 
  // ── Helpers ──────────────────────────────────────────────────────────────────
 
  /// Return the category's accent colour from Hive (falls back to blueberry).
  Color get _categoryColor {
    try {
      final box = Hive.box<CategoryModel>('categories');
      final cat = box.values.firstWhere(
        (c) => c.title == widget.categoryName,
        orElse: () => throw StateError('not found'),
      );
      return Color(cat.color);
    } catch (_) {
      return _blueberry;
    }
  }
 
  /// All transactions for this category, sorted newest-first.
  List<TransactionModel> get _allTx {
    final box = Hive.box<TransactionModel>('transactions');
    return box.values
        .where((tx) => tx.category == widget.categoryName)
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));
  }
 
  /// Monday of the week that is [weekOffset] weeks from now.
  DateTime _weekStart(int weekOffset) {
    final now    = DateTime.now();
    final today  = DateTime(now.year, now.month, now.day);
    final monday = today.subtract(
        Duration(days: today.weekday - 1)); // ISO Monday
    return monday.add(Duration(days: weekOffset * 7));
  }
 
  /// Build a 7-element list (Mon–Sun) of total spend per day
  /// for the week that starts on [weekStart].
  List<double> _weekData(DateTime weekStart) {
    final result = List<double>.filled(7, 0);
    final txs    = _allTx;
    for (final tx in txs) {
      final d   = DateTime(tx.date.year, tx.date.month, tx.date.day);
      final diff = d.difference(weekStart).inDays;
      if (diff >= 0 && diff < 7) {
        result[diff] += tx.amount;
      }
    }
    return result;
  }
 
  /// Day labels for a given week start.
  List<String> _weekLabels(DateTime weekStart, bool isCurrentWeek) {
    const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final today = DateTime.now();
    return List.generate(7, (i) {
      final d = weekStart.add(Duration(days: i));
      if (isCurrentWeek &&
          d.day == today.day &&
          d.month == today.month &&
          d.year == today.year) {
        return 'Today';
      }
      return names[i];
    });
  }
 
  /// Data for a custom DateTimeRange (one value per day, capped at 14).
  List<double> _customData() {
    final txs  = _allTx;
    final days = _customRange!.end
            .difference(_customRange!.start)
            .inDays +
        1;
    final count = days.clamp(1, 14);
    final result = List<double>.filled(count, 0);
    for (final tx in txs) {
      final d    = DateTime(tx.date.year, tx.date.month, tx.date.day);
      final diff = d.difference(_customRange!.start).inDays;
      if (diff >= 0 && diff < count) {
        result[diff] += tx.amount;
      }
    }
    return result;
  }
 
  List<String> _customLabels() {
    final days = _customRange!.end
            .difference(_customRange!.start)
            .inDays +
        1;
    return List.generate(days.clamp(1, 14), (i) {
      final d = _customRange!.start.add(Duration(days: i));
      return '${d.day}/${d.month}';
    });
  }
 
  // Active data / labels based on current mode
  List<double> get _activeData {
    if (_customRange != null) return _customData();
    return _weekData(_weekStart(_weekOffset));
  }
 
  List<String> get _activeLabels {
    if (_customRange != null) return _customLabels();
    return _weekLabels(_weekStart(_weekOffset), _weekOffset == 0);
  }
 
  String get _periodLabel {
    if (_customRange != null) {
      return '${_fmtDate(_customRange!.start)} – ${_fmtDate(_customRange!.end)}';
    }
    if (_weekOffset == 0) return 'This Week';
    if (_weekOffset == -1) return 'Last Week';
    return '${_weekOffset.abs()} Weeks Ago';
  }
 
  String _fmtDate(DateTime d) {
    const m = ['Jan','Feb','Mar','Apr','May','Jun',
                'Jul','Aug','Sep','Oct','Nov','Dec'];
    return '${d.day} ${m[d.month - 1]}';
  }
 
  String _fmtFull(DateTime d) {
    const m = ['Jan','Feb','Mar','Apr','May','Jun',
                'Jul','Aug','Sep','Oct','Nov','Dec'];
    return '${d.day} ${m[d.month - 1]} ${d.year}';
  }
 
  Future<void> _pickCustomRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2023),
      lastDate: DateTime.now(),
      initialDateRange: _customRange ??
          DateTimeRange(
            start: DateTime.now().subtract(const Duration(days: 6)),
            end: DateTime.now(),
          ),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: ColorScheme.light(
            primary: _categoryColor,
            onPrimary: Colors.white,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null) setState(() => _customRange = picked);
  }
 
  void _clearCustomRange() => setState(() => _customRange = null);
 
  // ── Budget status helper ──────────────────────────────────────────────────────
  String _budgetStatus(double totalSpent) {
    try {
      final cat = Hive.box<CategoryModel>('categories')
          .values
          .firstWhere((c) => c.title == widget.categoryName);
      final pct = cat.budget > 0 ? totalSpent / cat.budget : 0.0;
      if (pct >= 1.0) return 'Over budget — watch your spending! ⚠️';
      if (pct >= 0.75) return 'Approaching limit — ${(pct * 100).toStringAsFixed(0)}% used';
      return 'Doing great! ${(pct * 100).toStringAsFixed(0)}% of budget used 🎉';
    } catch (_) {
      return 'No budget set for this category.';
    }
  }
 
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable:
          Hive.box<TransactionModel>('transactions').listenable(),
      builder: (_, txBox, __) {
        return ValueListenableBuilder(
          valueListenable:
              Hive.box<CategoryModel>('categories').listenable(),
          builder: (_, catBox, __) {
            final accent  = _categoryColor;
            final data    = _activeData;
            final labels  = _activeLabels;
 
            // Guard: all-zero data
            final hasData = data.any((v) => v > 0);
 
            final double total   = data.fold(0, (a, b) => a + b);
            final double average = total / (data.isEmpty ? 1 : data.length);
            final double highest = hasData
                ? data.reduce((a, b) => a > b ? a : b)
                : 0;
            final double lowest  = hasData
                ? data.where((v) => v > 0).fold(
                    double.infinity, (a, b) => a < b ? a : b)
                : 0;
            final int peakIndex  =
                hasData ? data.indexOf(highest) : 0;
            final String peakDay =
                labels.isNotEmpty ? labels[peakIndex] : '—';
 
            // All-time totals for this category
            final allTx        = _allTx;
            final allTimeTotal = allTx.fold(0.0, (s, t) => s + t.amount);
 
            // Traffic-light colour for the progress bar
            Color progressColor(double pct) {
              if (pct >= 1.0) return _raspberry;
              if (pct >= 0.75) return _orange;
              return _mint;
            }
 
            double budgetPct = 0;
            double budget    = 0;
            try {
              final cat = catBox.values.firstWhere(
                  (c) => c.title == widget.categoryName);
              budget    = cat.budget;
              budgetPct = budget > 0
                  ? (allTimeTotal / budget).clamp(0.0, 1.0)
                  : 0;
            } catch (_) {}
 
            return Scaffold(
              backgroundColor: _bg,
              body: CustomScrollView(
                slivers: [
 
                  // ── GRADIENT HEADER ─────────────────────────────────────
                  SliverToBoxAdapter(
                    child: Container(
                      padding: EdgeInsets.only(
                        top: MediaQuery.of(context).padding.top + 16,
                        left: 20,
                        right: 20,
                        bottom: 28,
                      ),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [accent, accent.withOpacity(0.7)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: const BorderRadius.only(
                          bottomLeft: Radius.circular(32),
                          bottomRight: Radius.circular(32),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: accent.withOpacity(0.32),
                            blurRadius: 24,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Back button
                          GestureDetector(
                            onTap: () => Navigator.pop(context),
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(Icons.arrow_back_ios_new,
                                  color: Colors.white, size: 16),
                            ),
                          ),
                          const SizedBox(height: 16),
 
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    widget.categoryName,
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                      letterSpacing: 0.3,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '₹${allTimeTotal >= 1000 ? (allTimeTotal / 1000).toStringAsFixed(1) + 'k' : allTimeTotal.toStringAsFixed(0)}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 38,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: -1,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'total spent • ${allTx.length} transactions',
                                    style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 12),
                                  ),
                                ],
                              ),
                              const Spacer(),
                              // Budget ring
                              if (budget > 0)
                                SizedBox(
                                  width: 64,
                                  height: 64,
                                  child: CustomPaint(
                                    painter: _RingPainter(
                                      progress: budgetPct,
                                      color: Colors.white,
                                      trackColor:
                                          Colors.white.withOpacity(0.25),
                                    ),
                                    child: Center(
                                      child: Text(
                                        '${(budgetPct * 100).round()}%',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
 
                          // Budget bar
                          if (budget > 0) ...[
                            const SizedBox(height: 18),
                            Row(
                              mainAxisAlignment:
                                  MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  '₹${allTimeTotal.toStringAsFixed(0)} of ₹${budget.toStringAsFixed(0)}',
                                  style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 12),
                                ),
                                Text(
                                  budget - allTimeTotal >= 0
                                      ? '₹${(budget - allTimeTotal).toStringAsFixed(0)} left'
                                      : '₹${(allTimeTotal - budget).toStringAsFixed(0)} over',
                                  style: TextStyle(
                                    color: allTimeTotal > budget
                                        ? const Color(0xFFFFCDD2)
                                        : const Color(0xFFB9F6CA),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: budgetPct,
                                minHeight: 7,
                                backgroundColor:
                                    Colors.white.withOpacity(0.25),
                                valueColor: AlwaysStoppedAnimation(
                                    progressColor(budgetPct)),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
 
                  // ── BODY ───────────────────────────────────────────────────
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
 
                          // ── STAT CHIPS ─────────────────────────────────────
                          Row(
                            children: [
                              _StatChip(
                                  label: 'Highest',
                                  value:
                                      '₹${highest.toStringAsFixed(0)}',
                                  color: _raspberry),
                              const SizedBox(width: 10),
                              _StatChip(
                                  label: 'Daily Avg',
                                  value:
                                      '₹${average.toStringAsFixed(0)}',
                                  color: _blueberry),
                              const SizedBox(width: 10),
                              _StatChip(
                                  label: 'Lowest',
                                  value: lowest == double.infinity
                                      ? '₹0'
                                      : '₹${lowest.toStringAsFixed(0)}',
                                  color: _mint),
                            ],
                          ),
 
                          const SizedBox(height: 20),
 
                          // ── CHART CARD ─────────────────────────────────────
                          Container(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              color: _surface,
                              borderRadius:
                                  BorderRadius.circular(22),
                              border: Border.all(
                                  color: _border, width: 1.2),
                              boxShadow: [
                                BoxShadow(
                                  color: accent.withOpacity(0.07),
                                  blurRadius: 16,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment:
                                  CrossAxisAlignment.start,
                              children: [
 
                                // Title + clear filter
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text('Spending Chart',
                                        style: TextStyle(
                                            fontSize: 16,
                                            fontWeight:
                                                FontWeight.w800,
                                            color: _textPri)),
                                    if (_customRange != null)
                                      GestureDetector(
                                        onTap: _clearCustomRange,
                                        child: Container(
                                          padding:
                                              const EdgeInsets
                                                  .symmetric(
                                                  horizontal: 10,
                                                  vertical: 4),
                                          decoration: BoxDecoration(
                                            color: accent
                                                .withOpacity(0.1),
                                            borderRadius:
                                                BorderRadius.circular(
                                                    20),
                                            border: Border.all(
                                                color: accent
                                                    .withOpacity(0.3)),
                                          ),
                                          child: Row(children: [
                                            Icon(Icons.close,
                                                size: 12,
                                                color: accent),
                                            const SizedBox(width: 4),
                                            Text('Clear',
                                                style: TextStyle(
                                                    fontSize: 11,
                                                    color: accent,
                                                    fontWeight:
                                                        FontWeight
                                                            .w600)),
                                          ]),
                                        ),
                                      ),
                                  ],
                                ),
 
                                const SizedBox(height: 12),
 
                                // Date range picker pill
                                GestureDetector(
                                  onTap: _pickCustomRange,
                                  child: Container(
                                    padding:
                                        const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 10),
                                    decoration: BoxDecoration(
                                      color: _customRange != null
                                          ? accent.withOpacity(0.08)
                                          : _bg,
                                      borderRadius:
                                          BorderRadius.circular(12),
                                      border: Border.all(
                                        color: _customRange != null
                                            ? accent.withOpacity(0.4)
                                            : _border,
                                      ),
                                    ),
                                    child: Row(children: [
                                      Icon(Icons.date_range,
                                          size: 15,
                                          color: _customRange != null
                                              ? accent
                                              : _textSec),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          _customRange != null
                                              ? '${_fmtDate(_customRange!.start)}  →  ${_fmtDate(_customRange!.end)}'
                                              : 'Select custom date range',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight:
                                                FontWeight.w600,
                                            color: _customRange !=
                                                    null
                                                ? accent
                                                : _textSec,
                                          ),
                                        ),
                                      ),
                                      _customRange != null
                                          ? GestureDetector(
                                              onTap:
                                                  _clearCustomRange,
                                              child: Icon(
                                                  Icons.close,
                                                  size: 13,
                                                  color: accent),
                                            )
                                          : Icon(
                                              Icons.chevron_right,
                                              size: 15,
                                              color: _textSec),
                                    ]),
                                  ),
                                ),
 
                                const SizedBox(height: 12),
 
                                // Week arrows (hidden in custom mode)
                                if (_customRange == null)
                                  Row(children: [
                                    _NavButton(
                                      icon: Icons.chevron_left,
                                      enabled: _weekOffset > -3,
                                      color: accent,
                                      onTap: () {
                                        if (_weekOffset > -3) {
                                          setState(() =>
                                              _weekOffset--);
                                          _pageController.previousPage(
                                            duration: const Duration(
                                                milliseconds: 300),
                                            curve: Curves.easeInOut,
                                          );
                                        }
                                      },
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Center(
                                        child: Text(
                                          _periodLabel,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight:
                                                FontWeight.w600,
                                            color: _textSec,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    _NavButton(
                                      icon: Icons.chevron_right,
                                      enabled: _weekOffset < 0,
                                      color: accent,
                                      onTap: () {
                                        if (_weekOffset < 0) {
                                          setState(() =>
                                              _weekOffset++);
                                          _pageController.nextPage(
                                            duration: const Duration(
                                                milliseconds: 300),
                                            curve: Curves.easeInOut,
                                          );
                                        }
                                      },
                                    ),
                                  ])
                                else
                                  Text(
                                    _periodLabel,
                                    style: TextStyle(
                                        fontSize: 13,
                                        color: _textSec,
                                        fontWeight:
                                            FontWeight.w500),
                                  ),
 
                                const SizedBox(height: 16),
 
                                // Bar chart — swipeable in week mode
                                if (_customRange == null)
                                  SizedBox(
                                    height: 200,
                                    child: PageView.builder(
                                      controller: _pageController,
                                      onPageChanged: (page) {
                                        final offset = page - 50;
                                        if (offset >= -3 &&
                                            offset <= 0) {
                                          setState(() =>
                                              _weekOffset = offset);
                                        }
                                      },
                                      itemBuilder: (_, page) {
                                        final offset = (page - 50)
                                            .clamp(-3, 0);
                                        final ws =
                                            _weekStart(offset);
                                        return _BarChart(
                                          data: _weekData(ws),
                                          labels: _weekLabels(
                                              ws, offset == 0),
                                          color: accent,
                                        );
                                      },
                                    ),
                                  )
                                else
                                  SizedBox(
                                    height: 200,
                                    child: _BarChart(
                                      data: data,
                                      labels: labels,
                                      color: accent,
                                    ),
                                  ),
 
                                // Swipe hint
                                if (_customRange == null)
                                  Padding(
                                    padding: const EdgeInsets.only(
                                        top: 8),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(Icons.swipe,
                                            size: 13,
                                            color: _textSec),
                                        const SizedBox(width: 4),
                                        Text(
                                          'Swipe to see previous weeks',
                                          style: TextStyle(
                                              fontSize: 11,
                                              color: _textSec),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
 
                          const SizedBox(height: 20),
 
                          // ── RECENT TRANSACTIONS LIST ───────────────────────
                          _SectionHeader(
                            icon: Icons.receipt_long_rounded,
                            iconColor: accent,
                            title: 'Recent Transactions',
                            subtitle: '${allTx.length} total',
                          ),
 
                          const SizedBox(height: 12),
 
                          if (allTx.isEmpty)
                            _EmptyTx(color: accent)
                          else
                            ...allTx.take(10).map((tx) =>
                                _TxTile(
                                    tx: tx,
                                    color: accent,
                                    fmt: _fmtFull)),
 
                          if (allTx.length > 10)
                            Padding(
                              padding:
                                  const EdgeInsets.only(top: 8),
                              child: Center(
                                child: Text(
                                  '+ ${allTx.length - 10} more transactions',
                                  style: TextStyle(
                                      color: accent,
                                      fontSize: 12,
                                      fontWeight:
                                          FontWeight.w600),
                                ),
                              ),
                            ),
 
                          const SizedBox(height: 20),
 
                          // ── INSIGHTS ───────────────────────────────────────
                          _SectionHeader(
                            icon: Icons.lightbulb_outline_rounded,
                            iconColor: _lemon,
                            title: 'Spending Insights',
                            subtitle: _periodLabel,
                          ),
 
                          const SizedBox(height: 12),
 
                          _InsightTile(
                            icon: Icons.trending_up_rounded,
                            iconColor: _raspberry,
                            title: 'Peak Day',
                            subtitle: hasData
                                ? 'You spend the most on $peakDay (₹${highest.toStringAsFixed(0)})'
                                : 'No data yet for this period',
                          ),
 
                          const SizedBox(height: 10),
 
                          _InsightTile(
                            icon: Icons.pie_chart_outline_rounded,
                            iconColor: _blueberry,
                            title: 'Budget Status',
                            subtitle: _budgetStatus(allTimeTotal),
                          ),
 
                          const SizedBox(height: 10),
 
                          _InsightTile(
                            icon: Icons.receipt_long_rounded,
                            iconColor: _mint,
                            title: 'This Period',
                            subtitle: hasData
                                ? '${data.where((v) => v > 0).length} active days — ₹${total.toStringAsFixed(0)} total'
                                : 'No transactions in this period',
                          ),
 
                          const SizedBox(height: 100),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
 
// =============================================================================
// BAR CHART — stateless, animated
// =============================================================================
class _BarChart extends StatelessWidget {
  final List<double> data;
  final List<String> labels;
  final Color color;
 
  const _BarChart({
    required this.data,
    required this.labels,
    required this.color,
  });
 
  @override
  Widget build(BuildContext context) {
    final maxVal =
        data.isEmpty ? 1.0 : data.reduce((a, b) => a > b ? a : b);
    final hasData = maxVal > 0;
 
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: List.generate(data.length, (i) {
        final val       = data[i];
        final barHeight =
            hasData ? (val / maxVal) * 140.0 : 0.0;
        final isToday   = labels[i] == 'Today';
        final isEmpty   = val == 0;
 
        return Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            // Value label above bar (only if non-zero)
            if (val > 0)
              Text(
                val >= 1000
                    ? '${(val / 1000).toStringAsFixed(1)}k'
                    : val.toStringAsFixed(0),
                style: TextStyle(
                  fontSize: 9,
                  color: color,
                  fontWeight: FontWeight.w700,
                ),
              ),
            const SizedBox(height: 3),
 
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: barHeight),
              duration: Duration(
                  milliseconds: 500 + i * 50),
              curve: Curves.easeOutCubic,
              builder: (_, h, __) => Container(
                width: data.length > 7 ? 18 : 26,
                height: h.clamp(4, 160),
                decoration: BoxDecoration(
                  gradient: isEmpty
                      ? null
                      : LinearGradient(
                          colors: [
                            color.withOpacity(0.55),
                            color,
                          ],
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                        ),
                  color:
                      isEmpty ? _border : null,
                  borderRadius:
                      BorderRadius.circular(6),
                  boxShadow: isEmpty
                      ? null
                      : [
                          BoxShadow(
                            color:
                                color.withOpacity(0.25),
                            blurRadius: 6,
                            offset:
                                const Offset(0, 2),
                          ),
                        ],
                ),
              ),
            ),
 
            const SizedBox(height: 8),
 
            Text(
              labels[i],
              style: TextStyle(
                fontSize: 10,
                fontWeight: isToday
                    ? FontWeight.w800
                    : FontWeight.w500,
                color: isToday ? color : _textSec,
              ),
            ),
          ],
        );
      }),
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
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
  });
 
  @override
  Widget build(BuildContext context) {
    return Row(children: [
      Icon(icon, color: iconColor, size: 18),
      const SizedBox(width: 8),
      Text(title,
          style: const TextStyle(
              color: _textPri,
              fontSize: 16,
              fontWeight: FontWeight.w800)),
      const SizedBox(width: 8),
      Container(
        padding: const EdgeInsets.symmetric(
            horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: iconColor.withOpacity(0.12),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(subtitle,
            style: TextStyle(
                color: iconColor,
                fontSize: 11,
                fontWeight: FontWeight.w600)),
      ),
    ]);
  }
}
 
// =============================================================================
// STAT CHIP
// =============================================================================
class _StatChip extends StatelessWidget {
  final String label, value;
  final Color color;
  const _StatChip(
      {required this.label,
      required this.value,
      required this.color});
 
  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(
            vertical: 12, horizontal: 12),
        decoration: BoxDecoration(
          color: _surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: color.withOpacity(0.3), width: 1.2),
          boxShadow: [
            BoxShadow(
              color: color.withOpacity(0.08),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value,
                style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w800,
                    fontSize: 15)),
            const SizedBox(height: 3),
            Text(label,
                style: const TextStyle(
                    color: _textSec,
                    fontSize: 10,
                    fontWeight: FontWeight.w500)),
          ],
        ),
      ),
    );
  }
}
 
// =============================================================================
// INSIGHT TILE
// =============================================================================
class _InsightTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title, subtitle;
 
  const _InsightTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
  });
 
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border, width: 1.1),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: iconColor.withOpacity(0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: iconColor, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: _textPri)),
                const SizedBox(height: 3),
                Text(subtitle,
                    style: const TextStyle(
                        fontSize: 12, color: _textSec)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
 
// =============================================================================
// TRANSACTION TILE (read-only — delete is in CategoryDetailScreen)
// =============================================================================
class _TxTile extends StatelessWidget {
  final TransactionModel tx;
  final Color color;
  final String Function(DateTime) fmt;
 
  const _TxTile({
    required this.tx,
    required this.color,
    required this.fmt,
  });
 
  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(
          horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border, width: 1.1),
      ),
      child: Row(children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: color.withOpacity(0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Center(
              child: Icon(Icons.receipt_long,
                  size: 16, color: color)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tx.note,
                  style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: _textPri)),
              const SizedBox(height: 2),
              Text(fmt(tx.date),
                  style: const TextStyle(
                      color: _textSec, fontSize: 11)),
            ],
          ),
        ),
        Text(
          '₹${tx.amount.toStringAsFixed(0)}',
          style: TextStyle(
              color: color,
              fontWeight: FontWeight.w800,
              fontSize: 15),
        ),
      ]),
    );
  }
}
 
// =============================================================================
// EMPTY TRANSACTIONS STATE
// =============================================================================
class _EmptyTx extends StatelessWidget {
  final Color color;
  const _EmptyTx({required this.color});
 
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      ),
      child: Center(
        child: Column(children: [
          Text('💸', style: const TextStyle(fontSize: 32)),
          const SizedBox(height: 8),
          const Text('No transactions yet',
              style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: _textPri)),
          const SizedBox(height: 4),
          const Text(
            'Add expenses from the category screen',
            style: TextStyle(color: _textSec, fontSize: 12),
          ),
        ]),
      ),
    );
  }
}
 
// =============================================================================
// NAV BUTTON (week arrows)
// =============================================================================
class _NavButton extends StatelessWidget {
  final IconData icon;
  final bool enabled;
  final Color color;
  final VoidCallback onTap;
 
  const _NavButton({
    required this.icon,
    required this.enabled,
    required this.color,
    required this.onTap,
  });
 
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: enabled
              ? color.withOpacity(0.1)
              : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
              color: enabled
                  ? color.withOpacity(0.3)
                  : Colors.transparent),
        ),
        child: Icon(icon,
            size: 18,
            color: enabled ? color : Colors.grey.shade300),
      ),
    );
  }
}
 
// =============================================================================
// RING PAINTER (matches ProgressScreen)
// =============================================================================
class _RingPainter extends CustomPainter {
  final double progress;
  final Color color, trackColor;
 
  const _RingPainter({
    required this.progress,
    required this.color,
    required this.trackColor,
  });
 
  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 7.0;
    final center = Offset(size.width / 2, size.height / 2);
    final radius =
        (size.width / 2 - stroke / 2).clamp(0.0, double.infinity);
    const pi = 3.1415926535;
 
    canvas.drawCircle(
        center,
        radius,
        Paint()
          ..color = trackColor
          ..strokeWidth = stroke
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round);
 
    canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -pi / 2,
        2 * pi * progress.clamp(0.0, 1.0),
        false,
        Paint()
          ..color = color
          ..strokeWidth = stroke
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round);
  }
 
  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress;
}