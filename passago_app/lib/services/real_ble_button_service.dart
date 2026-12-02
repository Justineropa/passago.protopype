import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';

import 'passenger_button_service.dart';

class RealBleButtonService implements PassengerButtonService {
  static const serviceUuid = '7b2e0001-6d3a-4f8c-9a21-5c8d7e4b1000';
  static const statusUuid = '7b2e0002-6d3a-4f8c-9a21-5c8d7e4b1000';
  static const eventsUuid = '7b2e0003-6d3a-4f8c-9a21-5c8d7e4b1000';
  static const commandsUuid = '7b2e0004-6d3a-4f8c-9a21-5c8d7e4b1000';
  static const _msgReassignPending = 0x05;
  static const _msgDiscardPending = 0x06;
  static const _msgTripEnd = 0x07;
  static const _msgTripSync = 0x08;
  static const _msgShiftProgress = 0x09;

  final _events = StreamController<ButtonEvent>.broadcast();
  final _connection = StreamController<ButtonConnection>.broadcast();
  final _discoveries = StreamController<DiscoveredButtonDevice>.broadcast();
  final _scanErrors = StreamController<String>.broadcast();
  final _scanDiagnostics = StreamController<String>.broadcast();
  final List<StreamSubscription<dynamic>> _subscriptions = [];
  final List<StreamSubscription<dynamic>> _gattSubscriptions = [];

  BluetoothDevice? _device;
  BluetoothCharacteristic? _commandCharacteristic;
  ButtonConnection _current = ButtonConnection.disconnected;
  int? _battery;
  bool _userDisconnected = false;
  bool _hasConnected = false;
  Future<void>? _gattSetup;
  Future<void> _commandWriteTail = Future<void>.value();
  final Set<String> _reportedDevices = {};

  @override
  Stream<ButtonEvent> get events => _events.stream;
  @override
  Stream<ButtonConnection> get connection => _connection.stream;
  @override
  Stream<DiscoveredButtonDevice> get discoveries => _discoveries.stream;
  @override
  Stream<String> get scanErrors => _scanErrors.stream;
  @override
  Stream<String> get scanDiagnostics => _scanDiagnostics.stream;
  @override
  ButtonConnection get currentConnection => _current;
  @override
  int? get batteryPercent => _battery;

  void _setConnection(ButtonConnection value) {
    _current = value;
    if (!_connection.isClosed) _connection.add(value);
  }

  Future<bool> _ensurePermissions() async {
    try {
      final scan = await Permission.bluetoothScan.request();
      final connect = await Permission.bluetoothConnect.request();
      if (!scan.isGranted || !connect.isGranted) {
        _scanErrors.add('Bluetooth permissions denied');
        return false;
      }
      final adapterState = await FlutterBluePlus.adapterState.first
          .timeout(const Duration(seconds: 5));
      if (adapterState != BluetoothAdapterState.on) {
        _scanErrors.add('Bluetooth is turned off');
        return false;
      }
      return true;
    } catch (error) {
      _scanErrors.add('Unable to check Bluetooth state: $error');
      return false;
    }
  }

