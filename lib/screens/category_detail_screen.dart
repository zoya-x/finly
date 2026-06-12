import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:finly/models/category_model.dart';
import 'package:finly/models/transaction_model.dart';
import 'package:finly/screens/spending_analytics_screen.dart';
 
// ── Colour palette for the settings sheet ────────────────────────────────────
const _textPri = Color(0xFF2D2235);
const _textSec = Color(0xFF9A8FAA);
const _border  = Color(0xFFEDE8F5);
const _bg      = Color(0xFFF7F4FF);
 
// 16 theme colours the user can pick from
const _themeColors = [
  Color(0xFFEC4899), // pink  (default feel)
  Color(0xFF7C3AED), // violet
  Color(0xFF6C63FF), // indigo
  Color(0xFF3B82F6), // blue
  Color(0xFF06B6D4), // cyan
  Color(0xFF10B981), // emerald
  Color(0xFF56CFB2), // mint
  Color(0xFF84CC16), // lime
  Color(0xFFFBBF24), // amber
  Color(0xFFF97316), // orange
  Color(0xFFEF4444), // red
  Color(0xFFD946EF), // fuchsia
  Color(0xFF8B5CF6), // purple
  Color(0xFF0EA5E9), // sky
  Color(0xFF14B8A6), // teal
  Color(0xFFF43F5E), // rose
];
 
// Common category emojis the user can pick
const _emojiOptions = [
  '🍕','🛒','✈️','🏋️','💊','🎮','📚','🎬',
  '🏠','🚗','👗','💄','🐶','☕','🎸','💰',
  '💸','🎯','🏖️','🎁','🍺','🎓','💻','📱',
  '❤️','💅','🌿','🍜','🏥','⚽','🎨','🌙',
];
 
// =============================================================================
// MAIN SCREEN
// =============================================================================
class CategoryDetailScreen extends StatefulWidget {
  final String title;
  final String emoji;
  final Color  color1;
  final Color  color2;
  final int    hiveKey;
 
  const CategoryDetailScreen({
    super.key,
    required this.title,
    required this.emoji,
    required this.color1,
    required this.color2,
    required this.hiveKey,
  });
 
  @override
  State<CategoryDetailScreen> createState() => _CategoryDetailScreenState();
}
 
class _CategoryDetailScreenState extends State<CategoryDetailScreen> {
  bool isPinned = false;
  DateTimeRange? selectedRange;
 
