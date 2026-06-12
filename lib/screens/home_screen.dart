import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:hive_flutter/hive_flutter.dart';
import 'package:finly/models/category_model.dart';
import 'package:finly/models/transaction_model.dart';
import 'package:finly/screens/category_detail_screen.dart';
import 'package:finly/screens/new_category_screen.dart';
import 'package:finly/screens/progress_screen.dart';
import 'package:finly/screens/profile_screen.dart';
 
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
const _aiPurple  = Color(0xFF6C63FF);
const _aiPurple2 = Color(0xFF9B8FFF);
 
const _presetColors = [
  0xFF7C3AED, 0xFF10B981, 0xFFEC4899, 0xFFF97316,
  0xFF8B5CF6, 0xFF3B82F6, 0xFFFBBF24, 0xFF06B6D4,
  0xFFEF4444, 0xFF84CC16, 0xFFD946EF, 0xFF0EA5E9,
];
 
class _MiniMsg {
  final String text;
  final bool   isAI;
  const _MiniMsg({required this.text, required this.isAI});
}
 
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}
 
class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  int _selectedIndex = 0;
 
  bool _chatOpen = false;
  final _chatMsgCtrl    = TextEditingController();
  final _chatScrollCtrl = ScrollController();
  final List<_MiniMsg> _chatMessages = [
    const _MiniMsg(
      text: '\u{1F44B} Hi! I can log expenses AND create categories.\n'
            'Try:\n'
            '  "spent 150 on coffee"\n'
            '  "create category Shopping"\n'
            '  "make a category called Date"',
      isAI: true,
    ),
  ];
  bool _chatLoading = false;
  static const _kApiKey = 'YOUR_ANTHROPIC_API_KEY';
 
  late final AnimationController _entranceCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 800))..forward();
  late final Animation<double> _fadeIn = CurvedAnimation(parent: _entranceCtrl, curve: Curves.easeOut);
  late final Animation<Offset> _slideIn = Tween<Offset>(begin: const Offset(0, 0.05), end: Offset.zero).animate(CurvedAnimation(parent: _entranceCtrl, curve: Curves.easeOut));
  late final AnimationController _orbCtrl = AnimationController(vsync: this, duration: const Duration(seconds: 4))..repeat(reverse: true);
  late final AnimationController _pulseCtrl = AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat(reverse: true);
  late final AnimationController _chatPanelCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 280));
  late final Animation<Offset> _chatSlide = Tween<Offset>(begin: const Offset(0, 1), end: Offset.zero).animate(CurvedAnimation(parent: _chatPanelCtrl, curve: Curves.easeOutCubic));
  late final Animation<double> _chatFade = CurvedAnimation(parent: _chatPanelCtrl, curve: Curves.easeOut);
 
  @override
  void dispose() {
    _entranceCtrl.dispose(); _orbCtrl.dispose(); _pulseCtrl.dispose();
    _chatPanelCtrl.dispose(); _chatMsgCtrl.dispose(); _chatScrollCtrl.dispose();
    super.dispose();
  }
 
  void _onItemTapped(int index) => setState(() => _selectedIndex = index);
 
  void _toggleChat() {
    setState(() => _chatOpen = !_chatOpen);
    _chatOpen ? _chatPanelCtrl.forward() : _chatPanelCtrl.reverse();
  }
 
  // ── Category creation ──────────────────────────────────────────────────────
  bool _isCategoryCreateCommand(String text) {
    final l = text.trim().toLowerCase();
    return l.startsWith('create') ||
        l.startsWith('make a category') || l.startsWith('make category') ||
        l.startsWith('new category') || l.startsWith('add category') ||
        l.startsWith('add a category') || l.startsWith('add new category') ||
        RegExp(r'make\s+a\s+(?:new\s+)?categor', caseSensitive: false).hasMatch(l);
  }
 
  Future<bool> _tryCreateCategory(String text) async {
    if (!_isCategoryCreateCommand(text)) return false;
    String rest = text.trim().replaceFirst(
      RegExp(r'^(?:create|add|make|new)\s+(?:a\s+)?(?:new\s+)?categor(?:y|ies)\s*(?:called|named|name[d]?|titled?)?\s*', caseSensitive: false), '').trim();
 
    if (rest.isEmpty) {
      setState(() => _chatMessages.add(const _MiniMsg(text: 'What should I call it? e.g. "create category Gym"', isAI: true)));
      return true;
    }
 
    double budget = 5000;
    final bm = RegExp(r'(\d+(?:\.\d+)?)').firstMatch(rest);
    if (bm != null) { budget = double.parse(bm.group(1)!); rest = rest.replaceFirst(bm.group(0)!, '').trim(); }
 
    String emoji = '';
    for (final r in rest.runes) {
      if (r > 0x2000) { emoji = String.fromCharCode(r); rest = rest.replaceFirst(String.fromCharCode(r), '').trim(); break; }
    }
 
    rest = rest.replaceAll(RegExp(r'\b(?:with|budget|of|rs\.?|inr|rupees?)\b', caseSensitive: false), '').replaceAll(RegExp(r'\s{2,}'), ' ').trim();
    if (rest.isEmpty) {
      setState(() => _chatMessages.add(const _MiniMsg(text: 'Please include a name, e.g. "create category Food"', isAI: true)));
      return true;
    }
 
    final title = '${rest[0].toUpperCase()}${rest.substring(1).toLowerCase()}';
    final catBox = Hive.box<CategoryModel>('categories');
    if (catBox.values.any((c) => c.title.toLowerCase() == title.toLowerCase())) {
      setState(() => _chatMessages.add(_MiniMsg(text: '\u2757 "$title" already exists.', isAI: true)));
      return true;
    }
 
    final colorInt = _presetColors[catBox.length % _presetColors.length];
    await catBox.add(CategoryModel(title: title, emoji: emoji.isNotEmpty ? emoji : '\u{1F4B0}', budget: budget, color: colorInt, totalSpent: 0));
 
    setState(() => _chatMessages.add(_MiniMsg(
      text: '\u{1F195} "$title" ${emoji.isNotEmpty ? emoji : "\u{1F4B0}"} created with \u20B9${budget.toStringAsFixed(0)}/mo budget! Check your home screen.',
      isAI: true,
    )));
    return true;
  }
 
  // ── Expense logging ────────────────────────────────────────────────────────
  Future<bool> _tryLogExpense(String text) async {
    final m = RegExp(
      r'(?:spent|spend|paid|add(?:ed)?|log(?:ged)?)\s+(?:rs\.?|inr|\u20B9)?\s*(\d+(?:\.\d+)?)(?:\s+(?:on|for|to|in))?\s+(.+)|'
      r'(\d+(?:\.\d+)?)\s+(?:on|for)\s+(.+)|'
      r'^([a-z][a-z\s]+?)\s+(\d+(?:\.\d+)?)$|'
      r'^(\d+(?:\.\d+)?)\s+([a-z].+)$',
      caseSensitive: false,
    ).firstMatch(text.toLowerCase());
    if (m == null) return false;
 
    double? amount; String? hint;
    if (m.group(1) != null) { amount = double.tryParse(m.group(1)!); hint = m.group(2); }
    else if (m.group(3) != null) { amount = double.tryParse(m.group(3)!); hint = m.group(4); }
    else if (m.group(5) != null) { amount = double.tryParse(m.group(6)!); hint = m.group(5); }
    else if (m.group(7) != null) { amount = double.tryParse(m.group(7)!); hint = m.group(8); }
 
    if (amount == null || amount <= 0 || hint == null) return false;
 
    final catBox = Hive.box<CategoryModel>('categories');
    if (catBox.isEmpty) {
      setState(() => _chatMessages.add(const _MiniMsg(text: 'No categories yet! Try: "create category Food" \u{1F355}', isAI: true)));
      return true;
    }
 
    final h = hint.toLowerCase().trim();
    CategoryModel? matched;
    for (final cat in catBox.values) {
      if (cat.title.toLowerCase() == h || h.contains(cat.title.toLowerCase()) || cat.title.toLowerCase().contains(h)) { matched = cat; break; }
    }
    matched ??= catBox.values.first;
 
    await Hive.box<TransactionModel>('transactions').add(TransactionModel(amount: amount, category: matched.title, note: hint.trim(), date: DateTime.now(), isManual: true));
    matched.totalSpent += amount;
    await matched.save();
 
    setState(() => _chatMessages.add(_MiniMsg(text: '\u2705 \u20B9${amount!.toStringAsFixed(0)} logged to ${matched!.emoji} ${matched.title}!', isAI: true)));
    return true;
  }
 
  // ── Main send ──────────────────────────────────────────────────────────────
  Future<void> _chatSend() async {
    final text = _chatMsgCtrl.text.trim();
    if (text.isEmpty || _chatLoading) return;
    setState(() { _chatMessages.add(_MiniMsg(text: text, isAI: false)); _chatLoading = true; _chatMsgCtrl.clear(); });
    _chatScrollToBottom();
    try {
      if (await _tryCreateCategory(text)) return;
      if (await _tryLogExpense(text)) return;
      await _callClaudeApi(text);
    } catch (_) {
      setState(() => _chatMessages.add(const _MiniMsg(text: 'Something went wrong.', isAI: true)));
    } finally {
      setState(() => _chatLoading = false);
      _chatScrollToBottom();
    }
  }
 
  Future<void> _callClaudeApi(String text) async {
    final catBox = Hive.box<CategoryModel>('categories');
    final ctx = catBox.isEmpty ? 'No categories yet.' : catBox.values.map((c) => '${c.title}: \u20B9${c.totalSpent.toStringAsFixed(0)} of \u20B9${c.budget.toStringAsFixed(0)}').join(', ');
    final resp = await http.post(Uri.parse('https://api.anthropic.com/v1/messages'),
      headers: {'Content-Type': 'application/json', 'x-api-key': _kApiKey, 'anthropic-version': '2023-06-01'},
      body: jsonEncode({'model': 'claude-haiku-4-5-20251001', 'max_tokens': 256,
        'system': 'You are Finly AI, a concise finance assistant. User categories: $ctx. Reply in 1-2 short sentences. Use \u20B9 for currency.',
        'messages': [{'role': 'user', 'content': text}]}));
    if (resp.statusCode == 200) {
      final body = jsonDecode(resp.body) as Map<String, dynamic>;
      final reply = ((body['content'] as List).cast<Map<String, dynamic>>()).firstWhere((b) => b['type'] == 'text', orElse: () => {})['text'] as String? ?? 'Sorry.';
      setState(() => _chatMessages.add(_MiniMsg(text: reply.trim(), isAI: true)));
    } else {
      setState(() => _chatMessages.add(const _MiniMsg(text: 'Check your API key or connection.', isAI: true)));
    }
  }
 
  void _chatScrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_chatScrollCtrl.hasClients) _chatScrollCtrl.animateTo(_chatScrollCtrl.position.maxScrollExtent, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    });
  }
 
  Future<void> _openNewCategoryScreen() async {
    final int? newKey = await Navigator.push<int>(context, PageRouteBuilder(
      pageBuilder: (_, a, __) => const NewCategoryScreen(),
      transitionsBuilder: (_, a, __, child) => SlideTransition(position: Tween<Offset>(begin: const Offset(0, 1), end: Offset.zero).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)), child: child),
      transitionDuration: const Duration(milliseconds: 400),
    ));
    if (newKey != null && mounted) {
      final newCat = Hive.box<CategoryModel>('categories').get(newKey);
      if (newCat != null) Navigator.push(context, _fadeRoute(CategoryDetailScreen(title: newCat.title, emoji: newCat.emoji, color1: Color(newCat.color), color2: Color(newCat.color).withOpacity(0.7), hiveKey: newKey)));
    }
  }
 
  PageRoute _fadeRoute(Widget page) => PageRouteBuilder(pageBuilder: (_, a, __) => page, transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child), transitionDuration: const Duration(milliseconds: 300));
 
  void _showQuickPay(CategoryModel cat, int hiveKey) {
    final color = Color(cat.color);
    final ac = TextEditingController(); final nc = TextEditingController(); final fk = GlobalKey<FormState>();
    showModalBottomSheet(context: context, isScrollControlled: true, backgroundColor: Colors.transparent, builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
      child: Container(decoration: const BoxDecoration(color: _surface, borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
        child: Form(key: fk, child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 38, height: 4, decoration: BoxDecoration(color: _border, borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 22),
          Container(width: 60, height: 60, decoration: BoxDecoration(color: color.withOpacity(0.15), borderRadius: BorderRadius.circular(18), border: Border.all(color: color.withOpacity(0.35), width: 1.5)), child: Center(child: Text(cat.emoji, style: const TextStyle(fontSize: 28)))),
          const SizedBox(height: 12),
          const Text('Quick Pay', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: _textPri)),
          const SizedBox(height: 2),
          Text(cat.title, style: const TextStyle(color: _textSec, fontSize: 13)),
          const SizedBox(height: 22),
          TextFormField(controller: ac, keyboardType: const TextInputType.numberWithOptions(decimal: true), style: const TextStyle(color: _textPri, fontSize: 15), decoration: _fieldDeco('Amount (\u20B9)', color), validator: (v) { if (v == null || v.trim().isEmpty) return 'Enter an amount'; if (double.tryParse(v.trim()) == null) return 'Enter a valid number'; return null; }),
          const SizedBox(height: 12),
          TextField(controller: nc, style: const TextStyle(color: _textPri, fontSize: 15), decoration: _fieldDeco('Note (Optional)', color)),
          const SizedBox(height: 22),
          Row(children: [
            Expanded(child: OutlinedButton(style: OutlinedButton.styleFrom(side: const BorderSide(color: _border, width: 1.5), padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))), onPressed: () => Navigator.pop(ctx), child: const Text('Cancel', style: TextStyle(color: _textSec, fontWeight: FontWeight.w600)))),
            const SizedBox(width: 12),
            Expanded(child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: color, padding: const EdgeInsets.symmetric(vertical: 14), elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
              onPressed: () async {
                if (!fk.currentState!.validate()) return;
                final amount = double.parse(ac.text.trim());
                final note = nc.text.trim().isEmpty ? cat.title : nc.text.trim();
                await Hive.box<TransactionModel>('transactions').add(TransactionModel(amount: amount, category: cat.title, note: note, date: DateTime.now(), isManual: true));
                final catModel = Hive.box<CategoryModel>('categories').get(hiveKey);
                if (catModel != null) { catModel.totalSpent += amount; await catModel.save(); }
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('\u20B9${amount.toStringAsFixed(0)} added to ${cat.title}'), backgroundColor: color, behavior: SnackBarBehavior.floating, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))));
              },
              child: const Text('Add Expense', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)))),
          ]),
        ])),
      ),
    ));
  }
 
  InputDecoration _fieldDeco(String label, Color accent) => InputDecoration(
    labelText: label, labelStyle: const TextStyle(color: _textSec), filled: true, fillColor: _bg,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: _border)),
    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: _border, width: 1.2)),
    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: accent, width: 1.8)),
    errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: _raspberry, width: 1.2)),
    focusedErrorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: _raspberry, width: 1.8)),
  );
 
  Color _barColor(double p) { if (p >= 1.0) return _raspberry; if (p >= 0.75) return const Color(0xFFFFB347); return _blueberry; }
 
  Widget _buildCategoryCard(CategoryModel cat, int index, int hiveKey) {
    final color = Color(cat.color); final spent = cat.totalSpent; final budget = cat.budget;
    final percent = budget > 0 ? (spent / budget).clamp(0.0, 1.0) : 0.0; final pct = (percent * 100).round();
    return TweenAnimationBuilder<double>(tween: Tween(begin: 0, end: 1), duration: Duration(milliseconds: 350 + index * 70), curve: Curves.easeOutBack,
      builder: (_, v, child) => Opacity(opacity: v.clamp(0.0, 1.0), child: Transform.translate(offset: Offset(0, 20 * (1 - v)), child: child)),
      child: _CardInner(cat: cat, color: color, spent: spent, budget: budget, percent: percent, pct: pct, barColor: _barColor(percent),
        onTap: () => Navigator.push(context, _fadeRoute(CategoryDetailScreen(title: cat.title, emoji: cat.emoji, color1: color, color2: color.withOpacity(0.7), hiveKey: hiveKey))),
        onLongPress: () => _showQuickPay(cat, hiveKey)));
  }
 
  Widget _summaryRow(List<CategoryModel> cats) {
    final tb = cats.fold(0.0, (s, c) => s + c.budget); final ts = cats.fold(0.0, (s, c) => s + c.totalSpent);
    return Row(children: [
      _SummaryChip(label: 'Budget', value: '\u20B9${_fmt(tb)}', color: _blueberry),
      const SizedBox(width: 10),
      _SummaryChip(label: 'Spent', value: '\u20B9${_fmt(ts)}', color: _raspberry),
      const SizedBox(width: 10),
      _SummaryChip(label: 'Left', value: '\u20B9${_fmt(tb - ts)}', color: _lemon, textColor: const Color(0xFF7A7830)),
    ]);
  }
 
  String _fmt(double v) => v >= 1000 ? '${(v / 1000).toStringAsFixed(1)}k' : v.toStringAsFixed(0);
 
  Widget _homeContent() {
    return SafeArea(child: FadeTransition(opacity: _fadeIn, child: SlideTransition(position: _slideIn, child: SingleChildScrollView(padding: const EdgeInsets.symmetric(horizontal: 18), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SizedBox(height: 20), _AnimatedHeader(orbCtrl: _orbCtrl), const SizedBox(height: 20),
      ValueListenableBuilder(valueListenable: Hive.box<CategoryModel>('categories').listenable(), builder: (_, Box<CategoryModel> box, __) {
        final cats = box.values.toList();
        if (cats.isEmpty) return _EmptyState(onAdd: _openNewCategoryScreen);
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _summaryRow(cats), const SizedBox(height: 20),
          const Text('Categories', style: TextStyle(color: _textPri, fontSize: 17, fontWeight: FontWeight.w800, letterSpacing: 0.2)),
          const SizedBox(height: 14),
          GridView.builder(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), itemCount: cats.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 14, mainAxisSpacing: 14, childAspectRatio: 0.88),
            itemBuilder: (_, i) { final key = box.keyAt(i) as int; return _buildCategoryCard(cats[i], i, key); }),
        ]);
      }),
      const SizedBox(height: 20), _AddButton(onTap: _openNewCategoryScreen), const SizedBox(height: 100),
    ])))));
  }
 
  Widget _buildChatPanel() {
    return Positioned(bottom: 90, right: 16, width: 320, child: FadeTransition(opacity: _chatFade, child: SlideTransition(position: _chatSlide, child: Container(height: 400,
      decoration: BoxDecoration(color: _surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: _aiPurple.withOpacity(0.15), width: 1.2),
        boxShadow: [BoxShadow(color: _aiPurple.withOpacity(0.22), blurRadius: 28, offset: const Offset(0, 8))]),
      child: Column(children: [
        // Header
        Container(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: const BoxDecoration(gradient: LinearGradient(colors: [_aiPurple, _aiPurple2], begin: Alignment.centerLeft, end: Alignment.centerRight), borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
          child: Row(children: [
            Container(width: 28, height: 28, decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), shape: BoxShape.circle), child: const Center(child: Text('\u{1F916}', style: TextStyle(fontSize: 14)))),
            const SizedBox(width: 8),
            const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Finly AI', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
              Text('Expenses & categories', style: TextStyle(color: Colors.white70, fontSize: 10)),
            ])),
            GestureDetector(onTap: _toggleChat, child: Container(width: 26, height: 26, decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), shape: BoxShape.circle), child: const Icon(Icons.close, color: Colors.white, size: 14))),
          ])),
        // Messages
        Expanded(child: ListView.builder(controller: _chatScrollCtrl, padding: const EdgeInsets.all(12), itemCount: _chatMessages.length + (_chatLoading ? 1 : 0), itemBuilder: (_, i) {
          if (_chatLoading && i == _chatMessages.length) return Align(alignment: Alignment.centerLeft, child: Container(margin: const EdgeInsets.only(bottom: 6), padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), decoration: BoxDecoration(color: _aiPurple.withOpacity(0.08), borderRadius: BorderRadius.circular(12)), child: SizedBox(width: 28, height: 14, child: LinearProgressIndicator(backgroundColor: _aiPurple.withOpacity(0.2), valueColor: const AlwaysStoppedAnimation(_aiPurple)))));
          final msg = _chatMessages[i];
          return Align(alignment: msg.isAI ? Alignment.centerLeft : Alignment.centerRight,
            child: Container(margin: const EdgeInsets.only(bottom: 6), padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), constraints: const BoxConstraints(maxWidth: 240),
              decoration: BoxDecoration(color: msg.isAI ? _aiPurple.withOpacity(0.08) : _aiPurple.withOpacity(0.85), borderRadius: BorderRadius.only(topLeft: const Radius.circular(12), topRight: const Radius.circular(12), bottomLeft: Radius.circular(msg.isAI ? 2 : 12), bottomRight: Radius.circular(msg.isAI ? 12 : 2))),
              child: Text(msg.text, style: TextStyle(color: msg.isAI ? _textPri : Colors.white, fontSize: 12, height: 1.4))));
        })),
        // Input
        Container(padding: const EdgeInsets.fromLTRB(12, 8, 12, 12), decoration: BoxDecoration(border: Border(top: BorderSide(color: _border, width: 1))),
          child: Row(children: [
            Expanded(child: TextField(controller: _chatMsgCtrl, style: const TextStyle(fontSize: 13, color: _textPri), onSubmitted: (_) => _chatSend(), textInputAction: TextInputAction.send,
              decoration: InputDecoration(hintText: '"spent 50 on food" or "create category Gym"', hintStyle: const TextStyle(color: _textSec, fontSize: 11), filled: true, fillColor: _bg, contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9), border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none)))),
            const SizedBox(width: 8),
            GestureDetector(onTap: _chatLoading ? null : _chatSend, child: Container(width: 34, height: 34,
              decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: _chatLoading ? [Colors.grey.shade400, Colors.grey.shade400] : [_aiPurple, _aiPurple2])),
              child: const Icon(Icons.send_rounded, color: Colors.white, size: 15))),
          ])),
      ])))));
  }
 
  @override
  Widget build(BuildContext context) {
    final screens = [_homeContent(), const ProgressScreen(), const ProfileScreen()];
    return Scaffold(backgroundColor: _bg, body: Stack(children: [
      AnimatedSwitcher(duration: const Duration(milliseconds: 260), child: KeyedSubtree(key: ValueKey(_selectedIndex), child: screens[_selectedIndex])),
      if (_chatOpen) _buildChatPanel(),
    ]),
    floatingActionButton: AnimatedBuilder(animation: _pulseCtrl, builder: (_, __) => GestureDetector(onTap: _toggleChat, child: Stack(alignment: Alignment.center, children: [
      Transform.scale(scale: _chatOpen ? 1.0 : 1.0 + 0.12 * _pulseCtrl.value, child: Container(width: 62, height: 62, decoration: BoxDecoration(shape: BoxShape.circle, color: _chatOpen ? _aiPurple.withOpacity(0.15) : _aiPurple.withOpacity(0.2 + 0.1 * _pulseCtrl.value)))),
      Container(width: 52, height: 52, decoration: BoxDecoration(shape: BoxShape.circle, gradient: const LinearGradient(colors: [_aiPurple, _aiPurple2], begin: Alignment.topLeft, end: Alignment.bottomRight), boxShadow: [BoxShadow(color: _aiPurple.withOpacity(0.45), blurRadius: 16, offset: const Offset(0, 6))]),
        child: Center(child: AnimatedSwitcher(duration: const Duration(milliseconds: 200), child: _chatOpen ? const Icon(Icons.close, key: ValueKey('close'), color: Colors.white, size: 22) : const Text('\u{1F916}', key: ValueKey('robot'), style: TextStyle(fontSize: 22))))),
    ]))),
    bottomNavigationBar: _BottomBar(selectedIndex: _selectedIndex, onTap: _onItemTapped));
  }
}
 
