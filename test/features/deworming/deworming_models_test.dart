import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pranidoctor_user/features/deworming/data/models/models.dart';

DewormJson fixture(String name) => dewormJsonObject(
  jsonDecode(File('test/fixtures/deworming/$name.json').readAsStringSync()),
);
DewormJson data(String name) => dewormJsonObject(fixture(name)['data']);

void main() {
  test('setup and setup write round trip', () {
    for (final name in ['setup', 'setup-put']) {
      final json = data(name);
      expect(DewormSetup.fromJson(json).toJson(), json);
    }
    expect(DewormSetup.fromJson(data('setup')).historyDeclaration, isNull);
    expect(
      DewormDeclaration.noneGiven.wire,
      data('setup-put')['historyDeclaration'],
    );
  });

  test('plan and item round trip', () {
    final json = data('plan');
    final plan = DewormPlan.fromJson(json);
    expect(plan.toJson(), json);
    expect(plan.items.single.toJson(), (json['items'] as List).single);
    expect(plan.items.single.state, 'DUE');
    expect(plan.weight, isNull);
  });

  test('brands retain MRP, server date, and dose error', () {
    final json = data('products');
    final products = DewormProducts.fromJson(json);
    expect(products.toJson(), json);
    final brand = products.brands.first;
    expect(brand.priceBdt, isA<num>());
    expect(brand.priceAsOfKey, isA<String>());
    expect(brand.dose!.ok, isFalse);
    expect(brand.dose!.messageBn, isNotEmpty);
    expect(brand.dose!.toJson(), (json['brands'] as List).first['dose']);
    expect(products.brands.last.priceBdt, isNull);
    expect(products.brands.last.priceAsOfKey, isNull);
  });

  test('withdrawal unknown stays distinct', () {
    final json = data('withdrawal');
    final withdrawal = DewormWithdrawal.fromJson(json);
    expect(withdrawal.result.status, DewormWithdrawalStatus.unknown);
    expect(withdrawal.toJson(), json);
    expect(withdrawal.result.toJson(), json['result']);
    expect(
      () => DewormWithdrawalResult.fromJson({'status': 'INVALID'}),
      throwsFormatException,
    );
  });

  test('events and history round trip', () {
    final events = data('events-get');
    expect(DewormEvents.fromJson(events).toJson(), events);
    final event = data('events-post');
    expect(DewormEvent.fromJson(event).toJson(), event);
    expect(
      DewormEvent.fromJson(data('history-post')).toJson(),
      data('history-post'),
    );
    final history = data('history');
    final parsed = DewormHistory.fromJson(history);
    expect(parsed.toJson(), history);
    expect(parsed.targets.single.toJson(), (history['targets'] as List).single);
    expect(parsed.events.single.toJson(), (history['events'] as List).single);
    final input = DewormEventInput.fromJson(event);
    expect(input.toJson()['targetCode'], event['targetCode']);
    expect(input.toJson()['administeredOnKey'], event['administeredOnKey']);
    expect(
      DewormHistoryInput.fromJson(event).toJson()['targetCode'],
      event['targetCode'],
    );
  });

  test('care filters deworm tasks and round trips completion and error', () {
    final json = data('care-get');
    final care = DewormCare.fromJson(json);
    expect(care.toJson(), json);
    final task = care.tasks.single;
    final rawTask = (json['buckets'] as List).first['tasks'].first;
    expect(task.toJson(), rawTask);
    expect(task.doseCard!.toJson(), rawTask['doseCard']);
    final completion = fixture('care-task');
    expect(
      DewormCompletion.fromJson(dewormJsonObject(completion['data'])).toJson(),
      completion['data'],
    );
    expect(
      DewormCompletionInput.fromJson(dewormJsonObject(completion['request']))
          .toJson()['proofUploadId'],
      completion['request']['proofUploadId'],
    );
    final error = dewormJsonObject(fixture('care-proof-required')['error']);
    expect(DewormError.fromJson(error).code, 'PROOF_REQUIRED');
    expect(DewormError.fromJson(error).toJson(), error);
    final mixed = dewormJsonObject(jsonDecode(jsonEncode(json)));
    (mixed['buckets'] as List).first['tasks'].add({'kind': 'VACCINE'});
    expect(DewormCare.fromJson(mixed).tasks.length, 1);
  });
}