  @override
  Future<void> startScan(
      {Duration timeout = const Duration(seconds: 15)}) async {
    if (!await _ensurePermissions()) return;
    await FlutterBluePlus.stopScan();
    _reportedDevices.clear();
    _scanDiagnostics.add('Scanning for BLE advertisements...');
    final sub = FlutterBluePlus.onScanResults.listen((results) {
      final names = <String>[];
      for (final result in results) {
        final advertisedName = result.advertisementData.advName;
        final name = advertisedName.isNotEmpty
            ? advertisedName
            : result.device.platformName;
        if (name.isNotEmpty && !names.contains(name)) names.add(name);
        final hasService = result.advertisementData.serviceUuids
            .any((uuid) => uuid.toString().toLowerCase() == serviceUuid);
        if ((hasService || name.toLowerCase().contains('passago')) &&
            _reportedDevices.add(result.device.remoteId.str)) {
          _discoveries.add(
            DiscoveredButtonDevice(id: result.device.remoteId.str, name: name),
          );
        }
      }
      final sample = names.take(3).join(', ');
      _scanDiagnostics.add(
        'BLE devices seen: ${results.length}'
        '${sample.isEmpty ? '' : ' ($sample${names.length > 3 ? ', …' : ''})'}',
      );
    }, onError: (Object error) {
      _scanErrors.add(error.toString());
    });
    _subscriptions.add(sub);
    try {
      await FlutterBluePlus.startScan(
        timeout: timeout,
        androidScanMode: AndroidScanMode.lowLatency,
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
    if (deviceId.isEmpty) {
      _scanErrors.add('Connection failed: no device selected');
      return;
    }
    await FlutterBluePlus.stopScan();
    final device = BluetoothDevice(remoteId: DeviceIdentifier(deviceId));
    _device = device;
    _userDisconnected = false;
    _hasConnected = false;
    _setConnection(ButtonConnection.connecting);

    _subscriptions.add(
      device.connectionState.listen((state) {
        if (state == BluetoothConnectionState.connected) {
          _hasConnected = true;
          unawaited(_completeConnectionSetup().catchError((Object _) {}));
        } else if (state == BluetoothConnectionState.disconnected) {
          _battery = null;
          if (_hasConnected && !_userDisconnected) {
            _setConnection(ButtonConnection.reconnecting);
            unawaited(_attemptReconnect());
          } else {
            if (_userDisconnected) {
              _setConnection(ButtonConnection.disconnected);
            }
          }
        }
      }),
    );

    try {
      await device.connect(
        license: License.nonprofit,
        timeout: const Duration(seconds: 20),
      );
      await _completeConnectionSetup();
    } catch (error) {
      _setConnection(ButtonConnection.disconnected);
      _scanErrors.add('Connection failed: $error');
      rethrow;
    }
  }

  Future<void> _completeConnectionSetup() async {
    try {
      await _ensureGattReady();
      _setConnection(ButtonConnection.connected);
    } catch (error) {
      _setConnection(ButtonConnection.disconnected);
      _scanErrors.add('Connection failed during service discovery: $error');
      rethrow;
    }
  }

  Future<void> _ensureGattReady() {
    final setup = _gattSetup;
    if (setup != null) return setup;
    final future = _rediscoverAndSubscribe();
    _gattSetup = future;
    return future.whenComplete(() {
      if (identical(_gattSetup, future)) _gattSetup = null;
    });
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
    for (final subscription in _gattSubscriptions) {
      await subscription.cancel();
    }
    _gattSubscriptions.clear();
    _commandCharacteristic = null;
    final services = await device.discoverServices();
    var foundService = false;
    BluetoothCharacteristic? eventCharacteristic;
    BluetoothCharacteristic? statusCharacteristic;
    for (final service in services) {
      if (service.uuid.toString().toLowerCase() != serviceUuid) continue;
      foundService = true;
      for (final characteristic in service.characteristics) {
        final uuid = characteristic.uuid.toString().toLowerCase();
        if (uuid == eventsUuid) {
          eventCharacteristic = characteristic;
        } else if (uuid == statusUuid) {
          statusCharacteristic = characteristic;
        } else if (uuid == commandsUuid) {
          _commandCharacteristic = characteristic;
        }
      }
      break;
    }
    if (!foundService ||
        _commandCharacteristic == null ||
        eventCharacteristic == null ||
        statusCharacteristic == null) {
      throw StateError(
          'PassaGo service or required characteristics were not found');
    }
    _gattSubscriptions.add(
      eventCharacteristic.onValueReceived.listen(_handleEventPacket),
    );
    _gattSubscriptions.add(
      statusCharacteristic.onValueReceived.listen(_handleStatusPacket),
    );
    await eventCharacteristic.setNotifyValue(true);
    await statusCharacteristic.setNotifyValue(true);
  }

  void _handleStatusPacket(List<int> value) {
    if (value.length != 5 || value[0] != 1 || value[1] != 0x04) return;
    _battery = value[2] == 255 ? null : value[2].clamp(0, 100);
  }

  void _handleEventPacket(List<int> value) {
    if (value.length != 18 ||
        value[0] != 1 ||
        (value[1] != 0x01 && value[1] != _msgTripEnd)) {
      return;
    }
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
      isTripEnd: value[1] == _msgTripEnd,
    ));
  }

  @override
  Future<void> acknowledge(String eventId) =>
      _sendAcknowledgement(eventId, 0x00);

  @override
  Future<void> discard(String eventId) => _sendAcknowledgement(
        eventId,
        0x02,
        required: true,
      );

