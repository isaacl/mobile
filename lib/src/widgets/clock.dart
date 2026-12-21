import 'dart:async';

import 'package:clock/clock.dart';
import 'package:lichess_mobile/src/constants.dart';
import 'package:lichess_mobile/src/model/account/account_preferences.dart';
import 'package:lichess_mobile/src/styles/styles.dart';
import 'package:lichess_mobile/src/utils/screen.dart';
import 'package:material_ui/material_ui.dart';

const _kClockFontSize = 26.0;
const _kClockTenthFontSize = 20.0;
const _kClockHundredsFontSize = 18.0;

/// A stateless widget that displays the time left on the clock.
///
/// For a clock widget that automatically counts down, see [CountdownClockBuilder].
class const Clock({
  /// The time left to be displayed on the clock.
  required final Duration timeLeft,

  /// If `true`, the active colors are used unless the clock is in emergency.
  final bool active = false,

  /// Clock style to use.
  final ClockStyle? clockStyle,

  /// If [timeLeft] is at or below [emergencyThreshold], the emergency background is used, dimmed
  /// when the clock is inactive and still has time remaining.
  final Duration? emergencyThreshold,
  final ClockTenths? clockTenths,

  /// Whether to pad with a leading zero (default is `false`).
  final bool padLeft = false,

  /// Padding around the clock.
  final EdgeInsets padding = const EdgeInsets.symmetric(vertical: 3.0, horizontal: 5.0),
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final hours = timeLeft.inHours;
    final mins = timeLeft.inMinutes.remainder(60);
    final secs = timeLeft.inSeconds.remainder(60).toString().padLeft(2, '0');
    final isEmergency = emergencyThreshold != null && timeLeft <= emergencyThreshold!;

    final showTenths = switch (clockTenths) {
      ClockTenths.never => false,
      ClockTenths.lessThan10s || null => timeLeft < const Duration(seconds: 10),
      ClockTenths.always => timeLeft < const Duration(hours: 1),
    };

    final hoursDisplay = padLeft ? hours.toString().padLeft(2, '0') : hours.toString();
    final minsDisplay = padLeft ? mins.toString().padLeft(2, '0') : mins.toString();

    final brightness = Theme.of(context).brightness;
    final colorScheme = ColorScheme.of(context);
    final effectiveClockStyle =
        clockStyle ?? ClockStyle.defaultStyle(brightness, colorScheme, context.lichessColors);
    final emergencyBackgroundColor = effectiveClockStyle.emergencyBackgroundColor.withValues(
      alpha: effectiveClockStyle.emergencyBackgroundColor.a * (active ? 1.0 : 0.5),
    );

    return Container(
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.all(Radius.circular(5.0)),
        color: timeLeft > Duration.zero
            ? active || isEmergency
                  ? isEmergency
                        ? emergencyBackgroundColor
                        : effectiveClockStyle.activeBackgroundColor
                  : effectiveClockStyle.backgroundColor
            : effectiveClockStyle.emergencyBackgroundColor,
      ),
      child: Padding(
        padding: padding,
        // The clock must stay on one line: wrapping (e.g. when tenths show up below 10 seconds
        // with a large text size) makes it taller and pushes away the widgets below it, such as
        // the crazyhouse pockets. Shrink it to fit the available width instead.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: kMaxClockTextScaleFactor,
            child: Text.rich(
              TextSpan(
                text: hours > 0
                    ? '$hoursDisplay:${mins.toString().padLeft(2, '0')}:$secs'
                    : '$minsDisplay:$secs',
                style: TextStyle(
                  color: timeLeft > Duration.zero
                      ? active
                            ? isEmergency
                                  ? effectiveClockStyle.emergencyTextColor
                                  : effectiveClockStyle.activeTextColor
                            : effectiveClockStyle.textColor
                      : effectiveClockStyle.emergencyTextColor,
                  fontSize: _kClockFontSize,
                  height: isShortVerticalScreen(context) ? 1.0 : null,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
                children: [
                  if (showTenths)
                    TextSpan(
                      text: '.${timeLeft.inMilliseconds.remainder(1000) ~/ 100}',
                      style: const TextStyle(fontSize: _kClockTenthFontSize),
                    ),
                  if (!active && timeLeft < const Duration(seconds: 1))
                    TextSpan(
                      text: '${timeLeft.inMilliseconds.remainder(1000) ~/ 10 % 10}',
                      style: const TextStyle(fontSize: _kClockHundredsFontSize),
                    ),
                ],
              ),
              maxLines: 1,
              softWrap: false,
            ),
          ),
        ),
      ),
    );
  }
}

