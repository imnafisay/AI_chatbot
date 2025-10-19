import 'package:sembast/sembast.dart';
import 'package:sembast/sembast_io.dart';
import 'package:sembast_web/sembast_web.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import '../models/message_model.dart';
import '../models/chat_session_model.dart';

class DatabaseService {
  static const String STORE_NAME = 'messages';
  static const String SESSIONS_STORE = 'chat_sessions';
  static const int MAX_CONTEXT_MESSAGES = 6;
  
  Database? _database;
  final _store = intMapStoreFactory.store(STORE_NAME);
  final _sessionsStore = intMapStoreFactory.store(SESSIONS_STORE);

  Future<void> init() async {
    if (kIsWeb) {
      _database = await databaseFactoryWeb.openDatabase('chatbot.db');
    } else {
      final appDir = await getApplicationDocumentsDirectory();
      await appDir.create(recursive: true);
      final dbPath = join(appDir.path, 'chatbot.db');
      _database = await databaseFactoryIo.openDatabase(dbPath);
    }
  }

  Database get database {
    if (_database == null) {
      throw Exception('Database not initialized. Call init() first.');
    }
    return _database!;
  }

  // Chat Sessions
  Future<int> createChatSession(String title) async {
    final session = ChatSession(
      title: title,
      createdAt: DateTime.now(),
      lastMessageAt: DateTime.now(),
    );
    return await _sessionsStore.add(database, session.toMap());
  }

  Future<List<ChatSession>> getAllChatSessions() async {
    final records = await _sessionsStore.find(
      database,
      finder: Finder(sortOrders: [SortOrder('lastMessageAt', false)]),
    );
    return records.map((snapshot) {
      return ChatSession.fromMap(snapshot.value, snapshot.key);
    }).toList();
  }

  Future<void> updateChatSession(int sessionId, String title) async {
    await _sessionsStore.record(sessionId).update(database, {
      'title': title,
      'lastMessageAt': DateTime.now().millisecondsSinceEpoch,
    });
  }

  Future<void> deleteChatSession(int sessionId) async {
    await _sessionsStore.record(sessionId).delete(database);
    // Delete all messages in this session
    await _store.delete(
      database,
      finder: Finder(filter: Filter.equals('sessionId', sessionId)),
    );
  }

  // Messages
  Future<void> saveMessage(Message message, int sessionId) async {
    final messageMap = message.toMap();
    messageMap['sessionId'] = sessionId;
    await _store.add(database, messageMap);
    
    // Update session's last message time
    await _sessionsStore.record(sessionId).update(database, {
      'lastMessageAt': DateTime.now().millisecondsSinceEpoch,
    });
  }

  Future<List<Message>> getMessagesForSession(int sessionId) async {
    final records = await _store.find(
      database,
      finder: Finder(
        filter: Filter.equals('sessionId', sessionId),
        sortOrders: [SortOrder('timestamp', true)],
      ),
    );
    return records.map((snapshot) {
      return Message.fromMap(snapshot.value, snapshot.key);
    }).toList();
  }

  Future<List<Message>> getContextMessages(int sessionId) async {
    final records = await _store.find(
      database,
      finder: Finder(
        filter: Filter.equals('sessionId', sessionId),
        sortOrders: [SortOrder('timestamp', false)],
        limit: MAX_CONTEXT_MESSAGES,
      ),
    );
    return records.map((snapshot) {
      return Message.fromMap(snapshot.value, snapshot.key);
    }).toList().reversed.toList();
  }

  Future<void> clearAllMessages() async {
    await _store.delete(database);
    await _sessionsStore.delete(database);
  }
}