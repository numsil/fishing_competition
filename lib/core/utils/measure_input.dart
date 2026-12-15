import 'package:flutter/services.dart';

/// 조과 계측값(길이 cm / 무게 g) 입력 칸의 공용 규칙.
///
/// ## 왜 공용인가
///
/// 소수점 입력 칸은 리그 조과·개인 조과·여러 장 한 번에·보관함 공유에
/// 흩어져 있었고, 거르는 규칙이 화면마다 달랐다. 그래서 같은 입력이
/// 화면마다 다른 값으로 저장됐다.
///
/// ## 막는 사고
///
/// **쉼표를 지우면 10배가 된다.** 숫자 자판에서 점 대신 쉼표를 누르는 일이
/// 잦은데, 예전 규칙은 쉼표를 조용히 지워서 `42,5` 가 `425` 가 됐다.
/// 42.5cm 짜리가 425cm 로 올라가고 경고도 없었다. 그래서 여기서는 쉼표를
/// **점으로 바꿔서** 받는다.
///
/// **점을 두 번 누르면 숫자가 엉뚱한 자리에 붙었다.** `12.3` 뒤에 `.4` 를
/// 치면 `12.34` 가 되거나, 아예 숫자로 안 읽혀서 길이가 비어 있는 채로
/// 올라갔다. 소수점을 한 자리로 묶으면 둘 다 사라진다 — `12.3.4` 는
/// `12.3` 에서 멈춘다.
///
/// 낚시 계측은 0.1cm / 1g 단위면 충분하므로 소수점 한 자리로 제한한다.
class MeasureInputFormatter extends TextInputFormatter {
  const MeasureInputFormatter({
    this.maxDecimals = 1,
    this.maxIntegerDigits = 6,
  });

  /// 소수점 아래 자릿수.
  final int maxDecimals;

  /// 정수부 자릿수. 무게 100000g 이 들어가야 하므로 기본 6자리.
  final int maxIntegerDigits;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    // 쉼표는 소수점으로 친다. 지우지 않는다 (10배 사고의 원인).
    var text = newValue.text.replaceAll(',', '.');

    // 맨 앞 점은 0 을 붙여 준다 — `.5` 를 `0.5` 로.
    if (text.startsWith('.')) text = '0$text';

    if (text.isNotEmpty && !_accepted.hasMatch(text)) {
      // 규칙에 안 맞는 편집은 통째로 물린다. 걸러낸 글자만 지우면
      // 커서가 멋대로 튀어서, 가운데를 고치던 사람이 값을 잃는다.
      return oldValue;
    }

    if (text == newValue.text) return newValue;

    // 길이가 바뀐 만큼(= `0.` 보정) 커서를 밀어 준다.
    final shift = text.length - newValue.text.length;
    final offset = (newValue.selection.baseOffset + shift).clamp(0, text.length);
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: offset),
      composing: TextRange.empty,
    );
  }

  RegExp get _accepted =>
      RegExp('^\\d{0,$maxIntegerDigits}(\\.\\d{0,$maxDecimals})?\$');
}

/// 계측값 입력 칸에 그대로 넣는 규칙 목록.
List<TextInputFormatter> measureInputFormatters({
  int maxDecimals = 1,
  int maxIntegerDigits = 6,
}) =>
    [
      MeasureInputFormatter(
        maxDecimals: maxDecimals,
        maxIntegerDigits: maxIntegerDigits,
      ),
    ];

/// 입력 칸의 글자를 값으로 읽는다. 못 읽으면 null.
///
/// `42.` 처럼 점으로 끝나도 읽는다 — 타이핑 중간 상태일 뿐이다.
double? parseMeasure(String raw) {
  final t = raw.trim();
  if (t.isEmpty || t == '.') return null;
  return double.tryParse(t.endsWith('.') ? t.substring(0, t.length - 1) : t);
}

/// 길이(cm) 범위. 대형 어종까지 들어가되 오타는 걸리는 선.
const double kMinCatchLength = 0.1;
const double kMaxCatchLength = 300.0;

/// 무게(g) 범위.
const double kMinCatchWeight = 1.0;
const double kMaxCatchWeight = 100000.0;

/// 저장 전 범위 검사. 통과하면 null, 아니면 사용자에게 보여 줄 문구.
///
/// [required] 가 false 면 비워 둔 칸은 통과시킨다 (보관함처럼 길이를
/// 나중에 넣어도 되는 화면용).
String? measureRangeError(
  double? value, {
  required bool isWeight,
  bool required = true,
}) {
  final what = isWeight ? '무게' : '길이';
  if (value == null) {
    return required ? '$what를 입력해주세요' : null;
  }
  final min = isWeight ? kMinCatchWeight : kMinCatchLength;
  final max = isWeight ? kMaxCatchWeight : kMaxCatchLength;
  if (value < min) return '$what를 입력해주세요';
  if (value > max) {
    final unit = isWeight ? 'g' : 'cm';
    final maxText = isWeight ? '100,000' : '300';
    return '$what가 너무 큽니다. $maxText$unit 이하로 입력해주세요';
  }
  return null;
}
