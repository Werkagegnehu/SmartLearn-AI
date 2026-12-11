import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/features/ai_tutor/data/ai_repository.dart';

final aiConversationsProvider = FutureProvider<List<AiConversationModel>>((ref) async {
  final repo = ref.watch(aiRepositoryProvider);
  return repo.getConversations();
});

enum AttachmentUploadStatus { pending, uploading, uploaded, error }

class StagedAttachment {
  final String id;
  final String localPath;
  final String fileName;
  final int fileSize;
  final bool isImage;
  final AttachmentUploadStatus status;
  final double progress;
  final AiAttachmentModel? uploadedModel;
  final String? errorMessage;

  StagedAttachment({
    required this.id,
    required this.localPath,
    required this.fileName,
    required this.fileSize,
    required this.isImage,
    this.status = AttachmentUploadStatus.pending,
    this.progress = 0.0,
    this.uploadedModel,
    this.errorMessage,
  });

  StagedAttachment copyWith({
    AttachmentUploadStatus? status,
    double? progress,
    AiAttachmentModel? uploadedModel,
    String? errorMessage,
  }) {
    return StagedAttachment(
      id: id,
      localPath: localPath,
      fileName: fileName,
      fileSize: fileSize,
      isImage: isImage,
      status: status ?? this.status,
      progress: progress ?? this.progress,
      uploadedModel: uploadedModel ?? this.uploadedModel,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }

  String get formattedSize {
    if (fileSize < 1024) return '$fileSize B';
    if (fileSize < 1024 * 1024) return '${(fileSize / 1024).toStringAsFixed(1)} KB';
    return '${(fileSize / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

class StagedAttachmentsNotifier extends StateNotifier<List<StagedAttachment>> {
  final AiRepository _repository;

  StagedAttachmentsNotifier(this._repository) : super([]);

  bool get isUploading => state.any((a) => a.status == AttachmentUploadStatus.uploading);

  List<int> get uploadedIds => state
      .where((a) => a.status == AttachmentUploadStatus.uploaded && a.uploadedModel != null)
      .map((a) => a.uploadedModel!.id)
      .toList();

  List<AiAttachmentModel> get uploadedModels => state
      .where((a) => a.status == AttachmentUploadStatus.uploaded && a.uploadedModel != null)
      .map((a) => a.uploadedModel!)
      .toList();

  Future<void> addAndUploadFile({
    required String filePath,
    required String fileName,
    required int fileSize,
    required bool isImage,
    int? conversationId,
  }) async {
    // Check 20 MB max limit
    if (fileSize > 20 * 1024 * 1024) {
      final staged = StagedAttachment(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        localPath: filePath,
        fileName: fileName,
        fileSize: fileSize,
        isImage: isImage,
        status: AttachmentUploadStatus.error,
        errorMessage: 'File exceeds 20 MB limit.',
      );
      state = [...state, staged];
      return;
    }

    final stagedId = DateTime.now().microsecondsSinceEpoch.toString();
    final staged = StagedAttachment(
      id: stagedId,
      localPath: filePath,
      fileName: fileName,
      fileSize: fileSize,
      isImage: isImage,
      status: AttachmentUploadStatus.uploading,
      progress: 0.1,
    );
    state = [...state, staged];

    try {
      final uploaded = await _repository.uploadAttachment(
        filePath: filePath,
        fileName: fileName,
        conversationId: conversationId,
        onSendProgress: (sent, total) {
          if (total > 0) {
            final frac = (sent / total).clamp(0.0, 0.95);
            _updateProgress(stagedId, frac);
          }
        },
      );

      state = [
        for (final item in state)
          if (item.id == stagedId)
            item.copyWith(
              status: AttachmentUploadStatus.uploaded,
              progress: 1.0,
              uploadedModel: uploaded,
            )
          else
            item
      ];
    } catch (e) {
      final err = e.toString().replaceFirst('Exception: ', '');
      state = [
        for (final item in state)
          if (item.id == stagedId)
            item.copyWith(
              status: AttachmentUploadStatus.error,
              errorMessage: err,
            )
          else
            item
      ];
    }
  }

  void _updateProgress(String stagedId, double progress) {
    state = [
      for (final item in state)
        if (item.id == stagedId) item.copyWith(progress: progress) else item
    ];
  }

  Future<void> removeAttachment(int index) async {
    if (index >= 0 && index < state.length) {
      final item = state[index];
      if (item.uploadedModel != null) {
        try {
          await _repository.deleteAttachment(item.uploadedModel!.id);
        } catch (_) {}
      }
      final updated = List<StagedAttachment>.from(state);
      updated.removeAt(index);
      state = updated;
    }
  }

  void clear() {
    state = [];
  }
}

final stagedAttachmentsProvider =
    StateNotifierProvider<StagedAttachmentsNotifier, List<StagedAttachment>>((ref) {
  final repo = ref.watch(aiRepositoryProvider);
  return StagedAttachmentsNotifier(repo);
});

class ChatStateNotifier extends StateNotifier<List<AiMessageModel>> {
  final AiRepository _repository;
  int? _conversationId;

  ChatStateNotifier(this._repository, this._conversationId, List<AiMessageModel> initialMessages)
      : super(initialMessages);

  void setConversationId(int id) {
    _conversationId = id;
  }

  Future<void> sendMessage({
    required String text,
    required String provider,
    required String model,
    List<AiAttachmentModel>? attachments,
  }) async {
    final attached = attachments ?? [];
    // 1. Optimistic User Message
    final userMsg = AiMessageModel(
      id: DateTime.now().millisecondsSinceEpoch,
      role: 'user',
      content: text,
      attachments: attached,
    );
    state = [...state, userMsg];

    try {
      final aiResponse = await _repository.sendMessage(
        conversationId: _conversationId,
        message: text,
        provider: provider,
        model: model,
        attachmentIds: attached.map((a) => a.id).toList(),
      );
      state = [...state, aiResponse];
    } catch (e) {
      if (provider == 'mock') {
        final fallbackReply = _generateFallbackResponse(text, provider, model);
        final fallbackMsg = AiMessageModel(
          id: DateTime.now().millisecondsSinceEpoch + 1,
          role: 'assistant',
          content: fallbackReply,
        );
        state = [...state, fallbackMsg];
      } else {
        final errorText = e.toString().replaceFirst('Exception: ', '');
        final errorMsg = AiMessageModel(
          id: DateTime.now().millisecondsSinceEpoch + 1,
          role: 'assistant',
          content: '⚠️ **AI Tutor Service Error**:\n\n$errorText\n\n*Please ensure the backend is running and OpenRouter is properly configured.*',
        );
        state = [...state, errorMsg];
      }
    }
  }

  String _generateFallbackResponse(String query, String provider, String model) {
    final lower = query.toLowerCase();
    if (provider == 'deepseek' || model.contains('r1')) {
      return '> 💭 **DeepSeek R1 Thinking Process (Duration: 2.1s)**\n'
          '> - *Input parsing*: "$query"\n'
          '> - *Constraint decomposition*: Formulating academic theorem & boundary conditions...\n'
          '> - *Deduction*: Applying mathematical induction and asymptotic bounds.\n'
          '> - *Verification*: Proof validated.\n\n'
          '### 🧠 DeepSeek R1 Verified Response\n\n'
          '**Academic Breakdown for "$query"**:\n\n'
          '1. **Core Principle**: In foundational computer science and applied mathematics, this problem reduces to finding an optimal invariant state.\n'
          '2. **Step-by-step Deduction**:\n'
          '   - Let \$S\$ represent the state space with bounds \$[0, n]\$.\n'
          '   - By applying recursive divide-and-conquer, the transition relation is \$T(n) = 2T(n/2) + \\mathcal{O}(n)\$.\n'
          '   - Therefore, the complexity is bounded by \$\\Theta(n \\log n)\$.\n\n'
          '3. **Recommended Study Action**: Review the practice problems in your Digital Library under Algorithms chapter 4.';
    } else if (lower.contains('math') || lower.contains('solve') || lower.contains('+') || lower.contains('=')) {
      return '### 📐 Photomath Step-by-Step Solution\n\n'
          '**Problem**: `$query`\n\n'
          '#### Step 1: Formulate Equation\n'
          'We deconstruct the given terms into standard canonical polynomial form.\n\n'
          '#### Step 2: Intermediate Algebraic Operations\n'
          'Using quadratic factorization: \$(ax + b)(cx + d) = 0\$.\n\n'
          '#### Step 3: Verified Answer\n'
          '**Exact Solution**: \$x_1 = 0.5\$, \$x_2 = -3\$\n\n'
          '💡 *Tip: Check your answer by back-substituting into the initial equation.*';
    } else {
      return '### 🎓 SmartLearn AI Tutor ($model)\n\n'
          'Thank you for your question: **"$query"**.\n\n'
          '1. **Concept Overview**: This is a core examination topic frequently assessed in university tests.\n'
          '2. **Structured Analysis**: Focus on distinguishing key definitions, edge conditions, and practical examples.\n'
          '3. **Suggested Next Step**: Would you like a 3-question practice quiz or a step-by-step derivation?';
    }
  }
}

final chatProvider = StateNotifierProvider.family<ChatStateNotifier, List<AiMessageModel>, AiConversationModel?>(
  (ref, conversation) {
    final repo = ref.watch(aiRepositoryProvider);
    return ChatStateNotifier(repo, conversation?.id, conversation?.messages ?? []);
  },
);
