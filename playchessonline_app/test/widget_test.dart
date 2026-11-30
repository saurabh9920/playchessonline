import 'package:flutter_test/flutter_test.dart';
import 'package:playchessonline_app/core/network/api_service.dart';
import 'package:playchessonline_app/core/network/socket_service.dart';
import 'package:playchessonline_app/main.dart';

void main() {
  testWidgets('PlayChessOnlineApp renders AuthScreen with Firebase Google login when unauthenticated',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      PlayChessOnlineRoot(
        apiService: ApiService(),
        socketService: SocketService(),
        restoreSessionOnStart: false,
      ),
    );

    expect(find.text('♚ PlayChessOnline'), findsOneWidget);
    expect(find.text('Continue with Google (Firebase)'), findsOneWidget);
  });
}
