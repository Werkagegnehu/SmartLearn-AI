import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';
import 'package:smartlearn_ai/core/localization/app_localizations.dart';

class DeepSeekThinkingAccordion extends StatefulWidget {
  final String content;
  final bool isDark;
  final String modelName;

  const DeepSeekThinkingAccordion({
    super.key,
    required this.content,
    required this.isDark,
    required this.modelName,
  });

  @override
  State<DeepSeekThinkingAccordion> createState() => _DeepSeekThinkingAccordionState();
}

class _DeepSeekThinkingAccordionState extends State<DeepSeekThinkingAccordion> {
  bool _isExpanded = false;

  @override
  Widget build(BuildContext context) {
    // Check if response contains DeepSeek reasoning block
    String thinkingText = '';
    String answerText = widget.content;

    if (widget.content.contains('> 💭') || widget.content.contains('Thinking Process')) {
      final parts = widget.content.split('\n\n###');
      if (parts.length >= 2) {
        thinkingText = parts[0].replaceAll('> ', '').replaceAll('💭 ', '').trim();
        answerText = '###' + parts.sublist(1).join('\n\n###');
      } else {
        // Fallback split if formatting differs
        final secondSplit = widget.content.split('###');
        if (secondSplit.length >= 2) {
          thinkingText = secondSplit[0].replaceAll('> ', '').trim();
          answerText = '###' + secondSplit.sublist(1).join('###');
        }
      }
    }

    final hasThinking = thinkingText.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Collapsible Thinking Process Accordion
        if (hasThinking) ...[
          GestureDetector(
            onTap: () {
              setState(() {
                _isExpanded = !_isExpanded;
              });
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: widget.isDark
                    ? const Color(0xFF0F172A)
                    : const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.primary.withOpacity(_isExpanded ? 0.6 : 0.25),
                  width: 1.2,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withOpacity(0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.psychology, size: 16, color: AppColors.primary),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      context.tr('deepseek_thinking_title'),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  Icon(
                    _isExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                    color: AppColors.primary,
                    size: 20,
                  ),
                ],
              ),
            ),
          ),
          if (_isExpanded) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: widget.isDark
                    ? const Color(0xFF0A0F1D)
                    : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: widget.isDark ? const Color(0xFF1E293B) : const Color(0xFFCBD5E1),
                ),
              ),
              child: Text(
                thinkingText,
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11.5,
                  height: 1.45,
                  color: widget.isDark ? Colors.cyanAccent.shade100 : const Color(0xFF0F172A),
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
        ],

        // Markdown Formatted Verified Answer
        MarkdownBody(
          data: answerText,
          styleSheet: MarkdownStyleSheet.fromTheme(Theme.of(context)).copyWith(
            p: TextStyle(
              color: widget.isDark ? Colors.grey.shade200 : Colors.grey.shade900,
              fontSize: 14,
              height: 1.5,
            ),
            code: TextStyle(
              backgroundColor: widget.isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
              fontFamily: 'monospace',
              fontSize: 12.5,
            ),
          ),
        ),
        const SizedBox(height: 8),

        // Response Footer (Copy button and model label)
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            InkWell(
              onTap: () {
                Clipboard.setData(ClipboardData(text: widget.content));
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(context.tr('response_copied'))),
                );
              },
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.copy, size: 13, color: Colors.grey),
                  const SizedBox(width: 4),
                  Text(context.tr('copy_word'), style: const TextStyle(color: Colors.grey, fontSize: 11)),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.grey.withOpacity(0.12),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                widget.modelName,
                style: TextStyle(color: Colors.grey.shade500, fontSize: 10, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
