import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';

import 'passenger_button_service.dart';

class RealBleButtonService implements PassengerButtonService {
  static const serviceUuid =
      '7b2e0001-6d3a-4f8c-9a21-5c8d7e4b1000';
  static const statusUuid =
      '7b2e0002-6d3a-4f8c-9a21-5c8d7e4b1000';
  static const eventsUuid =
      '7b2e0003-6d3a-4f8c-9a21-5c8d7e4b1000';
  static const commandsUuid =
      '7b2e0004-6d3a-4f8c-9a21-5c8d7e4b1000';

  final _events = StreamController<ButtonEvent>.broadcast();
  final _connection = StreamController<ButtonConnection>.broadcast();
  final _discoveries = StreamController<DiscoveredButtonDevice>.broadcast();
  final _scanErrors = StreamController<String>.broadcast();
  final List<StreamSubscription<dynamic>> _subscriptions = [];

  BluetoothDevice? _device;
  BluetoothCharacteristic? _commandCharacteristic;
  ButtonConnection _current = ButtonConnection.disconnected;
  int? _battery;
  bool _userDisconnected = false;

  @override
  Stream<ButtonEvent> get events => _events.stream;
  @override
  Stream<ButtonConnection> get connection => _connection.stream;
  @override
  Stream<DiscoveredButtonDevice> get discoveries => _discoveries.stream;
  @override
  Stream<String> get scanErrors => _scanErrors.stream;
  @override
  ButtonConnection get currentConnection => _current;
  @override
  int? get batteryPercent => _battery;

  void _setConnection(ButtonConnection value) {
    _current = value;
    if (!_connection.isClosed) _connection.add(value);
  }

  Future<bool> _ensurePermissions() async {
    final scan = await Permission.bluetoothScan.request();
    final connect = await Permission.bluetoothConnect.request();
    if (!scan.isGranted || !connect.isGranted) {
      _scanErrors.add('Bluetooth permissions denied');
      return false;
    }
    if (FlutterBluePlus.adapterStateNow != BluetoothAdapterState.on) {
      _scanErrors.add('Bluetooth is turned off');
      return false;
    }
    return true;
  }

  @override
  Future<void> startScan({Duration timeout = const Duration(seconds: 15)}) async {
    if (!await _ensurePermissions()) return;
    await FlutterBluePlus.stopScan();
    final sub = FlutterBluePlus.onScanResults.listen((results) {
      for (final result in results) {
        final advertisedName = result.advertisementData.advName;
        final name = advertisedName.isNotEmpty
            ? advertisedName
            : result.device.platformName;
        if (name.isEmpty && result.advertisementData.serviceUuids.isEmpty) {
          continue;
        }
        final hasService = result.advertisementData.serviceUuids
            .any((uuid) => uuid.toString().toLowerCase() == serviceUuid);
        if (hasService || name.toLowerCase().contains('passago')) {
          _discoveries.add(
            DiscoveredButtonDevice(id: result.device.remoteId.str, name: name),
          );
        }
      }
    }, onError: (Object error) {
      _scanErrors.add(error.toString());
    });
    _subscriptions.add(sub);
    try {
      await FlutterBluePlus.startScan(
        withServices: [Guid(serviceUuid)],
        timeout: timeout,
      );
    } catch (error) {
      _scanErrors.add(error.toString());
    }
  }

  @override
  Future<void> stopScan() => FlutterBluePlus.stopScan();

  @override
  Future<void> connect() async {
    if (_device != null) await connectTo(_device!.remoteId.str);
  }

  @override
  Future<void> connectTo(String deviceId) async {
    if (!await _ensurePermissions()) return;
    await FlutterBluePlus.stopScan();
    final device = BluetoothDevice(remoteId: DeviceIdentifier(deviceId));
    _device = device;
    _userDisconnected = false;
    _setConnection(ButtonConnection.connecting);

    _subscriptions.add(
      device.connectionState.listen((state) async {
        if (state == BluetoothConnectionState.connected) {
          await _rediscoverAndSubscribe();
          _setConnection(ButtonConnection.connected);
        } else if (state == BluetoothConnectionState.disconnected) {
          _battery = null;
          if (!_userDisconnected) {
            _setConnection(ButtonConnection.reconnecting);
            await _attemptReconnect();
          } else {
            _setConnection(ButtonConnection.disconnected);
          }
        }
      }),
    );

    try {
      await device.connect(license: License.nonprofit);
    } catch (error) {
      _setConnection(ButtonConnection.disconnected);
      _scanErrors.add('Connection failed: $error');
    }
  }

