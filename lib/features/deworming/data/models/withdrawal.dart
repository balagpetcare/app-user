import 'json.dart';

enum DewormWithdrawalIntent { slaughter, milk, egg }

enum DewormWithdrawalStatus { clear, blocked, notPermitted, unknown }

class DewormWithdrawalResult {
  const DewormWithdrawalResult(this.status, this.earliestAllowedKey);
  final DewormWithdrawalStatus status;
  final String? earliestAllowedKey;
  factory DewormWithdrawalResult.fromJson(DewormJson j) {
    final status = switch (j['status']) {
      'CLEAR' => DewormWithdrawalStatus.clear,
      'BLOCKED' => DewormWithdrawalStatus.blocked,
      'NOT_PERMITTED' => DewormWithdrawalStatus.notPermitted,
      'UNKNOWN' => DewormWithdrawalStatus.unknown,
      _ => throw const FormatException('Invalid withdrawal status.'),
    };
    final key = status == DewormWithdrawalStatus.blocked
        ? j['earliestAllowedKey'] as String
        : null;
    return DewormWithdrawalResult(status, key);
  }
  DewormJson toJson() => {
    'status': switch (status) {
      DewormWithdrawalStatus.clear => 'CLEAR',
      DewormWithdrawalStatus.blocked => 'BLOCKED',
      DewormWithdrawalStatus.notPermitted => 'NOT_PERMITTED',
      DewormWithdrawalStatus.unknown => 'UNKNOWN',
    },
    if (status == DewormWithdrawalStatus.blocked)
      'earliestAllowedKey': earliestAllowedKey,
  };
}

class DewormWithdrawal {
  const DewormWithdrawal(
    this.intent,
    this.onKey,
    this.result,
    this.treatmentsConsidered,
  );
  final DewormWithdrawalIntent intent;
  final String onKey;
  final DewormWithdrawalResult result;
  final int treatmentsConsidered;
  factory DewormWithdrawal.fromJson(DewormJson j) => DewormWithdrawal(
    switch (j['intent']) {
      'SLAUGHTER' => DewormWithdrawalIntent.slaughter,
      'MILK' => DewormWithdrawalIntent.milk,
      'EGG' => DewormWithdrawalIntent.egg,
      _ => throw const FormatException('Invalid withdrawal intent.'),
    },
    j['onKey'] as String,
    DewormWithdrawalResult.fromJson(dewormJsonObject(j['result'])),
    j['treatmentsConsidered'] as int,
  );
  DewormJson toJson() => {
    'intent': intent.name.toUpperCase(),
    'onKey': onKey,
    'result': result.toJson(),
    'treatmentsConsidered': treatmentsConsidered,
  };
}
