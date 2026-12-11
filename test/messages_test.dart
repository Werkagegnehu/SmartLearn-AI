import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartlearn_ai/core/localization/app_localizations.dart';
import 'package:smartlearn_ai/core/localization/app_localizations_delegates.dart';
import 'package:smartlearn_ai/core/network/api_client.dart';
import 'package:smartlearn_ai/core/storage/secure_storage.dart';
import 'package:smartlearn_ai/features/auth/data/auth_repository.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_provider.dart';
import 'package:smartlearn_ai/features/main_scaffold.dart';
import 'package:smartlearn_ai/features/messages/data/messaging_models.dart';
import 'package:smartlearn_ai/features/messages/data/messaging_repository.dart';
import 'package:smartlearn_ai/features/messages/data/messaging_ws_service.dart';
import 'package:smartlearn_ai/features/messages/presentation/chat_screen.dart';
import 'package:smartlearn_ai/features/messages/presentation/find_connect_screen.dart';
import 'package:smartlearn_ai/features/messages/presentation/messages_screen.dart';

class _InMemStorage extends SecureStorageService {
  @override
  Future<String?> getAccessToken() async => 'fake-jwt-token';

  @override
  Future<bool> getRememberMe() async => true;
}

class _StubAuthNotifier extends AuthNotifier {
  _StubAuthNotifier(UserAuthModel user) : super(_NoopAuthRepo()) {
    state = AuthState.authenticated(user);
  }
}

class _NoopAuthRepo implements AuthRepository {
  @override
  SecureStorageService get storage => _InMemStorage();

  @override
  Future<UserAuthModel> getCurrentUser() async => UserAuthModel(
        id: 1,
        email: 'student@aau.edu.et',
        fullName: 'Kidus Student',
        role: 'student',
        isActive: true,
        isVerified: true,
      );

  @override
  Future<UserAuthModel> login(String email, String password) => getCurrentUser();

  @override
  Future<void> logout() async {}

  @override
  Future<UserAuthModel> register({
    required String email,
    required String password,
    required String fullName,
    required String role,
    String? institution,
    String? educationLevel,
    String? gradeOrYear,
    String? department,
    String? qualification,
  }) =>
      getCurrentUser();
}

class _FakeSocket implements MessagingSocketService {
  final _events = StreamController<Map<String, dynamic>>.broadcast();
  final _states = StreamController<bool>.broadcast();
  bool _connected = false;
  final List<Map<String, dynamic>> sentEvents = [];

  @override
  Stream<Map<String, dynamic>> get events => _events.stream;

  @override
  Stream<bool> get connectionState => _states.stream;

  @override
  bool get isConnected => _connected;

  @override
  Future<void> connect() async {
    _connected = true;
    _states.add(true);
  }

  @override
  Future<void> disconnect() async {
    _connected = false;
    _states.add(false);
  }

  @override
  void sendEvent(Map<String, dynamic> payload) {
    sentEvents.add(payload);
  }

  void pushServerEvent(Map<String, dynamic> event) {
    _events.add(event);
  }
}

class _FakeMessagingRepository extends MessagingRepository {
  _FakeMessagingRepository() : super(ApiClient(_InMemStorage()), _InMemStorage());

  bool failNextSend = false;
  final List<String> sentClientIds = [];
  List<ConversationSummaryModel> storedConvs = [];
  List<InAppNotificationModel> storedNotifs = [];
  final Map<int, List<ChatMessageModel>> messagesByConv = {};

  static const _teacherPeer = ChatUserSummary(
    id: 2,
    fullName: 'Dr. Abebe Kebede',
    username: 'dr_abebe',
    role: 'teacher',
    institution: 'Addis Ababa University',
    department: 'Physics',
    isOnline: true,
  );

  @override
  Future<MessagingSummaryModel> getSummary() async => MessagingSummaryModel(
        totalUnreadMessages: storedConvs.fold(0, (sum, c) => sum + c.unreadCount),
        pendingRequestsCount: storedConvs.where((c) => c.requestStatus == 'pending').length,
        unreadNotificationsCount: storedNotifs.where((n) => !n.isRead).length,
      );

