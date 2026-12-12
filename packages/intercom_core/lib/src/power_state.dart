/// Power state of desktop computers: battery or mains, and the power saver.
/// Phones answer through the app's platform hooks instead.
library;

import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

import 'intercom_core.dart' show PowerSource;

/// What a desktop computer runs on, and whether its power saver is on.
class DesktopPower {
  const DesktopPower(this.source, this.lowPower);
  final PowerSource source;
  final bool lowPower;
}

/// Reads the power state of this Linux or Windows computer. Other systems
/// (and errors) give unknown / off.
DesktopPower desktopPower() {
  try {
    if (Platform.isLinux) return linuxPower();
    if (Platform.isWindows) return _windowsPower();
  } catch (_) {
    // Fall through: unknown.
  }
  return const DesktopPower(PowerSource.unknown, false);
}

String? _read(String path) {
  try {
    return File(path).readAsStringSync().trim();
  } catch (_) {
    return null;
  }
}

/// Linux: `/sys/class/power_supply` ([supplies]). A computer without a
/// system battery (a desktop PC) is on mains. The power saver is the ACPI
/// platform profile `low-power` ([profile]), which the desktop's
/// "Power saver" mode sets on most laptops.
DesktopPower linuxPower({
  String supplies = '/sys/class/power_supply',
  String profile = '/sys/firmware/acpi/platform_profile',
}) {
  final low = _read(profile) == 'low-power';
  final dir = Directory(supplies);
  if (!dir.existsSync()) return DesktopPower(PowerSource.unknown, low);
  var battery = false, discharging = false, mainsOnline = false;
  for (final e in dir.listSync()) {
    final p = e.path;
    final type = _read('$p/type');
    if (type == 'Battery') {
      // A mouse or headset battery has scope "Device": not the computer's.
      if (_read('$p/scope') == 'Device') continue;
      battery = true;
      if (_read('$p/status') == 'Discharging') discharging = true;
    } else if (type == 'Mains' || type == 'USB' || type == 'USB_C') {
      if (_read('$p/online') == '1') mainsOnline = true;
    }
  }
  // No system battery (a desktop PC), or a charger online: mains. A
  // battery that isn't discharging (charging, full) also has a charger.
  final source = battery && discharging && !mainsOnline
      ? PowerSource.battery
      : PowerSource.mains;
  return DesktopPower(source, low);
}

/// SYSTEM_POWER_STATUS (winbase.h).
final class _SystemPowerStatus extends Struct {
  @Uint8()
  external int acLineStatus;
  @Uint8()
  external int batteryFlag;
  @Uint8()
  external int batteryLifePercent;
  @Uint8()
  external int systemStatusFlag;
  @Uint32()
  external int batteryLifeTime;
  @Uint32()
  external int batteryFullLifeTime;
}

typedef _GetSystemPowerStatusC = Int32 Function(Pointer<_SystemPowerStatus>);
typedef _GetSystemPowerStatusDart = int Function(Pointer<_SystemPowerStatus>);

/// Windows: GetSystemPowerStatus. AC line 0 is battery, 1 mains. Battery
/// flag 128 means no system battery (a desktop PC: mains). System status
/// flag 1 means Battery saver is on.
DesktopPower _windowsPower() {
  final fn = DynamicLibrary.open('kernel32.dll')
      .lookupFunction<_GetSystemPowerStatusC, _GetSystemPowerStatusDart>(
        'GetSystemPowerStatus',
      );
  final s = calloc<_SystemPowerStatus>();
  try {
    if (fn(s) == 0) return const DesktopPower(PowerSource.unknown, false);
    final st = s.ref;
    final source = st.batteryFlag == 128 || st.acLineStatus == 1
        ? PowerSource.mains
        : st.acLineStatus == 0
        ? PowerSource.battery
        : PowerSource.unknown;
    return DesktopPower(source, st.systemStatusFlag & 1 == 1);
  } finally {
    calloc.free(s);
  }
}
