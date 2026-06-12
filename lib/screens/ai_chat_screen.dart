import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:hive_flutter/hive_flutter.dart';
import 'package:finly/models/category_model.dart';
import 'package:finly/models/transaction_model.dart';
 
// --- Palette ------------------------------------------------------------------
const _bg        = Color(0xFFF7F4FF);
const _surface   = Color(0xFFFFFFFF);
const _textPri   = Color(0xFF2D2235);
const _textSec   = Color(0xFF9A8FAA);
const _border    = Color(0xFFEDE8F5);
const _aiPurple  = Color(0xFF6C63FF);
const _aiPurple2 = Color(0xFF9B8FFF);
const _mint      = Color(0xFF56CFB2);
 
// Preset colour pool for new categories
const _presetColors = [
  0xFF7C3AED, 0xFF10B981, 0xFFEC4899, 0xFFF97316,
  0xFF8B5CF6, 0xFF3B82F6, 0xFFFBBF24, 0xFF06B6D4,
  0xFFEF4444, 0xFF84CC16, 0xFFD946EF, 0xFF0EA5E9,
];
 
// =============================================================================
// PARSED RESULT TYPES
// =============================================================================
class _ParsedExpense {
  final double amount;
  final String hint;
  final String? noteOverride;
  const _ParsedExpense({
    required this.amount,
    required this.hint,
    this.noteOverride,
  });
}
 
class _ParsedCategory {
  final String title;
  final double budget;
  final String emoji;
  const _ParsedCategory({
    required this.title,
    required this.budget,
    required this.emoji,
  });
}
 
// =============================================================================
// LOCAL PARSER
// =============================================================================
class _LocalParser {
 
  static _ParsedExpense? tryExpense(String text) {
    final t = text.trim().toLowerCase();
 
    final addTo = RegExp(
      r'^(?:add|put|log|deposit|record)\s+'
      r'(?:rs\.?|inr|rupees?)?\s*'
      r'(\d+(?:\.\d+)?)'
      r'\s+(?:to|in|into|for|under)\s+'
      r'(.+)$',
      caseSensitive: false,
    ).firstMatch(t);
    if (addTo != null) {
      return _ParsedExpense(
        amount: double.parse(addTo.group(1)!),
        hint:   addTo.group(2)!.trim(),
        noteOverride: 'Manual entry',
      );
    }
 
    final numTo = RegExp(
      r'^(?:rs\.?|inr|rupees?)?\s*'
      r'(\d+(?:\.\d+)?)'
      r'\s+(?:to|in|into)\s+'
      r'(.+)$',
      caseSensitive: false,
    ).firstMatch(t);
    if (numTo != null) {
      return _ParsedExpense(
        amount: double.parse(numTo.group(1)!),
        hint:   numTo.group(2)!.trim(),
        noteOverride: 'Manual entry',
      );
    }
 
    final spentOn = RegExp(
      r'(?:i\s+)?(?:spent?|spend|spending|paid?|pay|bought|added?|log(?:ged)?)\s+'
      r'(?:rs\.?|inr|rupees?)?\s*'
      r'(\d+(?:\.\d+)?)'
      r'(?:\s+(?:on|for|in|to|at))?\s+'
      r'(.+)',
      caseSensitive: false,
    ).firstMatch(t);
    if (spentOn != null) {
      return _ParsedExpense(amount: double.parse(spentOn.group(1)!), hint: spentOn.group(2)!.trim());
    }
 
    final amountOn = RegExp(
      r'^(?:rs\.?|inr|rupees?)?\s*'
      r'(\d+(?:\.\d+)?)'
      r'\s+(?:on|for|at)\s+'
      r'(.+)$',
      caseSensitive: false,
    ).firstMatch(t);
    if (amountOn != null) {
      return _ParsedExpense(
        amount: double.parse(amountOn.group(1)!),
        hint:   amountOn.group(2)!.trim(),
      );
    }
 
    final wordAmount = RegExp(
      r'^([a-z][a-z\s]*?)\s+(?:rs\.?|inr|rupees?)?\s*(\d+(?:\.\d+)?)$',
      caseSensitive: false,
    ).firstMatch(t);
    if (wordAmount != null) {
      return _ParsedExpense(
        amount: double.parse(wordAmount.group(2)!),
        hint:   wordAmount.group(1)!.trim(),
      );
    }
 
    final amountWord = RegExp(
      r'^(?:rs\.?|inr|rupees?)?\s*(\d+(?:\.\d+)?)\s+([a-z].*)$',
      caseSensitive: false,
    ).firstMatch(t);
    if (amountWord != null) {
      return _ParsedExpense(
        amount: double.parse(amountWord.group(1)!),
        hint:   amountWord.group(2)!.trim(),
      );
    }
 
    return null;
  }
 
