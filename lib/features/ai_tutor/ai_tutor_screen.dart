import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/localization/language_provider.dart';
import 'package:smartlearn_ai/features/ai_tutor/data/ai_repository.dart';
import 'package:smartlearn_ai/features/ai_tutor/presentation/ai_provider.dart';

class AiTutorScreen extends ConsumerStatefulWidget {
  const AiTutorScreen({super.key});

  @override
  ConsumerState<AiTutorScreen> createState() => _AiTutorScreenState();
}

class _AiTutorScreenState extends ConsumerState<AiTutorScreen> {
  final TextEditingController _controller = TextEditingController();
  AiConversationModel? _activeConversation;
  
  // Selected Provider & Model combo
  String _selectedProvider = 'openai';
  String _selectedModel = 'gpt-4o';

  void _sendMessage() {
    final text = _controller.text.trim();
    if (text.isEmpty) return;

    ref.read(chatProvider(_activeConversation).notifier).sendMessage(
          text,
          _selectedProvider,
          _selectedModel,
        );
    _controller.clear();
  }

  void _startNewConversation() {
    setState(() {
      _activeConversation = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(chatProvider(_activeConversation));

    return Scaffold(
      appBar: AppBar(
        title: Text(ref.watch(translationProvider('ai_tutor'))),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_comment),
            tooltip: 'New Conversation',
            onPressed: _startNewConversation,
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.psychology),
            tooltip: 'Select AI Model',
            onSelected: (val) {
              final parts = val.split(':');
              setState(() {
                _selectedProvider = parts[0];
                _selectedModel = parts[1];
              });
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Switched to $_selectedProvider ($_selectedModel)')));
            },
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'openai:gpt-4o', child: Text('OpenAI GPT-4o')),
              PopupMenuItem(value: 'gemini:gemini-1.5-pro', child: Text('Google Gemini 1.5 Pro')),
              PopupMenuItem(value: 'claude:claude-3.5-sonnet', child: Text('Anthropic Claude 3.5 Sonnet')),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // Active Model Banner
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 4),
            color: Colors.indigo.withValues(alpha: 0.1),
            child: Text(
              'Powered by: ${_selectedProvider.toUpperCase()} ($_selectedModel)',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.indigo),
            ),
          ),

          Expanded(
            child: messages.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.auto_awesome, size: 64, color: Colors.amber),
                        const SizedBox(height: 16),
                        Text('Start a new conversation with SmartLearn AI', style: TextStyle(color: Colors.grey[600])),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: messages.length,
                    itemBuilder: (context, index) {
                      final msg = messages[index];
                      final isUser = msg.role == 'user';
                      return Align(
                        alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.symmetric(vertical: 6),
                          padding: const EdgeInsets.all(12),
                          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
                          decoration: BoxDecoration(
                            color: isUser ? Theme.of(context).colorScheme.primary : Theme.of(context).cardColor,
                            borderRadius: BorderRadius.circular(16),
                            border: isUser ? null : Border.all(color: Colors.grey.withValues(alpha: 0.2)),
                          ),
                          child: Text(
                            msg.content,
                            style: TextStyle(
                              color: isUser ? Colors.white : (Theme.of(context).brightness == Brightness.dark ? Colors.white : Colors.black87),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
          
          // Input Area
          Container(
            padding: const EdgeInsets.all(12),
            color: Theme.of(context).cardColor,
            child: Row(
              children: [
                IconButton(icon: const Icon(Icons.attach_file), onPressed: () {}),
                Expanded(
                  child: TextField(
                    controller: _controller,
                    decoration: const InputDecoration(
                      hintText: 'Ask AI Tutor anything...',
                      border: InputBorder.none,
                    ),
                    onSubmitted: (_) => _sendMessage(),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.send, color: Colors.indigo),
                  onPressed: _sendMessage,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
