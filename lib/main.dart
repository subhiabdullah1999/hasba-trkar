import 'package:car_location/ui/admin_page.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:geolocator/geolocator.dart'; 
import 'package:battery_plus/battery_plus.dart'; 
import 'services/car_security_service.dart';
import 'dart:async';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  
  // إعداد رابط قاعدة البيانات
  FirebaseDatabase.instance.databaseURL = "https://car-location-67e15-default-rtdb.firebaseio.com/";

  await requestPermissions(); 

  runApp(const MaterialApp(
    debugShowCheckedModeBanner: false,
    home: SplashScreen(),
  ));
}

// طلب صلاحيات الموقع والحساسات وتجاهل تحسين البطارية لضمان العمل في الخلفية
Future<void> requestPermissions() async {
  await [
    Permission.location,
    Permission.phone,
    Permission.sensors,
    Permission.ignoreBatteryOptimizations,
  ].request();
}

// --- شاشة السبلاش المطورة بأنيميشن ---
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
    // أنيميشن الظهور المنبثق
    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted) {
        setState(() {
          _opacity = 1.0;
          _scale = 1.0;
        });
      }
    });

    // الانتقال بعد 3.5 ثانية
    Timer(const Duration(milliseconds: 3500), () {
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const AppTypeSelector()),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1A1A1A),
      body: Stack(
        children: [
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
                  width: MediaQuery.of(context).size.width * 0.9,
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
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

// --- شاشة جهاز السيارة (تحديث شامل للعمل في الخلفية) ---
class CarAppDevice extends StatefulWidget {
  const CarAppDevice({super.key});

  @override
  State<CarAppDevice> createState() => _CarAppDeviceState();
}

class _CarAppDeviceState extends State<CarAppDevice> {
  // استدعاء خدمة الحماية (Singleton) لضمان بقائها في الذاكرة
  final CarSecurityService _service = CarSecurityService();
  final DatabaseReference _dbRef = FirebaseDatabase.instance.ref();
  
  // مستمع ثابت (Static) لضمان عدم توقفه عند الرجوع من الشاشة
  static StreamSubscription? _backgroundCommandSub;

  @override
  void initState() {
    super.initState();
    _initBackgroundListener();
  }

  // تهيئة المستمع للأوامر ليعمل بشكل مستقل عن الواجهة
  void _initBackgroundListener() {
    if (_backgroundCommandSub != null) return; // منع التكرار

    _backgroundCommandSub = _dbRef.child('commands').onValue.listen((event) async {
      if (event.snapshot.value != null) {
        final data = Map<dynamic, dynamic>.from(event.snapshot.value as Map);
        final int cmdId = data['id'] ?? 0;

        // تنفيذ الأوامر عبر الخدمة المستمرة
        if (cmdId == 1) await _service.sendLocationReport();
        if (cmdId == 2) await _service.sendBatteryReport();
        if (cmdId == 3) {
           _dbRef.child('car_responses').set({
            'type': 'status',
            'message': 'تم استقبال الأمر 3: الجهاز يعمل بنجاح في الخلفية',
            'timestamp': ServerValue.timestamp,
          });
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("جهاز تتبع السيارة"), 
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              _service.isSystemActive ? Icons.security : Icons.security_outlined,
              size: 120,
              color: _service.isSystemActive ? Colors.green : Colors.red,
            ),
            const SizedBox(height: 20),
            Text(
              _service.isSystemActive ? "نظام الحماية: نشط" : "نظام الحماية: متوقف",
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            const Text(
              "النظام سيستمر في العمل حتى عند الخروج من التطبيق",
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey, fontSize: 12),
            ),
            const SizedBox(height: 40),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _service.isSystemActive ? Colors.red : Colors.green,
                padding: const EdgeInsets.symmetric(horizontal: 50, vertical: 15),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
              ),
              onPressed: () {
                setState(() {
                  if (_service.isSystemActive) {
                    _service.stopSecuritySystem();
                  } else {
                    _service.initSecuritySystem();
                  }
                });
              },
              child: Text(
                _service.isSystemActive ? "إيقاف نظام الحماية" : "تفعيل نظام الحماية",
                style: const TextStyle(fontSize: 16, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }
}