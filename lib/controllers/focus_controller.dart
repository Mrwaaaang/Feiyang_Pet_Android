import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models.dart';

/// 番茄钟状态机：专注 → 自动进入休息 → 空闲；用绝对结束时间，切后台回来不丢秒。
class FocusController extends ChangeNotifier {
  FocusController({DateTime Function()? clock, this.useTimer = true})
    : _now = clock ?? DateTime.now;

  static const focusPresets = [15, 25, 50];
  static const defaultBreakMinutes = 5;
  static const _prefsFocusMinutes = 'focus.minutes';
  static const _prefsStats = 'focus.stats.v1';

  final DateTime Function() _now;
  final bool useTimer;

  FocusPhase _phase = FocusPhase.idle;
  bool _running = false;
  int _focusMinutes = 25;
  int _remainingSeconds = 25 * 60;
  DateTime? _endAt;
  Timer? _timer;
  int _todayFocusSeconds = 0;
  int _todayRounds = 0;
  String _dayKey = '';
  bool _disposed = false;
  SharedPreferences? _prefs;

  FocusPhase get phase => _phase;
  bool get running => _running;
  int get focusMinutes => _focusMinutes;
  int get breakMinutes => defaultBreakMinutes;
  int get remainingSeconds => _remainingSeconds;
  int get todayFocusSeconds => _todayFocusSeconds;
  int get todayRounds => _todayRounds;

  double get progress {
    final total = switch (_phase) {
      FocusPhase.focus => _focusMinutes * 60,
      FocusPhase.breakTime => defaultBreakMinutes * 60,
      FocusPhase.idle => _focusMinutes * 60,
    };
    if (total <= 0) return 0;
    return (1 - _remainingSeconds / total).clamp(0.0, 1.0);
  }

  String get phaseLabel => switch (_phase) {
    FocusPhase.idle => '准备开始',
    FocusPhase.focus => _running ? '专注中' : '已暂停',
    FocusPhase.breakTime => _running ? '休息中' : '休息已暂停',
  };

  String get mascotAsset => switch (_phase) {
    FocusPhase.focus => 'assets/images/mascot/cool_sm.webp',
    FocusPhase.breakTime => 'assets/images/mascot/coffee_sm.webp',
    FocusPhase.idle => 'assets/images/mascot/stand_sm.webp',
  };

  String _keyFor(DateTime time) =>
      '${time.year.toString().padLeft(4, '0')}-${time.month.toString().padLeft(2, '0')}-${time.day.toString().padLeft(2, '0')}';

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    final savedMinutes = _prefs!.getInt(_prefsFocusMinutes);
    if (savedMinutes != null && focusPresets.contains(savedMinutes)) {
      _focusMinutes = savedMinutes;
    }
    _remainingSeconds = _focusMinutes * 60;
    final today = _keyFor(_now());
    final raw = _prefs!.getString(_prefsStats);
    if (raw != null) {
      try {
        final decoded = _decodeStats(raw);
        if (decoded.dayKey == today) {
          _todayFocusSeconds = decoded.seconds;
          _todayRounds = decoded.rounds;
        }
      } catch (_) {
        // 旧数据损坏时从零开始，不影响计时器。
      }
    }
    _dayKey = today;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void setFocusMinutes(int minutes) {
    if (!focusPresets.contains(minutes)) return;
    if (_running || _phase != FocusPhase.idle) return;
    _focusMinutes = minutes;
    _remainingSeconds = minutes * 60;
    unawaited(_prefs?.setInt(_prefsFocusMinutes, minutes));
    _notify();
  }

  void start() {
    if (_running) return;
    _rolloverDayIfNeeded();
    if (_phase == FocusPhase.idle) {
      _phase = FocusPhase.focus;
      _remainingSeconds = _focusMinutes * 60;
    }
    if (_remainingSeconds <= 0) {
      _remainingSeconds =
          (_phase == FocusPhase.focus ? _focusMinutes : defaultBreakMinutes) *
          60;
    }
    _running = true;
    _endAt = _now().add(Duration(seconds: _remainingSeconds));
    _startTicker();
    _notify();
  }

  void pause() {
    if (!_running) return;
    final left = _endAt?.difference(_now()).inSeconds ?? _remainingSeconds;
    _remainingSeconds = left > 0 ? left : 0;
    _running = false;
    _endAt = null;
    _stopTicker();
    _notify();
  }

  void resume() {
    if (_running || _phase == FocusPhase.idle) return;
    start();
  }

  /// 结束本轮专注（不计入完成统计），或跳过休息回到准备开始。
  void stop() {
    _stopTicker();
    _running = false;
    _endAt = null;
    _phase = FocusPhase.idle;
    _remainingSeconds = _focusMinutes * 60;
    _notify();
  }

  void skipBreak() => stop();

  void _startTicker() {
    _stopTicker();
    if (!useTimer) return;
    _timer = Timer.periodic(const Duration(milliseconds: 250), (_) => tick());
  }

  void _stopTicker() {
    _timer?.cancel();
    _timer = null;
  }

  void _rolloverDayIfNeeded() {
    final today = _keyFor(_now());
    if (_dayKey.isNotEmpty && _dayKey != today) {
      _dayKey = today;
      _todayFocusSeconds = 0;
      _todayRounds = 0;
      _persistStats();
    }
  }

  /// 由周期计时器或 App 回到前台时调用；可在测试里手动推进时间后调用。
  void tick() {
    if (!_running || _endAt == null) return;
    final now = _now();
    final left = _endAt!.difference(now).inSeconds;
    if (left > 0) {
      if (left != _remainingSeconds) {
        _remainingSeconds = left;
        _notify();
      }
      return;
    }
    if (_phase == FocusPhase.focus) {
      _rolloverDayIfNeeded();
      _todayFocusSeconds += _focusMinutes * 60;
      _todayRounds += 1;
      _persistStats();
      _phase = FocusPhase.breakTime;
      _remainingSeconds = defaultBreakMinutes * 60;
      _endAt = now.add(Duration(seconds: _remainingSeconds));
      _notify();
    } else if (_phase == FocusPhase.breakTime) {
      _stopTicker();
      _running = false;
      _endAt = null;
      _phase = FocusPhase.idle;
      _remainingSeconds = _focusMinutes * 60;
      _notify();
    }
  }

  void _persistStats() {
    final prefs = _prefs;
    if (prefs == null) return;
    unawaited(
      prefs.setString(
        _prefsStats,
        '{"day":"$_dayKey","seconds":$_todayFocusSeconds,"rounds":$_todayRounds}',
      ),
    );
  }

  static ({String dayKey, int seconds, int rounds}) _decodeStats(String raw) {
    final match = RegExp(r'"day"\s*:\s*"([^"]+)"').firstMatch(raw);
    final seconds =
        int.tryParse(
          RegExp(r'"seconds"\s*:\s*(\d+)').firstMatch(raw)?.group(1) ?? '',
        ) ??
        0;
    final rounds =
        int.tryParse(
          RegExp(r'"rounds"\s*:\s*(\d+)').firstMatch(raw)?.group(1) ?? '',
        ) ??
        0;
    return (dayKey: match?.group(1) ?? '', seconds: seconds, rounds: rounds);
  }

  @override
  void dispose() {
    _disposed = true;
    _stopTicker();
    super.dispose();
  }
}
