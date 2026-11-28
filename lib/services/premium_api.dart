import 'dart:convert';
import 'package:http/http.dart' as http;

class PremiumApi {
  PremiumApi({http.Client? client}) : client = client ?? http.Client();
  final http.Client client;
  String? token;
  String? uid;

  Uri url(String path) {
    const base = String.fromEnvironment('COACH_API_BASE');
    final origin = ['https', 'http'].contains(Uri.base.scheme)
        ? Uri.base.origin
        : 'http://127.0.0.1:8787';
    final target = Uri.parse(base.isEmpty ? origin : base);
    if (target.scheme != 'https' &&
        !['localhost', '127.0.0.1'].contains(target.host)) {
      throw StateError('A secure service connection is required');
    }
    return target.resolve(path);
  }

  Future<Map<String, dynamic>> request(String path,
      {Map<String, dynamic>? data,
      bool delete = false,
      bool put = false}) async {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
    final response = await (delete
            ? client.delete(url('/api/v1$path'), headers: headers)
            : put && data != null
                ? client.put(url('/api/v1$path'),
                    headers: headers, body: jsonEncode(data))
                : data == null
                    ? client.get(url('/api/v1$path'), headers: headers)
                    : client.post(url('/api/v1$path'),
                        headers: headers, body: jsonEncode(data)))
        .timeout(const Duration(seconds: 65));
    final body =
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    if (response.statusCode >= 400) {
      if (response.statusCode == 401) token = null;
      throw StateError(body['detail'] is String
          ? body['detail']
          : 'Please check your entries and try again.');
    }
    return body;
  }

  Future<void> signIn(String key, String email, String password,
      {bool register = false}) async {
    final response = await client
        .post(
            Uri.https(
                'identitytoolkit.googleapis.com',
                '/v1/accounts:${register ? 'signUp' : 'signInWithPassword'}',
                {'key': key}),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'email': email,
              'password': password,
              'returnSecureToken': true
            }))
        .timeout(const Duration(seconds: 20));
    final result = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw StateError('Sign-in failed. Check your email and password.');
    }
    token = result['idToken'] as String;
    uid = result['localId'] as String;
    if (register) {
      await client
          .post(
              Uri.https('identitytoolkit.googleapis.com',
                  '/v1/accounts:sendOobCode', {'key': key}),
              headers: {'Content-Type': 'application/json'},
              body:
                  jsonEncode({'requestType': 'VERIFY_EMAIL', 'idToken': token}))
          .timeout(const Duration(seconds: 20));
      token = null;
      throw StateError(
          'Verification email requested. Verify your email, then sign in.');
    }
  }

  void signOut() {
    token = null;
    uid = null;
  }

  void dispose() {
    signOut();
    client.close();
  }
}
