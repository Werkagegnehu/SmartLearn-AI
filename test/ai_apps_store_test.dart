import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartlearn_ai/core/localization/app_localizations.dart';
import 'package:smartlearn_ai/core/localization/app_localizations_delegates.dart';
import 'package:smartlearn_ai/core/theme/app_theme.dart';
import 'package:smartlearn_ai/core/theme/appearance_settings.dart';
import 'package:smartlearn_ai/features/ai_tutor/data/ai_apps_directory.dart';
import 'package:smartlearn_ai/features/ai_tutor/presentation/ai_directory_screen.dart';
import 'package:smartlearn_ai/features/ai_tutor/services/app_launcher_service.dart';

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    AppLauncherService.resetMocks();
  });

  tearDown(() {
    AppLauncherService.resetMocks();
  });

  group('AiAppsDirectory Data Catalog Tests', () {
    test('contains all 9 required AI assistants with official Android packages', () {
      final appsById = {for (final a in AiAppsDirectory.apps) a.id: a};

      expect(appsById.keys, containsAll([
        'chatgpt',
        'gemini',
        'claude',
        'deepseek',
        'perplexity',
        'copilot',
        'grok',
        'notebooklm',
        'photomath',
      ]));

      expect(appsById['chatgpt']!.packageName, 'com.openai.chatgpt');
      expect(appsById['gemini']!.packageName, 'com.google.android.apps.bard');
      expect(appsById['claude']!.packageName, 'com.anthropic.claude');
      expect(appsById['deepseek']!.packageName, 'com.deepseek.chat');
      expect(appsById['perplexity']!.packageName, 'ai.perplexity.app.android');
      expect(appsById['copilot']!.packageName, 'com.microsoft.copilot');
      expect(appsById['grok']!.packageName, 'ai.x.grok');
      expect(appsById['notebooklm']!.packageName, 'com.google.android.apps.labs.language.tailwind');
      expect(appsById['photomath']!.packageName, 'com.microblink.photomath');
    });

    test('filter tabs and Play Store URLs are properly configured', () {
      expect(AiAppsDirectory.filterTabs, ['All', 'Installed', 'Not Installed']);
      for (final app in AiAppsDirectory.apps) {
        expect(app.hasAndroidApp, isTrue);
        expect(app.playStoreUrl, 'https://play.google.com/store/apps/details?id=${app.packageName}');
        expect(app.officialWebUrl, startsWith('https://'));
        expect(app.capabilities, isNotEmpty);
      }
    });
  });

  group('AppLauncherService Folder Persistence & Sync Tests', () {
    test('syncs installed apps, persists removals and reorders layout', () async {
      final service = AppLauncherService();

      // 1. Initial sync adds newly installed apps
      var folder = await service.syncInstalledAppsWithFolder(['chatgpt', 'gemini', 'claude']);
      expect(folder, ['chatgpt', 'gemini', 'claude']);

      // 2. Removing an app from folder removes shortcut and preserves removal choice on re-sync
      folder = await service.removeFolderShortcut('gemini');
      expect(folder, ['chatgpt', 'claude']);

      folder = await service.syncInstalledAppsWithFolder(['chatgpt', 'gemini', 'claude', 'deepseek']);
      expect(folder, ['chatgpt', 'claude', 'deepseek']);

      // 3. Reordering shortcuts persists accurately
      folder = await service.moveFolderShortcut('deepseek', 0);
      expect(folder, ['deepseek', 'chatgpt', 'claude']);
      expect(await service.getFolderShortcuts(), ['deepseek', 'chatgpt', 'claude']);

      // 4. Re-adding previously removed shortcut brings it back
      folder = await service.addFolderShortcut('gemini');
      expect(folder, ['deepseek', 'chatgpt', 'claude', 'gemini']);
    });
  });

  group('AiDirectoryScreen Installation Workflow & Folder Tests', () {
    testWidgets('shows Install from Play Store when nothing installed and opens Play Store', (tester) async {
      tester.view.physicalSize = const Size(420, 920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      AppLauncherService.setMockInstalledPackages({});
      String? playStoreOpenedPkg;
      AppLauncherService.mockOnOpenPlayStore = (pkg, _) {
        playStoreOpenedPkg = pkg;
      };

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: AiDirectoryScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Hero Card
      expect(find.text('AI Apps Folder'), findsOneWidget);
      expect(find.text('Install and access your AI apps in one place.'), findsOneWidget);
      expect(find.text('Open AI Apps Folder'), findsOneWidget);
      expect(find.text('0/9'), findsOneWidget);

      // One Search Bar & Filter Tabs
      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('Search AI apps...'), findsOneWidget);
      expect(find.text('All'), findsOneWidget);
      expect(find.text('Installed'), findsOneWidget);
      expect(find.text('Not Installed'), findsOneWidget);

      // Two Sections
      expect(find.text('Installed AI Apps'), findsOneWidget);
      expect(find.text('Available to Install'), findsOneWidget);
      expect(find.text('Install from Play Store'), findsWidgets);
      expect(find.text('Open'), findsNothing);

      // Tap first "Install from Play Store" (ChatGPT)
      await tester.tap(find.text('Install from Play Store').first);
      await tester.pumpAndSettle();

      expect(playStoreOpenedPkg, 'com.openai.chatgpt');
      // Must NOT falsely claim installed until Android reports it
      expect(find.text('0/9'), findsOneWidget);
    });

    testWidgets('empty AI Apps Folder encourages installing first AI app', (tester) async {
      tester.view.physicalSize = const Size(420, 920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      AppLauncherService.setMockInstalledPackages({});

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: AiDirectoryScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open AI Apps Folder'));
      await tester.pumpAndSettle();

      expect(find.text('Your AI Apps Folder is Empty'), findsOneWidget);
      expect(
        find.textContaining('Installing apps automatically adds them to this folder'),
        findsOneWidget,
      );
      expect(find.text('Install Your First AI App'), findsOneWidget);

      // Tapping button dismisses sheet back to store
      await tester.tap(find.text('Install Your First AI App'));
      await tester.pumpAndSettle();

      expect(find.text('Your AI Apps Folder is Empty'), findsNothing);
      expect(find.text('Available to Install'), findsOneWidget);
    });

    testWidgets('shows installed apps with Open button and auto-refreshes on resume', (tester) async {
      tester.view.physicalSize = const Size(420, 920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      AppLauncherService.setMockInstalledPackages({
        'com.openai.chatgpt',
        'com.google.android.apps.bard',
      });

      String? launchedPackage;
      AppLauncherService.mockOnLaunchApp = (pkg) {
        launchedPackage = pkg;
      };

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: AiDirectoryScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('2/9'), findsOneWidget);
      expect(find.text('Open'), findsNWidgets(2));
      expect(find.text('Install from Play Store'), findsNWidgets(7));

      // Launch ChatGPT directly
      await tester.tap(find.text('Open').first);
      await tester.pumpAndSettle();
      expect(launchedPackage, 'com.openai.chatgpt');

      // Simulate returning from Play Store after installing Claude
      AppLauncherService.setMockInstalledPackages({
        'com.openai.chatgpt',
        'com.google.android.apps.bard',
        'com.anthropic.claude',
      });
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      // Claude automatically moves into Installed AI Apps
      expect(find.text('3/9'), findsOneWidget);
      expect(find.text('Open'), findsNWidgets(3));
      expect(find.text('Install from Play Store'), findsNWidgets(6));
      expect(find.textContaining('Claude installed and added to your AI Apps Folder'), findsOneWidget);
    });

    testWidgets('AI Apps Folder supports launching, searching, customizing, reordering, removing and adding', (tester) async {
      tester.view.physicalSize = const Size(420, 920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      AppLauncherService.setMockInstalledPackages({
        'com.openai.chatgpt',
        'com.google.android.apps.bard',
        'com.deepseek.chat',
      });

      String? launchedPackage;
      AppLauncherService.mockOnLaunchApp = (pkg) {
        launchedPackage = pkg;
      };

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: AiDirectoryScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Open Folder Sheet
      await tester.tap(find.text('Open AI Apps Folder'));
      await tester.pumpAndSettle();

      final folderGrid = find.byKey(const Key('ai_apps_folder_grid'));
      expect(folderGrid, findsOneWidget);
      expect(find.text('3 apps in folder'), findsOneWidget);
      expect(find.text('Search apps inside folder...'), findsOneWidget);

      // Tap Gemini inside folder -> launches com.google.android.apps.bard directly
      await tester.tap(find.descendant(of: folderGrid, matching: find.text('Gemini')));
      await tester.pumpAndSettle();
      expect(launchedPackage, 'com.google.android.apps.bard');

      // Search inside folder
      await tester.enterText(
        find.widgetWithText(TextField, 'Search apps inside folder...'),
        'DeepSeek',
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: folderGrid, matching: find.text('DeepSeek')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: folderGrid, matching: find.text('ChatGPT')),
        findsNothing,
      );

      // Clear folder search
      await tester.enterText(
        find.widgetWithText(TextField, 'Search apps inside folder...'),
        '',
      );
      await tester.pumpAndSettle();

      // Toggle Customize mode, reorder ChatGPT right, and verify persisted layout
      await tester.tap(find.text('Customize'));
      await tester.pumpAndSettle();

      await tester.tap(
        find.descendant(of: folderGrid, matching: find.byIcon(Icons.arrow_circle_right_outlined)).first,
      );
      await tester.pumpAndSettle();
      expect(await AppLauncherService().getFolderShortcuts(), ['gemini', 'chatgpt', 'deepseek']);

      // Remove Gemini (now first tile) from folder without uninstalling
      final gridRemoveButtons = find.descendant(
        of: folderGrid,
        matching: find.byIcon(Icons.close_rounded),
      );
      expect(gridRemoveButtons, findsNWidgets(3));
      await tester.tap(gridRemoveButtons.first);
      await tester.pumpAndSettle();

      expect(find.text('2 apps in folder'), findsOneWidget);
      expect(
        find.textContaining('Removed Gemini from folder (app remains installed on your device)'),
        findsOneWidget,
      );

      // Exit customize mode
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      // Re-add Gemini via "+ Add" button
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(find.text('Add Installed Apps to Folder'), findsOneWidget);

      await tester.tap(find.text('Add').last);
      await tester.pumpAndSettle();
      Navigator.pop(tester.element(find.text('Add Installed Apps to Folder')));
      await tester.pumpAndSettle();

      expect(find.text('3 apps in folder'), findsOneWidget);

      // Close folder sheet & confirm all 3 apps are still installed on store
      Navigator.pop(tester.element(find.text('3 apps in folder')));
      await tester.pumpAndSettle();
      expect(find.text('3/9'), findsOneWidget);
    });

    testWidgets('Search, filter chips, and app detail sheet work properly', (tester) async {
      tester.view.physicalSize = const Size(420, 920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      AppLauncherService.setMockInstalledPackages({'com.openai.chatgpt'});

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: AiDirectoryScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Tap 'Installed' filter
      await tester.tap(find.text('Installed'));
      await tester.pumpAndSettle();
      expect(find.text('Installed AI Apps'), findsOneWidget);
      expect(find.text('Available to Install'), findsNothing);

      // Tap 'Not Installed' filter
      await tester.tap(find.text('Not Installed'));
      await tester.pumpAndSettle();
      expect(find.text('Installed AI Apps'), findsNothing);
      expect(find.text('Available to Install'), findsOneWidget);

      // Search for Perplexity in Not Installed
      await tester.enterText(
        find.widgetWithText(TextField, 'Search AI apps...'),
        'perpl',
      );
      await tester.pumpAndSettle();
      expect(find.text('Perplexity'), findsOneWidget);

      // Tap Perplexity card to open App Detail Sheet
      await tester.tap(find.text('Perplexity'));
      await tester.pumpAndSettle();

      expect(find.text('About this AI App'), findsOneWidget);
      expect(find.text('Key Capabilities'), findsOneWidget);
      expect(find.text('Available on Play Store'), findsOneWidget);
    });

    testWidgets(
      'AI Apps Store buttons never clip labels across small screens, portrait/landscape, text scale 1.0/1.3/2.0, Dark/Light themes, and long translations',
      (tester) async {
        Future<void> verifyViewport({
          required Size size,
          required double textScale,
          required ThemeData theme,
          required Locale locale,
          required String expectedOpenLabel,
          required String expectedInstallLabel,
        }) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 48);
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetViewPadding();
          });

          AppLauncherService.mockGooglePlaySupported = true;
          AppLauncherService.setMockInstalledPackages({
            'com.openai.chatgpt',
            'com.anthropic.claude',
          });

          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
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
              home: Scaffold(
                body: const AiDirectoryScreen(),
                bottomNavigationBar: NavigationBar(
                  destinations: const [
                    NavigationDestination(icon: Icon(Icons.home), label: 'Home'),
                    NavigationDestination(icon: Icon(Icons.apps), label: 'AI'),
                  ],
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);

          final mainScrollable = find.descendant(
            of: find.byKey(const Key('ai_directory_scroll_view')),
            matching: find.byType(Scrollable),
          ).first;

          // Check Installed "Open" buttons (ChatGPT, Claude) under real AppTheme/AppearanceSettings padding
          final openTexts = find.text(expectedOpenLabel);
          expect(openTexts, findsWidgets);
          final firstOpenBtn = find.ancestor(of: openTexts.first, matching: find.byType(ElevatedButton));
          final openBtnBox = tester.getRect(firstOpenBtn.first);
          final openTxtBox = tester.getRect(openTexts.first);
          expect(openBtnBox.height, greaterThanOrEqualTo(47.99));
          expect(openTxtBox.height, greaterThan(12.0));
          expect(openTxtBox.top, greaterThanOrEqualTo(openBtnBox.top + 4.0));
          expect(openTxtBox.bottom, lessThanOrEqualTo(openBtnBox.bottom - 4.0));

          // Scroll to uninstalled card (DeepSeek / Perplexity / Copilot / Grok) and check Play Store button
          final installTexts = find.text(expectedInstallLabel);
          await tester.scrollUntilVisible(
            installTexts.first,
            180,
            scrollable: mainScrollable,
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          final installBtn = find.ancestor(of: installTexts.first, matching: find.byType(ElevatedButton));
          final installBtnBox = tester.getRect(installBtn.first);
          final installTxtBox = tester.getRect(installTexts.first);
          expect(installBtnBox.height, greaterThanOrEqualTo(47.99));
          expect(installTxtBox.top, greaterThanOrEqualTo(installBtnBox.top + 4.0));
          expect(installTxtBox.bottom, lessThanOrEqualTo(installBtnBox.bottom - 4.0));
          expect(installTxtBox.height, greaterThan(12.0));
          expect(installTxtBox.top, greaterThanOrEqualTo(installBtnBox.top));
          expect(installTxtBox.bottom, lessThanOrEqualTo(installBtnBox.bottom));

          // Scroll all the way to the very last card (Photomath) cleanly above bottom nav bar
          final lastCard = find.text('Photomath');
          await tester.scrollUntilVisible(
            lastCard,
            240,
            scrollable: mainScrollable,
          );
          await tester.pumpAndSettle();
          expect(lastCard, findsOneWidget);
          expect(tester.takeException(), isNull);
        }

        // Standard Android width, Dark theme (AppearanceSettings global vertical:16 padding), scale 1.0
        await verifyViewport(
          size: const Size(360, 640),
          textScale: 1.0,
          theme: const AppearanceSettings(themeMode: ThemeMode.dark).buildThemeData(Brightness.dark),
          locale: const Locale('en'),
          expectedOpenLabel: 'Open',
          expectedInstallLabel: 'Install from Play Store',
        );

        // Small Android screen (320px), scale 1.3, Light AppTheme (global vertical:18 padding)
        await verifyViewport(
          size: const Size(320, 568),
          textScale: 1.3,
          theme: AppTheme.lightTheme,
          locale: const Locale('en'),
          expectedOpenLabel: 'Open',
          expectedInstallLabel: 'Install from Play Store',
        );

        // Large Accessibility font scale 2.0, Afaan Oromo long button label
        await verifyViewport(
          size: const Size(360, 700),
          textScale: 2.0,
          theme: AppTheme.darkTheme,
          locale: const Locale('om'),
          expectedOpenLabel: 'Bani',
          expectedInstallLabel: 'Play Store Irraa Fe’i',
        );

        // Landscape orientation with Tigrinya localization
        await verifyViewport(
          size: const Size(640, 360),
          textScale: 1.3,
          theme: const AppearanceSettings(themeMode: ThemeMode.dark).buildThemeData(Brightness.dark),
          locale: const Locale('ti'),
          expectedOpenLabel: 'ክፈት',
          expectedInstallLabel: 'ካብ Play Store ትኸል',
        );
      },
    );

    testWidgets('Non-Google-Play platform renders Open website button and shows fallback if launch fails',
        (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      AppLauncherService.mockGooglePlaySupported = false;
      AppLauncherService.setMockInstalledPackages({});
      String? openedUrl;
      bool shouldFailWeb = false;
      AppLauncherService.mockOnOpenExternalUrl = (url) {
        openedUrl = url;
        return !shouldFailWeb;
      };

      await tester.pumpWidget(
        MaterialApp(
          theme: const AppearanceSettings().buildThemeData(Brightness.dark),
          home: const Scaffold(body: AiDirectoryScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Install from Play Store'), findsNothing);
      expect(find.text('Open website'), findsWidgets);

      final mainScrollable = find.descendant(
        of: find.byKey(const Key('ai_directory_scroll_view')),
        matching: find.byType(Scrollable),
      ).first;
      await tester.scrollUntilVisible(
        find.text('Open website').first,
        180,
        scrollable: mainScrollable,
      );
      await tester.pumpAndSettle();

      final webBtn = find.ancestor(of: find.text('Open website').first, matching: find.byType(ElevatedButton));
      final webBtnRect = tester.getRect(webBtn.first);
      final webTxtRect = tester.getRect(find.text('Open website').first);
      expect(webBtnRect.height, greaterThanOrEqualTo(47.99));
      expect(webTxtRect.top, greaterThanOrEqualTo(webBtnRect.top + 4.0));
      expect(webTxtRect.bottom, lessThanOrEqualTo(webBtnRect.bottom - 4.0));

      await tester.tap(find.text('Open website').first);
      await tester.pumpAndSettle();
      expect(openedUrl, 'https://chatgpt.com');

      // Verify clear SnackBar fallback on URL failure
      shouldFailWeb = true;
      await tester.tap(find.text('Open website').first);
      await tester.pumpAndSettle();
      expect(find.textContaining('Unable to open official website for ChatGPT'), findsOneWidget);
    });

    testWidgets('Failed launch of installed app shows SnackBar with working website fallback action',
        (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      AppLauncherService.mockGooglePlaySupported = false;
      AppLauncherService.setMockInstalledPackages({'com.openai.chatgpt'});
      String? openedUrl;
      AppLauncherService.mockOnOpenExternalUrl = (url) {
        openedUrl = url;
        return true;
      };

      await tester.pumpWidget(
        MaterialApp(
          theme: const AppearanceSettings().buildThemeData(Brightness.dark),
          home: const Scaffold(body: AiDirectoryScreen()),
        ),
      );
      await tester.pumpAndSettle();

      final openBtn = find.text('Open').first;
      await tester.ensureVisible(openBtn);
      await tester.pumpAndSettle();

      // Simulate app becoming unavailable before launch completes
      AppLauncherService.setMockInstalledPackages({});
      await tester.tap(openBtn);
      await tester.pumpAndSettle();

      expect(find.byType(SnackBar), findsOneWidget);
      final actionFinder = find.descendant(
        of: find.byType(SnackBar),
        matching: find.text('Open website'),
      );
      expect(actionFinder, findsOneWidget);
      await tester.tap(actionFinder);
      await tester.pumpAndSettle();
      expect(openedUrl, 'https://chatgpt.com');
    });
  });
}