  // ---------------------------------------------------------------------------
  // tryCategory -- handles natural chat phrases like:
  //   "make a category called Date"
  //   "create a new category named Gym with 2000 budget"
  //   "add category Travel 8000"
  //   "new category Food 🍕 5000"
  // ---------------------------------------------------------------------------
  static _ParsedCategory? tryCategory(String text) {
    final lower = text.trim().toLowerCase();
 
    // Natural language patterns first
    final namedPattern = RegExp(
      r'(?:make|create|add|new)\s+(?:a\s+)?(?:new\s+)?categor(?:y|ies)\s+'
      r'(?:called|named|name[d]?|titled?)?\s*'
      r'(.+)',
      caseSensitive: false,
    ).firstMatch(lower);
 
    if (namedPattern != null) {
      String rest = namedPattern.group(1)!.trim();
      return _extractCategoryParts(rest, text);
    }
 
    // Fallback: keyword-prefixed commands
    final keywords = [
      'create', 'add category', 'new category', 'make a',
      'make category', 'add a category', 'add new',
    ];
    if (!keywords.any((k) => lower.startsWith(k))) return null;
 
    String rest = text.trim();
    for (final k in keywords) {
      if (lower.startsWith(k)) {
        rest = text.trim().substring(k.length).trim();
        break;
      }
    }
    rest = rest.replaceFirst(
        RegExp(r'\bcategory\b', caseSensitive: false), '').trim();
 
    if (rest.isEmpty) return null;
    return _extractCategoryParts(rest, text);
  }
 
  static _ParsedCategory? _extractCategoryParts(String rest, String originalText) {
    if (rest.isEmpty) return null;
 
    double budget = 5000;
    final budgetMatch = RegExp(r'(\d+(?:\.\d+)?)').firstMatch(rest);
    if (budgetMatch != null) {
      budget = double.parse(budgetMatch.group(1)!);
      rest   = rest.replaceFirst(budgetMatch.group(0)!, '').trim();
    }
 
    // Extract emoji -- any char with codepoint > 0x2000
    String emoji = '';
    for (final rune in rest.runes) {
      if (rune > 0x2000) {
        emoji = String.fromCharCode(rune);
        rest  = rest.replaceFirst(String.fromCharCode(rune), '').trim();
        break;
      }
    }
 
    // Clean up filler words from the title
    rest = rest
        .replaceAll(RegExp(r'\b(?:with|budget|of|rs\.?|inr|rupees?)\b', caseSensitive: false), '')
        .replaceAll(RegExp(r'\s{2,}'), ' ')
        .trim();
 
    if (rest.isEmpty) return null;
 
    return _ParsedCategory(
      title:  '${rest[0].toUpperCase()}${rest.substring(1).toLowerCase()}',
      budget: budget,
      emoji:  emoji,
    );
  }
 
  static CategoryModel? matchCategory(
      String hint, Iterable<CategoryModel> cats) {
    if (cats.isEmpty) return null;
    final h = hint.toLowerCase().trim();
 
    for (final cat in cats) {
      if (cat.title.toLowerCase() == h) return cat;
    }
    for (final cat in cats) {
      if (h.contains(cat.title.toLowerCase())) return cat;
    }
    for (final cat in cats) {
      if (cat.title.toLowerCase().contains(h)) return cat;
    }
    final hWords = h.split(RegExp(r'\s+'));
    CategoryModel? best;
    int bestScore = 0;
    for (final cat in cats) {
      final cWords = cat.title.toLowerCase().split(RegExp(r'\s+'));
      final score  = hWords.where((w) => cWords.contains(w)).length;
      if (score > bestScore) {
        bestScore = score;
        best      = cat;
      }
    }
    return bestScore > 0 ? best : null;
  }
}
 