class _AnimatedHeader extends StatelessWidget {
  final AnimationController orbCtrl;
  const _AnimatedHeader({required this.orbCtrl});
 
  int _computeStreak() {
    try {
      final box = Hive.box<TransactionModel>('transactions');
      if (box.isEmpty) return 0;
      final days = box.values.map((tx) => DateTime(tx.date.year, tx.date.month, tx.date.day)).toSet().toList()..sort((a, b) => b.compareTo(a));
      if (days.isEmpty) return 0;
      final today = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
      if (days.first != today && days.first != today.subtract(const Duration(days: 1))) return 0;
      int streak = 1;
      for (int i = 1; i < days.length; i++) { if (days[i - 1].difference(days[i]).inDays == 1) streak++; else break; }
      return streak;
    } catch (_) { return 0; }
  }
 
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(valueListenable: Hive.box<TransactionModel>('transactions').listenable(), builder: (_, __, ___) {
      final streak = _computeStreak();
      return AnimatedBuilder(animation: orbCtrl, builder: (_, __) {
        final t = orbCtrl.value;
        return Container(padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
          decoration: BoxDecoration(color: _surface, borderRadius: BorderRadius.circular(24), border: Border.all(color: _border, width: 1.2), boxShadow: [BoxShadow(color: _lilac.withOpacity(0.3 + 0.1 * t), blurRadius: 22, offset: const Offset(0, 6))]),
          child: Stack(children: [
            Positioned(right: -8, top: -8, child: Transform.scale(scale: 0.9 + 0.1 * t, child: Container(width: 80, height: 80, decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [_lilac.withOpacity(0.45 + 0.15 * t), Colors.transparent]))))),
            Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                ShaderMask(shaderCallback: (r) => const LinearGradient(colors: [_raspberry, _blueberry]).createShader(r), child: const Text('Finly', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: -0.5))),
                const SizedBox(height: 8),
                Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5), decoration: BoxDecoration(color: _lemon.withOpacity(0.55), borderRadius: BorderRadius.circular(20), border: Border.all(color: _lemon, width: 1.2)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text('\u{1F525}', style: TextStyle(fontSize: 11 + t * 1.5)), const SizedBox(width: 5),
                    Text(streak == 0 ? 'Start a streak!' : '$streak day streak', style: const TextStyle(color: Color(0xFF7A7830), fontSize: 12, fontWeight: FontWeight.w700)),
                  ])),
              ]),
              const Spacer(),
              Container(width: 44, height: 44, decoration: BoxDecoration(shape: BoxShape.circle, gradient: const LinearGradient(colors: [_raspberry, _lilac], begin: Alignment.topLeft, end: Alignment.bottomRight), boxShadow: [BoxShadow(color: _raspberry.withOpacity(0.3 + 0.1 * t), blurRadius: 12, offset: const Offset(0, 4))]),
                child: const Center(child: Text('K', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold)))),
            ]),
          ]));
      });
    });
  }
}
 
