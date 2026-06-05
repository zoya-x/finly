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
const _lemon     = Color(0xFFEDE986);
 
// Preset colour pool for new categories
const _presetColors = [
  0xFF7C3AED, 0xFF10B981, 0xFFEC4899, 0xFFF97316,
  0xFF8B5CF6, 0xFF3B82F6, 0xFFFBBF24, 0xFF06B6D4,
  0xFFEF4444, 0xFF84CC16, 0xFFD946EF, 0xFF0EA5E9,
];
 
// =============================================================================
// LOCAL PARSER
// Handles simple inputs instantly -- no API call, no latency.
// =============================================================================
class _LocalParser {
 
  // Try to parse an expense from raw text
  static _ParsedExpense? tryExpense(String text) {
    final t = text.trim().toLowerCase();
 
    // "spent 200 on food" / "paid 150 for lunch" / "i spent 80 travel"
    final spentOn = RegExp(
      r'(?:i\s+)?(?:spent|spend|spending|paid|pay|bought|added?|log(?:ged)?)\s+'
      r'(?:rs\.?|inr)?\s*(\d+(?:\.\d+)?)'
      r'(?:\s+(?:on|for|in|to))?\s+(.+)',
      caseSensitive: false,
    ).firstMatch(t);
    if (spentOn != null) {
      return _ParsedExpense(
        amount: double.parse(spentOn.group(1)!),
        hint:   spentOn.group(2)!.trim(),
      );
    }
 
    // "200 on food" / "150 for lunch"
    final amountOn = RegExp(
      r'^(?:rs\.?|inr)?\s*(\d+(?:\.\d+)?)'
      r'\s+(?:on|for|in|to)\s+(.+)$',
      caseSensitive: false,
    ).firstMatch(t);
    if (amountOn != null) {
      return _ParsedExpense(
        amount: double.parse(amountOn.group(1)!),
        hint:   amountOn.group(2)!.trim(),
      );
    }
 
    // "chai 20" / "lunch 150"
    final wordAmount = RegExp(
      r'^([a-z][a-z\s]*?)\s+(?:rs\.?|inr)?\s*(\d+(?:\.\d+)?)$',
      caseSensitive: false,
    ).firstMatch(t);
    if (wordAmount != null) {
      return _ParsedExpense(
        amount: double.parse(wordAmount.group(2)!),
        hint:   wordAmount.group(1)!.trim(),
      );
    }
 
    // "20 chai" / "150 lunch"
    final amountWord = RegExp(
      r'^(?:rs\.?|inr)?\s*(\d+(?:\.\d+)?)\s+([a-z].*)$',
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
 
  // Try to parse a create-category command
  static _ParsedCategory? tryCategory(String text) {
    final lower = text.trim().toLowerCase();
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
 
    double budget = 5000;
    final budgetMatch =
        RegExp(r'(\d+(?:\.\d+)?)').firstMatch(rest);
    if (budgetMatch != null) {
      budget = double.parse(budgetMatch.group(1)!);
      rest   = rest.replaceFirst(budgetMatch.group(0)!, '').trim();
    }
 
    // Extract emoji -- any char with codepoint > 0x2000
    String emoji = '';
    for (final rune in rest.runes) {
      if (rune > 0x2000) {
        emoji = String.fromCharCode(rune);
        rest  = rest
            .replaceFirst(String.fromCharCode(rune), '')
            .trim();
        break;
      }
    }
 
    final title = rest.trim();
    if (title.isEmpty) return null;
 
    return _ParsedCategory(
      title:  '${title[0].toUpperCase()}${title.substring(1)}',
      budget: budget,
      emoji:  emoji,
    );
  }
 
  // Match hint text to the closest existing category
  static CategoryModel? matchCategory(
      String hint, Iterable<CategoryModel> cats) {
    final h = hint.toLowerCase();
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
      final cWords =
          cat.title.toLowerCase().split(RegExp(r'\s+'));
      final score =
          hWords.where((w) => cWords.contains(w)).length;
      if (score > bestScore) {
        bestScore = score;
        best      = cat;
      }
    }
    return bestScore > 0 ? best : null;
  }
}
 
class _ParsedExpense {
  final double amount;
  final String hint;
  const _ParsedExpense({required this.amount, required this.hint});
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
      // NOTE: emoji literals replaced with \u{} escapes to avoid encoding issues
      text: '\u{1F44B} Hi! I\'m your Finly AI assistant.\n\n'
          'Just tell me what you spent:\n'
          '  chai 20\n'
          '  spent 500 on travel\n'
          '  create Gym category 2000\n'
          '  how much have I spent?\n\n'
          'I\'ll take care of the rest instantly \u{26A1}',
      isAI: true,
    ),
  ];
 
  final List<Map<String, dynamic>> _apiHistory = [];
  bool _loading = false;
 
  // --- Replace with your Anthropic API key ----------------------------------
  // In production move this to a backend -- never ship the key in an APK.
  static const _kApiKey = 'YOUR_ANTHROPIC_API_KEY';
  // --------------------------------------------------------------------------
 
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
          'Log a new expense to an existing category and increment its '
          'totalSpent. Call this whenever the user says they spent money.',
      'input_schema': {
        'type': 'object',
        'properties': {
          'category': {
            'type': 'string',
            'description': 'Exact category title (case-insensitive).',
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
      'description': 'Create a brand-new spending category.',
      'input_schema': {
        'type': 'object',
        'properties': {
          'title':     {'type': 'string'},
          'budget':    {'type': 'number'},
          'emoji':     {'type': 'string'},
          'color_hex': {'type': 'string'},
        },
        'required': ['title', 'budget', 'emoji', 'color_hex'],
      },
    },
    {
      'name': 'get_spending_summary',
      'description':
          'Fetch live spending summary. Call before answering any '
          'question about totals or budgets.',
      'input_schema': {
        'type': 'object',
        'properties': {},
        'required': [],
      },
    },
  ];
 
  // --- Financial context string ---------------------------------------------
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
                  'RS.${c.totalSpent.toStringAsFixed(0)} spent '
                  'of RS.${c.budget.toStringAsFixed(0)} budget')
              .join('\n');
 
      final recentTxs = txBox.values.toList()
        ..sort((a, b) => b.date.compareTo(a.date));
      final txLines = recentTxs.isEmpty
          ? '  (no transactions yet)'
          : recentTxs
              .take(5)
              .map((tx) =>
                  '  - ${tx.category}: RS.${tx.amount.toStringAsFixed(0)}'
                  ' -- "${tx.note}"')
              .join('\n');
 
      return '''
=== USER FINANCIAL DATA ===
Total budget : RS.${totalBudget.toStringAsFixed(0)}
Total spent  : RS.${totalSpent.toStringAsFixed(0)}
Remaining    : RS.${(totalBudget - totalSpent).toStringAsFixed(0)}
 
Categories:
$catLines
 
Recent transactions (last 5):
$txLines
===========================''';
    } catch (_) {
      return '=== No financial data yet ===';
    }
  }
 
  // --- Execute tool locally -------------------------------------------------
  Future<_ToolResult> _executeTool(
      String name, Map<String, dynamic> input) async {
    if (name == 'add_expense') {
      return _doAddExpense(
        rawCategory: input['category'] as String? ?? '',
        amount:      (input['amount'] as num?)?.toDouble() ?? 0,
        note:        input['note']    as String? ?? '',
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
      return _ToolResult(
          success: true, apiText: _buildFinancialContext());
    }
    return _ToolResult(
        success: false, apiText: 'Unknown tool "$name".');
  }
 
  Future<_ToolResult> _doAddExpense({
    required String rawCategory,
    required double amount,
    required String note,
  }) async {
    if (amount <= 0) {
      return _ToolResult(
          success: false,
          apiText: 'ERROR: Amount must be positive.');
    }
    final catBox = Hive.box<CategoryModel>('categories');
    if (catBox.isEmpty) {
      return _ToolResult(
          success: false,
          apiText: 'ERROR: No categories exist yet.');
    }
    final matched =
        _LocalParser.matchCategory(rawCategory, catBox.values);
    if (matched == null) {
      final available =
          catBox.values.map((c) => '"${c.title}"').join(', ');
      return _ToolResult(
          success: false,
          apiText:
              'ERROR: No category matching "$rawCategory". '
              'Available: $available');
    }
    final txBox = Hive.box<TransactionModel>('transactions');
    await txBox.add(TransactionModel(
      amount:   amount,
      category: matched.title,
      note:     note.isEmpty ? matched.title : note,
      date:     DateTime.now(),
      isManual: true,
    ));
    matched.totalSpent += amount;
    await matched.save();
 
    return _ToolResult(
      success:    true,
      apiText:    'SUCCESS: Logged RS.${amount.toStringAsFixed(0)} to '
          '"${matched.title}". '
          'Now at RS.${matched.totalSpent.toStringAsFixed(0)} '
          'of RS.${matched.budget.toStringAsFixed(0)}.',
      actionChip: '\u{2705}  RS.${amount.toStringAsFixed(0)} '
          '-> ${matched.emoji} ${matched.title}',
    );
  }
 
  Future<_ToolResult> _doCreateCategory({
    required String title,
    required double budget,
    required String emoji,
    required String colorHex,
  }) async {
    if (title.isEmpty) {
      return _ToolResult(
          success: false, apiText: 'ERROR: Title cannot be empty.');
    }
    final catBox = Hive.box<CategoryModel>('categories');
    final exists = catBox.values.any(
        (c) => c.title.toLowerCase() == title.toLowerCase());
    if (exists) {
      return _ToolResult(
          success: false,
          apiText: 'ERROR: Category "$title" already exists.');
    }
 
    int colorInt;
    try {
      final hex = colorHex.replaceAll('#', '').replaceAll('0x', '');
      colorInt =
          int.parse('FF${hex.padLeft(6, '0')}', radix: 16);
    } catch (_) {
      colorInt = _presetColors[catBox.length % _presetColors.length];
    }
 
    final safeEmoji = emoji.isNotEmpty ? emoji : '\u{1F4B0}';
 
    await catBox.add(CategoryModel(
      title:      title,
      emoji:      safeEmoji,
      budget:     budget,
      color:      colorInt,
      totalSpent: 0,
    ));
 
    return _ToolResult(
      success:    true,
      apiText:    'SUCCESS: Created "$title" $safeEmoji with '
          'RS.${budget.toStringAsFixed(0)}/mo budget.',
      actionChip: '\u{1F195}  $safeEmoji $title '
          '-- RS.${budget.toStringAsFixed(0)}/mo',
    );
  }
 
  // --- Send message entry point ---------------------------------------------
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
 
  // --- Local parse handler --------------------------------------------------
  Future<bool> _tryLocalParse(String text) async {
    // 1. Create category
    final parsedCat = _LocalParser.tryCategory(text);
    if (parsedCat != null) {
      final result = await _doCreateCategory(
        title:    parsedCat.title,
        budget:   parsedCat.budget,
        emoji:    parsedCat.emoji,
        colorHex: '',
      );
      _showLocalResult(result,
          fallback: result.success
              ? 'Created "${parsedCat.title}" with '
                  'RS.${parsedCat.budget.toStringAsFixed(0)} budget! \u{1F389}'
              : result.apiText.replaceFirst('ERROR: ', ''));
      return true;
    }
 
    // 2. Expense log
    final parsedExp = _LocalParser.tryExpense(text);
    if (parsedExp != null) {
      final catBox = Hive.box<CategoryModel>('categories');
      if (catBox.isEmpty) {
        setState(() => _messages.add(_ChatMsg(
          text: 'You don\'t have any categories yet! '
              'Try: "create Food category 5000" \u{1F355}',
          isAI: true,
        )));
        return true;
      }
      final matched =
          _LocalParser.matchCategory(parsedExp.hint, catBox.values);
      if (matched == null) {
        final catNames =
            catBox.values.map((c) => '${c.emoji} ${c.title}').join(', ');
        setState(() => _messages.add(_ChatMsg(
          text: 'Which category should I log '
              'RS.${parsedExp.amount.toStringAsFixed(0)} to?\n'
              'Your categories: $catNames',
          isAI: true,
        )));
        return true;
      }
      final result = await _doAddExpense(
        rawCategory: matched.title,
        amount:      parsedExp.amount,
        note:        parsedExp.hint,
      );
      _showLocalResult(result,
          fallback: result.success
              ? 'RS.${parsedExp.amount.toStringAsFixed(0)} logged '
                  'to ${matched.title}! \u{1F4B8}'
              : result.apiText.replaceFirst('ERROR: ', ''));
      return true;
    }
 
    return false;
  }
 
  void _showLocalResult(_ToolResult result,
      {required String fallback}) {
    if (result.actionChip != null) {
      setState(() => _messages.add(_ChatMsg(
        text:     result.actionChip!,
        isAI:     true,
        isAction: true,
      )));
    }
    setState(
        () => _messages.add(_ChatMsg(text: fallback, isAI: true)));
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
 
      final body       =
          jsonDecode(response.body) as Map<String, dynamic>;
      final stopReason =
          body['stop_reason'] as String? ?? 'end_turn';
      final content    =
          (body['content'] as List<dynamic>)
              .cast<Map<String, dynamic>>();
 
      _apiHistory.add({'role': 'assistant', 'content': content});
 
      final toolUses =
          content.where((b) => b['type'] == 'tool_use').toList();
 
      if (toolUses.isEmpty) {
        final textBlock = content.firstWhere(
          (b) => b['type'] == 'text',
          orElse: () => <String, dynamic>{},
        );
        final reply =
            (textBlock['text'] as String?)?.trim() ?? '';
        if (reply.isNotEmpty) {
          setState(() =>
              _messages.add(_ChatMsg(text: reply, isAI: true)));
        }
        return;
      }
 
      final toolResults = <Map<String, dynamic>>[];
      for (final block in toolUses) {
        final toolName  = block['name']  as String;
        final toolId    = block['id']    as String;
        final toolInput =
            (block['input'] as Map<String, dynamic>?) ?? {};
 
        final result = await _executeTool(toolName, toolInput);
 
        if (result.success && result.actionChip != null) {
          setState(() => _messages.add(_ChatMsg(
            text:     result.actionChip!,
            isAI:     true,
            isAction: true,
          )));
          _scrollToBottom();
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
 
  String _systemPrompt() => '''
You are Finly AI -- a fast, friendly personal finance assistant.
 
RULES:
1. User says they spent/bought/paid -> call add_expense IMMEDIATELY. No confirmation.
2. User asks to create/add/make a category -> call create_category IMMEDIATELY.
3. User asks about totals or budget -> call get_spending_summary first, then answer.
4. After a successful tool call -> confirm in 1 short sentence with one emoji.
5. Keep replies short and conversational. Use RS. for currency (rupees).
6. Never say you cannot take actions.
 
${_buildFinancialContext()}''';
 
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
 
  // --- Build ----------------------------------------------------------------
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
                child: Text('\u{1F916}',
                    style: TextStyle(fontSize: 16))),
          ),
          const SizedBox(width: 10),
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Finly AI',
                  style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15)),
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
                borderRadius: BorderRadius.vertical(
                    top: Radius.circular(24)),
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
            itemCount:
                _messages.length + (_loading ? 1 : 0),
            itemBuilder: (_, i) {
              if (_loading && i == _messages.length) {
                return const _TypingBubble();
              }
              return _BubbleWidget(msg: _messages[i]);
            },
          ),
        ),
 
        // Suggested prompts on fresh chat
        if (_messages.length == 1)
          _SuggestedPrompts(onTap: (q) {
            _msgCtrl.text = q;
            _sendMessage();
          }),
 
        // Input bar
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
                style: const TextStyle(
                    fontSize: 14, color: _textPri),
                onSubmitted: (_) => _sendMessage(),
                maxLines: null,
                textInputAction: TextInputAction.send,
                decoration: InputDecoration(
                  hintText: 'e.g. "chai 20" or "create Gym 2000"',
                  hintStyle: const TextStyle(
                      color: _textSec, fontSize: 13),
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
                        ? [
                            Colors.grey.shade400,
                            Colors.grey.shade400
                          ]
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
                              strokeWidth: 2,
                              color: Colors.white),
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
// TOOL RESULT
// =============================================================================
class _ToolResult {
  final bool    success;
  final String  apiText;
  final String? actionChip;
 