@immutable
class const ClockStyle({
  required final Color textColor,
  required final Color activeTextColor,
  required final Color emergencyTextColor,
  required final Color backgroundColor,
  required final Color activeBackgroundColor,
  required final Color emergencyBackgroundColor,
}) {
  factory defaultStyle(
    Brightness brightness,
    ColorScheme colorScheme,
    LichessCustomColors lichessColors,
  ) => ClockStyle(
    backgroundColor: colorScheme.surface,
    textColor: colorScheme.outline,
    activeBackgroundColor: brightness == Brightness.dark
        ? colorScheme.inverseSurface
        : colorScheme.secondary.withValues(alpha: 0.85),
    activeTextColor: brightness == Brightness.dark
        ? colorScheme.onInverseSurface
        : colorScheme.onSecondary,
    emergencyBackgroundColor: lichessColors.red.withValues(
      alpha: brightness == Brightness.dark ? 0.6 : 0.4,
    ),
    emergencyTextColor: brightness == Brightness.dark ? Colors.white60 : Colors.black87,
  );
}

typedef ClockWidgetBuilder = Widget Function(BuildContext, Duration);

/// A widget that automatically starts a countdown from [timeLeft] when [active] is `true`.
///
/// The clock will update the UI every [tickInterval], which defaults to 100ms,
/// and the [builder] will be called with the new [timeLeft] value.
///
/// The countdown can be synchronized to an absolute start time by setting [startAt].
/// When [startAt] is set, changing it resets [timeLeft], even if the duration is unchanged.
///
/// The countdown will stop when [active] is set to `false`.
///
/// The clock will stop counting down when the time left reaches zero.
class const CountdownClockBuilder({
  /// The duration left on the clock.
  required final Duration timeLeft,

  /// If `true`, the clock starts counting down.
  required final bool active,

  /// A [ClockWidgetBuilder] that builds the clock on each tick with the new [timeLeft] value.
  required final ClockWidgetBuilder builder,

  /// The interval at which the clock updates the UI.
  final Duration tickInterval = const Duration(milliseconds: 100),

  /// The absolute time at which [timeLeft] starts counting down.
  ///
  /// A future timestamp delays the countdown until then. A past timestamp accounts for elapsed
  /// time since the countdown started. When set, changes to this value reset the countdown even if
  /// [timeLeft] is unchanged.
  final DateTime? startAt,
  super.key,
}) extends StatefulWidget {
  @override
  State<CountdownClockBuilder> createState() => _CountdownClockState();
}

class _CountdownClockState() extends State<CountdownClockBuilder> {
  Timer? _countdownTimer;
  DateTime? _countdownStartAt;
  Duration _timeLeftAtStart = Duration.zero;
  bool _isPaused = false;

  Duration get timeLeft {
    final countdownStartAt = _countdownStartAt;
    if (countdownStartAt == null) return _timeLeftAtStart;
    final elapsed = clock.now().difference(countdownStartAt);
    final remaining = _timeLeftAtStart - (elapsed.isNegative ? Duration.zero : elapsed);
    return remaining.isNegative ? Duration.zero : remaining;
  }

  void _startCountdown({DateTime? startAt, bool restart = false}) {
    if (_countdownStartAt != null && !restart) return;
    _countdownStartAt = startAt ?? clock.now();
    _isPaused = false;
    _scheduleCountdownTick();
  }

  void _scheduleCountdownTick() {
    _countdownTimer?.cancel();
    final countdownStartAt = _countdownStartAt;
    if (countdownStartAt == null) return;
    final untilStart = countdownStartAt.difference(clock.now());
    _countdownTimer = Timer(
      untilStart.isNegative ? widget.tickInterval : untilStart,
      _tickCountdown,
    );
  }

  void _tickCountdown() {
    setState(() {});
    if (timeLeft > Duration.zero) {
      _scheduleCountdownTick();
    }
  }

  void _stopCountdown({bool preserveTime = true}) {
    if (preserveTime) {
      _timeLeftAtStart = timeLeft;
    }
    _countdownStartAt = null;
    _isPaused = preserveTime;
    _countdownTimer?.cancel();
  }

  @override
  void initState() {
    super.initState();
    _timeLeftAtStart = widget.timeLeft;
    if (widget.active) {
      _startCountdown(startAt: widget.startAt);
    }
  }

  @override
  void didUpdateWidget(CountdownClockBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);

    final countdownUpdated = widget.startAt == null
        ? widget.timeLeft != oldWidget.timeLeft
        : widget.startAt != oldWidget.startAt;
    if (countdownUpdated) {
      _timeLeftAtStart = widget.timeLeft;
      if (!widget.active) _isPaused = false;
    }

    if (widget.active != oldWidget.active) {
      if (widget.active) {
        _startCountdown(startAt: _isPaused && !countdownUpdated ? null : widget.startAt);
      } else {
        _stopCountdown(preserveTime: !countdownUpdated);
      }
    } else if (countdownUpdated && widget.active) {
      _startCountdown(startAt: widget.startAt, restart: true);
    }
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(child: widget.builder(context, timeLeft));
  }
}
