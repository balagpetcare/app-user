import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranidoctor_user/main.dart';
import 'package:pranidoctor_user/features/auth/auth_api.dart';
import 'package:pranidoctor_user/features/auth/auth_models.dart';
import 'package:pranidoctor_user/features/auth/secure_token_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ActiveServiceApi extends AuthApi {
  ActiveServiceApi()
    : super(baseUrl: 'https://example.invalid', storage: SecureTokenStorage());
  @override
  Future<Map<String, dynamic>> unreadNotifications() async => {'count': 2};
  @override
  Future<Map<String, dynamic>> telemedRequest(
    String method,
    String path, [
    Map<String, dynamic>? body,
  ]) async {
    final now = DateTime.now().toUtc();
    final timing = {
      'id': 'consult1',
      'status': 'AWAITING_DOCTOR',
      'serverNow': now.toIso8601String(),
      'respondBy': now.add(const Duration(minutes: 8)).toIso8601String(),
      'responseWindowSeconds': 600,
      'peerName': 'Dr. Rahman',
    };
    if (path == '/api/telemed/instant/mine') {
      return {
        'consultations': [timing],
      };
    }
    if (path == '/api/telemed/instant/consultations/consult1') return timing;
    throw StateError(path);
  }
}

void main() {
  testWidgets('center services button resumes the active consultation', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final api = ActiveServiceApi();
    final controller = AppController(prefs, authApi: api)
      ..user = const AuthUser(id: 'user1', name: 'Test', phone: '');
    await tester.pumpWidget(PraniDoctorUserApp(controller: controller));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('সেবা').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(InstantWaitingScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    api.dispose();
    controller.dispose();
  });
}
