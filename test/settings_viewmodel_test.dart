import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lehrerzeit/data/database.dart';
import 'package:lehrerzeit/viewmodels/settings_viewmodel.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [dbProvider.overrideWithValue(db)],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  test('initial value is null when no setting is stored', () async {
    final hours = await container.read(weeklyTargetProvider.future);
    expect(hours, isNull);
  });

  test('setHours persists the value and invalidates the provider', () async {
    await container.read(weeklyTargetProvider.notifier).setHours(25.5);
    final hours = await container.read(weeklyTargetProvider.future);
    expect(hours, 25.5);
  });

  test('setHours with an integer value stores correctly', () async {
    await container.read(weeklyTargetProvider.notifier).setHours(40.0);
    final hours = await container.read(weeklyTargetProvider.future);
    expect(hours, 40.0);
  });

  test('setHours with null removes the setting', () async {
    await container.read(weeklyTargetProvider.notifier).setHours(25.5);
    await container.read(weeklyTargetProvider.notifier).setHours(null);
    final hours = await container.read(weeklyTargetProvider.future);
    expect(hours, isNull);
  });

  test('setHours with 0 removes the setting', () async {
    await container.read(weeklyTargetProvider.notifier).setHours(25.0);
    await container.read(weeklyTargetProvider.notifier).setHours(0.0);
    final hours = await container.read(weeklyTargetProvider.future);
    expect(hours, isNull);
  });

  test('setHours clamps values above 168 (more hours than a week has)', () async {
    await container.read(weeklyTargetProvider.notifier).setHours(999.0);
    final hours = await container.read(weeklyTargetProvider.future);
    expect(hours, 168.0);
  });

  test('overwriting a previous value updates correctly', () async {
    await container.read(weeklyTargetProvider.notifier).setHours(20.0);
    await container.read(weeklyTargetProvider.notifier).setHours(30.0);
    final hours = await container.read(weeklyTargetProvider.future);
    expect(hours, 30.0);
  });
}
