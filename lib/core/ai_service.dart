import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';

class AIService {
  late final String _apiKey;

  AIService() {
    final apiKey = dotenv.env['GEMINI_API_KEY'];
    if (apiKey == null || apiKey.isEmpty) {
      throw Exception('GEMINI_API_KEY is not defined in .env');
    }
    _apiKey = apiKey;
  }

Future<Map<String, dynamic>> extractMedicineInfo(File imageFile) async {
  final imageBytes = await imageFile.readAsBytes();
  final base64Image = base64Encode(imageBytes);

  final prompt = '''
You are an expert pharmaceutical computer vision and medical knowledge assistant.
Examine the provided image of the medicine packaging, label, or prescription carefully.

PRIMARY INSTRUCTIONS:
1. EXTRACT PACKAGING DATA: Read the printed text on the package to extract exact details.
2. EXPLAIN GENERAL USAGE: Based on the identified medicine or active generic ingredient, provide a concise 2-to-3 sentence summary explaining why this medicine is generally prescribed and what condition it treats, written in simple, patient-friendly terms. Provide this exact summary translated into three languages: English (en), Telugu (te), and Tamil (ta).
3. IDENTIFY MEDICINE FORM: Identify the form of the medicine (tablet, capsule, syrup, injection, ointment, drops). If none match or unable to determine, use "unknown".

STRICT ACCURACY RULES:
- If a field on the physical package (such as batch_number, expiry_date, or manufacturer) is missing, blurry, or unreadable, set its JSON value to null. NEVER invent or assume package details.
- For expiry dates, format as YYYY-MM-DD or YYYY-MM whenever possible.
- If the image does not show a medicine package or is completely unreadable, set all general_usage language fields to a translated version of "Unable to identify medicine from the provided image."
''';

  final uri = Uri.parse('https://generativelanguage.googleapis.com/v1beta/interactions');

  final response = await http.post(
    uri,
    headers: {
      'Content-Type': 'application/json',
      'x-goog-api-key': _apiKey,
      'Api-Revision': '2026-05-20',
    },
    body: jsonEncode({
      "model": "gemini-3.5-flash-lite",
      "input": [
        {"type": "text", "text": prompt},
        {
          "type": "image",
          "data": base64Image,
          "mime_type": "image/jpeg"
        }
      ],
      "response_format": {
        "type": "text",
        "mime_type": "application/json",
        "schema": {
          "type": "object",
          "properties": {
            "brand_name": { "type": "string", "description": "Trade name e.g. Okacet, Dolo-650" },
            "generic_name": { "type": "string", "description": "Active active ingredient e.g. Cetirizine Hydrochloride, Paracetamol" },
            "strength": { "type": "string", "description": "Dosage e.g. 10 mg, 650 mg" },
            "medicine_form": { "type": "string", "enum": ["tablet", "capsule", "syrup", "injection", "ointment", "drops", "unknown"] },
            "manufacturer": { "type": "string", "description": "e.g. Cipla Ltd." },
            "batch_number": { "type": "string" },
            "expiry_date": { "type": "string", "description": "YYYY-MM or YYYY-MM-DD" },
            "mrp": { "type": "number", "description": "Numeric price in local currency" },
            "pack_size": { "type": "string", "description": "e.g. 10 Tablets" },
            "is_prescription_required": { "type": "boolean", "description": "True if Schedule H / Rx symbol is present" },
            "general_usage": { 
              "type": "object", 
              "description": "2-3 sentence patient friendly explanation of what this treats, in 3 languages",
              "properties": {
                "en": { "type": "string", "description": "English translation" },
                "te": { "type": "string", "description": "Telugu translation" },
                "ta": { "type": "string", "description": "Tamil translation" }
              },
              "required": ["en", "te", "ta"]
            }
          },
          "required": ["brand_name", "generic_name", "strength", "general_usage"]
        }
      }
    }),
  );

  if (response.statusCode != 200) {
    throw Exception('Failed to extract information: ${response.body}');
  }

  final data = jsonDecode(response.body);

  try {
    final steps = data['steps'] as List;
    final lastStep = steps.last;
    if (lastStep['type'] == 'model_output') {
      final content = lastStep['content'] as List;
      final text = content[0]['text'] as String;
      return jsonDecode(text.trim()) as Map<String, dynamic>;
    } else {
      throw Exception("Unexpected step type: ${lastStep['type']}");
    }
  } catch (e) {
    throw Exception('Failed to parse interaction response: $e');
  }
  }
}
