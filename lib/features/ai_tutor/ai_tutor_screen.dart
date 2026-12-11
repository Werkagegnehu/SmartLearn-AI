import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';

import 'package:smartlearn_ai/features/ai_tutor/data/ai_repository.dart';
import 'package:smartlearn_ai/features/ai_tutor/presentation/ai_provider.dart';
import 'package:smartlearn_ai/features/ai_tutor/presentation/deepseek_thinking_accordion.dart';
import 'package:smartlearn_ai/features/ai_tutor/presentation/photomath_solver_view.dart';
import 'package:smartlearn_ai/features/ai_tutor/presentation/ai_directory_screen.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';
import 'package:smartlearn_ai/core/localization/app_localizations.dart';
import 'package:smartlearn_ai/core/theme/app_palette.dart';
import 'package:smartlearn_ai/core/widgets/animated_pressable.dart';
import 'package:smartlearn_ai/core/widgets/user_avatar.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_provider.dart';
import 'package:smartlearn_ai/features/profile/profile_screen.dart';

class AiTutorScreen extends ConsumerStatefulWidget {
  final String? initialPrompt;
  const AiTutorScreen({super.key, this.initialPrompt});

  @override
  ConsumerState<AiTutorScreen> createState() => _AiTutorScreenState();
}

class _AiTutorScreenState extends ConsumerState<AiTutorScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  AiConversationModel? _activeConversation;

  String _selectedProvider = 'openrouter';
  String _selectedModel = 'openai/gpt-4o';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    if (widget.initialPrompt != null && widget.initialPrompt!.isNotEmpty) {
      _controller.text = widget.initialPrompt!;
    }
  }

  void _sendMessage([String? presetText]) {
    final text = (presetText ?? _controller.text).trim();
    final staged = ref.read(stagedAttachmentsProvider);
    final stagedNotifier = ref.read(stagedAttachmentsProvider.notifier);

    // If there is no text and no attachments, do nothing
    if (text.isEmpty && staged.isEmpty) return;

    // Check if any attachment is still actively uploading
    if (stagedNotifier.isUploading) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.tr('wait_attachments_upload')),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }

    final messageText = text.isEmpty ? context.tr('analyze_attached_material') : text;
    final uploadedModels = stagedNotifier.uploadedModels;

    ref.read(chatProvider(_activeConversation).notifier).sendMessage(
          text: messageText,
          provider: _selectedProvider,
          model: _selectedModel,
          attachments: uploadedModels,
        );

    if (presetText == null) _controller.clear();
    stagedNotifier.clear();

    Future.delayed(const Duration(milliseconds: 250), () {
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
    ref.read(stagedAttachmentsProvider.notifier).clear();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.tr('fresh_ai_session'))),
    );
  }

  // ==================================================
  // ATTACHMENT PICKERS & BOTTOM SHEETS
  // ==================================================

  void _showAttachFileBottomSheet(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? const Color(0xFF0F172A) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.withOpacity(0.4),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF3B82F6).withOpacity(0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.attach_file_rounded, color: Color(0xFF3B82F6), size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            ctx.tr('attach_study_material'),
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                          Text(
                            ctx.tr('attach_formats_20mb'),
                            style: const TextStyle(fontSize: 11, color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Divider(),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0EA5E9).withOpacity(0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.folder_open_rounded, color: Color(0xFF0EA5E9)),
                  ),
                  title: Text(ctx.tr('browse_files'), style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(ctx.tr('browse_files_sub'), style: const TextStyle(fontSize: 11)),
                  onTap: () {
                    Navigator.pop(ctx);
                    _pickDocuments();
                  },
                ),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF8B5CF6).withOpacity(0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.history_rounded, color: Color(0xFF8B5CF6)),
                  ),
                  title: Text(ctx.tr('recent_files'), style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(ctx.tr('recent_files_sub'), style: const TextStyle(fontSize: 11)),
                  onTap: () {
                    Navigator.pop(ctx);
                    _pickDocuments();
                  },
                ),
                const SizedBox(height: 8),
                Center(
                  child: TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(ctx.tr('cancel'), style: const TextStyle(color: Colors.grey)),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showChooseImageBottomSheet(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? const Color(0xFF0F172A) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.withOpacity(0.4),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF8B5CF6).withOpacity(0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.image_outlined, color: Color(0xFF8B5CF6), size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            ctx.tr('upload_study_image'),
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                          Text(
                            ctx.tr('upload_study_image_sub'),
                            style: const TextStyle(fontSize: 11, color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Divider(),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF3B82F6).withOpacity(0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.photo_library_rounded, color: Color(0xFF3B82F6)),
                  ),
                  title: Text(ctx.tr('choose_from_gallery'), style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(ctx.tr('choose_from_gallery_sub'), style: const TextStyle(fontSize: 11)),
                  onTap: () {
                    Navigator.pop(ctx);
                    _pickImage(ImageSource.gallery);
                  },
                ),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withOpacity(0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.camera_alt_rounded, color: Color(0xFF10B981)),
                  ),
                  title: Text(ctx.tr('take_a_photo'), style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(ctx.tr('take_a_photo_sub'), style: const TextStyle(fontSize: 11)),
                  onTap: () {
                    Navigator.pop(ctx);
                    _pickImage(ImageSource.camera);
                  },
                ),
                const SizedBox(height: 8),
                Center(
                  child: TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(ctx.tr('cancel'), style: const TextStyle(color: Colors.grey)),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _pickDocuments() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        allowMultiple: true,
        type: FileType.custom,
        allowedExtensions: [
          'pdf', 'doc', 'docx', 'ppt', 'pptx', 'xls', 'xlsx', 'csv', 'txt', 'rtf'
        ],
      );

      if (result != null && result.files.isNotEmpty) {
        final notifier = ref.read(stagedAttachmentsProvider.notifier);
        for (final f in result.files) {
          if (f.path != null) {
            await notifier.addAndUploadFile(
              filePath: f.path!,
              fileName: f.name,
              fileSize: f.size,
              isImage: false,
              conversationId: _activeConversation?.id,
            );
          }
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.tr('file_selection_error', {'error': '$e'}))),
        );
      }
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picker = ImagePicker();
      if (source == ImageSource.gallery) {
        final images = await picker.pickMultiImage();
        final notifier = ref.read(stagedAttachmentsProvider.notifier);
        for (final img in images) {
          final file = File(img.path);
          final size = await file.length();
          await notifier.addAndUploadFile(
            filePath: img.path,
            fileName: img.name,
            fileSize: size,
            isImage: true,
            conversationId: _activeConversation?.id,
          );
        }
      } else {
        final photo = await picker.pickImage(source: ImageSource.camera);
        if (photo != null) {
          final file = File(photo.path);
          final size = await file.length();
          final notifier = ref.read(stagedAttachmentsProvider.notifier);
          await notifier.addAndUploadFile(
            filePath: photo.path,
            fileName: photo.name,
            fileSize: size,
            isImage: true,
            conversationId: _activeConversation?.id,
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.tr('image_selection_error', {'error': '$e'}))),
        );
      }
    }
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
    final p = AppPalette.of(context);
    final isDark = p.isDark;

    return Scaffold(
      backgroundColor: p.bgTop,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: _buildTopAppBar(context),
            ),
            _buildSegmentedTabBar(context),
            Expanded(
              child: TabBarView(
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
                    onQuickToolSelected: (prompt, provider, model) {
                      setState(() {
                        if (provider != null) _selectedProvider = provider;
                        if (model != null) _selectedModel = model;
                        if (prompt.isNotEmpty) _controller.text = prompt;
                      });
                      _tabController.animateTo(0);
                    },
                    onOpenPhotomath: () {
                      _tabController.animateTo(1);
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopAppBar(BuildContext context) {
    final p = AppPalette.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        // Left: Hamburger Menu + Logo + Branding
        Expanded(
          child: Row(
            children: [
              IconButton(
                icon: Icon(Icons.menu_rounded, color: p.textPrimary, size: 26),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(context.tr('nav_menu_snack')),
                      duration: const Duration(milliseconds: 1200),
                    ),
                  );
                },
              ),
              const SizedBox(width: 8),
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                      color: p.accent.withValues(alpha: p.isDark ? 0.4 : 0.2),
                      blurRadius: 10,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.asset(
                    'assets/icons/smartlearn_logo.png',
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => Container(
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF0052D4), Color(0xFF00D2FF)],
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.school, color: Colors.white, size: 20),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    RichText(
                      overflow: TextOverflow.ellipsis,
                      text: TextSpan(
                        style: const TextStyle(
                          fontFamily: 'Roboto',
                          fontSize: 15.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.2,
                        ),
                        children: [
                          TextSpan(text: 'SmartLearn ', style: TextStyle(color: p.textPrimary)),
                          TextSpan(
                            text: 'AI',
                            style: TextStyle(
                              color: p.isDark ? const Color(0xFFFFB800) : const Color(0xFFD97706),
                              shadows: p.isDark
                                  ? const [Shadow(color: Color(0xFFFFB800), blurRadius: 8)]
                                  : null,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      context.tr('learn_practice_excel'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: p.textMuted,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // Right: New Chat + Notification Bell + Student Avatar
        Row(
          children: [
            IconButton(
              icon: Icon(Icons.add_comment_outlined, color: p.textPrimary, size: 22),
              tooltip: context.tr('new_conversation_ai'),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              onPressed: _startNewConversation,
            ),
            const SizedBox(width: 12),
            Stack(
              clipBehavior: Clip.none,
              children: [
                IconButton(
                  icon: Icon(Icons.notifications_none_rounded, color: p.textPrimary, size: 24),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  onPressed: () {},
                ),
                Positioned(
                  top: -2,
                  right: -2,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: Color(0xFFFF2A6D),
                      shape: BoxShape.circle,
                    ),
                    child: const Text(
                      '3',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 9.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 12),
            Consumer(
              builder: (context, ref, _) {
                final user = ref.watch(authStateProvider).user;
                return AnimatedPressable(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const ProfileScreen()),
                    );
                  },
                  child: SmartUserAvatar(
                    avatarUrl: user?.avatarUrl,
                    fullName: user?.fullName ?? context.tr('student'),
                    size: 36,
                    backgroundColor: p.cardElevated,
                    fallbackAsset: 'assets/images/student_avatar.png',
                    border: Border.all(
                      color: p.accent,
                      width: 1.8,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: p.accent.withValues(alpha: p.isDark ? 0.5 : 0.22),
                        blurRadius: 8,
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSegmentedTabBar(BuildContext context) {
    final p = AppPalette.of(context);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      height: 44,
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: p.border,
          width: 1.2,
        ),
      ),
      child: TabBar(
        controller: _tabController,
        dividerColor: Colors.transparent,
        indicatorSize: TabBarIndicatorSize.tab,
        indicator: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF0052D4), Color(0xFF00D2FF)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: p.accent.withValues(alpha: p.isDark ? 0.4 : 0.22),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        labelColor: Colors.white,
        unselectedLabelColor: p.textMuted,
        labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
        unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
        tabs: [
          Tab(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.chat_bubble_outline_rounded, size: 16),
                  const SizedBox(width: 6),
                  Text(context.tr('ai_tutor_tab')),
                ],
              ),
            ),
          ),
          Tab(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.camera_alt_outlined, size: 16),
                  const SizedBox(width: 6),
                  Text(context.tr('photomath_tab')),
                ],
              ),
            ),
          ),
          Tab(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.apps_rounded, size: 16),
                  const SizedBox(width: 6),
                  Text(context.tr('ai_apps_store_tab')),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChatTab(BuildContext context, bool isDark) {
    final messages = ref.watch(chatProvider(_activeConversation));
    final stagedAttachments = ref.watch(stagedAttachmentsProvider);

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
                _buildProviderChip('openrouter', 'OpenRouter GPT-4o', 'openai/gpt-4o', Icons.bolt),
                const SizedBox(width: 8),
                _buildProviderChip('openrouter', 'OpenRouter Claude 3.5', 'anthropic/claude-3.5-sonnet', Icons.lightbulb_outline),
                const SizedBox(width: 8),
                _buildProviderChip('openrouter', 'OpenRouter DeepSeek R1', 'deepseek/deepseek-r1', Icons.psychology),
                const SizedBox(width: 8),
                _buildProviderChip('openrouter', 'OpenRouter GPT-4o-Mini', 'openai/gpt-4o-mini', Icons.speed),
              ],
            ),
          ),
        ),

        // OpenRouter Active Indicator Banner
        if (_selectedProvider == 'openrouter')
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFF10A37F).withOpacity(0.12),
              border: Border(
                bottom: BorderSide(color: const Color(0xFF10A37F).withOpacity(0.3)),
              ),
            ),
            child: Row(
              children: [
                const Icon(Icons.bolt, size: 16, color: Color(0xFF10A37F)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    context.tr('openrouter_live_banner', {'model': _selectedModel}),
                    style: const TextStyle(color: Color(0xFF10A37F), fontSize: 11, fontWeight: FontWeight.bold),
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
                Expanded(
                  child: Text(
                    context.tr('deepseek_active_banner'),
                    style: const TextStyle(color: AppColors.primary, fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                ),
                TextButton(
                  onPressed: () => _tabController.animateTo(1),
                  child: Text(context.tr('try_photomath'), style: const TextStyle(fontSize: 11)),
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
                      Text(
                        context.tr('personal_multi_model_tutor'),
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        context.tr('personal_multi_model_desc'),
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
                                child: Column(
                                  children: [
                                    const Icon(Icons.camera_alt, color: AppColors.primary, size: 24),
                                    const SizedBox(height: 6),
                                    Text(context.tr('photomath_scanner'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                                    Text(context.tr('instant_step_solver'), style: const TextStyle(color: Colors.grey, fontSize: 10)),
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
                                child: Column(
                                  children: [
                                    const Icon(Icons.hub, color: AppColors.secondary, size: 24),
                                    const SizedBox(height: 6),
                                    Text(context.tr('all_ai_apps_store'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                                    Text(context.tr('top_assistants_12'), style: const TextStyle(color: Colors.grey, fontSize: 10)),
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
                          context.tr('suggested_study_prompts'),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.grey.shade400 : Colors.grey.shade700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      ...[
                        context.tr('prompt_newton'),
                        context.tr('prompt_quad'),
                        context.tr('prompt_euee'),
                        context.tr('prompt_photosynthesis'),
                      ].map((prompt) {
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
                              decoration: const BoxDecoration(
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
                              child: Column(
                                crossAxisAlignment: isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                                children: [
                                  // Render attachments inside user message bubble
                                  if (msg.attachments.isNotEmpty) ...[
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: msg.attachments.map((att) {
                                        final isDoc = att.attachmentType == 'document';
                                        return Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                          decoration: BoxDecoration(
                                            color: Colors.black.withOpacity(0.2),
                                            borderRadius: BorderRadius.circular(10),
                                            border: Border.all(color: Colors.white.withOpacity(0.25)),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                isDoc ? Icons.description_rounded : Icons.image_rounded,
                                                size: 16,
                                                color: Colors.white,
                                              ),
                                              const SizedBox(width: 6),
                                              ConstrainedBox(
                                                constraints: const BoxConstraints(maxWidth: 160),
                                                child: Text(
                                                  att.originalFilename,
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                '(${att.formattedSize})',
                                                style: TextStyle(
                                                  color: Colors.white.withOpacity(0.8),
                                                  fontSize: 10,
                                                ),
                                              ),
                                            ],
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                    const SizedBox(height: 8),
                                  ],
                                  if (isUser)
                                    Text(
                                      msg.content,
                                      style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.4),
                                    )
                                  else
                                    DeepSeekThinkingAccordion(
                                      content: msg.content,
                                      isDark: isDark,
                                      modelName: _selectedModel,
                                    ),
                                ],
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

        // ==================================================
        // ATTACHMENT PREVIEW TRAY (Above Input Bar)
        // ==================================================
        if (stagedAttachments.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF0D142E) : const Color(0xFFF1F5F9),
              border: Border(
                top: BorderSide(
                  color: const Color(0xFF00E5FF).withOpacity(0.3),
                  width: 1.2,
                ),
              ),
            ),
            child: SizedBox(
              height: 64,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: stagedAttachments.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (context, index) {
                  final item = stagedAttachments[index];
                  final isUploading = item.status == AttachmentUploadStatus.uploading;
                  final isError = item.status == AttachmentUploadStatus.error;

                  return Container(
                    width: 180,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1E293B) : Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isError
                            ? Colors.redAccent
                            : isUploading
                                ? const Color(0xFF00E5FF)
                                : const Color(0xFF38BDF8).withOpacity(0.5),
                        width: 1,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF00E5FF).withOpacity(0.08),
                          blurRadius: 6,
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        // Thumbnail or File Type Badge
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            width: 44,
                            height: 44,
                            color: item.isImage
                                ? Colors.transparent
                                : _getDocumentBadgeColor(item.fileName).withOpacity(0.2),
                            child: item.isImage && File(item.localPath).existsSync()
                                ? Image.file(
                                    File(item.localPath),
                                    fit: BoxFit.cover,
                                  )
                                : Icon(
                                    _getDocumentIcon(item.fileName),
                                    color: _getDocumentBadgeColor(item.fileName),
                                    size: 24,
                                  ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        // Name and Size / Status
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.fileName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 2),
                              if (isUploading)
                                Row(
                                  children: [
                                    const SizedBox(
                                      width: 10,
                                      height: 10,
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      '${(item.progress * 100).toInt()}%',
                                      style: const TextStyle(fontSize: 9, color: Color(0xFF00E5FF)),
                                    ),
                                  ],
                                )
                              else if (isError)
                                Text(
                                  item.errorMessage ?? context.tr('upload_failed_short'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 9, color: Colors.redAccent),
                                )
                              else
                                Text(
                                  item.formattedSize,
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        // Remove Button
                        GestureDetector(
                          onTap: () => ref
                              .read(stagedAttachmentsProvider.notifier)
                              .removeAttachment(index),
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: Colors.grey.withOpacity(0.2),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.close_rounded, size: 14, color: Colors.grey),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),

        // ==================================================
        // FUTURISTIC CHAT INPUT BAR (Matches Reference Image)
        // ==================================================
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF0A0F24) : Colors.white,
            border: Border(
              top: BorderSide(
                color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
              ),
            ),
          ),
          child: Row(
            children: [
              // 1. Paperclip Button (Attach File)
              Container(
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF131D3B) : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: const Color(0xFF38BDF8).withOpacity(0.4),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF38BDF8).withOpacity(0.12),
                      blurRadius: 8,
                    ),
                  ],
                ),
                child: IconButton(
                  icon: const Icon(Icons.attach_file_rounded, size: 20, color: Color(0xFF38BDF8)),
                  tooltip: context.tr('attach_doc_tooltip'),
                  onPressed: () => _showAttachFileBottomSheet(context),
                  constraints: const BoxConstraints(minWidth: 42, minHeight: 42),
                  padding: EdgeInsets.zero,
                ),
              ),
              const SizedBox(width: 8),

              // 2. Image Button (Choose Image / Camera)
              Container(
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF131D3B) : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: const Color(0xFF818CF8).withOpacity(0.4),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF818CF8).withOpacity(0.12),
                      blurRadius: 8,
                    ),
                  ],
                ),
                child: IconButton(
                  icon: const Icon(Icons.image_outlined, size: 20, color: Color(0xFF818CF8)),
                  tooltip: context.tr('upload_img_tooltip'),
                  onPressed: () => _showChooseImageBottomSheet(context),
                  constraints: const BoxConstraints(minWidth: 42, minHeight: 42),
                  padding: EdgeInsets.zero,
                ),
              ),
              const SizedBox(width: 8),

              // 3. Text Input Field
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF131D3B) : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: isDark ? const Color(0xFF243258) : const Color(0xFFCBD5E1),
                    ),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TextField(
                    controller: _controller,
                    style: TextStyle(
                      color: isDark ? Colors.white : Colors.black87,
                      fontSize: 13.5,
                    ),
                    decoration: InputDecoration(
                      hintText: context.tr('ask_model_hint', {'model': _selectedModel}),
                      hintStyle: TextStyle(
                        color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                        fontSize: 12.5,
                      ),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    onSubmitted: (_) => _sendMessage(),
                  ),
                ),
              ),
              const SizedBox(width: 8),

              // 4. Send Button (Purple Neon Glowing Circular Button)
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    colors: [Color(0xFF8B5CF6), Color(0xFF6366F1)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF8B5CF6).withOpacity(0.45),
                      blurRadius: 10,
                      spreadRadius: 1,
                    ),
                  ],
                ),
                child: IconButton(
                  icon: const Icon(Icons.send_rounded, color: Colors.white, size: 19),
                  onPressed: () => _sendMessage(),
                  padding: EdgeInsets.zero,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildProviderChip(String provider, String label, String model, IconData icon) {
    final p = AppPalette.of(context);
    final isSelected = _selectedProvider == provider && _selectedModel == model;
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
            color: isSelected ? AppColors.primary : p.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: isSelected ? Colors.white : p.textMuted),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? Colors.white : p.textSecondary,
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _getDocumentBadgeColor(String filename) {
    final ext = filename.split('.').last.toLowerCase();
    switch (ext) {
      case 'pdf':
        return Colors.redAccent;
      case 'doc':
      case 'docx':
        return const Color(0xFF2563EB);
      case 'ppt':
      case 'pptx':
        return Colors.orangeAccent;
      case 'xls':
      case 'xlsx':
      case 'csv':
        return const Color(0xFF10B981);
      default:
        return const Color(0xFF00E5FF);
    }
  }

  IconData _getDocumentIcon(String filename) {
    final ext = filename.split('.').last.toLowerCase();
    switch (ext) {
      case 'pdf':
        return Icons.picture_as_pdf_rounded;
      case 'doc':
      case 'docx':
        return Icons.article_rounded;
      case 'ppt':
      case 'pptx':
        return Icons.slideshow_rounded;
      case 'xls':
      case 'xlsx':
      case 'csv':
        return Icons.table_chart_rounded;
      default:
        return Icons.insert_drive_file_rounded;
    }
  }
}
