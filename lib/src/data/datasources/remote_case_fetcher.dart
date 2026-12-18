import 'package:dio/dio.dart';

/// Remote datasource responsible solely for downloading case files (e.g.
/// Discord attachment links or raw JSON URLs) over HTTP/HTTPS.
class RemoteCaseFetcher {
  const RemoteCaseFetcher();

  Future<String> fetchText(String url) async {
    final Response<String> response = await Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 12),
        receiveTimeout: const Duration(seconds: 15),
        responseType: ResponseType.plain,
      ),
    ).get<String>(url.trim());
    return response.data ?? '';
  }
}
