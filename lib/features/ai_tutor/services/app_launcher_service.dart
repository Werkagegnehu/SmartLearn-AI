import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

class AppLauncherService {
  static const MethodChannel _channel = MethodChannel('com.smartlearn.ai/app_launcher');
  static const String _folderStorageKey = 'smartlearn_ai_apps_folder_shortcuts';
  static const String _removedShortcutsKey = 'smartlearn_ai_apps_removed_shortcuts';

  // Test & simulation hooks
  static Set<String>? _mockInstalledPackages;
  static bool? mockGooglePlaySupported;
  static void Function(String packageName)? mockOnLaunchApp;
  static void Function(String packageName, String? webFallbackUrl)? mockOnOpenPlayStore;
  static bool Function(String url)? mockOnOpenExternalUrl;

  static void setMockInstalledPackages(Set<String>? packages) {
    _mockInstalledPackages = packages;
  }

  static void resetMocks() {
    _mockInstalledPackages = null;
    mockGooglePlaySupported = null;
    mockOnLaunchApp = null;
    mockOnOpenPlayStore = null;
    mockOnOpenExternalUrl = null;
  }

  /// Checks whether Google Play Store is available on this device/platform.
  /// Returns `false` on web, desktop targets, or Android devices lacking Google Play.
  Future<bool> isGooglePlaySupported() async {
    if (mockGooglePlaySupported != null) {
      return mockGooglePlaySupported!;
    }
    if (_mockInstalledPackages != null) {
      return true;
    }
    if (kIsWeb || !Platform.isAndroid) {
      return false;
    }
    try {
      final bool? available = await _channel.invokeMethod<bool>('isPlayStoreAvailable');
      return available ?? true;
    } catch (_) {
      return true;
    }
  }

  /// Checks if an Android app with [packageName] is installed on the device.
  /// Never returns true without platform verification (or explicit test mock).
  Future<bool> isAppInstalled(String? packageName) async {
    if (packageName == null || packageName.isEmpty) return false;

    if (_mockInstalledPackages != null) {
      return _mockInstalledPackages!.contains(packageName);
    }

    if (kIsWeb || !Platform.isAndroid) {
      return false;
    }

    try {
      final bool? isInstalled = await _channel.invokeMethod<bool>(
        'isAppInstalled',
        {'packageName': packageName},
      );
      return isInstalled ?? false;
    } on PlatformException catch (e) {
      debugPrint('Error checking package $packageName: ${e.message}');
      return false;
    } catch (e) {
      return false;
    }
  }

