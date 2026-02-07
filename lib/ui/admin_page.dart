import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:url_launcher/url_launcher.dart'; // لفتح الخرائط
import 'package:audioplayers/audioplayers.dart'; // لاصدار صوت التنبيه

class AdminPage extends StatefulWidget {
  @override
  _AdminPageState createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  final DatabaseReference _dbRef = FirebaseDatabase.instance.ref();
  final AudioPlayer _audioPlayer = AudioPlayer();
  String _lastStatus = "في انتظار بيانات من السيارة...";

  @override
  void initState() {
    super.initState();
    _listenToCarResponses(); // البدء بمراقبة ردود السيارة
  }

  // مستمع للردود القادمة من السيارة
  void _listenToCarResponses() {
    _dbRef.child('car_responses').onValue.listen((event) {
      if (event.snapshot.value != null) {
        Map data = event.snapshot.value as Map;
        String type = data['type'] ?? '';
        String message = data['message'] ?? '';
        
        setState(() {
          _lastStatus = "إشعار جديد: $message";
        });

        _playNotificationSound(); // تشغيل صوت عند وصول أي بيانات
        _showNotificationDialog(type, data); // إظهار تفاصيل الرد
      }
    });
  }

  void _playNotificationSound() {
    _audioPlayer.play(AssetSource('notification.mp3'));
  }

  // إرسال الأمر (1 أو 2 أو 3)
  void _sendCommand(int cmd) {
    _dbRef.child('commands').set({
      'id': cmd,
      'timestamp': ServerValue.timestamp,
    });
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("تم إرسال الأمر رقم $cmd")));
  }

  void _showNotificationDialog(String type, Map data) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text("تنبيه من السيارة"),
        content: Text(data['message']),
        actions: [
          if (type == 'location') 
            TextButton(
              onPressed: () => _openMap(data['lat'], data['lng']),
              child: Text("فتح في خرائط جوجل"),
            ),
          TextButton(onPressed: () => Navigator.pop(context), child: Text("إغلاق")),
        ],
      ),
    );
  }

  Future<void> _openMap(double lat, double lng) async {
    String url = "https://www.google.com/maps/search/?api=1&query=$lat,$lng";
    if (await canLaunchUrl(Uri.parse(url))) {
      await launchUrl(Uri.parse(url));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text("لوحة تحكم الأدمن")),
      body: Column(
        children: [
          Container(
            padding: EdgeInsets.all(20),
            color: Colors.blueGrey.shade50,
            child: Text(_lastStatus, style: TextStyle(fontWeight: FontWeight.bold)),
          ),
          Expanded(
            child: GridView.count(
              crossAxisCount: 2,
              padding: EdgeInsets.all(20),
              children: [
                _buildCmdButton(1, "طلب الموقع", Icons.location_on),
                _buildCmdButton(2, "حالة البطارية", Icons.battery_charging_full),
                _buildCmdButton(3, "فتح الميكروفون", Icons.mic),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCmdButton(int id, String label, IconData icon) {
    return Card(
      child: InkWell(
        onTap: () => _sendCommand(id),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [Icon(icon, size: 40, color: Colors.blue), Text(label)],
        ),
      ),
    );
  }
}