class _CardInner extends StatefulWidget {
  final CategoryModel cat; final Color color, barColor; final double spent, budget, percent; final int pct; final VoidCallback onTap, onLongPress;
  const _CardInner({required this.cat, required this.color, required this.barColor, required this.spent, required this.budget, required this.percent, required this.pct, required this.onTap, required this.onLongPress});
  @override State<_CardInner> createState() => _CardInnerState();
}
 
class _CardInnerState extends State<_CardInner> with SingleTickerProviderStateMixin {
  late final AnimationController _press = AnimationController(vsync: this, duration: const Duration(milliseconds: 110), lowerBound: 0.94, upperBound: 1.0)..value = 1.0;
  @override void dispose() { _press.dispose(); super.dispose(); }
  @override Widget build(BuildContext context) {
    final c = widget.color;
    return GestureDetector(onTap: () { _press.reverse().then((_) => _press.forward()); widget.onTap(); }, onLongPress: widget.onLongPress, onTapDown: (_) => _press.reverse(), onTapCancel: () => _press.forward(),
      child: ScaleTransition(scale: _press, child: Container(
        decoration: BoxDecoration(color: _surface, borderRadius: BorderRadius.circular(22), border: Border.all(color: c.withOpacity(0.28), width: 1.3), boxShadow: [BoxShadow(color: c.withOpacity(0.1), blurRadius: 14, offset: const Offset(0, 4))]),
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Container(width: 44, height: 44, decoration: BoxDecoration(color: c.withOpacity(0.13), borderRadius: BorderRadius.circular(13), border: Border.all(color: c.withOpacity(0.22))), child: Center(child: Text(widget.cat.emoji, style: const TextStyle(fontSize: 20)))),
            Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: widget.barColor.withOpacity(0.13), borderRadius: BorderRadius.circular(20), border: Border.all(color: widget.barColor.withOpacity(0.35))), child: Text('${widget.pct}%', style: TextStyle(color: widget.barColor, fontSize: 11, fontWeight: FontWeight.w700))),
          ]),
          const Spacer(),
          Text(widget.cat.title, style: const TextStyle(color: _textSec, fontSize: 12, fontWeight: FontWeight.w500), maxLines: 1, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 3),
          Text('\u20B9${widget.spent.toStringAsFixed(0)}', style: const TextStyle(color: _textPri, fontWeight: FontWeight.w800, fontSize: 20)),
          const SizedBox(height: 2),
          Text('of \u20B9${widget.budget.toStringAsFixed(0)}', style: const TextStyle(color: _textSec, fontSize: 11)),
          const SizedBox(height: 10),
          ClipRRect(borderRadius: BorderRadius.circular(6), child: TweenAnimationBuilder<double>(tween: Tween(begin: 0, end: widget.percent), duration: const Duration(milliseconds: 700), curve: Curves.easeOutCubic,
            builder: (_, v, __) => LinearProgressIndicator(value: v, minHeight: 5, backgroundColor: _border, valueColor: AlwaysStoppedAnimation<Color>(widget.barColor)))),
        ]))));
  }
}
 
