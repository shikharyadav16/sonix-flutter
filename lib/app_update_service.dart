import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'constants.dart';
import 'user_storage.dart';

class AppUpdateInfo {
  const AppUpdateInfo({
    required this.installedVersion,
    required this.latestVersion,
    required this.updateUrl,
    required this.message,
  });

  final String installedVersion;
  final String latestVersion;
  final String updateUrl;
  final String message;

  bool get needsUpdate =>
      AppUpdateService.isMajorUpdate(installedVersion, latestVersion);
}

enum UpdateCheckStatus { upToDate, updateRequired, unreachable }

class UpdateCheckResult {
  const UpdateCheckResult._(this.status, [this.info]);

  const UpdateCheckResult.upToDate() : this._(UpdateCheckStatus.upToDate);
  const UpdateCheckResult.unreachable() : this._(UpdateCheckStatus.unreachable);
  const UpdateCheckResult.updateRequired(AppUpdateInfo info)
    : this._(UpdateCheckStatus.updateRequired, info);

  final UpdateCheckStatus status;
  final AppUpdateInfo? info;
}

class AppUpdateService {
  AppUpdateService._internal();
  static final AppUpdateService instance = AppUpdateService._internal();

  static const String defaultMessage =
      'To continue using Sonix Music, download the latest version from our official website.';

  /// Optional override used in tests to deterministically simulate server
  /// version responses (returning mismatch info or `null` for up-to-date).
  @visibleForTesting
  Future<AppUpdateInfo?> Function()? checkOverrideForTesting;

  /// Optional override returning full status (including `unreachable`).
  @visibleForTesting
  Future<UpdateCheckResult> Function()? resultOverrideForTesting;

  Uri _versionEndpoint() {
    final base = AppConstants.authApiBaseUrl.replaceAll(RegExp(r'/+$'), '');
    return Uri.parse('$base/api/app/version');
  }

  /// Normalizes a version string like `3.0.3+7` or `v3.0.3` to `3.0.3`.
  @visibleForTesting
  static String normalizeVersion(String raw) {
    var clean = raw.trim();
    if (clean.startsWith('v') || clean.startsWith('V')) {
      clean = clean.substring(1).trim();
    }
    final plusIndex = clean.indexOf('+');
    if (plusIndex != -1) {
      clean = clean.substring(0, plusIndex);
    }
    return clean.trim();
  }

  /// Extracts the numeric major segment from a version string (e.g. `3.0.3` -> `3`).
  @visibleForTesting
  static int? parseMajorVersion(String raw) {
    final clean = normalizeVersion(raw);
    if (clean.isEmpty) return null;
    final majorSegment = clean.split('.').first.trim();
    return int.tryParse(majorSegment);
  }

  /// Returns `true` only when [latestVersion] is a higher major version than
  /// [installedVersion] (e.g. `1.1.3` -> `2.0.0`). Minor/patch updates and
  /// downgrades do not trigger a forced update.
  @visibleForTesting
  static bool isMajorUpdate(String installedVersion, String latestVersion) {
    final installedMajor = parseMajorVersion(installedVersion);
    final latestMajor = parseMajorVersion(latestVersion);
    if (installedMajor == null || latestMajor == null) return false;
    return latestMajor > installedMajor;
  }

  /// Loads any previously confirmed forced-update requirement from storage.
  /// Automatically clears it if the installed app version now matches.
  Future<AppUpdateInfo?> loadCachedUpdate() async {
    try {
      final cached = await UserStorage.getCachedUpdateRequired();
      if (cached == null) return null;
      final pkg = await PackageInfo.fromPlatform();
      final installed = normalizeVersion(pkg.version);
      final latest = normalizeVersion(
        cached['latestVersion']?.toString() ?? '',
      );
      final url = cached['updateUrl']?.toString().trim() ?? '';
      final msg = cached['message']?.toString().trim() ?? '';
      if (installed.isEmpty || latest.isEmpty || url.isEmpty) {
        await UserStorage.clearCachedUpdateRequired();
        return null;
      }
      final info = AppUpdateInfo(
        installedVersion: installed,
        latestVersion: latest,
        updateUrl: url,
        message: msg.isNotEmpty ? msg : defaultMessage,
      );
      if (!info.needsUpdate) {
        await UserStorage.clearCachedUpdateRequired();
        return null;
      }
      return info;
    } catch (_) {
      return null;
    }
  }