  /// Batch-checks installation state for specific declared catalog packages.
  Future<Map<String, bool>> checkInstalledPackages(List<String> packageNames) async {
    final cleaned = packageNames.where((p) => p.trim().isNotEmpty).toSet().toList();
    if (cleaned.isEmpty) return {};

    if (_mockInstalledPackages != null) {
      return {for (final p in cleaned) p: _mockInstalledPackages!.contains(p)};
    }

    if (kIsWeb || !Platform.isAndroid) {
      return {for (final p in cleaned) p: false};
    }

    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'areAppsInstalled',
        {'packageNames': cleaned},
      );
      if (raw != null) {
        return {for (final p in cleaned) p: raw[p] == true};
      }
    } catch (_) {}

    final entries = await Future.wait(
      cleaned.map((p) async => MapEntry(p, await isAppInstalled(p))),
    );
    return Map<String, bool>.fromEntries(entries);
  }

  /// Launches an installed Android app directly via its launch intent.
  Future<bool> launchApp(String? packageName) async {
    if (packageName == null || packageName.isEmpty) return false;

    if (mockOnLaunchApp != null) {
      mockOnLaunchApp!(packageName);
      if (_mockInstalledPackages != null) {
        return _mockInstalledPackages!.contains(packageName);
      }
    }

    if (_mockInstalledPackages != null) {
      return _mockInstalledPackages!.contains(packageName);
    }

    if (kIsWeb || !Platform.isAndroid) {
      return false;
    }

    try {
      final bool? launched = await _channel.invokeMethod<bool>(
        'launchApp',
        {'packageName': packageName},
      );
      return launched ?? false;
    } on PlatformException catch (e) {
      debugPrint('Error launching package $packageName: ${e.message}');
      return false;
    } catch (e) {
      return false;
    }
  }

  /// Opens the official Google Play Store listing for [packageName].
  /// Falls back to official HTTPS Play Store listing if Play Store is unavailable.
  Future<bool> openPlayStore(String? packageName, {String? webFallbackUrl}) async {
    if (packageName == null || packageName.isEmpty) {
      if (webFallbackUrl != null && webFallbackUrl.isNotEmpty) {
        return launchExternalUrl(webFallbackUrl);
      }
      return false;
    }

    if (mockOnOpenPlayStore != null) {
      mockOnOpenPlayStore!(packageName, webFallbackUrl);
      return true;
    }

    if (kIsWeb || !Platform.isAndroid) {
      final targetUrl =
          webFallbackUrl ?? 'https://play.google.com/store/apps/details?id=$packageName';
      return launchExternalUrl(targetUrl);
    }

    try {
      final bool? opened = await _channel.invokeMethod<bool>(
        'openPlayStore',
        {
          'packageName': packageName,
          if (webFallbackUrl != null && webFallbackUrl.isNotEmpty) 'playStoreUrl': webFallbackUrl,
        },
      );
      if (opened == true) return true;
    } catch (_) {}

    final fallback =
        webFallbackUrl ?? 'https://play.google.com/store/apps/details?id=$packageName';
    return launchExternalUrl(fallback);
  }

  /// Opens an official HTTPS website safely via external browser.
  Future<bool> launchExternalUrl(String url) async {
    if (mockOnOpenExternalUrl != null) {
      return mockOnOpenExternalUrl!(url);
    }
    try {
      final uri = Uri.parse(url);
      final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!launched) {
        return await launchUrl(uri, mode: LaunchMode.platformDefault);
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  // ==========================================
  // FOLDER PERSISTENCE (SharedPreferences)
  // ==========================================

  /// Retrieves the persisted ordered list of app IDs saved in the AI Apps Folder.
  Future<List<String>> getFolderShortcuts() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_folderStorageKey) ?? [];
  }

  Future<List<String>> _getRemovedShortcuts() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_removedShortcutsKey) ?? [];
  }

  /// Persists the list of app IDs in the AI Apps Folder.
  Future<void> saveFolderShortcuts(List<String> shortcuts) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_folderStorageKey, shortcuts);
  }

  /// Synchronizes folder shortcuts with currently installed Android apps:
  /// - Preserves user-chosen ordering for still-installed apps.
  /// - Drops apps no longer installed on the device.
  /// - Automatically adds newly installed apps unless explicitly removed by the user.
  Future<List<String>> syncInstalledAppsWithFolder(
    List<String> orderedInstalledIds,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final installedSet = orderedInstalledIds.toSet();

    final current = prefs.getStringList(_folderStorageKey) ?? [];
    final removed = prefs.getStringList(_removedShortcutsKey) ?? [];

    // Remove uninstalled IDs from both lists so reinstalling re-enables auto-add
    final keptRemoved = removed.where(installedSet.contains).toList();
    final removedSet = keptRemoved.toSet();

    final synced = <String>[
      for (final id in current)
        if (installedSet.contains(id) && !removedSet.contains(id)) id,
    ];
    final syncedSet = synced.toSet();

    for (final id in orderedInstalledIds) {
      if (!syncedSet.contains(id) && !removedSet.contains(id)) {
        synced.add(id);
        syncedSet.add(id);
      }
    }

    await prefs.setStringList(_folderStorageKey, synced);
    await prefs.setStringList(_removedShortcutsKey, keptRemoved);
    return synced;
  }

  /// Adds an installed app shortcut to the folder if not already present.
  Future<List<String>> addFolderShortcut(String appId) async {
    final prefs = await SharedPreferences.getInstance();
    final current = await getFolderShortcuts();
    final removed = await _getRemovedShortcuts();

    final updatedRemoved = removed.where((id) => id != appId).toList();
    await prefs.setStringList(_removedShortcutsKey, updatedRemoved);

    if (!current.contains(appId)) {
      final updated = [...current, appId];
      await saveFolderShortcuts(updated);
      return updated;
    }
    return current;
  }

  /// Removes an app shortcut from the folder (does NOT uninstall the app).
  Future<List<String>> removeFolderShortcut(String appId) async {
    final prefs = await SharedPreferences.getInstance();
    final current = await getFolderShortcuts();
    final removed = await _getRemovedShortcuts();

    final updated = current.where((id) => id != appId).toList();
    final updatedRemoved = removed.contains(appId) ? removed : [...removed, appId];

    await saveFolderShortcuts(updated);
    await prefs.setStringList(_removedShortcutsKey, updatedRemoved);
    return updated;
  }

  /// Reorders shortcuts inside the folder from [oldIndex] to [newIndex] and persists.
  Future<List<String>> reorderShortcuts(int oldIndex, int newIndex) async {
    final current = await getFolderShortcuts();
    if (oldIndex < 0 || oldIndex >= current.length || newIndex < 0 || newIndex > current.length) {
      return current;
    }

    var targetIndex = newIndex;
    if (targetIndex > oldIndex) {
      targetIndex -= 1;
    }
    if (targetIndex < 0) targetIndex = 0;
    if (targetIndex >= current.length) targetIndex = current.length - 1;

    final updated = List<String>.from(current);
    final item = updated.removeAt(oldIndex);
    updated.insert(targetIndex, item);
    await saveFolderShortcuts(updated);
    return updated;
  }

  /// Moves a shortcut to an exact target index in the folder (for drag/drop or arrow swap).
  Future<List<String>> moveFolderShortcut(String appId, int targetIndex) async {
    final current = await getFolderShortcuts();
    final oldIndex = current.indexOf(appId);
    if (oldIndex == -1 || targetIndex < 0 || targetIndex >= current.length || oldIndex == targetIndex) {
      return current;
    }
    final updated = List<String>.from(current);
    updated.removeAt(oldIndex);
    updated.insert(targetIndex, appId);
    await saveFolderShortcuts(updated);
    return updated;
  }
}