class _SummaryChip extends StatelessWidget {
  final String label, value; final Color color; final Color? textColor;
  const _SummaryChip({required this.label, required this.value, required this.color, this.textColor});
  @override Widget build(BuildContext context) => Expanded(child: Container(
    padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 12),
    decoration: BoxDecoration(color: color.withOpacity(0.18), borderRadius: BorderRadius.circular(16), border: Border.all(color: color.withOpacity(0.4), width: 1.1)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: TextStyle(color: (textColor ?? color).withOpacity(0.8), fontSize: 10, fontWeight: FontWeight.w600, letterSpacing: 0.4)),
      const SizedBox(height: 4),
      Text(value, style: TextStyle(color: textColor ?? _textPri, fontSize: 15, fontWeight: FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis),
    ])));
}
 
class _EmptyState extends StatelessWidget {
  final VoidCallback onAdd; const _EmptyState({required this.onAdd});
  @override Widget build(BuildContext context) => Padding(padding: const EdgeInsets.symmetric(vertical: 60), child: Center(child: Column(children: [
    Container(width: 84, height: 84, decoration: BoxDecoration(color: _lilac.withOpacity(0.3), shape: BoxShape.circle, border: Border.all(color: _lilac, width: 1.5)), child: const Center(child: Text('\u{1F4B8}', style: TextStyle(fontSize: 36)))),
    const SizedBox(height: 18), const Text('No categories yet', style: TextStyle(color: _textPri, fontSize: 17, fontWeight: FontWeight.w700)),
    const SizedBox(height: 6), const Text('Tap below to create your first one', style: TextStyle(color: _textSec, fontSize: 13)),
  ])));
}
 
