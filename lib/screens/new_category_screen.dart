import 'package:flutter/material.dart';
import 'dart:math' as math;
import 'package:hive/hive.dart';
import '../models/category_model.dart';
 
class NewCategoryScreen extends StatefulWidget {
  const NewCategoryScreen({super.key});
 
  @override
  State<NewCategoryScreen> createState() => _NewCategoryScreenState();
}
 
class _NewCategoryScreenState extends State<NewCategoryScreen> {
  final TextEditingController _nameController   = TextEditingController();
  final TextEditingController _budgetController = TextEditingController();
 
  String selectedEmoji = "💰";
  Color  selectedColor = const Color(0xFF7C3AED);
 
  final List<String> emojis = [
    "🏠", "🍕", "🚗", "🎬", "🛍️", "💊",
    "🎓", "💰", "🎮", "✈️", "🏋️", "🎵",
    "📚", "💡", "☕", "🐶", "💄", "🧴",
  ];
 
  final List<Color> presetColors = [
    const Color(0xFF7C3AED),
    const Color(0xFF10B981),
    const Color(0xFFEC4899),
    const Color(0xFFF97316),
    const Color(0xFF8B5CF6),
    const Color(0xFFF472B6),
    const Color(0xFF3B82F6),
    const Color(0xFFFBBF24),
  ];
 
  // ── Custom emoji text picker ───────────────────────────────────────────────
  void _openEmojiPicker() {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Enter or paste any emoji"),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: const TextStyle(fontSize: 28),
          decoration: const InputDecoration(
            hintText: "😊🔥💸...",
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF7C3AED)),
            onPressed: () {
              final input = controller.text.trim();
              if (input.isNotEmpty) {
                final runes = input.runes.toList();
                if (runes.isNotEmpty) {
                  setState(() {
                    selectedEmoji = String.fromCharCodes(runes.take(2));
                  });
                }
              }
              Navigator.pop(ctx);
            },
            child: const Text("Use it",
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
 
  // ── Our own color wheel dialog (NO flutter_colorpicker dependency) ─────────
  void _openColorWheel() {
    Color tempColor = selectedColor;
 
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        contentPadding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        title: const Text("Pick a color"),
        content: SizedBox(
          width: 300,
          child: _ColorWheelPicker(
            initialColor: selectedColor,
            onColorChanged: (c) => tempColor = c,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF7C3AED)),
            onPressed: () {
              setState(() => selectedColor = tempColor);
              Navigator.pop(ctx);
            },
            child: const Text("Select",
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
 
  // ── Save to Hive and return new key to HomeScreen ─────────────────────────
  Future<void> _createCategory() async {
    final name       = _nameController.text.trim();
    final budgetText = _budgetController.text.trim();
 
    if (name.isEmpty || budgetText.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please fill all fields")),
      );
      return;
    }
 
    final budget = double.tryParse(budgetText);
    if (budget == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Budget must be a number")),
      );
      return;
    }
 
    final box = Hive.box<CategoryModel>('categories');
    final int newKey = await box.add(CategoryModel(
      title:  name,
      emoji:  selectedEmoji,
      budget: budget,
      color:  selectedColor.value,
    ));
 
    // Return the Hive key so HomeScreen can look up the new category and
    // immediately navigate into its detail screen.
    if (mounted) Navigator.pop(context, newKey);
  }
 
  @override
  void dispose() {
    _nameController.dispose();
    _budgetController.dispose();
    super.dispose();
  }
 
  @override
  Widget build(BuildContext context) {
    final categoryName = _nameController.text.trim();
 
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        title: const Text("New Category"),
        backgroundColor: const Color(0xFF7C3AED),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
 
            // ── LIVE PREVIEW CARD ─────────────────────────────────────────
            Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                width: 140,
                height: 120,
                decoration: BoxDecoration(
                  color: selectedColor,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: selectedColor.withOpacity(0.4),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(selectedEmoji,
                        style: const TextStyle(fontSize: 28)),
                    const Spacer(),
                    Text(
                      categoryName.isEmpty ? "Category Name" : categoryName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _budgetController.text.isEmpty
                          ? "₹0"
                          : "₹${_budgetController.text}",
                      style: const TextStyle(
                          color: Colors.white70, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
 
            const SizedBox(height: 24),
 
            _label("Category Name"),
            const SizedBox(height: 8),
            TextField(
              controller: _nameController,
              onChanged: (_) => setState(() {}),
              decoration: _inputDecoration("e.g. Gaming, Health, Books"),
            ),
 
            const SizedBox(height: 20),
 
            _label("Monthly Budget"),
            const SizedBox(height: 8),
            TextField(
              controller: _budgetController,
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() {}),
              decoration: _inputDecoration("₹ 5000"),
            ),
 
            const SizedBox(height: 24),
 
            // ── EMOJI GRID ────────────────────────────────────────────────
            _label("Choose Icon"),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                ...emojis.map((emoji) {
                  final isSelected = selectedEmoji == emoji;
                  return GestureDetector(
                    onTap: () => setState(() => selectedEmoji = emoji),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: isSelected ? selectedColor : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected
                              ? selectedColor
                              : Colors.grey.shade200,
                          width: 2,
                        ),
                        boxShadow: [
                          if (isSelected)
                            BoxShadow(
                              color: selectedColor.withOpacity(0.3),
                              blurRadius: 8,
                            ),
                        ],
                      ),
                      child: Text(emoji,
                          style: const TextStyle(fontSize: 22)),
                    ),
                  );
                }),
                GestureDetector(
                  onTap: _openEmojiPicker,
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                          color: Colors.grey.shade300, width: 2),
                    ),
                    child: const Icon(Icons.add,
                        size: 22, color: Colors.grey),
                  ),
                ),
              ],
            ),
 
            const SizedBox(height: 24),
 
            // ── COLOR SWATCHES + WHEEL BUTTON ─────────────────────────────
            _label("Choose Color"),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                ...presetColors.map((color) {
                  final isSelected = selectedColor.value == color.value;
                  return GestureDetector(
                    onTap: () => setState(() => selectedColor = color),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isSelected
                              ? Colors.white
                              : Colors.transparent,
                          width: 3,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: color.withOpacity(0.5),
                            blurRadius: isSelected ? 10 : 4,
                          ),
                        ],
                      ),
                      child: isSelected
                          ? const Icon(Icons.check,
                              color: Colors.white, size: 18)
                          : null,
                    ),
                  );
                }),
 
                // Rainbow button → opens our custom wheel (not flutter_colorpicker)
                GestureDetector(
                  onTap: _openColorWheel,
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                          color: Colors.grey.shade300, width: 2),
                      gradient: const SweepGradient(
                        colors: [
                          Colors.red,
                          Colors.yellow,
                          Colors.green,
                          Colors.cyan,
                          Colors.blue,
                          Colors.purple,
                          Colors.red,
                        ],
                      ),
                    ),
                    child: const Icon(Icons.add,
                        color: Colors.white, size: 20),
                  ),
                ),
              ],
            ),
 
            const SizedBox(height: 32),
 
            // ── CREATE BUTTON ─────────────────────────────────────────────
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _createCategory,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF7C3AED),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                  elevation: 4,
                  shadowColor:
                      const Color(0xFF7C3AED).withOpacity(0.4),
                ),
                child: const Text(
                  "Create Category",
                  style: TextStyle(
                      fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ),
 
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
 
  Widget _label(String text) => Text(
        text,
        style: const TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 15,
          color: Color(0xFF1F1F1F),
        ),
      );
 
  InputDecoration _inputDecoration(String hint) => InputDecoration(
        hintText: hint,
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade200),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade200),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide:
              const BorderSide(color: Color(0xFF7C3AED), width: 2),
        ),
      );
}
 