  Future<void> _attemptReconnect() async {
    final device = _device;
    if (device == null) return;
    try {
      await device.connect(
        license: License.nonprofit,
        timeout: const Duration(seconds: 35),
        autoConnect: true,
      );
    } catch (_) {
      // The next app connection attempt or automatic platform reconnect can retry.
    }
  }

  Future<void> _rediscoverAndSubscribe() async {
    final device = _device;
    if (device == null) return;
    final services = await device.discoverServices();
    for (final service in services) {
      if (service.uuid.toString().toLowerCase() != serviceUuid) continue;
      for (final characteristic in service.characteristics) {
        final uuid = characteristic.uuid.toString().toLowerCase();
        if (uuid == eventsUuid) {
          await characteristic.setNotifyValue(true);
          _subscriptions.add(
            characteristic.onValueReceived.listen(_handleEventPacket),
          );
        } else if (uuid == statusUuid) {
          await characteristic.setNotifyValue(true);
          _subscriptions.add(
            characteristic.onValueReceived.listen(_handleStatusPacket),
          );
        } else if (uuid == commandsUuid) {
          _commandCharacteristic = characteristic;
        }
      }
    }
  }

  void _handleStatusPacket(List<int> value) {
    if (value.length != 5 || value[0] != 1 || value[1] != 0x04) return;
    _battery = value[2] == 255 ? null : value[2].clamp(0, 100);
  }

  void _handleEventPacket(List<int> value) {
    if (value.length != 18 || value[0] != 1 || value[1] != 0x01) return;
    final bytes = Uint8List.fromList(value);
    final byteData = ByteData.sublistView(bytes);
    final deviceId = byteData.getUint32(2, Endian.little);
    final sequence = byteData.getUint32(6, Endian.little);
    final shiftId = byteData.getUint64(10, Endian.little);
    if (shiftId > 0x7fffffffffffffff) return;
    _events.add(ButtonEvent(
      id: '$deviceId:$sequence',
      at: DateTime.now(),
      deviceId: deviceId,
      sequence: sequence,
      shiftId: shiftId,
    ));
  }

  @override
  Future<void> acknowledge(String eventId) async {
    final parts = eventId.split(':');
    if (parts.length != 2) return;
    final deviceId = int.tryParse(parts[0]);
    final sequence = int.tryParse(parts[1]);
    final characteristic = _commandCharacteristic;
    if (deviceId == null || sequence == null || characteristic == null) return;
    final packet = Uint8List(11);
    packet[0] = 1;
    packet[1] = 0x03;
    final data = ByteData.sublistView(packet);
    data.setUint32(2, deviceId, Endian.little);
    data.setUint32(6, sequence, Endian.little);
    packet[10] = 0x00;
    await characteristic.write(packet, timeout: 5);
  }

  @override
  Future<void> syncShift({required bool active, required int shiftId}) async {
    final characteristic = _commandCharacteristic;
    if (characteristic == null) return;
    final packet = Uint8List(11);
    packet[0] = 1;
    packet[1] = 0x02;
    packet[2] = active ? 1 : 0;
    ByteData.sublistView(packet).setUint64(3, shiftId, Endian.little);
    await characteristic.write(packet, timeout: 5);
  }

  @override
  Future<void> disconnect() async {
    _userDisconnected = true;
    await _device?.disconnect();
    _setConnection(ButtonConnection.disconnected);
  }

  @override
  void dispose() {
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    _device?.disconnect();
    _events.close();
    _connection.close();
    _discoveries.close();
    _scanErrors.close();
  }
}