  List<TransactionModel> get _allTransactions {
    final box = Hive.box<TransactionModel>('transactions');
    return box.values
        .where((tx) => tx.category == widget.title)
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));
  }
 
  List<TransactionModel> get _filteredTransactions {
    if (selectedRange == null) return _allTransactions;
    return _allTransactions.where((tx) {
      return !tx.date.isBefore(selectedRange!.start) &&
          !tx.date.isAfter(
              selectedRange!.end.add(const Duration(days: 1)));
    }).toList();
  }
 
  // ── Settings sheet ─────────────────────────────────────────────────────────
  void _showCategorySettings(CategoryModel cat) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _CategorySettingsSheet(
        cat:     cat,
        hiveKey: widget.hiveKey,
        currentColor: widget.color1,
      ),
    );
  }
 
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: Hive.box<CategoryModel>('categories').listenable(),
      builder: (_, catBox, __) {
        return ValueListenableBuilder(
          valueListenable:
              Hive.box<TransactionModel>('transactions').listenable(),
          builder: (_, txBox, __) {
            final cat = catBox.get(widget.hiveKey);
            if (cat == null) {
              WidgetsBinding.instance
                  .addPostFrameCallback((_) => Navigator.pop(context));
              return const SizedBox.shrink();
            }
 
            // Use live values from Hive (so renames/recolours reflect instantly)
            final liveColor = Color(cat.color);
            final liveColor2 = liveColor.withOpacity(0.7);
 
            final double budget   = cat.budget;
            final double spent    = cat.totalSpent;
            final double progress = budget > 0 ? spent / budget : 0;
 
            return Scaffold(
              backgroundColor: Colors.transparent,
              body: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [liveColor, liveColor2],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: SafeArea(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        // ── Top bar: Back + Settings ──────────────────────
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            TextButton.icon(
                              onPressed: () => Navigator.pop(context),
                              icon: const Icon(Icons.arrow_back,
                                  color: Colors.white),
                              label: const Text(
                                'Back to Dashboard',
                                style: TextStyle(color: Colors.white),
                              ),
                            ),
                            // ⚙️ Settings icon
                            GestureDetector(
                              onTap: () => _showCategorySettings(cat),
                              child: Container(
                                width: 38, height: 38,
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.2),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                      color: Colors.white.withOpacity(0.4),
                                      width: 1.2),
                                ),
                                child: const Icon(Icons.settings_rounded,
                                    color: Colors.white, size: 18),
                              ),
                            ),
                          ],
                        ),
 
                        const SizedBox(height: 6),
 
                        // ── Emoji bubble (live from Hive) ─────────────────
                        Container(
                          padding: const EdgeInsets.all(15),
                          decoration: BoxDecoration(
                            color: Colors.white24,
                            borderRadius: BorderRadius.circular(15),
                          ),
                          child: Text(cat.emoji,
                              style: const TextStyle(fontSize: 40)),
                        ),
                        const SizedBox(height: 15),
 
                        // Category name (live from Hive)
                        Text(cat.title,
                            style: const TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.bold,
                                color: Colors.white)),
                        const SizedBox(height: 6),
                        Text(
                          '${_allTransactions.length} transactions  '
                          '₹${spent.toStringAsFixed(0)} spent',
                          style: const TextStyle(color: Colors.white70),
                        ),
                        const SizedBox(height: 30),
 
                        _budgetCard(progress, spent, budget, liveColor),
                        const SizedBox(height: 20),
                        _pinCard(liveColor),
                        const SizedBox(height: 20),
                        _transactionCard(liveColor, cat.title),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
 
  // ── Budget card ─────────────────────────────────────────────────────────────
  Widget _budgetCard(
      double progress, double spent, double budget, Color color) {
    final double leftAmount = budget - spent;
    final bool isOverspent  = spent > budget;
 
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(children: [
            Icon(Icons.access_time, color: Colors.blue),
            SizedBox(width: 8),
            Text('Monthly Budget',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ]),
          const SizedBox(height: 20),
          Row(children: [
            Expanded(
                child: _statBox(
                    'Spent', '₹${spent.toStringAsFixed(0)}', Colors.red)),
            const SizedBox(width: 10),
            Expanded(
                child: _statBox(
                    'Budget', '₹${budget.toStringAsFixed(0)}', Colors.black87)),
          ]),
          const SizedBox(height: 15),
          LinearProgressIndicator(
            value: progress > 1 ? 1 : progress,
            minHeight: 8,
            backgroundColor: Colors.grey.shade300,
            valueColor: AlwaysStoppedAnimation(
                isOverspent ? Colors.red : color),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('${(progress * 100).toStringAsFixed(1)}% used'),
              Text(
                isOverspent
                    ? '₹${(-leftAmount).toStringAsFixed(0)} over'
                    : '₹${leftAmount.toStringAsFixed(0)} left',
                style: TextStyle(
                  color: isOverspent ? Colors.red : Colors.green,
                  fontWeight:
                      isOverspent ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: color,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: _editBudget,
              child: const Text('Edit Budget',
                  style: TextStyle(color: Colors.white)),
            ),
          ),
        ],
      ),
    );
  }
 
  Widget _statBox(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label),
          Text(value,
              style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: color)),
        ],
      ),
    );
  }
 
  // ── Pin card ────────────────────────────────────────────────────────────────
  Widget _pinCard(Color color) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text('Pin Category',
              style: TextStyle(fontWeight: FontWeight.bold)),
          Switch(
            value: isPinned,
            activeColor: color,
            onChanged: (v) => setState(() => isPinned = v),
          ),
        ],
      ),
    );
  }
 
  // ── Transaction card ────────────────────────────────────────────────────────
  Widget _transactionCard(Color color, String catTitle) {
    final txs = _filteredTransactions;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Transaction History',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              Row(children: [
                OutlinedButton.icon(
                  onPressed: _showFilterDialog,
                  icon: const Icon(Icons.filter_list, size: 16),
                  label:
                      Text(selectedRange == null ? 'Filter' : 'Filtered'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: color,
                    side: BorderSide(color: color),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 6),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20)),
                    textStyle: const TextStyle(fontSize: 13),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: color,
                    shape: const CircleBorder(),
                    padding: const EdgeInsets.all(8),
                  ),
                  onPressed: () => _showAddTransactionDialog(catTitle),
                  child: const Icon(Icons.add,
                      size: 18, color: Colors.white),
                ),
              ]),
            ],
          ),
 
          if (selectedRange != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: GestureDetector(
                onTap: () => setState(() => selectedRange = null),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                    border:
                        Border.all(color: color.withOpacity(0.4)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${_fmtDate(selectedRange!.start)} - '
                        '${_fmtDate(selectedRange!.end)}',
                        style: TextStyle(
                            color: color,
                            fontSize: 12,
                            fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(width: 4),
                      Icon(Icons.close, size: 14, color: color),
                    ],
                  ),
                ),
              ),
            ),
 
          const SizedBox(height: 15),
 
          if (txs.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Column(children: [
                  const Text('🙈', style: TextStyle(fontSize: 32)),
                  const SizedBox(height: 8),
                  Text(
                    selectedRange == null
                        ? 'No transactions yet.\nTap + to add one!'
                        : 'No transactions in this date range.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: Colors.grey.shade500, fontSize: 13),
                  ),
                ]),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: txs.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (_, i) => _TransactionTile(
                tx: txs[i],
                color: color,
                onDelete: () => _deleteTransaction(txs[i]),
              ),
            ),
 
          const SizedBox(height: 20),
 
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: color,
              minimumSize: const Size(double.infinity, 45),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                    SpendingAnalyticsScreen(categoryName: widget.title),
              ),
            ),
            child: const Text('View Analytics',
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
 
  String _fmtDate(DateTime d) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${d.day} ${months[d.month - 1]} ${d.year}';
  }
 
  Future<void> _deleteTransaction(TransactionModel tx) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete transaction?'),
        content: Text('₹${tx.amount.toStringAsFixed(0)}  ${tx.note}'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style:
                ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete',
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirm != true) return;
 
    final cat = Hive.box<CategoryModel>('categories').get(widget.hiveKey);
    if (cat != null) {
      cat.totalSpent =
          (cat.totalSpent - tx.amount).clamp(0, double.infinity);
      await cat.save();
    }
    await tx.delete();
  }
 
  Future<void> _showFilterDialog() async {
    final cat = Hive.box<CategoryModel>('categories').get(widget.hiveKey);
    final color = cat != null ? Color(cat.color) : widget.color1;
 
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      initialDateRange: selectedRange ??
          DateTimeRange(
            start: DateTime.now().subtract(const Duration(days: 30)),
            end: DateTime.now(),
          ),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: ColorScheme.light(
              primary: color, onPrimary: Colors.white),
        ),
        child: child!,
      ),
    );
    if (picked != null) setState(() => selectedRange = picked);
  }
 
  void _editBudget() {
    final cat = Hive.box<CategoryModel>('categories').get(widget.hiveKey);
    final controller = TextEditingController(
        text: (cat?.budget ?? 0).toStringAsFixed(0));
 
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Edit Monthly Budget'),
        content: TextField(
          controller: controller,
          keyboardType:
              const TextInputType.numberWithOptions(decimal: true),
          decoration:
              const InputDecoration(labelText: 'New Budget (₹)'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final val = double.tryParse(controller.text.trim());
              if (val == null || val <= 0) {
                ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('Enter a valid amount')));
                return;
              }
              final c = Hive.box<CategoryModel>('categories')
                  .get(widget.hiveKey);
              if (c != null) {
                c.budget = val;
                await c.save();
              }
              if (mounted) Navigator.pop(context);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
 
  void _showAddTransactionDialog(String catTitle) {
    final amountController = TextEditingController();
    final noteController   = TextEditingController();
    final formKey          = GlobalKey<FormState>();
 
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Add Manual Transaction'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: amountController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration:
                    const InputDecoration(labelText: 'Amount (₹)'),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return 'Required';
                  if (double.tryParse(v.trim()) == null)
                    return 'Enter a valid number';
                  return null;
                },
              ),
              const SizedBox(height: 15),
              TextField(
                controller: noteController,
                decoration:
                    const InputDecoration(labelText: 'Note (optional)'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              final amount =
                  double.parse(amountController.text.trim());
              final note = noteController.text.trim().isEmpty
                  ? catTitle
                  : noteController.text.trim();
 
              final txBox =
                  Hive.box<TransactionModel>('transactions');
              await txBox.add(TransactionModel(
                amount:   amount,
                category: catTitle,
                note:     note,
                date:     DateTime.now(),
                isManual: true,
              ));
 
              final cat = Hive.box<CategoryModel>('categories')
                  .get(widget.hiveKey);
              if (cat != null) {
                cat.totalSpent += amount;
                await cat.save();
              }
              if (mounted) Navigator.pop(context);
            },
            child: const Text('Add Transaction'),
          ),
        ],
      ),
    );
  }
}
 