// =============================================================================
// SCREEN
// =============================================================================
class AIChatScreen extends StatefulWidget {
  const AIChatScreen({super.key});
 
  @override
  State<AIChatScreen> createState() => _AIChatScreenState();
}
 
class _AIChatScreenState extends State<AIChatScreen> {
  final _msgCtrl    = TextEditingController();
  final _scrollCtrl = ScrollController();
 
  final List<_ChatMsg> _messages = [
    _ChatMsg(
      text: '👋 Hi! I\'m your Finly AI assistant.\n\n'
          'To log an expense:\n'
          '  add 200 to Food\n'
          '  spent 500 on travel\n'
          '  chai 30\n\n'
          'To create a category:\n'
          '  make a category called Date\n'
          '  create Gym category with 2000 budget\n\n'
          'I save everything instantly ⚡',
      isAI: true,
    ),
  ];
 
  double? _pendingAmount;
  String? _pendingNote;
 
  final List<Map<String, dynamic>> _apiHistory = [];
  bool _loading = false;
 
  static const _kApiKey = 'YOUR_ANTHROPIC_API_KEY';
 
  @override
  void dispose() {
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }
 
  // --- Tool definitions for Claude ------------------------------------------
  static const List<Map<String, dynamic>> _tools = [
    {
      'name': 'add_expense',
      'description':
          'Log a new expense to an existing category. '
          'Sets isManual=true so it shows as a manual entry. '
          'Call this whenever the user says they spent money.',
      'input_schema': {
        'type': 'object',
        'properties': {
          'category': {
            'type': 'string',
            'description': 'Category title (case-insensitive match).',
          },
          'amount': {
            'type': 'number',
            'description': 'Amount in rupees. Must be positive.',
          },
          'note': {
            'type': 'string',
            'description': 'Short description of the purchase.',
          },
        },
        'required': ['category', 'amount', 'note'],
      },
    },
    {
      'name': 'create_category',
      'description':
          'Create a brand-new spending category. '
          'Call this whenever the user asks to make/create/add a new category.',
      'input_schema': {
        'type': 'object',
        'properties': {
          'title':     {'type': 'string', 'description': 'Category name, e.g. "Date" or "Gym"'},
          'budget':    {'type': 'number', 'description': 'Monthly budget in rupees. Default 5000 if not specified.'},
          'emoji':     {'type': 'string', 'description': 'A single emoji that suits the category.'},
          'color_hex': {'type': 'string', 'description': 'Hex color code, e.g. #EC4899'},
        },
        'required': ['title', 'budget', 'emoji', 'color_hex'],
      },
    },
    {
      'name': 'get_spending_summary',
      'description':
          'Returns live spending data. Call before answering '
          'any question about totals, budgets, or categories.',
      'input_schema': {
        'type': 'object',
        'properties': {},
        'required': [],
      },
    },
  ];
 
  // --- Financial context ---------------------------------------------------
  String _buildFinancialContext() {
    try {
      final catBox = Hive.box<CategoryModel>('categories');
      final txBox  = Hive.box<TransactionModel>('transactions');
 
      final totalBudget =
          catBox.values.fold<double>(0, (s, c) => s + c.budget);
      final totalSpent  =
          catBox.values.fold<double>(0, (s, c) => s + c.totalSpent);
 
      final catLines = catBox.isEmpty
          ? '  (no categories yet)'
          : catBox.values
              .map((c) =>
                  '  - "${c.title}" ${c.emoji}: '
                  'RS.${c.totalSpent.toStringAsFixed(0)} of '
                  'RS.${c.budget.toStringAsFixed(0)}')
              .join('\n');
 
      final recentTxs = txBox.values.toList()
        ..sort((a, b) => b.date.compareTo(a.date));
      final txLines = recentTxs.isEmpty
          ? '  (none yet)'
          : recentTxs
              .take(5)
              .map((tx) =>
                  '  - ${tx.category}: RS.${tx.amount.toStringAsFixed(0)}'
                  ' "${tx.note}"')
              .join('\n');
 
      return '=== FINLY DATA ===\n'
          'Budget: RS.${totalBudget.toStringAsFixed(0)}  '
          'Spent: RS.${totalSpent.toStringAsFixed(0)}  '
          'Left: RS.${(totalBudget - totalSpent).toStringAsFixed(0)}\n'
          'Categories:\n$catLines\n'
          'Recent:\n$txLines\n'
          '=================';
    } catch (_) {
      return '=== No data yet ===';
    }
  }
 
