import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chatbot_app/main.dart';
import 'package:chatbot_app/services/database_service.dart';

void main() {
  testWidgets('App launches successfully', (WidgetTester tester) async {
    // Initialize the database service for testing
    final databaseService = DatabaseService();
    await databaseService.init();

    // Build our app and trigger a frame
    await tester.pumpWidget(MyApp(databaseService: databaseService));

    // Wait for splash screen to complete
    await tester.pumpAndSettle(const Duration(seconds: 4));

    // Verify that the chat screen loads
    expect(find.text('AI Assistant'), findsOneWidget);
    expect(find.text('Start a conversation'), findsOneWidget);
  });

  testWidgets('New chat button exists in drawer', (WidgetTester tester) async {
    final databaseService = DatabaseService();
    await databaseService.init();

    await tester.pumpWidget(MyApp(databaseService: databaseService));
    await tester.pumpAndSettle(const Duration(seconds: 4));

    // Open the drawer
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();

    // Verify drawer content
    expect(find.text('New Chat'), findsOneWidget);
    expect(find.text('Chat History'), findsOneWidget);
  });
}