class _AddButton extends StatefulWidget {
  final VoidCallback onTap; const _AddButton({required this.onTap});
  @override State<_AddButton> createState() => _AddButtonState();
}
class _AddButtonState extends State<_AddButton> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 120), lowerBound: 0.96, upperBound: 1.0)..value = 1.0;
  @override void dispose() { _ctrl.dispose(); super.dispose(); }
  @override Widget build(BuildContext context) => GestureDetector(onTap: () { _ctrl.reverse().then((_) => _ctrl.forward()); widget.onTap(); }, onTapDown: (_) => _ctrl.reverse(), onTapCancel: () => _ctrl.forward(),
    child: ScaleTransition(scale: _ctrl, child: Container(width: double.infinity, padding: const EdgeInsets.symmetric(vertical: 17),
      decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF56CFB2), Color(0xFF36B39A)], begin: Alignment.centerLeft, end: Alignment.centerRight), borderRadius: BorderRadius.circular(20), boxShadow: [BoxShadow(color: _mint.withOpacity(0.38), blurRadius: 18, offset: const Offset(0, 7))]),
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Container(width: 24, height: 24, decoration: BoxDecoration(color: Colors.white.withOpacity(0.25), shape: BoxShape.circle), child: const Icon(Icons.add, color: Colors.white, size: 17)),
        const SizedBox(width: 10), const Text('Add Category', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15, letterSpacing: 0.2)),
      ]))));
}
 