  // =========================================================================
  // CORE: save a transaction
  // =========================================================================
  Future<_SaveResult> _saveManualEntry({
    required CategoryModel cat,
    required double amount,
    required String note,
  }) async {
    await Hive.box<TransactionModel>('transactions').add(
      TransactionModel(
        amount:   amount,
        category: cat.title,
        note:     note.trim().isEmpty ? cat.title : note.trim(),
        date:     DateTime.now(),
        isManual: true,
      ),
    );
    cat.totalSpent += amount;
    await cat.save();
 
    final pct = cat.budget > 0 ? cat.totalSpent / cat.budget : 0.0;
    String? warning;
    if (cat.budget > 0) {
      if (pct >= 1.0) {
        warning = '⚠️ ${cat.title} is now over budget!';
      } else if (pct >= 0.80) {
        warning = '${cat.title} is at ${(pct * 100).round()}% of budget.';
      }
    }
 
    return _SaveResult(cat: cat, amount: amount, warning: warning);
  }
 
  // --- Execute tool ---------------------------------------------------------
  Future<_ToolResult> _executeTool(
      String name, Map<String, dynamic> input) async {
    if (name == 'add_expense') {
      final rawCat = input['category'] as String? ?? '';
      final amount = (input['amount'] as num?)?.toDouble() ?? 0;
      final note   = input['note'] as String? ?? '';
 
      if (amount <= 0) {
        return _ToolResult(success: false,
            apiText: 'ERROR: amount must be positive.');
      }
      final catBox = Hive.box<CategoryModel>('categories');
      if (catBox.isEmpty) {
        return _ToolResult(success: false,
            apiText: 'ERROR: no categories exist.');
      }
      final cat = _LocalParser.matchCategory(rawCat, catBox.values);
      if (cat == null) {
        final names = catBox.values.map((c) => '"${c.title}"').join(', ');
        return _ToolResult(success: false,
            apiText: 'ERROR: no match for "$rawCat". Available: $names');
      }
 
      final res = await _saveManualEntry(
          cat: cat, amount: amount, note: note.isEmpty ? cat.title : note);
 
      return _ToolResult(
        success:    true,
        apiText:    'SAVED RS.${amount.toStringAsFixed(0)} to "${cat.title}". '
            'Total: RS.${cat.totalSpent.toStringAsFixed(0)}/'
            'RS.${cat.budget.toStringAsFixed(0)}.',
        actionChip: '✅ RS.${amount.toStringAsFixed(0)} '
            '→ ${cat.emoji} ${cat.title}',
        warning:    res.warning,
      );
    }
 
    if (name == 'create_category') {
      return _doCreateCategory(
        title:    input['title']     as String? ?? '',
        budget:   (input['budget']  as num?)?.toDouble() ?? 5000,
        emoji:    input['emoji']    as String? ?? '',
        colorHex: input['color_hex'] as String? ?? '',
      );
    }
 
    if (name == 'get_spending_summary') {
      return _ToolResult(success: true, apiText: _buildFinancialContext());
    }
 
    return _ToolResult(success: false, apiText: 'Unknown tool "$name".');
  }
 
  Future<_ToolResult> _doCreateCategory({
    required String title,
    required double budget,
    required String emoji,
    required String colorHex,
  }) async {
    if (title.isEmpty) {
      return _ToolResult(success: false,
          apiText: 'ERROR: title cannot be empty.');
    }
    final catBox = Hive.box<CategoryModel>('categories');
    if (catBox.values.any(
        (c) => c.title.toLowerCase() == title.toLowerCase())) {
      return _ToolResult(success: false,
          apiText: 'ERROR: "$title" already exists.');
    }
 
    int colorInt;
    try {
      final hex = colorHex.replaceAll('#', '').replaceAll('0x', '');
      colorInt  = int.parse('FF${hex.padLeft(6, '0')}', radix: 16);
    } catch (_) {
      colorInt = _presetColors[catBox.length % _presetColors.length];
    }
 
    final safeEmoji = emoji.isNotEmpty ? emoji : '💰';
    await catBox.add(CategoryModel(
      title: title, emoji: safeEmoji,
      budget: budget, color: colorInt, totalSpent: 0,
    ));
 
    return _ToolResult(
      success:    true,
      apiText:    'CREATED "$title" $safeEmoji RS.${budget.toStringAsFixed(0)}/mo.',
      actionChip: '🆕 $safeEmoji $title '
          '(RS.${budget.toStringAsFixed(0)}/mo)',
    );
  }
 
