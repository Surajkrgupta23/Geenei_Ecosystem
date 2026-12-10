import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cp_provider_app/core/config/app_config.dart';
import 'package:cp_provider_app/core/network/dio_firebase_interceptor.dart';
import 'package:cp_provider_app/core/services/firebase_service.dart';
import 'package:cp_provider_app/core/services/remote_config_service.dart';
import 'package:cp_provider_app/core/widgets/remote_announcement_banner.dart';
import 'package:cp_provider_app/features/profile/presentation/profile_screen.dart';
import 'package:cp_provider_app/features/verification/presentation/pending_screen.dart';
import 'package:flutter/material.dart';

void main() {
  group('RemoteConfigService checks', () {
    test('default values are safe and non-blocking offline', () {
      expect(RemoteConfigService.maintenanceMode, isFalse);
      expect(RemoteConfigService.forceUpdateRequired, isFalse);
      expect(RemoteConfigService.enableAnalytics, isTrue);
      expect(RemoteConfigService.enablePerformanceMonitoring, isTrue);
      expect(RemoteConfigService.announcementEnabled, isFalse);
      expect(RemoteConfigService.statusRefreshSeconds, equals(30));
    });

    test('semantic version comparison detects outdated versions accurately', () {
      expect(RemoteConfigService.isVersionBelowMinimum('1.0.0', '1.1.0'), isTrue);
      expect(RemoteConfigService.isVersionBelowMinimum('1.9.9', '2.0.0'), isTrue);
      expect(RemoteConfigService.isVersionBelowMinimum('2.0.0', '2.0.0'), isFalse);
      expect(RemoteConfigService.isVersionBelowMinimum('2.1.0+4', '2.0.5'), isFalse);
      expect(RemoteConfigService.isVersionBelowMinimum('2.0.0', '1.9.9'), isFalse);
    });
  });

  group('AppFirebaseService safety guards', () {
    test('uninitialized calls remain safe no-ops in isolated tests', () async {
      expect(AppFirebaseService.navigatorObservers, isEmpty);
      await AppFirebaseService.logEvent('test_event', parameters: {'ok': true, 'count': 1});
      await AppFirebaseService.triggerForegroundEvent();
      await AppFirebaseService.recordNonFatalError(Exception('test'), StackTrace.current);
      final trace = await AppFirebaseService.startTrace('unit_trace');
      expect(trace, isNull);
    });

    test('AppConfig falls back to liveBaseUrl cleanly without RemoteConfig override', () {
      expect(AppConfig.baseUrl, isNotEmpty);
      expect(AppConfig.baseUrl, startsWith('http'));
    });
  });

  group('DioFirebaseInterceptor checks', () {
    test('handles request/response lifecycle without throwing when offline', () async {
      final interceptor = DioFirebaseInterceptor();
      final options = RequestOptions(
        path: AppConfig.baseUrl,
        queryParameters: {'action': 'status'},
        method: 'GET',
      );

      bool nextCalled = false;
      final reqHandler = _MockRequestHandler(() => nextCalled = true);
      await interceptor.onRequest(options, reqHandler);
      expect(nextCalled, isTrue);
      expect(options.extra['_firebase_api_action'], equals('status'));

      bool resNextCalled = false;
      final resHandler = _MockResponseHandler(() => resNextCalled = true);
      await interceptor.onResponse(
        Response(requestOptions: options, statusCode: 200, data: {'success': true}),
        resHandler,
      );
      expect(resNextCalled, isTrue);
    });
  });

  testWidgets('RemoteAnnouncementBanner hides cleanly when disabled', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: RemoteAnnouncementBanner(),
        ),
      ),
    );
    expect(find.byIcon(Icons.campaign_rounded), findsNothing);
  });

  group('Back navigation safety checks', () {
    testWidgets('ProfileScreen onBack runs without popping to empty black route', (tester) async {
      bool backCalled = false;
      await tester.pumpWidget(
        MaterialApp(
          home: ProfileScreen(
            provider: const {'name': 'Ramesh', 'verification_status': 'pending_verification'},
            onBack: () => backCalled = true,
          ),
        ),
      );
      await tester.tap(find.byIcon(Icons.arrow_back_ios_rounded));
      await tester.pump();
      expect(backCalled, isTrue);
      expect(find.byType(ProfileScreen), findsOneWidget);
    });

    testWidgets('PendingScreen switches Home -> Profile -> Home -> Profile cleanly and Back returns Home', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: PendingScreen(
            phone: '9876543210',
            initialProviderData: {
              'name': 'Ramesh Kumar',
              'verification_status': 'pending_verification',
              'category': 'Electrician',
            },
          ),
        ),
      );
      await tester.pump();

      // Home -> Profile -> Home -> Profile
      await tester.tap(find.text('प्रोफ़ाइल (Profile)'));
      await tester.pump();
      expect(find.text('Partner Profile | मेरी प्रोफाइल'), findsOneWidget);

      await tester.tap(find.text('होम (Home)'));
      await tester.pump();
      expect(find.text('Partner Profile | मेरी प्रोफाइल'), findsNothing);

      await tester.tap(find.text('प्रोफ़ाइल (Profile)'));
      await tester.pump();
      expect(find.text('Partner Profile | मेरी प्रोफाइल'), findsOneWidget);

      // Header back arrow goes back to Home without popping root (no black screen)
      await tester.tap(find.byIcon(Icons.arrow_back_ios_rounded));
      await tester.pump();
      expect(find.text('Partner Profile | मेरी प्रोफाइल'), findsNothing);
      expect(find.byType(PendingScreen), findsOneWidget);

      // Go to Profile again and trigger system hardware back -> returns to Home
      await tester.tap(find.text('प्रोफ़ाइल (Profile)'));
      await tester.pump();
      expect(find.text('Partner Profile | मेरी प्रोफाइल'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.text('Partner Profile | मेरी प्रोफाइल'), findsNothing);
      expect(find.byType(PendingScreen), findsOneWidget);

      // Back once on Home shows exit warning SnackBar instead of immediate close
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.text('ऐप बंद करने के लिए दोबारा Back दबाएँ'), findsOneWidget);
      expect(find.byType(PendingScreen), findsOneWidget);
    });
  });

  group('3-Attempt Re-Apply verification UI gate', () {
    testWidgets('hides Re-Apply button during pending_verification and under_review', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: PendingScreen(
            initialProviderData: {
              'name': 'Ramesh Kumar',
              'verification_status': 'pending_verification',
              'attempt_count': 1,
              'max_attempts': 3,
              'remaining_attempts': 2,
              'can_reapply': false,
            },
          ),
        ),
      );
      await tester.pump();
      expect(find.byKey(const Key('reapply_verification_button')), findsNothing);
      expect(find.byKey(const Key('attempts_exhausted_banner')), findsNothing);
      expect(find.text('प्रयास 1/3'), findsOneWidget);

      await tester.pumpWidget(
        const MaterialApp(
          home: PendingScreen(
            initialProviderData: {
              'name': 'Ramesh Kumar',
              'verification_status': 'under_review',
              'attempt_count': 2,
              'max_attempts': 3,
              'remaining_attempts': 1,
              'can_reapply': false,
              'active_request': {
                'attempt_no': 2,
                'step_1_pacs': {
                  'action': 'approved',
                  'actor_name': 'राम प्रकाश (समिति)',
                  'remarks': 'Samiti KYC verified',
                },
              },
            },
          ),
        ),
      );
      await tester.pump();
      expect(find.byKey(const Key('reapply_verification_button')), findsNothing);
      expect(find.text('प्रयास 2/3'), findsOneWidget);
      expect(find.textContaining('Samiti KYC verified'), findsOneWidget);
    });

    testWidgets('shows Re-Apply button ONLY when rejected and attempt_count < max_attempts', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: PendingScreen(
            initialProviderData: {
              'name': 'Ramesh Kumar',
              'verification_status': 'rejected',
              'rejection_reason': 'Blurred Aadhaar photo',
              'attempt_count': 1,
              'max_attempts': 3,
              'remaining_attempts': 2,
              'can_reapply': true,
              'active_request': {
                'attempt_no': 1,
                'step_1_pacs': {
                  'action': 'approved',
                  'actor_name': 'PACS Adhyaksh',
                  'remarks': 'L1 OK',
                },
                'step_2_admin': {
                  'action': 'rejected',
                  'actor_name': 'Super Admin',
                  'remarks': 'Blurred Aadhaar photo',
                },
              },
            },
          ),
        ),
      );
      await tester.pump();

      expect(find.byKey(const Key('reapply_verification_button')), findsOneWidget);
      expect(find.textContaining('2 अवसर शेष'), findsOneWidget);
      // Verify Step 1 PACS log wasn't overwritten by Step 2 rejection
      expect(find.textContaining('Step 1 (PACS Adhyaksh): L1 OK'), findsOneWidget);
      expect(find.textContaining('Step 2 (Super Admin): Blurred Aadhaar photo'), findsOneWidget);

      await tester.tap(find.byKey(const Key('reapply_verification_button')));
      await tester.pumpAndSettle();
      expect(find.text('पुनः आवेदन (प्रयास #2/3)'), findsOneWidget);
    });

    testWidgets('hides Re-Apply button and shows exhausted banner when 3/3 attempts used', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: PendingScreen(
            initialProviderData: {
              'name': 'Ramesh Kumar',
              'verification_status': 'rejected',
              'rejection_reason': 'Final criteria not met',
              'attempt_count': 3,
              'max_attempts': 3,
              'remaining_attempts': 0,
              'can_reapply': false,
            },
          ),
        ),
      );
      await tester.pump();

      expect(find.byKey(const Key('reapply_verification_button')), findsNothing);
      expect(find.byKey(const Key('attempts_exhausted_banner')), findsOneWidget);
      expect(find.text('प्रयास 3/3'), findsOneWidget);
    });
  });
}

class _MockRequestHandler extends RequestInterceptorHandler {
  final VoidCallback onNext;
  _MockRequestHandler(this.onNext);

  @override
  void next(RequestOptions requestOptions) {
    onNext();
  }
}

class _MockResponseHandler extends ResponseInterceptorHandler {
  final VoidCallback onNext;
  _MockResponseHandler(this.onNext);

  @override
  void next(Response response) {
    onNext();
  }
}
