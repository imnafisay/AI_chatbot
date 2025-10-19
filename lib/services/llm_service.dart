import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/message_model.dart';

class LLMService {
  static const String BASE_URL = 'http://127.0.0.1:1234/v1/chat/completions';
  
  // Streaming word-by-word response
  Stream<String> sendMessageStream(String userMessage, List<Message> context) async* {
    try {
      List<Map<String, String>> messages = [];
      
      messages.add({
        'role': 'system',
        'content': 'You are a helpful AI assistant. Provide concise and accurate responses.'
      });
      
      for (var msg in context) {
        messages.add({
          'role': msg.isUser ? 'user' : 'assistant',
          'content': msg.text
        });
      }
      
      messages.add({
        'role': 'user',
        'content': userMessage
      });

      final request = http.Request('POST', Uri.parse(BASE_URL));
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode({
        'model': 'qwen2.5-0.5b-instruct',
        'messages': messages,
        'temperature': 0.7,
        'max_tokens': 500,
        'stream': true,
      });

      final streamedResponse = await request.send();

      if (streamedResponse.statusCode == 200) {
        String buffer = '';
        
        await for (var chunk in streamedResponse.stream.transform(utf8.decoder)) {
          buffer += chunk;
          
          // Process complete lines
          while (buffer.contains('\n')) {
            final lineEnd = buffer.indexOf('\n');
            final line = buffer.substring(0, lineEnd).trim();
            buffer = buffer.substring(lineEnd + 1);
            
            if (line.isEmpty || line == 'data: [DONE]') continue;
            
            if (line.startsWith('data: ')) {
              try {
                final jsonData = jsonDecode(line.substring(6));
                final content = jsonData['choices'][0]['delta']['content'];
                if (content != null && content.isNotEmpty) {
                  // Yield word by word
                  final words = content.split(' ');
                  for (var i = 0; i < words.length; i++) {
                    yield words[i] + (i < words.length - 1 ? ' ' : '');
                    await Future.delayed(const Duration(milliseconds: 50));
                  }
                }
              } catch (e) {
                // Skip malformed chunks
              }
            }
          }
        }
      } else {
        yield 'Error: Server returned ${streamedResponse.statusCode}. Please check if LM Studio is running.';
      }
    } catch (e) {
      yield 'Error connecting to LM Studio. Please ensure:\n1. LM Studio is running\n2. Qwen2.5-0.5b model is loaded\n3. Server is started on port 1234\n\nError: $e';
    }
  }
}