import 'package:flutter/material.dart';

class AiAppItem {
  final String id;
  final String name;
  final String provider;
  final String category; // 'General AI', 'Research', 'Mathematics', 'Writing', 'Productivity'
  final String description;
  final String tag;
  final String? packageName;
  final String? playStoreUrl;
  final String officialWebUrl;
  final List<String> capabilities;
  final Color brandColor;
  final Color secondaryColor;
  final IconData? iconData;
  final String? assetIcon;
  final bool isTopApp;

  const AiAppItem({
    required this.id,
    required this.name,
    required this.provider,
    required this.category,
    required this.description,
    required this.tag,
    this.packageName,
    this.playStoreUrl,
    required this.officialWebUrl,
    required this.capabilities,
    required this.brandColor,
    required this.secondaryColor,
    this.iconData,
    this.assetIcon,
    this.isTopApp = false,
  });

  bool get hasAndroidApp => packageName != null && packageName!.isNotEmpty;
  bool get isWebOnly => !hasAndroidApp;
}

class AiAppsDirectory {
  static const List<String> filterTabs = [
    'All',
    'Installed',
    'Not Installed',
  ];

  static const List<String> categories = [
    'All Categories',
    'General AI',
    'Research',
    'Mathematics',
    'Writing',
    'Productivity',
  ];