// =============================================================================
// CUSTOM COLOR WHEEL PICKER — no third-party dependencies
// =============================================================================
class _ColorWheelPicker extends StatefulWidget {
  final Color initialColor;
  final ValueChanged<Color> onColorChanged;
 
  const _ColorWheelPicker({
    required this.initialColor,
    required this.onColorChanged,
  });
 
  @override
  State<_ColorWheelPicker> createState() => _ColorWheelPickerState();
}
 
class _ColorWheelPickerState extends State<_ColorWheelPicker> {
  late double _hue;
  late double _saturation;
  late double _brightness;
 
  @override
  void initState() {
    super.initState();
    final hsv   = HSVColor.fromColor(widget.initialColor);
    _hue        = hsv.hue;
    _saturation = hsv.saturation;
    _brightness = hsv.value;
  }
 
  Color get _currentColor =>
      HSVColor.fromAHSV(1.0, _hue, _saturation, _brightness).toColor();
 
  String get _hexString {
    final c = _currentColor;
    return '#'
        '${c.red.toRadixString(16).padLeft(2, '0')}'
        '${c.green.toRadixString(16).padLeft(2, '0')}'
        '${c.blue.toRadixString(16).padLeft(2, '0')}'
        .toUpperCase();
  }
 
  void _updateFromWheel(Offset localPos, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    final dx     = localPos.dx - center.dx;
    final dy     = localPos.dy - center.dy;
    final dist   = math.sqrt(dx * dx + dy * dy);
    if (dist > radius) return;
 
    double angle = math.atan2(dy, dx) * 180 / math.pi;
    if (angle < 0) angle += 360;
 
    setState(() {
      _hue        = angle;
      _saturation = (dist / radius).clamp(0.0, 1.0);
    });
    widget.onColorChanged(_currentColor);
  }
 
