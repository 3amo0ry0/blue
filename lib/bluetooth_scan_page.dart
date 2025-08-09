// lib/bluetooth_scan_page.dart
import 'package:flutter/material.dart';
import 'package:flutter_bluetooth_serial/flutter_bluetooth_serial.dart';
import 'package:permission_handler/permission_handler.dart';
import 'control_page.dart';
import 'dart:async';

class BluetoothScanPage extends StatefulWidget {
  const BluetoothScanPage({super.key});

  @override
  State<BluetoothScanPage> createState() => _BluetoothScanPageState();
}

class _BluetoothScanPageState extends State<BluetoothScanPage> {
  final List<BluetoothDiscoveryResult> _devices = [];
  bool _isDiscovering = false;
  StreamSubscription<BluetoothDiscoveryResult>? _discoverySub;

  @override
  void initState() {
    super.initState();
    _requestPermissionsAndEnable();
  }

  Future<void> _requestPermissionsAndEnable() async {
    // طلب صلاحيات
    await Permission.bluetoothScan.request();
    await Permission.bluetoothConnect.request();
    await Permission.locationWhenInUse.request();

    // حاول تشغل البلوتوث لو مقفول
    final bt = FlutterBluetoothSerial.instance;
    bool? enabled = await bt.isEnabled;
    if (enabled == false) {
      await bt.requestEnable();
    }
  }

  void _startDiscovery() {
    _devices.clear();
    setState(() => _isDiscovering = true);

    _discoverySub = FlutterBluetoothSerial.instance
        .startDiscovery()
        .listen((result) {
      final idx = _devices.indexWhere((d) => d.device.address == result.device.address);
      if (idx >= 0) {
        setState(() => _devices[idx] = result);
      } else {
        setState(() => _devices.add(result));
      }
    }, onError: (_) {
      setState(() => _isDiscovering = false);
    }, onDone: () {
      setState(() => _isDiscovering = false);
    });
  }

  void _stopDiscovery() {
    _discoverySub?.cancel();
    setState(() => _isDiscovering = false);
  }

  Future<void> _connectToDevice(BluetoothDiscoveryResult result) async {
    final address = result.device.address;
    final name = result.device.name ?? address;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final conn = await BluetoothConnection.toAddress(address);
      // connection success -> go to control page
      if (mounted) {
        Navigator.pop(context); // close loading
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ControlPage(connection: conn, deviceName: name),
          ),
        );
      }
    } catch (e) {
      Navigator.pop(context);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('فشل الاتصال')),
        );
      }
    }
  }

  @override
  void dispose() {
    _discoverySub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan & Connect'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _isDiscovering ? _stopDiscovery : _startDiscovery,
            tooltip: _isDiscovering ? 'Stop' : 'Scan',
          )
        ],
      ),
      body: Column(
        children: [
          if (_isDiscovering) LinearProgressIndicator(),
          Expanded(
            child: _devices.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Text(
                        _isDiscovering ? 'جارٍ البحث عن أجهزة...' : 'اضغط زر التحديث لبدء البحث',
                        style: TextStyle(fontSize: 16, color: Colors.grey[700]),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                : ListView.builder(
                    itemCount: _devices.length,
                    itemBuilder: (context, i) {
                      final r = _devices[i];
                      return Card(
                        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        child: ListTile(
                          leading: const Icon(Icons.bluetooth, color: Colors.indigo),
                          title: Text(r.device.name ?? 'Unknown'),
                          subtitle: Text('${r.device.address} • ${r.rssi} dBm'),
                          trailing: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.indigo,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                            onPressed: () => _connectToDevice(r),
                            child: const Text('Connect'),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