  const _ToolResult({
    required this.success,
    required this.apiText,
    this.actionChip,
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
      (
        '\u{1F4B8}',
        'Log an expense (instant)',
        'chai 20  -  spent 500 on travel\n'
            '150 food  -  paid 300 for lunch'
      ),
      (
        '\u{1F195}',
        'Create a category (instant)',
        'create Gym 2000\nnew category Travel 8000'
      ),
      (
        '\u{1F4CA}',
        'Check your spending (AI)',
        'How much have I spent?\nWhich category is over budget?'
      ),
      (
        '\u{1F4A1}',
        'Finance tips (AI)',
        'How can I save more?\nWhat is the 50/30/20 rule?'
      ),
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
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 40, height: 40,
                      decoration: BoxDecoration(
                        color: _aiPurple.withOpacity(0.1),
                        borderRadius:
                            BorderRadius.circular(12),
                      ),
                      child: Center(
                          child: Text(item.$1,
                              style: const TextStyle(
                                  fontSize: 18))),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,
                        children: [
                          Text(item.$2,
                              style: const TextStyle(
                                  fontWeight:
                                      FontWeight.w700,
                                  fontSize: 13,
                                  color: _textPri)),
                          const SizedBox(height: 2),
                          Text(item.$3,
                              style: const TextStyle(
                                  fontSize: 11.5,
                                  color: _textSec)),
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
    'chai 20',
    'spent 500 on food',
    'create Travel 8000',
    'How much have I spent?',
    'Which category is over budget?',
  ];
 
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        itemCount: _prompts.length,
        separatorBuilder: (_, __) =>
            const SizedBox(width: 8),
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
                  color: _aiPurple.withOpacity(0.35),
                  width: 1.2),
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
          margin:
              const EdgeInsets.symmetric(vertical: 5),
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
      alignment: msg.isAI
          ? Alignment.centerLeft
          : Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: const EdgeInsets.symmetric(
            horizontal: 14, vertical: 10),
        constraints: BoxConstraints(
            maxWidth:
                MediaQuery.of(context).size.width * 0.78),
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
                  color: _aiPurple.withOpacity(0.18),
                  width: 1)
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
          border:
              Border.all(color: _aiPurple.withOpacity(0.18)),
        ),
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (_, __) => Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(
                3,
                (i) => Container(
                      margin: const EdgeInsets.symmetric(
                          horizontal: 2),
                      width: 7, height: 7,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _aiPurple.withOpacity(0.3 +
                            0.7 *
                                ((_ctrl.value + i * 0.33) %
                                    1.0)),
                      ),
                    )),
          ),
        ),
      ),
    );
  }
}
 