  @override
  Future<void> reassignPendingToShift(int shiftId) {
    if (shiftId <= 0 || shiftId > 0x7fffffffffffffff) {
      throw RangeError.range(shiftId, 1, 0x7fffffffffffffff, 'shiftId');
    }
    return _sendQueueCommand(_msgReassignPending, shiftId: shiftId);
  }

  @override
  Future<void> discardAllPending() => _sendQueueCommand(_msgDiscardPending);

  Future<void> _sendQueueCommand(int type, {int? shiftId}) async {
    final characteristic = _commandCharacteristic;
    if (characteristic == null || _current != ButtonConnection.connected) {
      throw StateError(
          'Button is not connected; pending presses were not changed');
    }
    final packet = Uint8List(11);
    packet[0] = 1;
    packet[1] = type;
    if (shiftId != null) {
      ByteData.sublistView(packet).setUint64(2, shiftId, Endian.little);
    }
    await _writeCommand(packet);
  }

  Future<void> _writeCommand(Uint8List packet) {
    final operation = _commandWriteTail.then((_) async {
      final characteristic = _commandCharacteristic;
      if (characteristic == null || _current != ButtonConnection.connected) {
        throw StateError('Button disconnected before command was sent');
      }
      await characteristic.write(packet, timeout: 5);
    });
    _commandWriteTail = operation.then<void>(
      (_) {},
      onError: (Object error, StackTrace stackTrace) {},
    );
    return operation;
  }

  Future<void> _sendAcknowledgement(
    String eventId,
    int result, {
    bool required = false,
  }) async {
    final parts = eventId.split(':');
    if (parts.length != 2) {
      if (required) throw const FormatException('Invalid button event ID');
      return;
    }
    final deviceId = int.tryParse(parts[0]);
    final sequence = int.tryParse(parts[1]);
    final characteristic = _commandCharacteristic;
    if (deviceId == null ||
        sequence == null ||
        characteristic == null ||
        _current != ButtonConnection.connected) {
      if (required) {
        throw StateError(
            'Button is not connected; pending event was not discarded');
      }
      return;
    }
    final packet = Uint8List(11);
    packet[0] = 1;
    packet[1] = 0x03;
    final data = ByteData.sublistView(packet);
    data.setUint32(2, deviceId, Endian.little);
    data.setUint32(6, sequence, Endian.little);
    packet[10] = result;
    await _writeCommand(packet);
  }

  @override
  Future<void> syncShift({required bool active, required int shiftId}) async {
    final characteristic = _commandCharacteristic;
    if (characteristic == null || _current != ButtonConnection.connected) {
      return;
    }
    final packet = Uint8List(11);
    packet[0] = 1;
    packet[1] = 0x02;
    packet[2] = active ? 1 : 0;
    ByteData.sublistView(packet).setUint64(3, shiftId, Endian.little);
    await _writeCommand(packet);
  }

  @override
  Future<void> syncShiftProgress({
    required int passengers,
    required int quota,
  }) async {
    if (passengers < 0 || passengers > 0xffffffff) {
      throw RangeError.range(passengers, 0, 0xffffffff, 'passengers');
    }
    if (quota < 0 || quota > 0xffffffff) {
      throw RangeError.range(quota, 0, 0xffffffff, 'quota');
    }
    final characteristic = _commandCharacteristic;
    if (characteristic == null || _current != ButtonConnection.connected) {
      return;
    }
    final packet = Uint8List(11);
    packet[0] = 1;
    packet[1] = _msgShiftProgress;
    final data = ByteData.sublistView(packet);
    data.setUint32(2, passengers, Endian.little);
    data.setUint32(6, quota, Endian.little);
    await _writeCommand(packet);
  }

  @override
  Future<void> syncTrip({required bool active}) async {
    final characteristic = _commandCharacteristic;
    if (characteristic == null || _current != ButtonConnection.connected) {
      return;
    }
    final packet = Uint8List(11);
    packet[0] = 1;
    packet[1] = _msgTripSync;
    packet[2] = active ? 1 : 0;
    await _writeCommand(packet);
  }

  @override
  Future<void> disconnect() async {
    _userDisconnected = true;
    _hasConnected = false;
    await _device?.disconnect();
    _setConnection(ButtonConnection.disconnected);
  }

  @override
  void dispose() {
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    for (final subscription in _gattSubscriptions) {
      subscription.cancel();
    }
    _device?.disconnect();
    _events.close();
    _connection.close();
    _discoveries.close();
    _scanErrors.close();
    _scanDiagnostics.close();
  }
}
