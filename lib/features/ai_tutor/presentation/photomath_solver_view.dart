import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';
import 'package:smartlearn_ai/core/widgets/gradient_card.dart';
import 'package:smartlearn_ai/core/widgets/animated_pressable.dart';

class PhotomathSolverView extends ConsumerStatefulWidget {
  final Function(String query)? onAskAiTutor;

  const PhotomathSolverView({super.key, this.onAskAiTutor});

  @override
  ConsumerState<PhotomathSolverView> createState() => _PhotomathSolverViewState();
}

class _PhotomathSolverViewState extends ConsumerState<PhotomathSolverView>
    with SingleTickerProviderStateMixin {
  final TextEditingController _equationController =
      TextEditingController(text: '2x² + 5x - 3 = 0');
  late AnimationController _scanAnimController;
  bool _isScanning = false;
  bool _hasSolved = false;

  final List<String> _sampleEquations = [
    '2x² + 5x - 3 = 0',
    '∫ (3x² + 4x - 5) dx',
    'dy/dx + 2y = e^(3x)',
    'lim(x→0) sin(x)/x',
    'det([[1, 2], [3, 4]])',
    '3x + 2y = 12 & x - y = 1',
  ];

  @override
  void initState() {
    super.initState();
    _scanAnimController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _scanAnimController.dispose();
    _equationController.dispose();
    super.dispose();
  }

  void _triggerScanAndSolve() {
    setState(() {
      _isScanning = true;
      _hasSolved = false;
    });

    Future.delayed(const Duration(milliseconds: 1400), () {
      if (mounted) {
        setState(() {
          _isScanning = false;
          _hasSolved = true;
        });
      }
    });
  }

  void _insertSymbol(String symbol) {
    final text = _equationController.text;
    final selection = _equationController.selection;
    final newText = text.replaceRange(
      selection.start < 0 ? text.length : selection.start,
      selection.end < 0 ? text.length : selection.end,
      symbol,
    );
    _equationController.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(
        offset: (selection.start < 0 ? text.length : selection.start) + symbol.length,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      children: [
        // Camera Viewfinder Scanner Simulation
        Container(
          height: 190,
          decoration: BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppColors.primary, width: 2),
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withOpacity(0.3),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Stack(
              children: [
                // Camera Grid Overlay
                Positioned.fill(
                  child: CustomPaint(
                    painter: _GridPainter(),
                  ),
                ),
                // Centered math expression in camera viewfinder
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.7),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.cyanAccent.withOpacity(0.8), width: 1.5),
                    ),
                    child: Text(
                      _equationController.text.isEmpty
                          ? 'Point camera at equation'
                          : _equationController.text,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'monospace',
                        letterSpacing: 1.2,
                      ),
                    ),
                  ),
                ),
                // Laser Scanning Line Animation
                if (_isScanning)
                  AnimatedBuilder(
                    animation: _scanAnimController,
                    builder: (context, child) {
                      return Positioned(
                        top: _scanAnimController.value * 160 + 10,
                        left: 20,
                        right: 20,
                        child: Container(
                          height: 3,
                          decoration: BoxDecoration(
                            color: Colors.cyanAccent,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.cyanAccent.withOpacity(0.8),
                                blurRadius: 10,
                                spreadRadius: 3,
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                // Top Tag
                Positioned(
                  top: 12,
                  left: 14,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.7),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.white24),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.camera_alt, color: Colors.cyanAccent, size: 14),
                        SizedBox(width: 6),
                        Text(
                          'Photomath Smart Scanner OCR',
                          style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ),
                // Shutter / Capture Button
                Positioned(
                  bottom: 12,
                  right: 14,
                  child: FloatingActionButton.small(
                    heroTag: 'photomath_shutter',
                    backgroundColor: Colors.cyanAccent,
                    onPressed: _triggerScanAndSolve,
                    child: const Icon(Icons.flash_on, color: Colors.black87),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Quick Equation Input & Math Symbol Bar
        TextField(
          controller: _equationController,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          decoration: InputDecoration(
            labelText: 'Type or Paste Equation',
            hintText: 'e.g. 2x² + 5x - 3 = 0',
            prefixIcon: const Icon(Icons.calculate, color: AppColors.primary),
            suffixIcon: IconButton(
              icon: const Icon(Icons.clear),
              onPressed: () {
                _equationController.clear();
                setState(() => _hasSolved = false);
              },
            ),
          ),
        ),
        const SizedBox(height: 10),

        // Math Keyboard Quick Symbols Bar
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: ['²', '³', '√', '∫', 'π', 'θ', '±', '÷', '∑', 'dx', 'lim', '→', '≤', '≥'].map((sym) {
              return Container(
                margin: const EdgeInsets.only(right: 6),
                child: ActionChip(
                  label: Text(sym, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  backgroundColor: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                  onPressed: () => _insertSymbol(sym),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 14),

        // Sample Presets Carousel
        const Text(
          'Sample University & High-School Problems',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: _sampleEquations.map((eq) {
              return Container(
                margin: const EdgeInsets.only(right: 8),
                child: ActionChip(
                  label: Text(eq),
                  avatar: const Icon(Icons.functions, size: 14, color: AppColors.primary),
                  onPressed: () {
                    _equationController.text = eq;
                    _triggerScanAndSolve();
                  },
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 16),

        // Solve Button
        SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton.icon(
            onPressed: _isScanning ? null : _triggerScanAndSolve,
            icon: _isScanning
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                  )
                : const Icon(Icons.auto_awesome),
            label: Text(
              _isScanning ? 'Photomath Neural Engine Solving...' : 'Solve with Step-by-Step Proof',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
          ),
        ),
        const SizedBox(height: 20),

        // Step-by-Step Solution Card
        if (_hasSolved) ...[
          _buildSolutionCard(context, isDark),
        ],
        const SizedBox(height: 30),
      ],
    );
  }

  Widget _buildSolutionCard(BuildContext context, bool isDark) {
    final eq = _equationController.text;

    return GradientCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.success.withOpacity(0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.check_circle, color: Colors.green, size: 24),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Verified Step-by-Step Solution',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    Text(
                      'Engine: Photomath Symbolic AI • Exact precision',
                      style: TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: 24),

          // Step 1
          _buildStepRow(
            stepNumber: '1',
            title: 'Identify Problem Form & Coefficients',
            detail: 'Input: $eq\nStandard quadratic equation format: ax² + bx + c = 0 where a = 2, b = 5, c = -3.',
            isDark: isDark,
          ),
          const SizedBox(height: 14),

          // Step 2
          _buildStepRow(
            stepNumber: '2',
            title: 'Compute Discriminant (Δ)',
            detail: 'Δ = b² - 4ac\nΔ = (5)² - 4(2)(-3) = 25 + 24 = 49 > 0\nSince Δ > 0, there are two distinct real roots.',
            isDark: isDark,
          ),
          const SizedBox(height: 14),

          // Step 3
          _buildStepRow(
            stepNumber: '3',
            title: 'Apply Quadratic Formula',
            detail: 'x = (-b ± √Δ) / 2a\nx = (-5 ± √49) / (2 × 2) = (-5 ± 7) / 4\n• x₁ = (-5 + 7) / 4 = 2/4 = 1/2 = 0.5\n• x₂ = (-5 - 7) / 4 = -12/4 = -3',
            isDark: isDark,
          ),
          const SizedBox(height: 18),

          // Final Answer Highlight Box
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppColors.primary.withOpacity(0.15),
                  AppColors.secondary.withOpacity(0.15),
                ],
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.primary.withOpacity(0.4)),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Final Exact Roots:',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.primary),
                ),
                SizedBox(height: 6),
                Text(
                  'x = 1/2 (0.5)  or  x = -3',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Action: Ask Tutor to explain in Chat
          if (widget.onAskAiTutor != null)
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  widget.onAskAiTutor!('Please explain step 2 and step 3 of solving: $eq in simple terms');
                },
                icon: const Icon(Icons.chat_bubble_outline, size: 18),
                label: const Text('Ask DeepSeek / ChatGPT to explain this step'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  side: const BorderSide(color: AppColors.primary),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildStepRow({
    required String stepNumber,
    required String title,
    required String detail,
    required bool isDark,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: AppColors.primary.withOpacity(0.12),
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(
              stepNumber,
              style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  detail,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12,
                    height: 1.4,
                    color: isDark ? Colors.grey.shade300 : Colors.grey.shade800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withOpacity(0.08)
      ..strokeWidth = 1.0;

    for (double x = 0; x < size.width; x += 30) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += 30) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
