import 'package:car_location/ui/admin_page.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:geolocator/geolocator.dart'; // مكتبة الموقع
import 'package:battery_plus/battery_plus.dart'; // مكتبة البطارية
import 'services/car_security_service.dart';
import 'dart:async';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  
  FirebaseDatabase.instance.databaseURL = "https://car-location-67e15-default-rtdb.firebaseio.com/";

  await requestPermissions(); 

  runApp(const MaterialApp(
    debugShowCheckedModeBanner: false,
    home: SplashScreen(),
  ));
}

Future<void> requestPermissions() async {
  await [
    Permission.location,
    Permission.phone,
    Permission.sensors,
    Permission.ignoreBatteryOptimizations,
  ].request();
}

// --- شاشة السبلاش ---
// استبدل كلاس SplashScreen في ملف main.dart بهذا الكود
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  double _opacity = 0.0;
  double _scale = 0.5;

  @override
  void initState() {
    super.initState();
    // أنيميشن الظهور بعد 500 ملي ثانية
    Future.delayed(const Duration(milliseconds: 500), () {
      setState(() {
        _opacity = 1.0;
        _scale = 1.0;
      });
    });

    // الانتقال لشاشة الاختيار بعد 3.5 ثانية
    Timer(const Duration(milliseconds: 3500), () {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const AppTypeSelector()),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1A1A1A),
      body: Stack(
        children: [
          // الخلفية الكاملة أو اللوجو بحجم الشاشة
          Center(
            child: AnimatedScale(
              scale: _scale,
              duration: const Duration(milliseconds: 1500),
              curve: Curves.elasticOut,
              child: AnimatedOpacity(
                opacity: _opacity,
                duration: const Duration(milliseconds: 1000),
                child: Image.asset(
                  'assets/images/logohasba.png',
                  width: MediaQuery.of(context).size.width ,
                  height: MediaQuery.of(context).size.height, 
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
          // مؤشر التحميل في الأسفل
          const Align(
            alignment: Alignment(0, 0.8),
            child: CircularProgressIndicator(color: Colors.blue),
          ),
        ],
      ),
    );
  }
}

// --- شاشة اختيار نوع التطبيق ---
class AppTypeSelector extends StatelessWidget {
  const AppTypeSelector({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        padding: const EdgeInsets.all(20),
        width: double.infinity,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.security, size: 80, color: Colors.blue),
            const SizedBox(height: 30),
            const Text("HASBA TRKAR", style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            const SizedBox(height: 40),
            
            ElevatedButton.icon(
              icon: const Icon(Icons.admin_panel_settings),
              label: const Text("أنا الأدمن (تتبع وتحكم)"),
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(double.infinity, 60),
                backgroundColor: Colors.blue.shade700,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => AdminPage())),
            ),
            
            const SizedBox(height: 20),
            
            ElevatedButton.icon(
              icon: const Icon(Icons.directions_car),
              label: const Text("جهاز السيارة (مراقب وحساس)"),
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(double.infinity, 60),
                backgroundColor: Colors.grey.shade800,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const CarAppDevice())),
            ),
          ],
        ),
      ),
    );
  }
}

// --- شاشة جهاز السيارة (تحديث شامل) ---
class CarAppDevice extends StatefulWidget {
  const CarAppDevice({super.key});

  @override
  State<CarAppDevice> createState() => _CarAppDeviceState();
}

class _CarAppDeviceState extends State<CarAppDevice> {
  final service = CarSecurityService();
  final DatabaseReference _dbRef = FirebaseDatabase.instance.ref();
  final Battery _battery = Battery();
  bool _isSystemActive = false;
  StreamSubscription? _commandSubscription;

  @override
  void initState() {
    super.initState();
    _listenToAdminCommands(); // بدء مراقبة الأوامر فور الدخول
  }

  @override
  void dispose() {
    _commandSubscription?.cancel(); // إغلاق المراقبة عند الخروج
    super.dispose();
  }

  // دالة الاستماع لأوامر الأدمن (1، 2، 3)
  void _listenToAdminCommands() {
    _commandSubscription = _dbRef.child('commands').onValue.listen((event) async {
      if (event.snapshot.value != null) {
        final data = Map<dynamic, dynamic>.from(event.snapshot.value as Map);
        final int cmdId = data['id'] ?? 0;

        switch (cmdId) {
          case 1: // طلب الموقع
            await _sendLocation();
            break;
          case 2: // طلب البطارية
            await _sendBattery();
            break;
          case 3: // رد عام أو أمر إضافي
            _respondStatus("تم استقبال الأمر 3: الجهاز في حالة تأهب");
            break;
        }
      }
    });
  }

  // تنفيذ إرسال الموقع
  Future<void> _sendLocation() async {
    try {
      Position position = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
      await _dbRef.child('car_responses').set({
        'type': 'location',
        'message': '📍 موقع السيارة محدث الآن',
        'lat': position.latitude,
        'lng': position.longitude,
        'timestamp': ServerValue.timestamp,
      });
    } catch (e) {
      _respondStatus("خطأ في تحديد الموقع: $e");
    }
  }

  // تنفيذ إرسال البطارية
  Future<void> _sendBattery() async {
    int level = await _battery.batteryLevel;
    await _dbRef.child('car_responses').set({
      'type': 'battery',
      'message': '🔋 مستوى بطارية الجهاز: $level%',
      'level': level,
      'timestamp': ServerValue.timestamp,
    });
  }

  void _respondStatus(String msg) {
    _dbRef.child('car_responses').set({
      'type': 'status',
      'message': msg,
      'timestamp': ServerValue.timestamp,
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("جهاز تتبع السيارة"), backgroundColor: Colors.white),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              _isSystemActive ? Icons.security : Icons.security_outlined,
              size: 100,
              color: _isSystemActive ? Colors.green : Colors.red,
            ),
            const SizedBox(height: 20),
            Text(
              _isSystemActive ? "نظام الحماية: نشط" : "نظام الحماية: متوقف",
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 30),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _isSystemActive ? Colors.red : Colors.green,
                padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 15),
              ),
              onPressed: () {
                setState(() => _isSystemActive = !_isSystemActive);
                if (_isSystemActive) {
                  service.initSecuritySystem();
                  _respondStatus("نظام الحماية تفعّل يدوياً من داخل السيارة");
                }
              },
              child: Text(_isSystemActive ? "إيقاف النظام" : "تفعيل النظام الآن"),
            ),
          ],
        ),
      ),
    );
  }
}