  static const List<AiAppItem> apps = [
    // 1. ChatGPT
    AiAppItem(
      id: 'chatgpt',
      name: 'ChatGPT',
      provider: 'OpenAI',
      category: 'General AI',
      description: 'The world\'s leading conversational AI model for academic reasoning, essay drafting, problem-solving, and tutoring.',
      tag: 'Official OpenAI App',
      packageName: 'com.openai.chatgpt',
      playStoreUrl: 'https://play.google.com/store/apps/details?id=com.openai.chatgpt',
      officialWebUrl: 'https://chatgpt.com',
      capabilities: [
        'Advanced Reasoning (GPT-4o)',
        'Multimodal Vision & Camera',
        'Voice Interaction Mode',
        'Study PDF & Document Analysis',
        'Step-by-Step Problem Solving',
      ],
      brandColor: Color(0xFF10A37F),
      secondaryColor: Color(0xFF0D8C6D),
      iconData: Icons.smart_toy_rounded,
      isTopApp: true,
    ),

    // 2. Google Gemini
    AiAppItem(
      id: 'gemini',
      name: 'Gemini',
      provider: 'Google',
      category: 'General AI',
      description: 'Google\'s multimodal AI assistant with 1M+ token context windows, YouTube video analysis, and Google Workspace integration.',
      tag: 'Official Google App',
      packageName: 'com.google.android.apps.bard',
      playStoreUrl: 'https://play.google.com/store/apps/details?id=com.google.android.apps.bard',
      officialWebUrl: 'https://gemini.google.com',
      capabilities: [
        '1M+ Context Token Window',
        'YouTube Video Analysis',
        'Multimodal Camera & Audio',
        'Google Workspace Grounding',
        'Real-Time Web Search',
      ],
      brandColor: Color(0xFF4285F4),
      secondaryColor: Color(0xFF9B51E0),
      assetIcon: 'assets/icons/google.png',
      iconData: Icons.auto_awesome_rounded,
      isTopApp: true,
    ),

    // 3. Anthropic Claude
    AiAppItem(
      id: 'claude',
      name: 'Claude',
      provider: 'Anthropic',
      category: 'Writing',
      description: 'Nuanced AI assistant specializing in human-like academic writing, step-by-step logic, code, and document synthesis.',
      tag: 'Official Anthropic App',
      packageName: 'com.anthropic.claude',
      playStoreUrl: 'https://play.google.com/store/apps/details?id=com.anthropic.claude',
      officialWebUrl: 'https://claude.ai',
      capabilities: [
        'Nuanced Academic Writing',
        'Deep Text Synthesis',
        'Scientific Document Analysis',
        '200K Context Window',
        'Constitutional Safety',
      ],
      brandColor: Color(0xFFD97706),
      secondaryColor: Color(0xFFEA580C),
      iconData: Icons.flare_rounded,
      isTopApp: true,
    ),

    // 4. DeepSeek
    AiAppItem(
      id: 'deepseek',
      name: 'DeepSeek',
      provider: 'DeepSeek AI',
      category: 'Research',
      description: 'Open-weights reasoning engine providing transparent chain-of-thought derivations for high-level mathematics, algorithms, and logic.',
      tag: 'Official DeepSeek App',
      packageName: 'com.deepseek.chat',
      playStoreUrl: 'https://play.google.com/store/apps/details?id=com.deepseek.chat',
      officialWebUrl: 'https://chat.deepseek.com',
      capabilities: [
        'Chain of Thought (CoT R1)',
        'Mathematical Proofs',
        'Algorithm Optimization',
        'Transparent Thought Steps',
        'Fast Code Generation',
      ],
      brandColor: Color(0xFF0284C7),
      secondaryColor: Color(0xFF0369A1),
      iconData: Icons.psychology_rounded,
      isTopApp: true,
    ),

    // 5. Perplexity AI
    AiAppItem(
      id: 'perplexity',
      name: 'Perplexity',
      provider: 'Perplexity AI',
      category: 'Research',
      description: 'Conversational answer engine combining AI synthesis with live academic and web citations for research papers.',
      tag: 'Official Perplexity App',
      packageName: 'ai.perplexity.app.android',
      playStoreUrl: 'https://play.google.com/store/apps/details?id=ai.perplexity.app.android',
      officialWebUrl: 'https://www.perplexity.ai',
      capabilities: [
        'Live Web Citations',
        'Academic Paper Discovery',
        'Pro Search Synthesis',
        'Source Verification',
        'Collection Notebooks',
      ],
      brandColor: Color(0xFF0D9488),
      secondaryColor: Color(0xFF06B6D4),
      iconData: Icons.explore_rounded,
      isTopApp: true,
    ),

    // 6. Microsoft Copilot
    AiAppItem(
      id: 'copilot',
      name: 'Copilot',
      provider: 'Microsoft',
      category: 'Productivity',
      description: 'Everyday AI companion integrated with web search, Microsoft 365, DALL-E image generation, and productivity workflows.',
      tag: 'Official Microsoft App',
      packageName: 'com.microsoft.copilot',
      playStoreUrl: 'https://play.google.com/store/apps/details?id=com.microsoft.copilot',
      officialWebUrl: 'https://copilot.microsoft.com',
      capabilities: [
        'Bing Real-Time Search',
        'DALL-E 3 Image Generation',
        'Document Summarization',
        'Office 365 Integration',
        'Voice Interaction',
      ],
      brandColor: Color(0xFF6366F1),
      secondaryColor: Color(0xFFEC4899),
      iconData: Icons.assistant_rounded,
      isTopApp: true,
    ),

    // 7. Photomath
    AiAppItem(
      id: 'photomath',
      name: 'Photomath',
      provider: 'Google / Photomath',
      category: 'Mathematics',
      description: 'Scan printed or handwritten math equations with camera to receive instant step-by-step solving steps and animated graphs.',
      tag: 'Official Photomath App',
      packageName: 'com.microblink.photomath',
      playStoreUrl: 'https://play.google.com/store/apps/details?id=com.microblink.photomath',
      officialWebUrl: 'https://photomath.com',
      capabilities: [
        'Camera Math OCR',
        'Step-by-Step Derivations',
        'Interactive 2D Graph Plotter',
        'Word Problem Comprehension',
        'Algebra, Calculus & Geometry',
      ],
      brandColor: Color(0xFFF97316),
      secondaryColor: Color(0xFFEF4444),
      iconData: Icons.camera_alt_rounded,
      isTopApp: false,
    ),

    // 8. Grok (xAI)
    AiAppItem(
      id: 'grok',
      name: 'Grok',
      provider: 'xAI',
      category: 'General AI',
      description: 'Real-time AI by xAI with deep reasoning, live knowledge intelligence, and image generation powered by Aurora.',
      tag: 'Official xAI App',
      packageName: 'ai.x.grok',
      playStoreUrl: 'https://play.google.com/store/apps/details?id=ai.x.grok',
      officialWebUrl: 'https://grok.com',
      capabilities: [
        'Real-Time Knowledge Search',
        'DeepSearch & Reasoning',
        'Image Generation',
        'Direct Concise Answers',
      ],
      brandColor: Color(0xFF3F3F46),
      secondaryColor: Color(0xFF18181B),
      iconData: Icons.bolt_rounded,
      isTopApp: false,
    ),

    // 9. Google NotebookLM
    AiAppItem(
      id: 'notebooklm',
      name: 'NotebookLM',
      provider: 'Google Labs',
      category: 'Research',
      description: 'Personalized AI research companion grounded strictly in your uploaded notes, Ethiopian textbooks, and generating audio podcast discussions.',
      tag: 'Official Google App',
      packageName: 'com.google.android.apps.labs.language.tailwind',
      playStoreUrl: 'https://play.google.com/store/apps/details?id=com.google.android.apps.labs.language.tailwind',
      officialWebUrl: 'https://notebooklm.google.com',
      capabilities: [
        'Strict PDF Grounding',
        'Audio Overview Podcasts',
        'Source Citations with Page Numbers',
        'Custom Study Guide Generation',
        'Zero Hallucinations',
      ],
      brandColor: Color(0xFF2563EB),
      secondaryColor: Color(0xFF7C3AED),
      iconData: Icons.menu_book_rounded,
      isTopApp: false,
    ),
  ];

  static AiAppItem? findById(String id) {
    for (final app in apps) {
      if (app.id == id) return app;
    }
    return null;
  }
}
