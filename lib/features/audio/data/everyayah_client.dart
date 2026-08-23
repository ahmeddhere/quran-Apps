import 'dart:typed_data';

import 'package:dio/dio.dart';

/// Raised when an ayah's audio could not be fetched from EveryAyah.com.
class EveryAyahFetchException implements Exception {
  final String message;
  final Object? cause;

  const EveryAyahFetchException(this.message, [this.cause]);

  @override
  String toString() => 'EveryAyahFetchException: $message';
}

/// Talks to `everyayah.com` — the only place in the app that knows its URL
/// scheme. Everything above this (the download manager, the repository)
/// works in terms of reciter/surah/ayah, never a URL.
class EveryAyahClient {
  static const String _baseUrl = 'https://everyayah.com/data';

  final Dio _dio;

  EveryAyahClient({Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 20),
            ),
          );

  /// `https://everyayah.com/data/{reciterKey}/{SSS}{AAA}.mp3` — `SSS`/`AAA`
  /// zero-padded 3-digit surah/ayah, EveryAyah's own file-naming convention.
  String audioUrl(String reciterKey, int surahNumber, int ayahNumber) {
    final surah = surahNumber.toString().padLeft(3, '0');
    final ayah = ayahNumber.toString().padLeft(3, '0');
    return '$_baseUrl/$reciterKey/$surah$ayah.mp3';
  }

  /// Fetches the raw MP3 bytes for one ayah.
  Future<Uint8List> fetchBytes(
    String reciterKey,
    int surahNumber,
    int ayahNumber, {
    CancelToken? cancelToken,
  }) async {
    final url = audioUrl(reciterKey, surahNumber, ayahNumber);
    try {
      final response = await _dio.get<List<int>>(
        url,
        options: Options(responseType: ResponseType.bytes),
        cancelToken: cancelToken,
      );
      final data = response.data;
      if (data == null || data.isEmpty) {
        throw EveryAyahFetchException('empty response from $url');
      }
      return Uint8List.fromList(data);
    } on DioException catch (error) {
      if (CancelToken.isCancel(error)) rethrow;
      throw EveryAyahFetchException('could not fetch $url', error);
    }
  }
}