class _BottomBar extends StatelessWidget {
  final int selectedIndex; final ValueChanged<int> onTap;
  const _BottomBar({required this.selectedIndex, required this.onTap});
  static const _items = [(Icons.home_rounded, Icons.home_outlined, 'Home'), (Icons.show_chart_rounded, Icons.show_chart, 'Progress'), (Icons.person_rounded, Icons.person_outline, 'Profile')];
  @override Widget build(BuildContext context) => Container(decoration: BoxDecoration(color: _surface, border: Border(top: BorderSide(color: _border, width: 1.2)), boxShadow: [BoxShadow(color: _lilac.withOpacity(0.18), blurRadius: 16, offset: const Offset(0, -3))]),
    child: SafeArea(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6), child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: List.generate(_items.length, (i) {
      final selected = selectedIndex == i; final item = _items[i];
      return GestureDetector(onTap: () => onTap(i), behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(duration: const Duration(milliseconds: 220), curve: Curves.easeOutCubic, padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 8),
          decoration: BoxDecoration(color: selected ? _raspberry.withOpacity(0.1) : Colors.transparent, borderRadius: BorderRadius.circular(14)),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            AnimatedSwitcher(duration: const Duration(milliseconds: 180), child: Icon(selected ? item.$1 : item.$2, key: ValueKey(selected), color: selected ? _raspberry : _textSec, size: 22)),
            const SizedBox(height: 3),
            AnimatedDefaultTextStyle(duration: const Duration(milliseconds: 180), style: TextStyle(color: selected ? _raspberry : _textSec, fontSize: 10, fontWeight: selected ? FontWeight.w700 : FontWeight.w400), child: Text(item.$3)),
          ])));
    })))));
}
 