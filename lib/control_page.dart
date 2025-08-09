// lib/control_page.dart
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_bluetooth_serial/flutter_bluetooth_serial.dart';
import 'package:flutter_joystick/flutter_joystick.dart';
import 'dart:math';

class ControlPage extends StatefulWidget {
  final BluetoothConnection connection;
  final String deviceName;

  const ControlPage({super.key, required this.connection, required this.deviceName});

  @override
  State<ControlPage> createState() => _ControlPageState();
}

class _ControlPageState extends State<ControlPage> {
  final List<String> _log = [];
  late BluetoothConnection _connection;
  bool _isConnected = true;

  @override
  void initState() {
    super.initState();
    _connection = widget.connection;

    // استماع للبيانات الواردة
    _connection.input?.listen((data) {
      final s = String.fromCharCodes(data);
      setState(() => _log.add('📥 $s'));
    }).onDone(() {
      setState(() {
        _isConnected = false;
        _log.add('⚠️ disconnected');
      });
    });
  }

  // نحول قيمة -1..1 إلى -100..100 int
  int _norm(double v) => (v * 100).round();

  // نبعت بيانات بصيغة: JX{vx}Y{vy}\n
  Future<void> _sendJoystick(int vx, int vy) async {
    if (!_isConnected) return;
    final text = 'JX${vx}Y${vy}\n';
    try {
      final bytes = Uint8List.fromList(text.codeUnits);
      _connection.output.add(bytes);
      await _connection.output.allSent;
      setState(() => _log.add('📤 $text'.trim()));
    } catch (e) {
      setState(() => _log.add('❌ send error'));
    }
  }

  // عند خروج المستخدم
  Future<void> _disconnect() async {
    await _connection.finish();
    if (mounted) Navigator.pop(context);
  }

  Widget _buildActionButtons() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        ElevatedButton.icon(
          onPressed: () => _sendJoystick(0, 100), // دفع أمام
          icon: const Icon(Icons.arrow_upward),
          label: const Text('Forward'),
        ),
        ElevatedButton.icon(
          onPressed: () => _sendJoystick(0, -100),
          icon: const Icon(Icons.arrow_downward),
          label: const Text('Back'),
        ),
      ],
    );
  }

  @override
  void dispose() {
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Control • ${widget.deviceName}'),
        backgroundColor: Colors.indigo,
        actions: [
          IconButton(
            icon: const Icon(Icons.close),
            tooltip: 'Disconnect',
            onPressed: _disconnect,
          )
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    _isConnected ? 'Connected' : 'Disconnected',
                    style: TextStyle(
                      color: _isConnected ? Colors.green : Colors.red,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Text('Live Joystick', style: TextStyle(color: Colors.grey[700])),
              ],
            ),
            const SizedBox(height: 12),

            Expanded(
              child: Row(
                children: [
                  // Joystick panel (يسار)
                  Expanded(
                    flex: 2,
                    child: Center(
                      child: Container(
                        width: 260,
                        height: 260,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(160),
                          boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 8, offset: Offset(0,4))],
                        ),
                        child: Center(
                          child: Joystick(
                            mode: JoystickMode.all,
                            //baseColor: Colors.indigo.shade50,
                            //innerCircleColor: Colors.white,
                            // لما الحركة تتغير
                            listener: (details) {
                              // details.x / details.y -> -1 .. 1
                              // invert y if تريد: joystick يعطي positive up or down?
                              final vx = _norm(details.x);
                              final vy = _norm(details.y * -1); // نستخدم y+ للأمام
                              _sendJoystick(vx, vy);
                            },
                          ),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(width: 12),

                  // Live log panel (يمين)
                  Expanded(
                    flex: 1,
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.black87,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Live Log', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 8),
                          Expanded(
                            child: ListView.builder(
                              itemCount: _log.length,
                              itemBuilder: (context, i) {
                                final m = _log[i];
                                final isSent = m.startsWith('📤');
                                return Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 2.0),
                                  child: Text(
                                    m,
                                    style: TextStyle(
                                      color: isSent ? Colors.greenAccent : Colors.orangeAccent,
                                      fontSize: 12,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),
            _buildActionButtons(),
            const SizedBox(height: 8),
            // شريط حالة بسيط
            Row(
              children: [
                Expanded(child: Text('Tip: اسحب العصاية لأي اتجاه لإرسال أوامر.')),
              ],
            )
          ],
        ),
      ),
    );
  }
}