  @override
  Widget build(BuildContext context) {
    // Right-end of brightness slider = the selected hue+saturation at full brightness
    final sliderRightColor =
        HSVColor.fromAHSV(1, _hue, _saturation, 1).toColor();
 
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
 
        // ── WHEEL ──────────────────────────────────────────────────────────
        LayoutBuilder(builder: (ctx, constraints) {
          final size = Size(constraints.maxWidth, constraints.maxWidth);
          return GestureDetector(
            onPanStart:  (d) => _updateFromWheel(d.localPosition, size),
            onPanUpdate: (d) => _updateFromWheel(d.localPosition, size),
            onTapDown:   (d) => _updateFromWheel(d.localPosition, size),
            child: CustomPaint(
              size: size,
              painter: _WheelPainter(
                hue:        _hue,
                saturation: _saturation,
                brightness: _brightness,
              ),
            ),
          );
        }),
 
        const SizedBox(height: 20),
 
        // ── BRIGHTNESS SLIDER ───────────────────────────────────────────────
        // black (left) → full colour (right)
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Container(
            height: 28,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              gradient: LinearGradient(
                colors: [Colors.black, sliderRightColor],
              ),
            ),
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight:        28,
                thumbShape:         const RoundSliderThumbShape(
                                        enabledThumbRadius: 13),
                overlayShape:       SliderComponentShape.noOverlay,
                activeTrackColor:   Colors.transparent,
                inactiveTrackColor: Colors.transparent,
                thumbColor:         Colors.white,
              ),
              child: Slider(
                value: _brightness,
                min: 0,
                max: 1,
                onChanged: (v) {
                  setState(() => _brightness = v);
                  widget.onColorChanged(_currentColor);
                },
              ),
            ),
          ),
        ),
 
        const SizedBox(height: 16),
 
        // ── HEX + PREVIEW ───────────────────────────────────────────────────
        Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "HEX",
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade500,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _hexString,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            AnimatedContainer(
              duration: const Duration(milliseconds: 100),
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: _currentColor,
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                    color: _currentColor.withOpacity(0.4),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
            ),
          ],
        ),
 
        const SizedBox(height: 8),
      ],
    );
  }
}
 
// =============================================================================
// WHEEL PAINTER
// 3-pass rendering:
//   Pass 1 — 360 solid hue wedges (always at full S=1, V=1)
//   Pass 2 — white radial overlay (centre→transparent-edge) encodes saturation
//   Pass 3 — black overlay at opacity=(1-brightness) darkens the wheel
// Selector — white stroke ring only (no filled disc → no ghost dot)
// =============================================================================
class _WheelPainter extends CustomPainter {
  final double hue;
  final double saturation;
  final double brightness;
 
  const _WheelPainter({
    required this.hue,
    required this.saturation,
    required this.brightness,
  });
 
  @override
  void paint(Canvas canvas, Size size) {
    final center     = Offset(size.width / 2, size.height / 2);
    final radius     = size.width / 2;
    const int steps  = 360;
    final sweepAngle = (2 * math.pi) / steps;
 
    // Pass 1 — hue wedges
    for (int i = 0; i < steps; i++) {
      final hueColor = HSVColor.fromAHSV(1, i.toDouble(), 1, 1).toColor();
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        i * sweepAngle,
        sweepAngle + 0.01,
        true,
        Paint()..color = hueColor,
      );
    }
 
    // Pass 2 — white radial fade (encodes saturation visually)
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [Colors.white, Colors.white.withOpacity(0)],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
 
    // Pass 3 — black overlay for brightness
    if (brightness < 1.0) {
      canvas.drawCircle(
        center,
        radius,
        Paint()..color = Colors.black.withOpacity(1.0 - brightness),
      );
    }
 
    // Outer border
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style       = PaintingStyle.stroke
        ..color       = Colors.black.withOpacity(0.08)
        ..strokeWidth = 1.5,
    );
 
    // Selector ring — stroke only (prevents the filled-disc ghost dot)
    final angleRad = hue * math.pi / 180;
    final dotDist  = saturation * radius;
    final dotPos   = Offset(
      center.dx + dotDist * math.cos(angleRad),
      center.dy + dotDist * math.sin(angleRad),
    );
 
    // Soft shadow for contrast on bright wheel areas
    canvas.drawCircle(
      dotPos, 14,
      Paint()..color = Colors.black.withOpacity(0.20),
    );
    // White ring
    canvas.drawCircle(
      dotPos, 12,
      Paint()
        ..style       = PaintingStyle.stroke
        ..color       = Colors.white
        ..strokeWidth = 2.5,
    );
  }
 
  @override
  bool shouldRepaint(_WheelPainter old) =>
      old.hue != hue ||
      old.saturation != saturation ||
      old.brightness != brightness;
}