  // =========================================================================
  // SEND MESSAGE
  // =========================================================================
  Future<void> _sendMessage() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty || _loading) return;
 
    setState(() {
      _messages.add(_ChatMsg(text: text, isAI: false));
      _loading = true;
      _msgCtrl.clear();
    });
    _scrollToBottom();
 
    try {
      if (_pendingAmount != null) {
        final resolved = await _resolvePendingCategory(text);
        if (resolved) return;
        _pendingAmount = null;
        _pendingNote   = null;
      }
 
      final handled = await _tryLocalParse(text);
      if (!handled) {
        _apiHistory.add({'role': 'user', 'content': text});
        if (_apiHistory.length > 20) {
          _apiHistory.removeRange(0, _apiHistory.length - 20);
        }
        await _runAgentLoop();
      }
    } catch (e) {
      setState(() => _messages.add(_ChatMsg(
        text: 'Something went wrong. Please try again.',
        isAI: true,
      )));
    } finally {
      setState(() => _loading = false);
      _scrollToBottom();
    }
  }
 
  Future<bool> _resolvePendingCategory(String reply) async {
    final catBox = Hive.box<CategoryModel>('categories');
    final cat    = _LocalParser.matchCategory(reply, catBox.values);
    if (cat == null) return false;
 
    final amount = _pendingAmount!;
    final note   = _pendingNote ?? reply;
    _pendingAmount = null;
    _pendingNote   = null;
 
    final res = await _saveManualEntry(cat: cat, amount: amount, note: note);
    _showSaveResult(res);
    return true;
  }
 
  // =========================================================================
  // LOCAL PARSE
  // =========================================================================
  Future<bool> _tryLocalParse(String text) async {
    // 1. Create category command (local, instant)
    final parsedCat = _LocalParser.tryCategory(text);
    if (parsedCat != null) {
      final result = await _doCreateCategory(
        title:    parsedCat.title,
        budget:   parsedCat.budget,
        emoji:    parsedCat.emoji,
        colorHex: '',
      );
      if (result.actionChip != null) {
        setState(() => _messages.add(_ChatMsg(
          text: result.actionChip!, isAI: true, isAction: true)));
      }
      setState(() => _messages.add(_ChatMsg(
        text: result.success
            ? '${parsedCat.emoji.isNotEmpty ? parsedCat.emoji : "✨"} "${parsedCat.title}" category created with '
              'RS.${parsedCat.budget.toStringAsFixed(0)} monthly budget! '
              'You can find it on your home screen.'
            : result.apiText.replaceFirst('ERROR: ', ''),
        isAI: true,
      )));
      return true;
    }
 
    // 2. Expense entry
    final parsedExp = _LocalParser.tryExpense(text);
    if (parsedExp != null) {
      final catBox = Hive.box<CategoryModel>('categories');
 
      if (catBox.isEmpty) {
        setState(() => _messages.add(_ChatMsg(
          text: 'No categories yet! Try: "make a category called Food" 🍕',
          isAI: true,
        )));
        return true;
      }
 
      final cat = _LocalParser.matchCategory(parsedExp.hint, catBox.values);
 
      if (cat == null) {
        _pendingAmount = parsedExp.amount;
        _pendingNote   = parsedExp.noteOverride ?? parsedExp.hint;
        final names    = catBox.values
            .map((c) => '${c.emoji} ${c.title}')
            .join('  |  ');
        setState(() => _messages.add(_ChatMsg(
          text: 'Which category should I add '
              'RS.${parsedExp.amount.toStringAsFixed(0)} to?\n$names',
          isAI: true,
        )));
        return true;
      }
 
      final note = parsedExp.noteOverride ?? parsedExp.hint;
      final res  = await _saveManualEntry(cat: cat, amount: parsedExp.amount, note: note);
      _showSaveResult(res);
      return true;
    }
 
    return false;
  }
 
  void _showSaveResult(_SaveResult res) {
    setState(() => _messages.add(_ChatMsg(
      text:     '✅ RS.${res.amount.toStringAsFixed(0)} '
                '→ ${res.cat.emoji} ${res.cat.title}',
      isAI:     true,
      isAction: true,
    )));
    final left = res.cat.budget - res.cat.totalSpent;
    setState(() => _messages.add(_ChatMsg(
      text: 'Saved! ${res.cat.title} now at '
          'RS.${res.cat.totalSpent.toStringAsFixed(0)} / '
          'RS.${res.cat.budget.toStringAsFixed(0)}. '
          '${left >= 0 ? "RS.${left.toStringAsFixed(0)} left." : "Over budget!"}',
      isAI: true,
    )));
    if (res.warning != null) {
      setState(() => _messages.add(_ChatMsg(text: res.warning!, isAI: true)));
    }
  }
 
  // --- Claude agentic loop --------------------------------------------------
  Future<void> _runAgentLoop() async {
    const maxRounds = 6;
    for (int round = 0; round < maxRounds; round++) {
      final response = await http.post(
        Uri.parse('https://api.anthropic.com/v1/messages'),
        headers: {
          'Content-Type':      'application/json',
          'x-api-key':         _kApiKey,
          'anthropic-version': '2023-06-01',
        },
        body: jsonEncode({
          'model':      'claude-sonnet-4-20250514',
          'max_tokens': 1024,
          'system':     _systemPrompt(),
          'tools':      _tools,
          'messages':   _apiHistory,
        }),
      );
 
      if (response.statusCode != 200) {
        setState(() => _messages.add(_ChatMsg(
          text: 'API error (${response.statusCode}). '
              'Check your API key or connection.',
          isAI: true,
        )));
        return;
      }
 
      final body       = jsonDecode(response.body) as Map<String, dynamic>;
      final stopReason = body['stop_reason'] as String? ?? 'end_turn';
      final content    = (body['content'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
 
      _apiHistory.add({'role': 'assistant', 'content': content});
 
      final toolUses = content.where((b) => b['type'] == 'tool_use').toList();
 
      if (toolUses.isEmpty) {
        final textBlock = content.firstWhere(
          (b) => b['type'] == 'text',
          orElse: () => <String, dynamic>{},
        );
        final reply = (textBlock['text'] as String?)?.trim() ?? '';
        if (reply.isNotEmpty) {
          setState(() => _messages.add(_ChatMsg(text: reply, isAI: true)));
        }
        return;
      }
 
      final toolResults = <Map<String, dynamic>>[];
      for (final block in toolUses) {
        final toolName  = block['name']  as String;
        final toolId    = block['id']    as String;
        final toolInput = (block['input'] as Map<String, dynamic>?) ?? {};
 
        final result = await _executeTool(toolName, toolInput);
 
        if (result.success && result.actionChip != null) {
          setState(() => _messages.add(_ChatMsg(
            text: result.actionChip!, isAI: true, isAction: true)));
          _scrollToBottom();
        }
        if (result.warning != null) {
          setState(() => _messages.add(_ChatMsg(
            text: result.warning!, isAI: true)));
        }
 
        toolResults.add({
          'type':        'tool_result',
          'tool_use_id': toolId,
          'content':     result.apiText,
        });
      }
 
      _apiHistory.add({'role': 'user', 'content': toolResults});
      if (stopReason == 'end_turn') break;
    }
  }
 
  String _systemPrompt() =>
      'You are Finly AI, a personal finance assistant for Indian users.\n'
      'RULES:\n'
      '1. User mentions spending/expense -> call add_expense immediately. No confirmation.\n'
      '2. User asks to create/make/add a new category -> call create_category immediately. '
      '   Pick a fitting emoji and a nice color_hex automatically.\n'
      '3. Questions about totals/budget -> call get_spending_summary first.\n'
      '4. After tool call -> confirm in 1 sentence. Use RS. for rupees. Max 1 emoji.\n'
      '5. Keep replies short and conversational.\n\n'
      '${_buildFinancialContext()}';
 
  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }
 
  // =========================================================================
  // BUILD
  // =========================================================================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _aiPurple,
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(children: [
          Container(
            width: 32, height: 32,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              shape: BoxShape.circle,
            ),
            child: const Center(
                child: Text('🤖',
                    style: TextStyle(fontSize: 16))),
          ),
          const SizedBox(width: 10),
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Finly AI',
                  style: TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 15)),
              Text('Your money assistant',
                  style: TextStyle(
                      color: Colors.white70, fontSize: 11)),
            ],
          ),
        ]),
        actions: [
          IconButton(
            icon: const Icon(Icons.info_outline, size: 20),
            onPressed: () => showModalBottomSheet(
              context: context,
              backgroundColor: _surface,
              shape: const RoundedRectangleBorder(
                borderRadius:
                    BorderRadius.vertical(top: Radius.circular(24)),
              ),
              builder: (_) => const _CapabilitiesSheet(),
            ),
          ),
        ],
      ),
      body: Column(children: [
        Expanded(
          child: ListView.builder(
            controller: _scrollCtrl,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            itemCount: _messages.length + (_loading ? 1 : 0),
            itemBuilder: (_, i) {
              if (_loading && i == _messages.length) {
                return const _TypingBubble();
              }
              return _BubbleWidget(msg: _messages[i]);
            },
          ),
        ),
 
        if (_messages.length == 1)
          _SuggestedPrompts(onTap: (q) {
            _msgCtrl.text = q;
            _sendMessage();
          }),
 
        Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
          decoration: BoxDecoration(
            color: _surface,
            border: Border(top: BorderSide(color: _border)),
            boxShadow: [
              BoxShadow(
                color: _aiPurple.withOpacity(0.06),
                blurRadius: 12,
                offset: const Offset(0, -3),
              ),
            ],
          ),
          child: Row(children: [
            Expanded(
              child: TextField(
                controller: _msgCtrl,
                style: const TextStyle(fontSize: 14, color: _textPri),
                onSubmitted: (_) => _sendMessage(),
                maxLines: null,
                textInputAction: TextInputAction.send,
                decoration: InputDecoration(
                  hintText: 'e.g. "make a category called Date" or "add 200 to Food"...',
                  hintStyle:
                      const TextStyle(color: _textSec, fontSize: 13),
                  filled: true,
                  fillColor: _bg,
                  contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: _loading ? null : _sendMessage,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 44, height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: _loading
                        ? [Colors.grey.shade400, Colors.grey.shade400]
                        : [_aiPurple, _aiPurple2],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: _loading
                    ? const Center(
                        child: SizedBox(
                          width: 18, height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        ),
                      )
                    : const Icon(Icons.arrow_forward,
                        color: Colors.white, size: 20),
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}
 
// =============================================================================
// DATA CLASSES
// =============================================================================
class _ToolResult {
  final bool    success;
  final String  apiText;
  final String? actionChip;
  final String? warning;
 
  const _ToolResult({
    required this.success,
    required this.apiText,
    this.actionChip,
    this.warning,
  });
}
 
class _SaveResult {
  final CategoryModel cat;
  final double        amount;
  final String?       warning;
  const _SaveResult({
    required this.cat,
    required this.amount,
    this.warning,
  });
}
 
// =============================================================================
// CAPABILITIES SHEET
// =============================================================================
class _CapabilitiesSheet extends StatelessWidget {
  const _CapabilitiesSheet();
 
  @override
  Widget build(BuildContext context) {
    const items = [
      ('💸', 'Log an expense (instant)',
          'add 200 to Food\nspent 500 on travel\nchai 30\n150 for lunch'),
      ('🆕', 'Create a category (instant)',
          'make a category called Date\ncreate Gym with 2000 budget\nnew category Travel'),
      ('📊', 'Check your spending (AI)',
          'How much have I spent?\nWhich category is over budget?'),
      ('💡', 'Finance tips (AI)',
          'How can I save more?\nWhat is the 50/30/20 rule?'),
    ];
 
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 38, height: 4,
              decoration: BoxDecoration(
                color: _border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 18),
          const Text('What I can do',
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: _textPri)),
          const SizedBox(height: 16),
          ...items.map((item) => Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 40, height: 40,
                      decoration: BoxDecoration(
                        color: _aiPurple.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Center(
                          child: Text(item.$1,
                              style: const TextStyle(fontSize: 18))),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(item.$2,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                  color: _textPri)),
                          const SizedBox(height: 2),
                          Text(item.$3,
                              style: const TextStyle(
                                  fontSize: 11.5, color: _textSec)),
                        ],
                      ),
                    ),
                  ],
                ),
              )),
        ],
      ),
    );
  }
}
 