// =============================================================================
// CATEGORY SETTINGS SHEET  ← the new piece
// =============================================================================
class _CategorySettingsSheet extends StatefulWidget {
  final CategoryModel cat;
  final int           hiveKey;
  final Color         currentColor;
 
  const _CategorySettingsSheet({
    required this.cat,
    required this.hiveKey,
    required this.currentColor,
  });
 
  @override
  State<_CategorySettingsSheet> createState() =>
      _CategorySettingsSheetState();
}
 
class _CategorySettingsSheetState
    extends State<_CategorySettingsSheet> {
  late TextEditingController _nameCtrl;
  late Color   _selectedColor;
  late String  _selectedEmoji;
  bool _saving = false;
 
  @override
  void initState() {
    super.initState();
    _nameCtrl      = TextEditingController(text: widget.cat.title);
    _selectedColor = widget.currentColor;
    _selectedEmoji = widget.cat.emoji;
  }
 
  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }
 
  Future<void> _save() async {
    final newName = _nameCtrl.text.trim();
    if (newName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Category name cannot be empty')));
      return;
    }
 
    setState(() => _saving = true);
    try {
      final catBox = Hive.box<CategoryModel>('categories');
      final cat    = catBox.get(widget.hiveKey);
      if (cat == null) return;
 
      final oldName = cat.title;
      cat.title = newName;
      cat.color = _selectedColor.value;
      cat.emoji = _selectedEmoji;
      await cat.save();
 
      // If name changed, update all transactions that referenced the old name
      if (oldName != newName) {
        final txBox = Hive.box<TransactionModel>('transactions');
        for (final tx in txBox.values) {
          if (tx.category == oldName) {
            tx.category = newName;
            await tx.save();
          }
        }
      }
 
      if (mounted) Navigator.pop(context);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
 
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 36),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Handle
              Center(
                child: Container(
                  width: 40, height: 4,
                  decoration: BoxDecoration(
                    color: _border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 20),
 
              // Title row
              Row(
                children: [
                  Container(
                    width: 42, height: 42,
                    decoration: BoxDecoration(
                      color: _selectedColor.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(
                          color: _selectedColor.withOpacity(0.4),
                          width: 1.5),
                    ),
                    child: Center(
                        child: Text(_selectedEmoji,
                            style: const TextStyle(fontSize: 20))),
                  ),
                  const SizedBox(width: 12),
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Category Settings',
                          style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: _textPri)),
                      Text('Rename, recolour, or change emoji',
                          style: TextStyle(
                              fontSize: 12, color: _textSec)),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 24),
 
              // ── Name ────────────────────────────────────────────────────
              const Text('Category Name',
                  style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: _textPri)),
              const SizedBox(height: 8),
              TextField(
                controller: _nameCtrl,
                style: const TextStyle(
                    fontSize: 15, color: _textPri),
                decoration: InputDecoration(
                  hintText: 'e.g. Food, Travel, Gym…',
                  hintStyle:
                      const TextStyle(color: _textSec),
                  filled: true,
                  fillColor: _bg,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: _border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide:
                        const BorderSide(color: _border, width: 1.2),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(
                        color: _selectedColor, width: 1.8),
                  ),
                ),
              ),
              const SizedBox(height: 24),
 
              // ── Emoji picker ─────────────────────────────────────────────
              const Text('Emoji',
                  style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: _textPri)),
              const SizedBox(height: 10),
              SizedBox(
                height: 150,
                child: GridView.builder(
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 8,
                    crossAxisSpacing: 6,
                    mainAxisSpacing: 6,
                  ),
                  itemCount: _emojiOptions.length,
                  itemBuilder: (_, i) {
                    final em       = _emojiOptions[i];
                    final selected = em == _selectedEmoji;
                    return GestureDetector(
                      onTap: () =>
                          setState(() => _selectedEmoji = em),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        decoration: BoxDecoration(
                          color: selected
                              ? _selectedColor.withOpacity(0.18)
                              : _bg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: selected
                                ? _selectedColor
                                : Colors.transparent,
                            width: 2,
                          ),
                        ),
                        child: Center(
                            child: Text(em,
                                style:
                                    const TextStyle(fontSize: 18))),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 24),
 
              // ── Colour picker ─────────────────────────────────────────────
              const Text('Colour Theme',
                  style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: _textPri)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: _themeColors.map((c) {
                  final selected = c.value == _selectedColor.value;
                  return GestureDetector(
                    onTap: () =>
                        setState(() => _selectedColor = c),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      width:  selected ? 42 : 36,
                      height: selected ? 42 : 36,
                      decoration: BoxDecoration(
                        color: c,
                        shape: BoxShape.circle,
                        border: selected
                            ? Border.all(
                                color: Colors.white, width: 3)
                            : null,
                        boxShadow: selected
                            ? [
                                BoxShadow(
                                  color: c.withOpacity(0.5),
                                  blurRadius: 10,
                                  spreadRadius: 2,
                                ),
                              ]
                            : null,
                      ),
                      child: selected
                          ? const Icon(Icons.check,
                              color: Colors.white, size: 16)
                          : null,
                    ),
                  );
                }).toList(),
              ),
 
              const SizedBox(height: 28),
 
              // ── Preview strip ─────────────────────────────────────────────
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      _selectedColor,
                      _selectedColor.withOpacity(0.7)
                    ],
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(children: [
                  Container(
                    width: 40, height: 40,
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                        child: Text(_selectedEmoji,
                            style:
                                const TextStyle(fontSize: 20))),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    _nameCtrl.text.trim().isEmpty
                        ? 'Preview'
                        : _nameCtrl.text.trim(),
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 15),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text('Preview',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w600)),
                  ),
                ]),
              ),
              const SizedBox(height: 20),
 
              // ── Save button ───────────────────────────────────────────────
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _selectedColor,
                    padding:
                        const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                    elevation: 0,
                  ),
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(
                          width: 20, height: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white),
                        )
                      : const Text('Save Changes',
                          style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 15)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
 
