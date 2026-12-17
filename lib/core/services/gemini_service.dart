import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:homehq/core/constants/app_constants.dart';

/// Centralized, resilient Google Gemini AI client with multi-model cascade
/// and automatic retry across active models on the free tier.
class GeminiService {
  GeminiService._();

  /// The active cascade of Gemini models available on this API key.
  /// If the primary model experiences a 503 (high demand) or 429 (rate limit),
  /// the client automatically and seamlessly falls back to the next model.
  static const List<String> candidateModels = [
    'gemini-2.5-flash',
    'gemini-3.6-flash',
    'gemini-3-flash-preview',
    'gemini-3.5-flash',
    'gemini-flash-latest',
  ];

  /// Executes a generateContent request across the candidate models with automatic failover.
  /// Returns the parsed candidate text.
  static Future<String> generate({
    required List<Map<String, dynamic>> contents,
    Map<String, dynamic>? generationConfig,
    String? systemInstruction,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    final apiKey = AppConstants.geminiApiKey.trim();
    if (apiKey.isEmpty) {
      throw const GeminiServiceException('Gemini API key is not configured.');
    }

    final requestBody = <String, dynamic>{
      'contents': contents,
      if (generationConfig != null) 'generationConfig': generationConfig,
      if (systemInstruction != null && systemInstruction.isNotEmpty)
        'systemInstruction': {
          'parts': [{'text': systemInstruction}]
        },
    };

    final bodyJson = jsonEncode(requestBody);
    String? lastError;

    for (final model in candidateModels) {
      final url = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent?key=$apiKey',
      );

      try {
        final response = await http
            .post(
              url,
              headers: {'Content-Type': 'application/json'},
              body: bodyJson,
            )
            .timeout(timeout);

        if (response.statusCode == 200) {
          final jsonResponse = jsonDecode(response.body) as Map<String, dynamic>;
          final candidates = jsonResponse['candidates'] as List<dynamic>?;
          if (candidates != null && candidates.isNotEmpty) {
            final content = candidates[0]['content'] as Map<String, dynamic>?;
            final parts = content?['parts'] as List<dynamic>?;
            if (parts != null && parts.isNotEmpty) {
              final text = parts[0]['text'] as String?;
              if (text != null && text.isNotEmpty) {
                return text;
              }
            }
          }
          throw const GeminiServiceException('Empty response received from AI model.');
        }

        // On 503 (High Demand), 429 (Rate Limit), or 404 (Not Found on key):
        // Record and attempt the next model in the cascade immediately.
        final statusCode = response.statusCode;
        try {
          final errBody = jsonDecode(response.body) as Map<String, dynamic>;
          lastError = (errBody['error']?['message'] as String?) ?? 'HTTP $statusCode';
        } catch (_) {
          lastError = 'HTTP $statusCode';
        }

        debugPrint('[GeminiService] Model $model returned $statusCode: $lastError. Cascading to next candidate...');

        if (statusCode == 503 || statusCode == 429) {
          // Brief 300ms pause before trying the alternate model queue
          await Future<void>.delayed(const Duration(milliseconds: 300));
        }
      } catch (e) {
        lastError = e.toString();
        debugPrint('[GeminiService] Request to $model failed with exception: $e. Cascading to next candidate...');
      }
    }

    // All candidate models in the cascade failed
    throw GeminiServiceException(
      'AI service is momentarily busy. Please try again in a few moments.',
      details: lastError,
    );
  }

  /// Convenience method for text-only prompts (e.g. AI Spending Insights).
  static Future<String> generateText({
    required String prompt,
    String? systemInstruction,
    Duration timeout = const Duration(seconds: 10),
  }) async {
    return generate(
      contents: [
        {
          'parts': [
            {'text': prompt}
          ]
        }
      ],
      systemInstruction: systemInstruction,
      timeout: timeout,
    );
  }

  /// Convenience method for JSON structured output (e.g. receipts and statements).
  static Future<String> generateJson({
    required List<Map<String, dynamic>> parts,
    String? systemInstruction,
    Duration timeout = const Duration(seconds: 35),
  }) async {
    return generate(
      contents: [
        {'parts': parts}
      ],
      generationConfig: {
        'responseMimeType': 'application/json',
      },
      systemInstruction: systemInstruction,
      timeout: timeout,
    );
  }
}

/// User-friendly exception for Gemini API errors.
class GeminiServiceException implements Exception {
  final String message;
  final String? details;

  const GeminiServiceException(this.message, {this.details});

  @override
  String toString() => message;
}