// =============================================================================
// SUGGESTED PROMPTS
// =============================================================================
class _SuggestedPrompts extends StatelessWidget {
  final ValueChanged<String> onTap;
  const _SuggestedPrompts({required this.onTap});
 
  static const _prompts = [
    'make a category called Date',
    'add 200 to Food',
    'spent 500 on travel',
    'chai 30',
    'How much have I spent?',
  ];
 
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        itemCount: _prompts.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) => GestureDetector(
          onTap: () => onTap(_prompts[i]),
          child: Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(
                horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: _surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                  color: _aiPurple.withOpacity(0.35), width: 1.2),
            ),
            child: Text(_prompts[i],
                style: const TextStyle(
                    color: _aiPurple,
                    fontSize: 12,
                    fontWeight: FontWeight.w600)),
          ),
        ),
      ),
    );
  }
}
 
// =============================================================================
// CHAT MESSAGE MODEL
// =============================================================================
class _ChatMsg {
  final String text;
  final bool   isAI;
  final bool   isAction;
 
  const _ChatMsg({
    required this.text,
    required this.isAI,
    this.isAction = false,
  });
}
 
// =============================================================================
// BUBBLE WIDGET
// =============================================================================
class _BubbleWidget extends StatelessWidget {
  final _ChatMsg msg;
  const _BubbleWidget({required this.msg});
 