// =============================================================================
// TRANSACTION TILE
// =============================================================================
class _TransactionTile extends StatelessWidget {
  final TransactionModel tx;
  final Color            color;
  final VoidCallback     onDelete;
 
  const _TransactionTile({
    required this.tx,
    required this.color,
    required this.onDelete,
  });
 
  String _fmt(DateTime d) {
    const m = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${d.day} ${m[d.month - 1]}, ${d.year}';
  }
 
  @override
  Widget build(BuildContext context) {
    return Dismissible(
      key: Key('${tx.key}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 16),
        decoration: BoxDecoration(
          color: Colors.red.shade100,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Icon(Icons.delete_outline, color: Colors.red),
      ),
      confirmDismiss: (_) async {
        onDelete();
        return false;
      },
      child: Container(
        padding: const EdgeInsets.symmetric(
            horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: tx.isManual
              ? Colors.amber.shade50
              : Colors.grey.shade50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Row(children: [
          Container(
            width: 36, height: 36,
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Center(
                child: Icon(
              tx.isManual
                  ? Icons.edit_note_rounded
                  : Icons.receipt_long,
              size: 16,
              color: color,
            )),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Expanded(
                    child: Text(tx.note,
                        style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13)),
                  ),
                  if (tx.isManual)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.amber.shade100,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text('manual',
                          style: TextStyle(
                              fontSize: 9,
                              color: Colors.orange,
                              fontWeight: FontWeight.w700)),
                    ),
                ]),
                const SizedBox(height: 2),
                Text(_fmt(tx.date),
                    style: TextStyle(
                        color: Colors.grey.shade500,
                        fontSize: 11)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '₹${tx.amount.toStringAsFixed(0)}',
            style: TextStyle(
                color: color,
                fontWeight: FontWeight.w800,
                fontSize: 15),
          ),
        ]),
      ),
    );
  }
}