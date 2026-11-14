import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/localization/language_provider.dart';
import 'package:smartlearn_ai/features/ai_tutor/data/ai_repository.dart';
import 'package:smartlearn_ai/features/ai_tutor/presentation/ai_provider.dart';
import 'package:smartlearn_ai/features/ai_tutor/presentation/deepseek_thinking_accordion.dart';
import 'package:smartlearn_ai/features/ai_tutor/presentation/photomath_solver_view.dart';
import 'package:smartlearn_ai/features/ai_tutor/presentation/ai_directory_screen.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';
import 'package:smartlearn_ai/core/widgets/app_logo.dart';
import 'package:smartlearn_ai/core/widgets/animated_pressable.dart';

class AiTutorScreen extends ConsumerStatefulWidget {
  const AiTutorScreen({super.key});

  @override
  ConsumerState<AiTutorScreen> createState() => _AiTutorScreenState();
}

class _AiTutorScreenState extends ConsumerState<AiTutorScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  AiConversationModel? _activeConversation;

  String _selectedProvider = 'openai';
  String _selectedModel = 'gpt-4o';

  final List<String> _suggestedPrompts = [
    'Explain Dijkstra Algorithm step-by-step',
    'GPT-4o: Solve quadratic equation 2x^2 + 5x - 12 = 0',
    'Generate 5 practice exam questions on Ethiopian Grade 12 Physics',
    'Translate and explain Newton Laws in Amharic (አማርኛ)',
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  void _sendMessage([String? presetText]) {
    final text = (presetText ?? _controller.text).trim();
    if (text.isEmpty) return;

    ref.read(chatProvider(_activeConversation).notifier).sendMessage(
          text,
          _selectedProvider,
          _selectedModel,
        );
    if (presetText == null) _controller.clear();

    Future.delayed(const Duration(milliseconds: 200), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _startNewConversation() {
    setState(() {
      _activeConversation = null;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Started a fresh AI tutoring session')),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const AppLogo(size: 28, borderRadius: 8, showGlow: false),
            const SizedBox(width: 10),
            Text(ref.watch(translationProvider('ai_tutor'))),
          ],
        ),
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppColors.primary,
          unselectedLabelColor: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
          indicatorColor: AppColors.primary,
          indicatorWeight: 3,
          labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          tabs: const [
            Tab(icon: Icon(Icons.chat_bubble_outline, size: 18), text: 'AI Tutor'),
            Tab(icon: Icon(Icons.camera_alt_outlined, size: 18), text: 'Photomath'),
            Tab(icon: Icon(Icons.apps_rounded, size: 18), text: 'AI Apps Store'),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_comment_outlined),
            tooltip: 'New Conversation',
            onPressed: _startNewConversation,
          ),
        ],
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // Tab 1: AI Chat & Reasoning Tutor
          _buildChatTab(context, isDark),

          // Tab 2: Photomath & Equation Studio
          PhotomathSolverView(
            onAskAiTutor: (query) {
              _tabController.animateTo(0);
              _sendMessage(query);
            },
          ),

          // Tab 3: AI Apps Directory
          AiDirectoryScreen(
            onSelectModelForChat: (provider, model) {
              setState(() {
                _selectedProvider = provider;
                _selectedModel = model;
              });
              _tabController.animateTo(0);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildChatTab(BuildContext context, bool isDark) {
    final messages = ref.watch(chatProvider(_activeConversation));

    return Column(
      children: [
        // AI Model Quick Switcher
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
            border: Border(
              bottom: BorderSide(
                color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
              ),
            ),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildProviderChip('openai', 'OpenAI GPT-4o', 'gpt-4o', Icons.bolt),
                const SizedBox(width: 8),
                _buildProviderChip('deepseek', 'DeepSeek R1', 'deepseek-r1', Icons.psychology),
                const SizedBox(width: 8),
                _buildProviderChip('gemini', 'Gemini 2.5', 'gemini-2.5-flash', Icons.auto_awesome),
                const SizedBox(width: 8),
                _buildProviderChip('claude', 'Claude 3.5', 'claude-3-5-sonnet', Icons.lightbulb_outline),
              ],
            ),
          ),
        ),

        // OpenAI Active Indicator Banner
        if (_selectedProvider == 'openai')
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFF10A37F).withOpacity(0.12),
              border: Border(
                bottom: BorderSide(color: const Color(0xFF10A37F).withOpacity(0.3)),
              ),
            ),
            child: const Row(
              children: [
                Icon(Icons.bolt, size: 16, color: Color(0xFF10A37F)),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'OpenAI GPT-4o Active: Advanced Academic Reasoning & MoE Curriculum Grounding.',
                    style: TextStyle(color: Color(0xFF10A37F), fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),

        // DeepSeek Active Indicator Banner
        if (_selectedProvider == 'deepseek')
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.12),
              border: Border(
                bottom: BorderSide(color: AppColors.primary.withOpacity(0.3)),
              ),
            ),
            child: Row(
              children: [
                const Icon(Icons.biotech, size: 16, color: AppColors.primary),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'DeepSeek R1 Active: Chain of thought and proof reasoning enabled.',
                    style: TextStyle(color: AppColors.primary, fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                ),
                TextButton(
                  onPressed: () => _tabController.animateTo(1),
                  child: const Text('Try Photomath', style: TextStyle(fontSize: 11)),
                ),
              ],
            ),
          ),

        // Messages View
        Expanded(
          child: messages.isEmpty
              ? SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withOpacity(0.12),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.school, size: 48, color: AppColors.primary),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Your Personal Multi-Model AI Tutor',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Powered by DeepSeek R1, ChatGPT, Gemini, and Claude. Ask any academic question, solve equations, or explore AI tools in the directory.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.grey.shade600, fontSize: 12.5, height: 1.4),
                      ),
                      const SizedBox(height: 20),

                      // Shortcut Action Cards
                      Row(
                        children: [
                          Expanded(
                            child: AnimatedPressable(
                              onTap: () => _tabController.animateTo(1),
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: isDark ? const Color(0xFF1E293B) : Colors.white,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: AppColors.primary.withOpacity(0.3)),
                                ),
                                child: const Column(
                                  children: [
                                    Icon(Icons.camera_alt, color: AppColors.primary, size: 24),
                                    SizedBox(height: 6),
                                    Text('Photomath Scanner', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                                    Text('Instant step solver', style: TextStyle(color: Colors.grey, fontSize: 10)),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: AnimatedPressable(
                              onTap: () => _tabController.animateTo(2),
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: isDark ? const Color(0xFF1E293B) : Colors.white,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: AppColors.secondary.withOpacity(0.3)),
                                ),
                                child: const Column(
                                  children: [
                                    Icon(Icons.hub, color: AppColors.secondary, size: 24),
                                    SizedBox(height: 6),
                                    Text('All AI Apps Store', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                                    Text('12+ Top Assistants', style: TextStyle(color: Colors.grey, fontSize: 10)),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),

                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Suggested Study Prompts',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.grey.shade400 : Colors.grey.shade700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      ..._suggestedPrompts.map((prompt) {
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          width: double.infinity,
                          child: OutlinedButton(
                            onPressed: () => _sendMessage(prompt),
                            style: OutlinedButton.styleFrom(
                              alignment: Alignment.centerLeft,
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              side: BorderSide(
                                color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.arrow_forward_ios, size: 12, color: AppColors.primary),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    prompt,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: isDark ? Colors.white : Colors.black87,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                )
              : ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final msg = messages[index];
                    final isUser = msg.role == 'user';
                    return Container(
                      margin: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
                        children: [
                          if (!isUser) ...[
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                gradient: AppColors.primaryGradient,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.psychology, size: 18, color: Colors.white),
                            ),
                            const SizedBox(width: 8),
                          ],
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: isUser
                                    ? AppColors.primary
                                    : (isDark ? const Color(0xFF1E293B) : Colors.white),
                                borderRadius: BorderRadius.circular(18),
                                border: isUser
                                    ? null
                                    : Border.all(
                                        color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                                      ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.04),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: isUser
                                  ? Text(
                                      msg.content,
                                      style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.4),
                                    )
                                  : DeepSeekThinkingAccordion(
                                      content: msg.content,
                                      isDark: isDark,
                                      modelName: _selectedModel,
                                    ),
                            ),
                          ),
                          if (isUser) ...[
                            const SizedBox(width: 8),
                            CircleAvatar(
                              radius: 14,
                              backgroundColor: AppColors.primaryLight,
                              child: const Icon(Icons.person, size: 18, color: Colors.white),
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
        ),

        // Message Input Bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF0F172A) : Colors.white,
            border: Border(
              top: BorderSide(
                color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
              ),
            ),
          ),
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.camera_alt_outlined, color: AppColors.primary),
                tooltip: 'Scan Equation with Photomath',
                onPressed: () => _tabController.animateTo(1),
              ),
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TextField(
                    controller: _controller,
                    decoration: InputDecoration(
                      hintText: 'Ask $_selectedModel a question...',
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                    onSubmitted: (_) => _sendMessage(),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                decoration: const BoxDecoration(
                  gradient: AppColors.primaryGradient,
                  shape: BoxShape.circle,
                ),
                child: IconButton(
                  icon: const Icon(Icons.send_rounded, color: Colors.white, size: 20),
                  onPressed: () => _sendMessage(),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildProviderChip(String provider, String label, String model, IconData icon) {
    final isSelected = _selectedProvider == provider;
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedProvider = provider;
          _selectedModel = model;
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? AppColors.primary : Colors.grey.withOpacity(0.3),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: isSelected ? Colors.white : Colors.grey),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? Colors.white : Colors.grey.shade600,
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
