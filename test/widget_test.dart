// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ssc_door_openclose/app_theme.dart';
import 'package:ssc_door_openclose/main.dart';
import 'package:ssc_door_openclose/user_profile.dart';

void main() {
  testWidgets('Glass theme builds', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: const Scaffold(body: Center(child: Text('SSC Door OpenClose'))),
      ),
    );

    expect(find.text('SSC Door OpenClose'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('Windows system username maps to the internal Firebase email', () {
    expect(mapWindowsLoginUsername('system'), 'system@sscdoorguard.local');
  });

  test('Unknown Windows usernames are rejected', () {
    expect(mapWindowsLoginUsername('admin'), isNull);
    expect(mapWindowsLoginUsername(' system '), 'system@sscdoorguard.local');
  });

  test(
    'Incorrect Windows credentials show the required authentication error',
    () {
      final message = windowsLoginAuthErrorMessage(
        FirebaseAuthException(code: 'wrong-password'),
      );
      expect(message, 'Invalid username or password.');
    },
  );

  test('Windows disabled-account message is in English', () {
    expect(
      windowsLoginAuthErrorMessage(
        FirebaseAuthException(code: 'user-disabled'),
      ),
      'This Windows account has been disabled.',
    );
  });

  test('Windows network-error message is in English', () {
    expect(
      windowsLoginAuthErrorMessage(
        FirebaseAuthException(code: 'network-request-failed'),
      ),
      'Network connection failed. Please check your internet connection.',
    );
  });

  test('Windows too-many-requests message is in English', () {
    expect(
      windowsLoginAuthErrorMessage(
        FirebaseAuthException(code: 'too-many-requests'),
      ),
      'Too many login attempts. Please try again later.',
    );
  });

  test('Windows default authentication message is in English', () {
    expect(
      windowsLoginAuthErrorMessage(
        FirebaseAuthException(
          code: 'unknown-code',
          message: 'Unexpected error',
        ),
      ),
      'Windows login failed. Unexpected error',
    );
  });

  test('Inactive Windows accounts are denied', () {
    const profile = UserProfile(
      uid: 'inactive',
      name: 'Inactive PC',
      badge: 'PC001',
      role: 'pc_admin',
      active: false,
      createdAt: null,
    );
    expect(isWindowsPcAdminProfile(profile), isFalse);
  });

  test('Windows accounts without pc_admin role are denied', () {
    const profile = UserProfile(
      uid: 'staff',
      name: 'Staff',
      badge: 'S001',
      role: 'staff',
      active: true,
      createdAt: null,
    );
    expect(isWindowsPcAdminProfile(profile), isFalse);
  });

  test('Active pc_admin on Windows is allowed', () {
    const profile = UserProfile(
      uid: 'pc-admin',
      name: 'PC Administrator',
      badge: 'PC001',
      role: 'pc_admin',
      active: true,
      createdAt: null,
    );
    expect(isWindowsPcAdminProfile(profile), isTrue);
  });

  test('Active pc_admin on Android is denied', () {
    const profile = UserProfile(
      uid: 'pc-admin',
      name: 'PC Administrator',
      badge: 'PC001',
      role: 'pc_admin',
      active: true,
      createdAt: null,
    );
    expect(isAndroidUserProfileAuthorized(profile), isFalse);
  });

  test('Inactive account on Android is denied', () {
    const profile = UserProfile(
      uid: 'inactive',
      name: 'Inactive User',
      badge: 'S001',
      role: 'staff',
      active: false,
      createdAt: null,
    );
    expect(isAndroidUserProfileAuthorized(profile), isFalse);
  });

  test('Normal active Android user is allowed', () {
    const profile = UserProfile(
      uid: 'staff',
      name: 'Staff User',
      badge: 'S001',
      role: 'staff',
      active: true,
      createdAt: null,
    );
    expect(isAndroidUserProfileAuthorized(profile), isTrue);
  });

  test('Normal active user on Windows is denied', () {
    const profile = UserProfile(
      uid: 'staff',
      name: 'Staff User',
      badge: 'S001',
      role: 'staff',
      active: true,
      createdAt: null,
    );
    expect(isWindowsUserProfileAuthorized(profile), isFalse);
  });
}
