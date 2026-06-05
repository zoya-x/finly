import 'dart:io';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:open_file/open_file.dart';
import 'package:finly/models/category_model.dart';
import 'package:finly/models/transaction_model.dart';
 
class OverallAnalyticsScreen extends StatefulWidget {
  const OverallAnalyticsScreen({super.key});
 
  @override
  State<OverallAnalyticsScreen> createState() =>
      _OverallAnalyticsScreenState();
}
 
class _OverallAnalyticsScreenState
    extends State<OverallAnalyticsScreen> {
  int _touchedIndex = -1;
  int _selectedTxFilter = 2; // 0=7d, 1=30d, 2=this month
  String _searchQuery = '';
  bool _pdfLoading = false; // FIX #17: loading state for PDF
 
  final TextEditingController _searchController =
      TextEditingController();
 
  DateTime _startDate =
      DateTime.now().subtract(const Duration(days: 29));
  DateTime _endDate = DateTime.now();
 
  // ── REAL data from Hive ───────────────────────────────────────────────────
 
  List<Map<String, dynamic>> _buildCategories(
      Box<CategoryModel> catBox,
      Box<TransactionModel> txBox) {
    final cats = catBox.values.toList();
    if (cats.isEmpty) return [];
 
    final totalSpent =
        cats.fold(0.0, (s, c) => s + c.totalSpent);
 
    // Assign colours deterministically based on hive color value
    return cats.map((cat) {
      final pct = totalSpent > 0
          ? (cat.totalSpent / totalSpent * 100)
          : 0.0;
      return <String, dynamic>{
        'emoji': cat.emoji,
        'title': cat.title,
        'amount': cat.totalSpent,
        'color': Color(cat.color),
        'pct': pct,
      };
    }).toList();
  }
 
  List<Map<String, dynamic>> _buildTransactions(
      Box<TransactionModel> txBox) {
    return txBox.values.map((tx) {
      return <String, dynamic>{
        'date':     tx.date,
        'category': tx.category,
        'emoji':    '💳',
        'amount':   tx.amount,
        'note':     tx.note,
        'color':    const Color(0xFF6A11CB),
      };
    }).toList()
      ..sort((a, b) =>
          (b['date'] as DateTime)
              .compareTo(a['date'] as DateTime));
  }
 
  List<Map<String, dynamic>> _filteredTransactions(
      List<Map<String, dynamic>> all) {
    final now = DateTime.now();
    DateTime cutoff;
    if (_selectedTxFilter == 0) {
      cutoff = now.subtract(const Duration(days: 7));
    } else if (_selectedTxFilter == 1) {
      cutoff = now.subtract(const Duration(days: 30));
    } else {
      cutoff = DateTime(now.year, now.month, 1);
    }
 
    return all.where((tx) {
      final d = tx['date'] as DateTime;
      final matchesDate = d.isAfter(
          cutoff.subtract(const Duration(days: 1)));
      final matchesSearch = _searchQuery.isEmpty ||
          (tx['note'] as String)
              .toLowerCase()
              .contains(_searchQuery.toLowerCase()) ||
          (tx['category'] as String)
              .toLowerCase()
              .contains(_searchQuery.toLowerCase());
      return matchesDate && matchesSearch;
    }).toList();
  }
 
  String _fmtShort(DateTime d) {
    const m = [
      'Jan','Feb','Mar','Apr','May','Jun',
      'Jul','Aug','Sep','Oct','Nov','Dec'
    ];
    return '${d.day} ${m[d.month - 1]} ${d.year.toString().substring(2)}';
  }
 
  String _fmt(DateTime d) {
    const m = [
      'Jan','Feb','Mar','Apr','May','Jun',
      'Jul','Aug','Sep','Oct','Nov','Dec'
    ];
    return '${d.day} ${m[d.month - 1]} ${d.year}';
  }
 
  Future<void> _pickDateRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024),
      lastDate: DateTime(2030),
      initialDateRange:
          DateTimeRange(start: _startDate, end: _endDate),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.light(
            primary: Color(0xFF6A11CB),
            onPrimary: Colors.white,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null) {
      setState(() {
        _startDate = picked.start;
        _endDate   = picked.end;
      });
    }
  }
 
  // FIX #17: loading indicator for PDF export
  Future<void> _downloadPdf(
      List<Map<String, dynamic>> txs,
      List<Map<String, dynamic>> categories) async {
    setState(() => _pdfLoading = true);
    try {
      final pdf    = pw.Document();
      final total  = txs.fold(
          0.0, (s, t) => s + (t['amount'] as double));
 
      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(32),
          build: (pw.Context ctx) {
            return pw.Column(
              crossAxisAlignment:
                  pw.CrossAxisAlignment.start,
              children: [
                pw.Text('All Transactions Overview',
                    style: pw.TextStyle(
                        fontSize: 22,
                        fontWeight: pw.FontWeight.bold)),
                pw.SizedBox(height: 4),
                pw.Text(
                    '${txs.length} transactions across ${categories.length} categories',
                    style: pw.TextStyle(
                        fontSize: 12,
                        color: PdfColors.grey600)),
                pw.SizedBox(height: 24),
                pw.Table(
                  border: pw.TableBorder.all(
                      color: PdfColors.grey300,
                      width: 0.5),
                  columnWidths: {
                    0: const pw.FlexColumnWidth(2),
                    1: const pw.FlexColumnWidth(2.5),
                    2: const pw.FlexColumnWidth(1.5),
                    3: const pw.FlexColumnWidth(1.5),
                  },
                  children: [
                    pw.TableRow(
                      decoration: pw.BoxDecoration(
                          color: PdfColors.purple100),
                      children: [
                        _pdfCell('Date', header: true),
                        _pdfCell('Category',
                            header: true),
                        _pdfCell('Amount', header: true),
                        _pdfCell('Note', header: true),
                      ],
                    ),
                    ...txs.map((tx) => pw.TableRow(
                          children: [
                            _pdfCell(_fmtShort(
                                tx['date'] as DateTime)),
                            _pdfCell(
                                tx['category'] as String),
                            _pdfCell(
                                '₹${(tx['amount'] as double).toStringAsFixed(0)}'),
                            _pdfCell(tx['note'] as String),
                          ],
                        )),
                  ],
                ),
                pw.SizedBox(height: 20),
                pw.Divider(),
                pw.SizedBox(height: 8),
                pw.Row(
                  mainAxisAlignment:
                      pw.MainAxisAlignment.end,
                  children: [
                    pw.Text('TOTAL: ',
                        style: pw.TextStyle(
                            fontWeight:
                                pw.FontWeight.bold,
                            fontSize: 14)),
                    pw.Text(
                        '₹${total.toStringAsFixed(0)}',
                        style: pw.TextStyle(
                            fontWeight:
                                pw.FontWeight.bold,
                            fontSize: 14,
                            color:
                                PdfColors.purple800)),
                  ],
                ),
              ],
            );
          },
        ),
      );
 
      final dir = await getTemporaryDirectory();
      final file = File(
          '${dir.path}/transactions_${DateTime.now().millisecondsSinceEpoch}.pdf');
      await file.writeAsBytes(await pdf.save());
      await OpenFile.open(file.path);
 
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('PDF saved & opened!'),
            backgroundColor: const Color(0xFF6A11CB),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content:
                Text('PDF failed: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _pdfLoading = false);
    }
  }
 
  pw.Widget _pdfCell(String text, {bool header = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(
          horizontal: 8, vertical: 8),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontWeight: header
              ? pw.FontWeight.bold
              : pw.FontWeight.normal,
          fontSize: header ? 11 : 10,
        ),
      ),
    );
  }
 
  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }
 
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable:
          Hive.box<CategoryModel>('categories').listenable(),
      builder: (_, Box<CategoryModel> catBox, __) {
        return ValueListenableBuilder(
          valueListenable:
              Hive.box<TransactionModel>('transactions')
                  .listenable(),
          builder: (_, Box<TransactionModel> txBox, __) {
            final categories =
                _buildCategories(catBox, txBox);
            final allTransactions =
                _buildTransactions(txBox);
            final filtered =
                _filteredTransactions(allTransactions);
 
            final double totalSpent = categories.fold<double>(
                0.0, (s, c) => s + (c['amount'] as double));
            final double dailyAvg = totalSpent /
                (_endDate
                        .difference(_startDate)
                        .inDays +
                    1);
            final double filteredTotal = filtered.fold<double>(
                0.0, (s, t) => s + (t['amount'] as double));
 
            Map<String, dynamic>? _topCategory() {
              if (categories.isEmpty) return null;
              Map<String, dynamic> best = categories.first;
              for (final c in categories) {
                if ((c['pct'] as double) > (best['pct'] as double)) {
                  best = c;
                }
              }
              return best;
            }
 
            final top = categories.isEmpty
                ? null
                : (_touchedIndex == -1
                    ? _topCategory()
                    : categories[_touchedIndex
                        .clamp(0, categories.length - 1)]);
 
            String hinglishInsight = '';
            if (top != null) {
              final roasts = [
                '${top['emoji']} ${(top['pct'] as double).toStringAsFixed(1)}% paisa sirf ${top['title']} mein gaya bhai 💸',
                'Bhai ${top['title']} pe itna? Ghar ka khayal bhi kar ${top['emoji']} 😭',
              ];
              hinglishInsight = roasts[
                  DateTime.now().second % roasts.length];
            }
 
            return Scaffold(
              backgroundColor: const Color(0xFFF5F4FF),
              body: CustomScrollView(
                slivers: [
                  // ── HEADER ──────────────────────────────────
                  SliverToBoxAdapter(
                    child: Container(
                      padding: EdgeInsets.only(
                        top: MediaQuery.of(context)
                                .padding
                                .top +
                            16,
                        left: 20,
                        right: 20,
                        bottom: 24,
                      ),
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Color(0xFF6A11CB),
                            Color(0xFFFC2D7E)
                          ],
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                        ),
                        borderRadius: BorderRadius.only(
                          bottomLeft: Radius.circular(28),
                          bottomRight:
                              Radius.circular(28),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,
                        children: [
                          GestureDetector(
                            onTap: () =>
                                Navigator.pop(context),
                            child: Container(
                              padding:
                                  const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.white
                                    .withOpacity(0.2),
                                borderRadius:
                                    BorderRadius.circular(
                                        10),
                              ),
                              child: const Icon(
                                  Icons.arrow_back_ios_new,
                                  color: Colors.white,
                                  size: 16),
                            ),
                          ),
                          const SizedBox(height: 16),
                          const Text('Spending Analytics',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 26,
                                fontWeight: FontWeight.bold,
                                letterSpacing: -0.5,
                              )),
                          const SizedBox(height: 6),
                          GestureDetector(
                            onTap: _pickDateRange,
                            child: Row(
                              children: [
                                const Icon(
                                    Icons.calendar_today,
                                    color: Colors.white60,
                                    size: 13),
                                const SizedBox(width: 6),
                                Text(
                                  '${_fmt(_startDate)}  →  ${_fmt(_endDate)}',
                                  style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 13),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding:
                                      const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3),
                                  decoration: BoxDecoration(
                                    color: Colors.white
                                        .withOpacity(0.2),
                                    borderRadius:
                                        BorderRadius.circular(
                                            8),
                                  ),
                                  child: const Text('Change',
                                      style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight:
                                              FontWeight
                                                  .w600)),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
 
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,
                        children: [
 
                          // ── TOTAL + DAILY AVG ──────────────────
                          Row(
                            children: [
                              Expanded(
                                child: Container(
                                  padding:
                                      const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: const Color(
                                        0xFF6A11CB),
                                    borderRadius:
                                        BorderRadius.circular(
                                            16),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment
                                            .start,
                                    children: [
                                      const Text(
                                          'Total Spent',
                                          style: TextStyle(
                                              color: Colors
                                                  .white60,
                                              fontSize: 12)),
                                      const SizedBox(
                                          height: 6),
                                      Text(
                                        totalSpent >= 1000
                                            ? '₹${(totalSpent / 1000).toStringAsFixed(1)}k'
                                            : '₹${totalSpent.toStringAsFixed(0)}',
                                        style:
                                            const TextStyle(
                                          color: Colors.white,
                                          fontSize: 26,
                                          fontWeight:
                                              FontWeight.bold,
                                          letterSpacing: -1,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Container(
                                  padding:
                                      const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius:
                                        BorderRadius.circular(
                                            16),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black
                                            .withOpacity(0.04),
                                        blurRadius: 8,
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment
                                            .start,
                                    children: [
                                      Text('Daily Avg',
                                          style: TextStyle(
                                              color: Colors
                                                  .grey
                                                  .shade500,
                                              fontSize: 12)),
                                      const SizedBox(
                                          height: 6),
                                      Text(
                                        '₹${dailyAvg.toStringAsFixed(0)}',
                                        style:
                                            const TextStyle(
                                          color: Color(
                                              0xFF1F1F1F),
                                          fontSize: 26,
                                          fontWeight:
                                              FontWeight.bold,
                                          letterSpacing: -1,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
 
                          const SizedBox(height: 16),
 
                          // ── DONUT CHART ───────────────────────
                          if (categories.isEmpty)
                            _EmptyAnalytics()
                          else
                            _DonutCard(
                              categories: categories,
                              touchedIndex: _touchedIndex,
                              top: top!,
                              onTouch: (i) => setState(
                                  () => _touchedIndex = i),
                            ),
 
                          const SizedBox(height: 12),
 
                          // ── HINGLISH INSIGHT ──────────────────
                          if (hinglishInsight.isNotEmpty)
                            Container(
                              width: double.infinity,
                              padding:
                                  const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 14),
                              decoration: BoxDecoration(
                                color: const Color(0xFF6A11CB)
                                    .withOpacity(0.08),
                                borderRadius:
                                    BorderRadius.circular(14),
                                border: Border.all(
                                  color: const Color(
                                          0xFF6A11CB)
                                      .withOpacity(0.2),
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Text('🤖',
                                      style: TextStyle(
                                          fontSize: 20)),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      hinglishInsight,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color:
                                            Color(0xFF6A11CB),
                                        fontWeight:
                                            FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
 
                          const SizedBox(height: 28),
 
                          // ── ALL TRANSACTIONS OVERVIEW ─────────
                          Center(
                            child: Column(
                              children: [
                                const Text('💰',
                                    style: TextStyle(
                                        fontSize: 32)),
                                const SizedBox(height: 8),
                                const Text(
                                    'All Transactions Overview',
                                    style: TextStyle(
                                        fontSize: 20,
                                        fontWeight:
                                            FontWeight.bold)),
                                const SizedBox(height: 4),
                                Text(
                                  '${filtered.length} transactions across ${categories.length} categories',
                                  style: TextStyle(
                                      color: Colors
                                          .grey.shade500,
                                      fontSize: 12),
                                ),
                              ],
                            ),
                          ),
 
                          const SizedBox(height: 20),
 
                          const Text('Filter',
                              style: TextStyle(
                                  fontSize: 14,
                                  fontWeight:
                                      FontWeight.w600)),
                          const SizedBox(height: 10),
 
                          // Search bar
                          Container(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius:
                                  BorderRadius.circular(12),
                              border: Border.all(
                                  color:
                                      Colors.grey.shade200),
                            ),
                            child: TextField(
                              controller: _searchController,
                              onChanged: (v) => setState(
                                  () => _searchQuery = v),
                              decoration: InputDecoration(
                                hintText:
                                    'Search notes...',
                                hintStyle: TextStyle(
                                    color: Colors
                                        .grey.shade400,
                                    fontSize: 13),
                                prefixIcon: Icon(
                                    Icons.search,
                                    color: Colors
                                        .grey.shade400,
                                    size: 20),
                                suffixIcon:
                                    _searchQuery.isNotEmpty
                                        ? GestureDetector(
                                            onTap: () {
                                              _searchController
                                                  .clear();
                                              setState(() =>
                                                  _searchQuery =
                                                      '');
                                            },
                                            child: Icon(
                                                Icons.close,
                                                color: Colors
                                                    .grey
                                                    .shade400,
                                                size: 18),
                                          )
                                        : null,
                                border: InputBorder.none,
                                contentPadding:
                                    const EdgeInsets.symmetric(
                                        horizontal: 16,
                                        vertical: 14),
                              ),
                            ),
                          ),
 
                          const SizedBox(height: 10),
 
                          // Filter chips
                          Row(
                            children: [
                              _txFilterChip(
                                  'Last 7 days', 0),
                              const SizedBox(width: 8),
                              _txFilterChip(
                                  'Last 30 days', 1),
                              const SizedBox(width: 8),
                              _txFilterChip(
                                  'This month', 2),
                            ],
                          ),
 
                          const SizedBox(height: 20),
 
                          // ── TRANSACTION TABLE ─────────────────
                          _TransactionTable(
                            transactions: filtered,
                            filteredTotal: filteredTotal,
                            fmtShort: _fmtShort,
                          ),
 
                          const SizedBox(height: 16),
 
                          // FIX #17: download button with loading
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: _pdfLoading
                                  ? null
                                  : () => _downloadPdf(
                                      filtered,
                                      categories),
                              icon: _pdfLoading
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child:
                                          CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(
                                      Icons
                                          .picture_as_pdf_outlined,
                                      size: 20),
                              label: Text(
                                _pdfLoading
                                    ? 'Generating PDF...'
                                    : 'Download as PDF',
                                style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight:
                                        FontWeight.w600),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor:
                                    const Color(0xFF6A11CB),
                                foregroundColor:
                                    Colors.white,
                                padding:
                                    const EdgeInsets.symmetric(
                                        vertical: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius:
                                      BorderRadius.circular(
                                          14),
                                ),
                                elevation: 0,
                              ),
                            ),
                          ),
 
                          const SizedBox(height: 30),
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
 
  Widget _txFilterChip(String label, int index) {
    final active = _selectedTxFilter == index;
    return GestureDetector(
      onTap: () =>
          setState(() => _selectedTxFilter = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(
            horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: active
              ? const Color(0xFF6A11CB)
              : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: active
                ? const Color(0xFF6A11CB)
                : Colors.grey.shade200,
          ),
          boxShadow: [
            if (active)
              BoxShadow(
                color: const Color(0xFF6A11CB)
                    .withOpacity(0.3),
                blurRadius: 8,
              ),
          ],
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: active
                ? Colors.white
                : Colors.grey.shade600,
          ),
        ),
      ),
    );
  }
}
 
// =============================================================================
// DONUT CHART CARD (extracted for clarity)
// =============================================================================
class _DonutCard extends StatelessWidget {
  final List<Map<String, dynamic>> categories;
  final int touchedIndex;
  final Map<String, dynamic> top;
  final ValueChanged<int> onTouch;
 
  const _DonutCard({
    required this.categories,
    required this.touchedIndex,
    required this.top,
    required this.onTouch,
  });
 
  @override
  Widget build(BuildContext context) {
    final total = categories.fold<double>(
        0.0, (s, c) => s + (c['amount'] as double));
 
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Where did it go?',
              style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16)),
          Text('Tap a slice to explore',
              style: TextStyle(
                  color: Colors.grey.shade400,
                  fontSize: 12)),
          const SizedBox(height: 20),
          SizedBox(
            height: 260,
            child: Stack(
              alignment: Alignment.center,
              children: [
                PieChart(
                  PieChartData(
                    sectionsSpace: 3,
                    centerSpaceRadius: 70,
                    pieTouchData: PieTouchData(
                      touchCallback: (event, response) {
                        onTouch(
                            response?.touchedSection ==
                                    null
                                ? -1
                                : response!.touchedSection!
                                    .touchedSectionIndex);
                      },
                    ),
                    sections: List.generate(
                        categories.length, (i) {
                      final cat = categories[i];
                      final isTouched = i == touchedIndex;
                      final pct = total > 0
                          ? ((cat['amount'] as double) /
                                  total *
                                  100)
                              .toStringAsFixed(1)
                          : '0.0';
                      return PieChartSectionData(
                        color: cat['color'] as Color,
                        value: cat['amount'] as double,
                        radius: isTouched ? 75 : 58,
                        title: isTouched ? '$pct%' : '',
                        titleStyle: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      );
                    }),
                  ),
                ),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: Column(
                    key: ValueKey(touchedIndex),
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(top['emoji'],
                          style:
                              const TextStyle(fontSize: 28)),
                      const SizedBox(height: 4),
                      Text(
                        top['title'],
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1F1F1F),
                        ),
                        textAlign: TextAlign.center,
                      ),
                      Text(
                        (top['amount'] as double) >= 1000
                            ? '₹${((top['amount'] as double) / 1000).toStringAsFixed(1)}k'
                            : '₹${(top['amount'] as double).toStringAsFixed(0)}',
                        style: TextStyle(
                          fontSize: 11,
                          color: top['color'] as Color,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 10,
            children: categories.map((cat) {
              final idx = categories.indexOf(cat);
              final isActive = touchedIndex == idx;
              return GestureDetector(
                onTap: () =>
                    onTouch(touchedIndex == idx ? -1 : idx),
                child: AnimatedContainer(
                  duration:
                      const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: isActive
                        ? (cat['color'] as Color)
                            .withOpacity(0.15)
                        : Colors.grey.shade50,
                    borderRadius:
                        BorderRadius.circular(20),
                    border: Border.all(
                      color: isActive
                          ? (cat['color'] as Color)
                              .withOpacity(0.4)
                          : Colors.grey.shade200,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(cat['emoji'],
                          style:
                              const TextStyle(fontSize: 12)),
                      const SizedBox(width: 5),
                      Text(
                        cat['title'],
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: isActive
                              ? FontWeight.bold
                              : FontWeight.normal,
                          color: isActive
                              ? cat['color'] as Color
                              : Colors.grey.shade600,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        (cat['amount'] as double) >= 1000
                            ? '₹${((cat['amount'] as double) / 1000).toStringAsFixed(1)}k'
                            : '₹${(cat['amount'] as double).toStringAsFixed(0)}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: isActive
                              ? cat['color'] as Color
                              : Colors.grey.shade500,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
 
// =============================================================================
// TRANSACTION TABLE
// =============================================================================
class _TransactionTable extends StatelessWidget {
  final List<Map<String, dynamic>> transactions;
  final double filteredTotal;
  final String Function(DateTime) fmtShort;
 
  const _TransactionTable({
    required this.transactions,
    required this.filteredTotal,
    required this.fmtShort,
  });
 
  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 8),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text('All Transaction Details',
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold)),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(
                horizontal: 16, vertical: 10),
            child: Row(
              children: [
                _tableHeader('Date', flex: 2),
                _tableHeader('Category', flex: 2),
                _tableHeader('Amount', flex: 2),
                _tableHeader('Note', flex: 3),
              ],
            ),
          ),
          const Divider(height: 1),
          transactions.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(30),
                  child: Center(
                    child: Column(
                      children: [
                        const Text('🔍',
                            style:
                                TextStyle(fontSize: 32)),
                        const SizedBox(height: 8),
                        Text(
                          'Koi transaction nahi mila',
                          style: TextStyle(
                            color: Colors.grey.shade500,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  shrinkWrap: true,
                  physics:
                      const NeverScrollableScrollPhysics(),
                  itemCount: transactions.length,
                  separatorBuilder: (_, __) =>
                      const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final tx = transactions[i];
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: Text(
                              fmtShort(
                                  tx['date'] as DateTime),
                              style: TextStyle(
                                  fontSize: 12,
                                  color: Colors
                                      .grey.shade700),
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Text(
                              tx['category'] as String,
                              style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight:
                                      FontWeight.w500),
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Text(
                              '₹${(tx['amount'] as double).toStringAsFixed(0)}',
                              style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight:
                                      FontWeight.w600),
                            ),
                          ),
                          Expanded(
                            flex: 3,
                            child: Text(
                              tx['note'] as String,
                              style: TextStyle(
                                  fontSize: 11,
                                  color: Colors
                                      .grey.shade600),
                              maxLines: 1,
                              overflow:
                                  TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(
                horizontal: 16, vertical: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'TOTAL: ₹${filteredTotal.toStringAsFixed(0)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: Color(0xFF6A11CB),
                    letterSpacing: 0.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
 
  Widget _tableHeader(String label, {int flex = 1}) {
    return Expanded(
      flex: flex,
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: Colors.grey.shade500,
        ),
      ),
    );
  }
}
 
// =============================================================================
// EMPTY STATE
// =============================================================================
class _EmptyAnalytics extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Center(
        child: Column(
          children: [
            const Text('📊',
                style: TextStyle(fontSize: 48)),
            const SizedBox(height: 12),
            const Text('No spending data yet',
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16)),
            const SizedBox(height: 6),
            Text(
              'Add categories and log expenses\nto see your analytics here.',
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: Colors.grey.shade500,
                  fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}