  @override
  Future<List<ConversationSummaryModel>> listConversations({
    String tab = 'all',
    String? query,
    int limit = 30,
    int offset = 0,
  }) async {
    return storedConvs.where((c) {
      if (tab == 'unread' && c.unreadCount <= 0) return false;
      if (tab == 'teachers' && c.peer?.role != 'teacher') return false;
      if (tab == 'students' && c.peer?.role != 'student') return false;
      if (tab == 'requests' && c.requestStatus != 'pending') return false;
      if (query != null && query.trim().isNotEmpty) {
        return c.displayTitle.toLowerCase().contains(query.toLowerCase());
      }
      return true;
    }).toList();
  }

  @override
  Future<List<InAppNotificationModel>> listNotifications() async => storedNotifs;

  @override
  Future<void> markNotificationRead(int notificationId) async {
    storedNotifs = storedNotifs
        .map((n) => n.id == notificationId ? n.copyWith(isRead: true) : n)
        .toList();
  }

  @override
  Future<List<ChatMessageModel>> getMessages(int convId, {int? beforeId, int? afterId, int limit = 30}) async {
    return messagesByConv[convId] ?? const [];
  }

  @override
  Future<void> markConversationRead(int convId, {int? lastReadMessageId}) async {}

  @override
  Future<Map<String, String>> getAuthHeaders() async => const {'Authorization': 'Bearer fake'};

  @override
  Future<List<ChatUserSummary>> listTeacherDirectory({
    String? query,
    String? institution,
    String? department,
    int? courseId,
  }) async {
    return const [_teacherPeer];
  }

  @override
  Future<List<ChatUserSummary>> listAuthorizedStudentDirectory({
    String? query,
    int? courseId,
  }) async {
    return const [
      ChatUserSummary(
        id: 1,
        fullName: 'Kidus Student',
        username: 'kidus_s',
        role: 'student',
        department: 'Natural Science',
      ),
    ];
  }

  @override
  Future<ConversationSummaryModel> createOrGetDirectConversation({
    int? targetUserId,
    String? username,
  }) async {
    return const ConversationSummaryModel(
      id: 10,
      kind: 'direct',
      peer: _teacherPeer,
      requestStatus: 'accepted',
      peerRequestStatus: 'pending',
    );
  }

  @override
  Future<ChatMessageModel> sendMessageRest({
    required int convId,
    required String clientMsgId,
    required String messageType,
    required String body,
    List<int> attachmentIds = const [],
    int? replyToMessageId,
  }) async {
    sentClientIds.add(clientMsgId);
    if (failNextSend) {
      throw Exception('Offline or server unreachable.');
    }
    final m = ChatMessageModel(
      id: 901,
      conversationId: convId,
      senderId: 1,
      senderName: 'Kidus Student',
      senderRole: 'student',
      clientMsgId: clientMsgId,
      messageType: messageType,
      body: body,
      deliveryStatus: 'delivered',
      createdAt: DateTime.now(),
    );
    messagesByConv[convId] = [...(messagesByConv[convId] ?? const []), m];
    return m;
  }

  @override
  Future<MessagingPrivacySettings> getPrivacySettings() async => const MessagingPrivacySettings();

  @override
  Future<List<ChatUserSummary>> listBlockedUsers() async => const [];

  @override
  Future<ChatAttachmentModel> uploadAttachment({
    required String filePath,
    required String filename,
    int? conversationId,
    CancelToken? cancelToken,
    void Function(int sent, int total)? onProgress,
  }) async {
    return ChatAttachmentModel(
      id: 55,
      originalFilename: filename,
      mimeType: 'application/pdf',
      fileSize: 1024,
      attachmentType: 'document',
      downloadUrl: '/api/v1/messages/attachments/55',
    );
  }
}