  /// Checks the server for the latest app version and distinguishes between
  /// `upToDate`, `updateRequired`, and `unreachable`.
  ///
  /// Confirmed mismatches are cached locally so a transient failure or network
  /// toggle cannot bypass a forced update.
  Future<UpdateCheckResult> checkForUpdateResult({http.Client? client}) async {
    if (resultOverrideForTesting != null) {
      final res = await resultOverrideForTesting!();
      if (res.status == UpdateCheckStatus.updateRequired && res.info != null) {
        await UserStorage.saveCachedUpdateRequired(
          latestVersion: res.info!.latestVersion,
          updateUrl: res.info!.updateUrl,
          message: res.info!.message,
        );
      } else if (res.status == UpdateCheckStatus.upToDate) {
        await UserStorage.clearCachedUpdateRequired();
      }
      return res;
    }
    if (checkOverrideForTesting != null) {
      final info = await checkOverrideForTesting!();
      return info != null
          ? UpdateCheckResult.updateRequired(info)
          : const UpdateCheckResult.upToDate();
    }

    try {
      final pkg = await PackageInfo.fromPlatform();
      final installed = normalizeVersion(pkg.version);
      if (installed.isEmpty) return const UpdateCheckResult.unreachable();

      final httpClient = client ?? http.Client();
      final shouldClose = client == null;
      http.Response response;
      try {
        response = await httpClient
            .get(_versionEndpoint())
            .timeout(const Duration(seconds: 6));
      } finally {
        if (shouldClose) httpClient.close();
      }

      if (response.statusCode != 200) {
        debugPrint(
          '[update] Server returned HTTP ${response.statusCode} for version check',
        );
        return const UpdateCheckResult.unreachable();
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map) return const UpdateCheckResult.unreachable();

      final latest = normalizeVersion(
        decoded['latestVersion']?.toString() ?? '',
      );
      final rawUrl = decoded['updateUrl']?.toString().trim() ?? '';
      final parsedUrl = Uri.tryParse(rawUrl);
      if (latest.isEmpty ||
          parsedUrl == null ||
          !parsedUrl.hasAuthority ||
          (parsedUrl.scheme != 'https' && parsedUrl.scheme != 'http')) {
        return const UpdateCheckResult.unreachable();
      }

      final message = decoded['message']?.toString().trim();
      final updateInfo = AppUpdateInfo(
        installedVersion: installed,
        latestVersion: latest,
        updateUrl: parsedUrl.toString(),
        message: (message != null && message.isNotEmpty)
            ? message
            : defaultMessage,
      );

      if (updateInfo.needsUpdate) {
        await UserStorage.saveCachedUpdateRequired(
          latestVersion: updateInfo.latestVersion,
          updateUrl: updateInfo.updateUrl,
          message: updateInfo.message,
        );
        return UpdateCheckResult.updateRequired(updateInfo);
      }

      await UserStorage.clearCachedUpdateRequired();
      return const UpdateCheckResult.upToDate();
    } catch (e) {
      debugPrint('[update] Version check unreachable: $e');
      return const UpdateCheckResult.unreachable();
    }
  }

  /// Convenience wrapper returning the [AppUpdateInfo] when an update is needed.
  Future<AppUpdateInfo?> checkForUpdate({http.Client? client}) async {
    final result = await checkForUpdateResult(client: client);
    return result.status == UpdateCheckStatus.updateRequired ? result.info : null;
  }

  Future<bool> openUpdateUrl(String url) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null ||
        !uri.hasAuthority ||
        (uri.scheme != 'https' && uri.scheme != 'http')) {
      return false;
    }
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('[update] Could not launch URL: $e');
      return false;
    }
  }
}
