import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/core/services/gemini_service.dart';

void main() {
  group('GeminiService Cascade Architecture Tests', () {
    test('Candidate models list has primary fast models and fallbacks', () {
      expect(GeminiService.candidateModels, isNotEmpty);
      expect(GeminiService.candidateModels.contains('gemini-2.5-flash'), isTrue);
      expect(GeminiService.candidateModels.contains('gemini-3.6-flash'), isTrue);
      expect(GeminiService.candidateModels.contains('gemini-flash-latest'), isTrue);
    });

    test('GeminiServiceException formats clean user-facing error message', () {
      const ex = GeminiServiceException('AI service is temporarily busy.');
      expect(ex.toString(), equals('AI service is temporarily busy.'));
    });
  });
}
