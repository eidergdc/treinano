import 'package:intl/intl.dart';

/// Formatacao de tempo, datas e numeros em pt-BR.
class Fmt {
  const Fmt._();

  /// `mm:ss`, ou `h:mm:ss` depois de uma hora.
  ///
  /// O `formatTimer` do workoutStore so dividia por 60, entao um treino de
  /// uma hora e dez aparecia como `70:00`. Passando de 60 minutos o
  /// cronometro vira hora, como qualquer outro: `1:10:00`.
  static String timer(int seconds) {
    final safe = seconds < 0 ? 0 : seconds;
    final hours = safe ~/ 3600;
    final minutes = (safe % 3600) ~/ 60;
    final rest = safe % 60;
    final mm = minutes.toString().padLeft(2, '0');
    final ss = rest.toString().padLeft(2, '0');
    if (hours > 0) return '$hours:$mm:$ss';
    return '$mm:$ss';
  }

  /// `1h 23m`, `1h`, `23m` ou `45s`.
  static String duration(int seconds) {
    final safe = seconds < 0 ? 0 : seconds;
    final hours = safe ~/ 3600;
    final minutes = (safe % 3600) ~/ 60;
    if (hours > 0) return minutes == 0 ? '${hours}h' : '${hours}h ${minutes}m';
    if (minutes > 0) return '${minutes}m';
    return '${safe}s';
  }

  /// Duracao por extenso para rotulos: `45 min`, `1h`, `1h10`.
  ///
  /// Mesma regra do cronometro — acima de uma hora o rotulo conta em horas,
  /// em vez de somar minutos indefinidamente ("90 min").
  static String minutes(int seconds) {
    final safe = seconds < 0 ? 0 : seconds;
    final totalMinutes = (safe / 60).round();
    final hours = totalMinutes ~/ 60;
    final rest = totalMinutes % 60;
    if (hours <= 0) return '$totalMinutes min';
    if (rest == 0) return '${hours}h';
    return '${hours}h${rest.toString().padLeft(2, '0')}';
  }

  /// Descanso por extenso, como no `formatTime` do Profile.jsx.
  static String restTime(int seconds) {
    if (seconds < 60) return '$seconds segundos';
    final minutes = seconds ~/ 60;
    final rest = seconds % 60;
    if (rest == 0) {
      return minutes == 1 ? '1 minuto' : '$minutes minutos';
    }
    return '$minutes min ${rest}s';
  }

  static final DateFormat _date = DateFormat('dd/MM/yyyy', 'pt_BR');
  static final DateFormat _time = DateFormat('HH:mm', 'pt_BR');
  static final DateFormat _monthYear = DateFormat('MMMM \'de\' y', 'pt_BR');
  static final DateFormat _dayMonth = DateFormat('d MMM', 'pt_BR');
  static final DateFormat _weekday = DateFormat('EEE', 'pt_BR');

  static String date(DateTime value) => _date.format(value);
  static String time(DateTime value) => _time.format(value);
  static String monthYear(DateTime value) => _monthYear.format(value);
  static String dayMonth(DateTime value) => _dayMonth.format(value);
  static String weekday(DateTime value) => _weekday.format(value);

  /// `Hoje`, `Ontem`, `3 dias atrás` ou a data.
  ///
  /// O React tinha essa conta duplicada em quatro telas, e em duas delas
  /// com `Math.ceil` sobre a diferenca em milissegundos — o que fazia um
  /// treino de 10 minutos atras aparecer como "Ontem".
  static String relativeDay(DateTime value, {DateTime? now}) {
    final reference = now ?? DateTime.now();
    final today = DateTime(reference.year, reference.month, reference.day);
    final day = DateTime(value.year, value.month, value.day);
    final diff = today.difference(day).inDays;

    if (diff <= 0) return 'Hoje';
    if (diff == 1) return 'Ontem';
    if (diff <= 7) return '$diff dias atrás';
    return date(value);
  }

  /// Peso sem casa decimal quando for inteiro.
  static String weight(double value) {
    if (value == value.roundToDouble()) return value.toStringAsFixed(0);
    return value.toStringAsFixed(1);
  }

  static String weightWithUnit(double value, String unit) =>
      '${weight(value)} $unit';

  /// Numero grande com separador de milhar.
  static String compactNumber(num value) {
    return NumberFormat.decimalPattern('pt_BR').format(value.round());
  }
}
