import 'dart:convert';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

/// Sends user messages to Gemini API with CivicHero/app context so the bot
/// can answer app-related and civic complaint questions accurately.
class GeminiChatService {
  static String? get _apiKey {
    final key = dotenv.maybeGet('GEMINI_API_KEY') ?? dotenv.maybeGet('GOOGLE_GEMINI_API_KEY');
    return key?.trim().isEmpty == true ? null : key;
  }

  // Use a current, supported Gemini model for text chat.
  // Previous value gemini-1.5-flash returned 404 for this project.
  static const String _modelName = 'gemini-2.5-flash';

  static const String _systemInstruction = '''
You are a helpful assistant for the CivicHero mobile app. CivicHero is an AI-powered civic issue reporting platform that helps citizens report problems like potholes, broken streetlights, drainage issues, garbage piles, and water leaks.

Your role:
- Answer questions about how to use the CivicHero app (e.g. how to report an issue, check status, use the camera, view history).
- Answer general questions about civic complaints: what they are, why reporting matters, what kinds of issues can be reported (potholes, streetlights, drainage, garbage, water leaks), and how municipal departments typically handle them.
- Be friendly, concise, and accurate. If you are not sure about something specific to the app (e.g. a feature that may have changed), say so and suggest checking the app or support.
- Do not make up feature names or steps; stick to what is described here.

App capabilities (for reference):
- Users can take a photo of a civic issue; the app uses AI to suggest the issue type and department.
- Users can report issues with location, description, and urgency.
- Users can view their report history and status updates.
- The app may send notifications when status changes.
''';

  /// Returns true if a valid API key is configured.
  static bool get isAvailable => _apiKey != null;

  /// Sends [userMessage] to Gemini and returns the model's reply or an error message.
  static Future<ChatResponse> sendMessage(String userMessage) async {
    final key = _apiKey;
    if (key == null) {
      return ChatResponse(error: 'Gemini API key not configured. Add GEMINI_API_KEY to .env');
    }

    final uri = Uri.https(
      'generativelanguage.googleapis.com',
      'v1beta/models/$_modelName:generateContent',
      {'key': key},
    );

    final body = {
      'contents': [
        {
          'role': 'user',
          'parts': [
            {'text': userMessage},
          ],
        },
      ],
      'systemInstruction': {
        'parts': [
          {'text': _systemInstruction},
        ],
      },
      'generationConfig': {
        'temperature': 0.7,
        'maxOutputTokens': 1024,
      },
    };

    try {
      final res = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(body),
      );
      if (res.statusCode != 200) {
        // Try to surface a clearer error from the API response
        String message = 'Request failed: ${res.statusCode}';
        try {
          final err = jsonDecode(res.body) as Map<String, dynamic>;
          final details = err['error']?['message'] ?? err['message'];
          if (details is String && details.isNotEmpty) {
            message = '$message - $details';
          }
        } catch (_) {
          // ignore JSON parse errors, fall back to basic message
        }
        return ChatResponse(error: message);
      }

      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final candidates = data['candidates'] as List<dynamic>?;
      if (candidates == null || candidates.isEmpty) {
        return ChatResponse(error: 'No response from model');
      }

      final content = candidates.first as Map<String, dynamic>;
      final parts = content['content']?['parts'] as List<dynamic>?;
      if (parts == null || parts.isEmpty) {
        return ChatResponse(error: 'Empty response');
      }

      final text = (parts.first as Map<String, dynamic>)['text'] as String?;
      return ChatResponse(text: text?.trim());
    } catch (e) {
      return ChatResponse(error: e.toString());
    }
  }
}

class ChatResponse {
  final String? text;
  final String? error;
  ChatResponse({this.text, this.error});
  bool get isOk => error == null && text != null;
}
