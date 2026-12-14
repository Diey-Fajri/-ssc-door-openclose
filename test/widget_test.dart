// This is a basic Flutter widget test.
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ssc_door_openclose/app_theme.dart';
import 'package:ssc_door_openclose/main.dart';
import 'package:ssc_door_openclose/models/user_profile.dart' as role_model;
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

  test('Standard admin accounts are denied on Windows', () {
    const profile = UserProfile(
      uid: 'admin-user',
      name: 'Administrator',
      badge: 'A001',
      role: 'admin',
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
      badge: 'I001',
      role: 'admin',
      active: false,
      createdAt: null,
    );
    expect(isAndroidUserProfileAuthorized(profile), isFalse);
  });

  test('Normal active Android admin is allowed', () {
    const profile = UserProfile(
      uid: 'admin-user',
      name: 'Administrator',
      badge: 'A001',
      role: 'admin',
      active: true,
      createdAt: null,
    );
    expect(isAndroidUserProfileAuthorized(profile), isTrue);
  });

  test('Missing role is denied on Android and Windows', () {
    const profile = UserProfile(
      uid: 'missing-role',
      name: 'Missing Role',
      badge: 'M001',
      role: '',
      active: true,
      createdAt: null,
    );
    expect(isAndroidUserProfileAuthorized(profile), isFalse);
    expect(isWindowsUserProfileAuthorized(profile), isFalse);
  });

  test('Invalid role is denied on Android and Windows', () {
    const profile = UserProfile(
      uid: 'invalid-role',
      name: 'Invalid Role',
      badge: 'I002',
      role: 'invalid-role',
      active: true,
      createdAt: null,
    );
    expect(isAndroidUserProfileAuthorized(profile), isFalse);
    expect(isWindowsUserProfileAuthorized(profile), isFalse);
  });

  test('Legacy staff and leader roles normalize to admin', () {
    expect(role_model.normalizeApplicationRole('staff'), 'admin');
    expect(role_model.normalizeApplicationRole('leader'), 'admin');
  });

  test('Missing and unknown roles normalize explicitly to empty', () {
    expect(role_model.normalizeApplicationRole(null), '');
    expect(role_model.normalizeApplicationRole('unknown'), '');
  });
}
