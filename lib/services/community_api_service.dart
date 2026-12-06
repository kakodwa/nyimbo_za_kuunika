import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'analytics_service.dart';

class CommunityApiService {
  static const String baseUrl = AnalyticsService.baseUrl;
  static const String cloudinaryCloudName = 'dpkicrcxm';
  static const String cloudinaryUploadPreset = 'nyimbo_unsigned_audio';

  static Map<String, String> _headers({String? token}) {
    final Map<String, String> headers = {'Content-Type': 'application/json'};
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Token $token';
    }
    return headers;
  }

  /// Register a new singer account
  static Future<dynamic> register({
    required String username,
    required String password,
    required String displayName,
    String congregation = '',
  }) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/api/auth/register/'),
          headers: _headers(),
          body: jsonEncode({
            'username': username,
            'password': password,
            'display_name': displayName,
            'congregation': congregation,
          }),
        )
        .timeout(const Duration(seconds: 10));

    return {
      'statusCode': response.statusCode,
      'data': jsonDecode(response.body),
    };
  }

  /// Login existing singer account
  static Future<dynamic> login({
    required String username,
    required String password,
  }) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/api/auth/login/'),
          headers: _headers(),
          body: jsonEncode({
            'username': username,
            'password': password,
          }),
        )
        .timeout(const Duration(seconds: 10));

    return {
      'statusCode': response.statusCode,
      'data': jsonDecode(response.body),
    };
  }

  /// Fetch paginated approved recordings for a specific hymn (or 0 for all hymns)
  static Future<dynamic> fetchRecordings({
    required int hymnNumber,
    String sort = 'top',
    int page = 1,
    int pageSize = 15,
    String? token,
  }) async {
    final uri = Uri.parse(
      '$baseUrl/api/hymns/$hymnNumber/recordings/?sort=$sort&page=$page&page_size=$pageSize',
    );
    final response = await http
        .get(uri, headers: _headers(token: token))
        .timeout(const Duration(seconds: 10));

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      if (data is Map) {
        return data;
      }
      if (data is List) {
        return {'recordings': data, 'has_next': false};
      }
    }
    throw Exception('Failed to load recordings (${response.statusCode})');
  }

  /// Upload audio bytes to Cloudinary (works on Android, iOS, and Web), then save in Django
  static Future<bool> uploadAndSubmitRecording({
    required Uint8List audioBytes,
    required String fileName,
    required int hymnNumber,
    required int durationSeconds,
    required String token,
  }) async {
    final cloudinaryUri = Uri.parse(
      'https://api.cloudinary.com/v1_1/$cloudinaryCloudName/video/upload',
    );
    final uploadRequest = http.MultipartRequest('POST', cloudinaryUri)
      ..fields['upload_preset'] = cloudinaryUploadPreset
      ..fields['folder'] = 'nyimbo_recordings/hymn_$hymnNumber'
      ..files.add(
        http.MultipartFile.fromBytes('file', audioBytes, filename: fileName),
      );

    final streamedRes = await uploadRequest.send();
    final resBody = await streamedRes.stream.bytesToString();
    if (streamedRes.statusCode != 200) return false;

    final cloudData = jsonDecode(resBody);
    final secureUrl = cloudData['secure_url'];
    final publicId = cloudData['public_id'];

    final djangoRes = await http
        .post(
          Uri.parse('$baseUrl/api/recordings/submit/'),
          headers: _headers(token: token),
          body: jsonEncode({
            'hymn_number': hymnNumber,
            'audio_url': secureUrl,
            'cloudinary_public_id': publicId,
            'duration_seconds': durationSeconds,
          }),
        )
        .timeout(const Duration(seconds: 10));

    return djangoRes.statusCode == 201;
  }

  /// Toggle like/unlike on an approved recording
  static Future<dynamic> toggleLike({
    required int recordingId,
    required String token,
  }) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/api/recordings/$recordingId/toggle-like/'),
          headers: _headers(token: token),
        )
        .timeout(const Duration(seconds: 8));

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    }
    return null;
  }
}