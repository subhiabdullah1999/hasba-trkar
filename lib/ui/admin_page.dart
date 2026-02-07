import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'dart:async';

class AdminPage extends StatefulWidget {
  const AdminPage({super.key});

  @override
  _AdminPageState createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  final DatabaseReference _dbRef = FirebaseDatabase.instance.ref();
  final AudioPlayer _audioPlayer = AudioPlayer();
  final FlutterLocalNotificationsPlugin _notifPlugin = FlutterLocalNotificationsPlugin();
  
  // متغير لتخزين الاشتراك في قاعدة البيانات لإغلاقه لاحقاً
  StreamSubscription? _carSubscription;
  
  String _lastStatus = "في انتظار بيانات من السيارة...";

  @override
  void initState() {
    super.initState();
    _initNotifications();
    _listenToCarResponses();
  }

  // إغلاق كافة المستمعين والمشغلات عند الخروج لمنع الأخطاء وتكرار الأصوات
  @override
  void dispose() {
    _carSubscription?.cancel(); 
    _audioPlayer.dispose();
    super.dispose();
  }

  void _initNotifications() async {
    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    await _notifPlugin.initialize(const InitializationSettings(android: androidSettings));
  }

  void _listenToCarResponses() {
    // تخزين الـ stream في متغير لتمكين التحكم به
    _carSubscription = _dbRef.child('car_responses').onValue.listen((event) {
      // التأكد من أن الصفحة موجودة حالياً في واجهة التطبيق
      if (!mounted) return;

      if (event.snapshot.value != null) {
        Map data = Map<dynamic, dynamic>.from(event.snapshot.value as Map);
        String type = data['type'] ?? '';
        String message = data['message'] ?? '';

        setState(() {
          _lastStatus = message;
        });

        // تشغيل الصوت (تأكد من وجود الملفات في assets/sounds/)
        _playNotificationSound(type); 
        
        // إظهار التنبيهات
        _showNotificationDialog(type, data);
        _showSystemNotification("تنبيه من HASBA TRKAR", message);
      }
    });
  }

  void _playNotificationSound(String type) async {
    try {
      String soundFile = (type == 'alert') ? 'sounds/alarm.mp3' : 'sounds/notification.mp3';
      await _audioPlayer.stop(); // إيقاف أي صوت يعمل حالياً لتجنب التداخل
      await _audioPlayer.play(AssetSource(soundFile));
    } catch (e) {
      debugPrint("خطأ في تشغيل الصوت: $e");
    }
  }

  void _sendCommand(int cmd) {
    _dbRef.child('commands').set({
      'id': cmd,
      'timestamp': ServerValue.timestamp,
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text("تم إرسال الأمر رقم $cmd إلى السيارة"), duration: const Duration(seconds: 1)),
    );
  }

  void _showNotificationDialog(String type, Map data) {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        title: Row(
          children: [
            Icon(type == 'alert' ? Icons.warning : Icons.info, color: type == 'alert' ? Colors.red : Colors.blue),
            const SizedBox(width: 10),
            const Text("تنبيه أمني"),
          ],
        ),
        content: Text(data['message'] ?? 'لا توجد تفاصيل'),
        actions: [
          if (type == 'location') 
            ElevatedButton.icon(
              icon: const Icon(Icons.map),
              label: const Text("فتح الخريطة"),
              onPressed: () => _openMap(data['lat'], data['lng']),
            ),
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("إغلاق")),
        ],
      ),
    );
  }

  Future<void> _openMap(dynamic lat, dynamic lng) async {
    final String googleMapsUrl = "https://www.google.com/maps/search/?api=1&query=$lat,$lng";
    if (await canLaunchUrl(Uri.parse(googleMapsUrl))) {
      await launchUrl(Uri.parse(googleMapsUrl), mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _showSystemNotification(String title, String body) async {
    const details = AndroidNotificationDetails(
      'car_alerts_channel', 
      'تنبيهات السيارة',
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
    );
    await _notifPlugin.show(0, title, body, const NotificationDetails(android: details));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("لوحة التحكم (الأدمن)"),
        centerTitle: true,
        backgroundColor: Colors.blue.shade900,
      ),
      body: Column(
        children: [
          // حالة الجهاز الأخيرة
          Container(
            padding: const EdgeInsets.all(20),
            margin: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              boxShadow: [BoxShadow(color: Colors.grey.withOpacity(0.3), blurRadius: 10)],
            ),
            child: Row(
              children: [
                const Icon(Icons.satellite_alt, color: Colors.blue),
                const SizedBox(width: 15),
                Expanded(child: Text(_lastStatus, style: const TextStyle(fontWeight: FontWeight.bold))),
              ],
            ),
          ),
          
          Expanded(
            child: GridView.count(
              crossAxisCount: 2,
              padding: const EdgeInsets.all(15),
              mainAxisSpacing: 15,
              crossAxisSpacing: 15,
              children: [
                _buildCmdButton(1, "طلب الموقع", Icons.location_on, Colors.blue),
                _buildCmdButton(2, "حالة البطارية", Icons.battery_charging_full, Colors.green),
                _buildCmdButton(3, "فتح الميكروفون", Icons.mic, Colors.red),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCmdButton(int id, String label, IconData icon, Color color) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: InkWell(
        onTap: () => _sendCommand(id),
        borderRadius: BorderRadius.circular(15),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 50, color: color),
            const SizedBox(height: 10),
            Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }
}