void main() {
  testWidgets('MainScaffold displays AI Tutor instead of Courses alongside Messages and other tabs', (tester) async {
    tester.view.physicalSize = const Size(430, 920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final repo = _FakeMessagingRepository();
    final socket = _FakeSocket();
    final student = UserAuthModel(
      id: 1,
      email: 'student@aau.edu.et',
      fullName: 'Kidus Student',
      role: 'student',
      isActive: true,
      isVerified: true,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith((_) => _StubAuthNotifier(student)),
          messagingRepositoryProvider.overrideWithValue(repo),
          messagingSocketProvider.overrideWithValue(socket),
        ],
        child: const MaterialApp(home: MainScaffold()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    final bottomNav = find.byKey(const Key('student_bottom_nav'));
    expect(find.descendant(of: bottomNav, matching: find.text('Home')), findsOneWidget);
    expect(find.descendant(of: bottomNav, matching: find.text('Courses')), findsNothing);
    expect(find.descendant(of: bottomNav, matching: find.text('AI Tutor')), findsOneWidget);
    expect(find.descendant(of: bottomNav, matching: find.text('Messages')), findsOneWidget);
    expect(find.descendant(of: bottomNav, matching: find.text('Quizzes')), findsOneWidget);
    expect(find.descendant(of: bottomNav, matching: find.text('Profile')), findsOneWidget);

    await tester.tap(find.descendant(of: bottomNav, matching: find.text('Messages')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('Start a conversation with a student or teacher.'), findsOneWidget);
  });

  testWidgets('Find & Connect shows teachers directory cleanly for students and hides student directory', (tester) async {
    tester.view.physicalSize = const Size(430, 920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final repo = _FakeMessagingRepository();
    final socket = _FakeSocket();
    final student = UserAuthModel(
      id: 1,
      email: 'student@aau.edu.et',
      fullName: 'Kidus Student',
      role: 'student',
      isActive: true,
      isVerified: true,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith((_) => _StubAuthNotifier(student)),
          messagingRepositoryProvider.overrideWithValue(repo),
          messagingSocketProvider.overrideWithValue(socket),
        ],
        child: MaterialApp(
          home: FindConnectScreen(
            onConversationStarted: (_) async {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Teachers Directory'), findsOneWidget);
    expect(find.text('My Students'), findsNothing);
    expect(find.text('Dr. Abebe Kebede'), findsOneWidget);
    // Private email must not appear anywhere in UI
    expect(find.textContaining('@aau.edu.et'), findsNothing);
  });

  testWidgets('ChatScreen supports emoji picker, PDF preview card, request controls, and offline retry dedup', (tester) async {
    tester.view.physicalSize = const Size(430, 920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final repo = _FakeMessagingRepository();
    final socket = _FakeSocket();
    const conv = ConversationSummaryModel(
      id: 10,
      kind: 'direct',
      peer: _FakeMessagingRepository._teacherPeer,
      requestStatus: 'pending',
    );
    repo.messagesByConv[10] = [
      ChatMessageModel(
        id: 1,
        conversationId: 10,
        senderId: 2,
        senderName: 'Dr. Abebe Kebede',
        senderRole: 'teacher',
        clientMsgId: 't-1',
        messageType: 'file',
        body: 'Review this worksheet PDF',
        attachments: const [
          ChatAttachmentModel(
            id: 77,
            originalFilename: 'Physics_Ch3.pdf',
            mimeType: 'application/pdf',
            fileSize: 20480,
            attachmentType: 'document',
            downloadUrl: '/api/v1/messages/attachments/77',
          ),
        ],
        createdAt: DateTime.now(),
      ),
    ];

    final student = UserAuthModel(
      id: 1,
      email: 'student@aau.edu.et',
      fullName: 'Kidus Student',
      role: 'student',
      isActive: true,
      isVerified: true,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith((_) => _StubAuthNotifier(student)),
          messagingRepositoryProvider.overrideWithValue(repo),
          messagingSocketProvider.overrideWithValue(socket),
        ],
        child: const MaterialApp(home: ChatScreen(conversation: conv)),
      ),
    );
    await tester.pumpAndSettle();

    // Renders PDF card & Message Request banner
    expect(find.text('Physics_Ch3.pdf'), findsOneWidget);
    expect(find.text('Accept'), findsOneWidget);
    expect(find.text('Decline'), findsOneWidget);

    // Toggle emoji picker and insert emoji
    await tester.tap(find.byIcon(Icons.emoji_emotions_outlined));
    await tester.pumpAndSettle();
    expect(find.text('📚'), findsOneWidget);
    await tester.tap(find.text('📚'));
    await tester.pump();

    // Simulate offline failure then retry with exact same clientMsgId
    repo.failNextSend = true;
    await tester.enterText(find.byType(TextField), 'Thank you teacher! 📚');
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pumpAndSettle();

    expect(find.text('Retry'), findsOneWidget);
    repo.failNextSend = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(repo.sentClientIds.length, 2);
    expect(repo.sentClientIds[0], repo.sentClientIds[1]);
    expect(find.text('Retry'), findsNothing);
  });

  testWidgets('Notifications tap navigates directly to matching conversation', (tester) async {
    tester.view.physicalSize = const Size(430, 920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final repo = _FakeMessagingRepository();
    final socket = _FakeSocket();
    repo.storedConvs = [
      const ConversationSummaryModel(
        id: 42,
        kind: 'direct',
        peer: _FakeMessagingRepository._teacherPeer,
        lastMessagePreview: 'See chapter 4 solution',
        unreadCount: 1,
      ),
    ];
    repo.storedNotifs = [
      InAppNotificationModel(
        id: 99,
        kind: 'message',
        title: 'Dr. Abebe Kebede',
        body: 'See chapter 4 solution',
        conversationId: 42,
        senderId: 2,
        isRead: false,
        createdAt: DateTime.now(),
      ),
    ];

    final student = UserAuthModel(
      id: 1,
      email: 'student@aau.edu.et',
      fullName: 'Kidus Student',
      role: 'student',
      isActive: true,
      isVerified: true,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith((_) => _StubAuthNotifier(student)),
          messagingRepositoryProvider.overrideWithValue(repo),
          messagingSocketProvider.overrideWithValue(socket),
        ],
        child: const MaterialApp(home: MessagesScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.notifications_none_rounded));
    await tester.pumpAndSettle();

    expect(find.text('Notifications Center'), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text('See chapter 4 solution'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ChatScreen), findsOneWidget);
    expect(repo.storedNotifs.first.isRead, isTrue);
  });

  testWidgets('MessagesScreen header shows only Messages title cleanly on narrow real-phone viewports',
      (tester) async {
    Future<void> verifyPhoneHeader(Size size, double textScale, Locale locale, String expectedTitle) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final repo = _FakeMessagingRepository();
      final socket = _FakeSocket();
      final student = UserAuthModel(
        id: 1,
        email: 'student@aau.edu.et',
        fullName: 'Kidus Student',
        role: 'student',
        isActive: true,
        isVerified: true,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateProvider.overrideWith((_) => _StubAuthNotifier(student)),
            messagingRepositoryProvider.overrideWithValue(repo),
            messagingSocketProvider.overrideWithValue(socket),
          ],
          child: MaterialApp(
            locale: locale,
            supportedLocales: const [Locale('en'), Locale('am'), Locale('om'), Locale('ti')],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
              FallbackMaterialLocalizationsDelegate(),
              FallbackCupertinoLocalizationsDelegate(),
              FallbackWidgetsLocalizationsDelegate(),
            ],
            builder: (ctx, child) => MediaQuery(
              data: MediaQuery.of(ctx).copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            ),
            home: const MessagesScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Live Student & Teacher Connect'), findsNothing);
      expect(find.text('Student & Teacher Connect'), findsNothing);

      final header = find.byKey(const Key('messages_header'));
      final titleFinder = find.descendant(of: header, matching: find.text(expectedTitle));
      expect(titleFinder, findsOneWidget);

      final headerRect = tester.getRect(header);
      final titleRect = tester.getRect(titleFinder);
      expect(titleRect.height, lessThanOrEqualTo(36.0));
      expect(titleRect.right, lessThanOrEqualTo(headerRect.right));
    }

    await verifyPhoneHeader(const Size(360, 640), 1.0, const Locale('en'), 'Messages');
    await verifyPhoneHeader(const Size(320, 568), 1.3, const Locale('en'), 'Messages');
    await verifyPhoneHeader(const Size(360, 640), 1.2, const Locale('am'), 'መልዕክቶች');
    await verifyPhoneHeader(const Size(360, 640), 1.2, const Locale('om'), 'Ergaawwan');
    await verifyPhoneHeader(const Size(360, 640), 1.2, const Locale('ti'), 'መልእኽትታት');
  });
}
