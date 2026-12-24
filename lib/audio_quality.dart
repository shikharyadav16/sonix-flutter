part of 'main.dart';

/// Only online variants participate in quality selection. A downloaded file
/// always plays from its original location regardless of streaming settings.
extension SongAudio on Song {
  bool get isLocalAudio {
    final path = streamUrl ?? '';
    return id.startsWith('offline_') ||
        path.startsWith('/') ||
        path.startsWith('file:') ||
        path.startsWith(r'\\') ||
        (path.length > 2 && path[1] == ':');
  }

  String? playbackUrl(String quality) =>
      isLocalAudio ? streamUrl : _selectAudio(downloadUrls, streamUrl, quality);

  String? get downloadUrl =>
      isLocalAudio ? null : _selectAudio(downloadUrls, streamUrl);
}

int? _bitrate(Object? value) => int.tryParse(
  RegExp(r'\d+').firstMatch(value?.toString() ?? '')?.group(0) ?? '',
);

String? _onlineAudio(Object? value) {
  if (value is! String) return null;
  final uri = Uri.tryParse(value.trim());
  if (uri == null ||
      !uri.hasAuthority ||
      uri.host.isEmpty ||
      (uri.scheme != 'https' && uri.scheme != 'http')) {
    return null;
  }
  return uri.toString();
}

/// With no streaming limit, take the highest available rate. If a requested
/// rate is absent, prefer a lower one before exceeding a data-saving choice.
String? _selectAudio(
  List<Map<String, dynamic>> variants,
  Object? fallback, [
  String? quality,
]) {
  final rates = <int, String>{};
  String? unlabelled;
  for (final item in variants) {
    final url = _onlineAudio(item['url']) ?? _onlineAudio(item['link']);
    if (url == null) continue;
    final rate = _bitrate(item['quality']);
    if (rate == null || rate <= 0) {
      unlabelled ??= url;
    } else {
      rates.putIfAbsent(rate, () => url);
    }
  }
  if (rates.isEmpty) return _onlineAudio(fallback) ?? unlabelled;
  final limit = _bitrate(quality);
  final sorted = rates.keys.toList()..sort();
  final rate = limit == null
      ? sorted.last
      : sorted.lastWhere((r) => r <= limit, orElse: () => sorted.first);
  return rates[rate];
}