  @override
  Widget build(BuildContext context) {
    if (msg.isAction) {
      return Align(
        alignment: Alignment.center,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 5),
          padding: const EdgeInsets.symmetric(
              horizontal: 16, vertical: 7),
          decoration: BoxDecoration(
            color: _mint.withOpacity(0.15),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
                color: _mint.withOpacity(0.5), width: 1.2),
          ),
          child: Text(msg.text,
              style: const TextStyle(
                  color: Color(0xFF2A8C78),
                  fontSize: 12,
                  fontWeight: FontWeight.w700)),
        ),
      );
    }
 
    return Align(
      alignment:
          msg.isAI ? Alignment.centerLeft : Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: const EdgeInsets.symmetric(
            horizontal: 14, vertical: 10),
        constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.78),
        decoration: BoxDecoration(
          color: msg.isAI
              ? _aiPurple.withOpacity(0.08)
              : _aiPurple.withOpacity(0.85),
          borderRadius: BorderRadius.only(
            topLeft:     const Radius.circular(18),
            topRight:    const Radius.circular(18),
            bottomLeft:  Radius.circular(msg.isAI ? 4 : 18),
            bottomRight: Radius.circular(msg.isAI ? 18 : 4),
          ),
          border: msg.isAI
              ? Border.all(
                  color: _aiPurple.withOpacity(0.18), width: 1)
              : null,
        ),
        child: Text(msg.text,
            style: TextStyle(
                color: msg.isAI ? _textPri : Colors.white,
                fontSize: 13.5,
                height: 1.45)),
      ),
    );
  }
}
 
// =============================================================================
// TYPING INDICATOR
// =============================================================================
class _TypingBubble extends StatefulWidget {
  const _TypingBubble();
 
  @override
  State<_TypingBubble> createState() => _TypingBubbleState();
}
 
class _TypingBubbleState extends State<_TypingBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
  )..repeat(reverse: true);
 
  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }
 
  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: const EdgeInsets.symmetric(
            horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: _aiPurple.withOpacity(0.08),
          borderRadius: const BorderRadius.only(
            topLeft:     Radius.circular(18),
            topRight:    Radius.circular(18),
            bottomRight: Radius.circular(18),
            bottomLeft:  Radius.circular(4),
          ),
          border: Border.all(color: _aiPurple.withOpacity(0.18)),
        ),
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (_, __) => Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(3, (i) => Container(
              margin: const EdgeInsets.symmetric(horizontal: 2),
              width: 7, height: 7,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _aiPurple.withOpacity(
                    0.3 + 0.7 * ((_ctrl.value + i * 0.33) % 1.0)),
              ),
            )),
          ),
        ),
      ),
    );
  }
}