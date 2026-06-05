import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:finly/models/category_model.dart';
import 'package:finly/models/transaction_model.dart';
import 'package:finly/screens/spending_analytics_screen.dart';
 
class CategoryDetailScreen extends StatefulWidget {
  final String title;
  final String emoji;
  final Color color1;
  final Color color2;
  final int hiveKey;
 
  const CategoryDetailScreen({
    super.key,
    required this.title,
    required this.emoji,
    required this.color1,
    required this.color2,
    required this.hiveKey,
  });
 
  @override
  State<CategoryDetailScreen> createState() =>
      _CategoryDetailScreenState();
}
 
class _CategoryDetailScreenState
    extends State<CategoryDetailScreen> {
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
 
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable:
          Hive.box<CategoryModel>('categories').listenable(),
      builder: (_, catBox, __) {
        return ValueListenableBuilder(
          valueListenable:
              Hive.box<TransactionModel>('transactions')
                  .listenable(),
          builder: (_, txBox, __) {
            final cat = catBox.get(widget.hiveKey);
            if (cat == null) {
              WidgetsBinding.instance.addPostFrameCallback(
                  (_) => Navigator.pop(context));
              return const SizedBox.shrink();
            }
 
            final double budget = cat.budget;
            final double spent  = cat.totalSpent;
            final double progress =
                budget > 0 ? spent / budget : 0;
 
            return Scaffold(
              backgroundColor: Colors.transparent,
              body: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [widget.color1, widget.color2],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: SafeArea(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: () =>
                                Navigator.pop(context),
                            icon: const Icon(
                                Icons.arrow_back,
                                color: Colors.white),
                            label: const Text(
                              "Back to Dashboard",
                              style: TextStyle(
                                  color: Colors.white),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(15),
                          decoration: BoxDecoration(
                            color: Colors.white24,
                            borderRadius:
                                BorderRadius.circular(15),
                          ),
                          child: Text(widget.emoji,
                              style: const TextStyle(
                                  fontSize: 40)),
                        ),
                        const SizedBox(height: 15),
                        Text(widget.title,
                            style: const TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.bold,
                                color: Colors.white)),
                        const SizedBox(height: 6),
                        Text(
                          "${_allTransactions.length} transactions  RS.${spent.toStringAsFixed(0)} spent",
                          style: const TextStyle(
                              color: Colors.white70),
                        ),
                        const SizedBox(height: 30),
                        _budgetCard(progress, spent, budget),
                        const SizedBox(height: 20),
                        _pinCard(),
                        const SizedBox(height: 20),
                        _transactionCard(),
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
 
  Widget _budgetCard(
      double progress, double spent, double budget) {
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
          Row(children: const [
            Icon(Icons.access_time, color: Colors.blue),
            SizedBox(width: 8),
            Text("Monthly Budget",
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16)),
          ]),
          const SizedBox(height: 20),
          Row(children: [
            Expanded(
                child: _statBox("Spent",
                    "RS.${spent.toStringAsFixed(0)}",
                    Colors.red)),
            const SizedBox(width: 10),
            Expanded(
                child: _statBox("Budget",
                    "RS.${budget.toStringAsFixed(0)}",
                    Colors.black87)),
          ]),
          const SizedBox(height: 15),
          LinearProgressIndicator(
            value: progress > 1 ? 1 : progress,
            minHeight: 8,
            backgroundColor: Colors.grey.shade300,
            valueColor: AlwaysStoppedAnimation(
                isOverspent ? Colors.red : widget.color1),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment:
                MainAxisAlignment.spaceBetween,
            children: [
              Text(
                  "${(progress * 100).toStringAsFixed(1)}% used"),
              Text(
                isOverspent
                    ? "RS.${(-leftAmount).toStringAsFixed(0)} over"
                    : "RS.${leftAmount.toStringAsFixed(0)} left",
                style: TextStyle(
                  color: isOverspent
                      ? Colors.red
                      : Colors.green,
                  fontWeight: isOverspent
                      ? FontWeight.bold
                      : FontWeight.normal,
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: widget.color1,
                shape: RoundedRectangleBorder(
                    borderRadius:
                        BorderRadius.circular(12)),
              ),
              onPressed: _editBudget,
              child: const Text("Edit Budget",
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
 
  Widget _pinCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text("Pin Category",
              style: TextStyle(fontWeight: FontWeight.bold)),
          Switch(
            value: isPinned,
            activeColor: widget.color1,
            onChanged: (v) =>
                setState(() => isPinned = v),
          ),
        ],
      ),
    );
  }
 
  Widget _transactionCard() {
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
            mainAxisAlignment:
                MainAxisAlignment.spaceBetween,
            children: [
              const Text("Transaction History",
                  style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16)),
              Row(children: [
                OutlinedButton.icon(
                  onPressed: _showFilterDialog,
                  icon: const Icon(Icons.filter_list,
                      size: 16),
                  label: Text(selectedRange == null
                      ? "Filter"
                      : "Filtered"),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: widget.color1,
                    side: BorderSide(color: widget.color1),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 6),
                    shape: RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(20)),
                    textStyle:
                        const TextStyle(fontSize: 13),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: widget.color1,
                    shape: const CircleBorder(),
                    padding: const EdgeInsets.all(8),
                  ),
                  onPressed: _showAddTransactionDialog,
                  child: const Icon(Icons.add,
                      size: 18, color: Colors.white),
                ),
              ]),
            ],
          ),
 
          // Active filter chip
          if (selectedRange != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: GestureDetector(
                onTap: () =>
                    setState(() => selectedRange = null),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: widget.color1.withOpacity(0.1),
                    borderRadius:
                        BorderRadius.circular(20),
                    border: Border.all(
                        color:
                            widget.color1.withOpacity(0.4)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        "${_fmtDate(selectedRange!.start)} - ${_fmtDate(selectedRange!.end)}",
                        style: TextStyle(
                            color: widget.color1,
                            fontSize: 12,
                            fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(width: 4),
                      Icon(Icons.close,
                          size: 14, color: widget.color1),
                    ],
                  ),
                ),
              ),
            ),
 
          const SizedBox(height: 15),
 
          // Empty state
          if (txs.isEmpty)
            Padding(
              padding:
                  const EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Column(children: [
                  const Text("�'�",
                      style: TextStyle(fontSize: 32)),
                  const SizedBox(height: 8),
                  Text(
                    selectedRange == null
                        ? "No transactions yet.\nTap + to add one!"
                        : "No transactions in this date range.",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: Colors.grey.shade500,
                        fontSize: 13),
                  ),
                ]),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: txs.length,
              separatorBuilder: (_, __) =>
                  const SizedBox(height: 8),
              itemBuilder: (_, i) => _TransactionTile(
                tx: txs[i],
                color: widget.color1,
                onDelete: () => _deleteTransaction(txs[i]),
              ),
            ),
 
          const SizedBox(height: 20),
 
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: widget.color1,
              minimumSize: const Size(double.infinity, 45),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => SpendingAnalyticsScreen(
                    categoryName: widget.title),
              ),
            ),
            child: const Text("View Analytics",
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
    return "${d.day} ${months[d.month - 1]} ${d.year}";
  }
 
  Future<void> _deleteTransaction(TransactionModel tx) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Delete transaction?"),
        content: Text(
            "RS.${tx.amount.toStringAsFixed(0)}  ${tx.note}"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text("Delete",
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirm != true) return;
 
    final catBox = Hive.box<CategoryModel>('categories');
    final cat    = catBox.get(widget.hiveKey);
    if (cat != null) {
      cat.totalSpent =
          (cat.totalSpent - tx.amount).clamp(0, double.infinity);
      await cat.save();
    }
 
    final txBox = Hive.box<TransactionModel>('transactions');
    // Find the key by matching all fields
    dynamic keyToDelete;
    for (final k in txBox.keys) {
      final t = txBox.get(k) as TransactionModel?;
      if (t != null &&
          t.date == tx.date &&
          t.amount == tx.amount &&
          t.note == tx.note) {
        keyToDelete = k;
        break;
      }
    }
    if (keyToDelete != null) await txBox.delete(keyToDelete);
  }
 
  Future<void> _showFilterDialog() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      initialDateRange: selectedRange ??
          DateTimeRange(
            start: DateTime.now()
                .subtract(const Duration(days: 30)),
            end: DateTime.now(),
          ),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: ColorScheme.light(
            primary: widget.color1,
            onPrimary: Colors.white,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null) {
      setState(() => selectedRange = picked);
    }
  }
 
  void _editBudget() {
    final controller = TextEditingController(
        text: (Hive.box<CategoryModel>('categories')
                    .get(widget.hiveKey)
                    ?.budget ??
                0)
            .toStringAsFixed(0));
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Edit Monthly Budget"),
        content: TextField(
          controller: controller,
          keyboardType: const TextInputType
              .numberWithOptions(decimal: true),
          decoration:
              const InputDecoration(labelText: "New Budget"),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () async {
              final val =
                  double.tryParse(controller.text.trim());
              if (val == null || val <= 0) {
                ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content:
                            Text("Enter a valid amount")));
                return;
              }
              final cat = Hive.box<CategoryModel>(
                      'categories')
                  .get(widget.hiveKey);
              if (cat != null) {
                cat.budget = val;
                await cat.save();
              }
              if (mounted) Navigator.pop(context);
            },
            child: const Text("Save"),
          ),
        ],
      ),
    );
  }
 
  void _showAddTransactionDialog() {
    final amountController = TextEditingController();
    final noteController   = TextEditingController();
    final formKey          = GlobalKey<FormState>();
 
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Add Manual Transaction"),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: amountController,
                keyboardType: const TextInputType
                    .numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                    labelText: "Amount (RS.)"),
                validator: (v) {
                  if (v == null || v.trim().isEmpty)
                    return 'Required';
                  if (double.tryParse(v.trim()) == null)
                    return 'Enter a valid number';
                  return null;
                },
              ),
              const SizedBox(height: 15),
              TextField(
                controller: noteController,
                decoration: const InputDecoration(
                    labelText: "Note (optional)"),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              final amount = double.parse(
                  amountController.text.trim());
              final note =
                  noteController.text.trim().isEmpty
                      ? widget.title
                      : noteController.text.trim();
 
              final txBox =
                  Hive.box<TransactionModel>('transactions');
              await txBox.add(TransactionModel(
                amount:   amount,
                category: widget.title,
                note:     note,
                date:     DateTime.now(),
                isManual: true,   // correctly marked
              ));
 
              final catBox =
                  Hive.box<CategoryModel>('categories');
              final cat = catBox.get(widget.hiveKey);
              if (cat != null) {
                cat.totalSpent += amount;
                await cat.save();
              }
              if (mounted) Navigator.pop(context);
            },
            child: const Text("Add Transaction"),
          ),
        ],
      ),
    );
  }
}
 
// =============================================================================
// TRANSACTION TILE
// =============================================================================
class _TransactionTile extends StatelessWidget {
  final TransactionModel tx;
  final Color color;
  final VoidCallback onDelete;
 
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
    return "${d.day} ${m[d.month - 1]}, ${d.year}";
  }
 
  @override
  Widget build(BuildContext context) {
    return Dismissible(
      key: Key(
          '${tx.date.millisecondsSinceEpoch}_${tx.amount}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 16),
        decoration: BoxDecoration(
          color: Colors.red.shade100,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Icon(Icons.delete_outline,
            color: Colors.red),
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
                        borderRadius:
                            BorderRadius.circular(8),
                      ),
                      child: const Text("manual",
                          style: TextStyle(
                              fontSize: 9,
                              color: Colors.orange,
                              fontWeight:
                                  FontWeight.w700)),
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
            "RS.${tx.amount.toStringAsFixed(0)}",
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