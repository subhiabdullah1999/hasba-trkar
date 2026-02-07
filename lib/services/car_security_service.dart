import 'package:firebase_database/firebase_database.dart';
import 'package:geolocator/geolocator.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:battery_plus/battery_plus.dart';
import 'package:flutter_phone_direct_caller/flutter_phone_direct_caller.dart';
import 'dart:async';

class CarSecurityService {
  // نمط الـ Singleton لضمان أن النظام يعمل بنسخة واحدة فقط في الخلفية
  static final CarSecurityService _instance = CarSecurityService._internal();
  factory CarSecurityService() => _instance;
  CarSecurityService._internal();

  final DatabaseReference _dbRef = FirebaseDatabase.instance.ref();
  final Battery _battery = Battery();
  
  // اشتراكات الحساسات والأوامر
  StreamSubscription? _vibrationSub;
  StreamSubscription? _locationSub;
  StreamSubscription? _adminCmdSub;
  
  bool isSystemActive = false;
  double? startLat, startLng;

  // 1. الدالة الرئيسية لتشغيل الحماية
  void initSecuritySystem() async {
    if (isSystemActive) return;
    isSystemActive = true;

    // جلب موقع البداية للمراقبة
    Position pos = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
    startLat = pos.latitude;
    startLng = pos.longitude;

    listenToVibration();      // ميزة الاهتزاز التلقائي
    monitorMovement();        // ميزة الـ 50 متر التلقائية
    listenToAdminCommands();  // ميزة الاستماع للأوامر (1، 2، 3)
    
    _respondStatus("🛡️ نظام الحماية المتكامل نشط الآن (يعمل في الخلفية)");
  }

  // 2. مراقبة الاهتزاز (ميزة تلقائية)
  void listenToVibration() {
    _vibrationSub?.cancel();
    _vibrationSub = accelerometerEvents.listen((AccelerometerEvent event) {
      if (event.x.abs() > 15 || event.y.abs() > 15) {
        _dbRef.child('car_responses').set({
          'type': 'alert',
          'message': '⚠️ تحذير: تم رصد اهتزاز قوي في السيارة!',
          'timestamp': ServerValue.timestamp,
        });
      }
    });
  }

  // 3. الاستماع لأوامر الأدمن (الميزة التي طلبت إرجاعها)
  void listenToAdminCommands() {
    _adminCmdSub?.cancel();
    _adminCmdSub = _dbRef.child('commands').onValue.listen((event) async {
      if (event.snapshot.value != null) {
        final data = Map<dynamic, dynamic>.from(event.snapshot.value as Map);
        final int cmdId = data['id'] ?? 0;

        switch (cmdId) {
          case 1: // طلب الموقع يدوياً
            await sendLocationReport();
            break;
          case 2: // طلب البطارية يدوياً
            await sendBatteryReport();
            break;
          case 3: // أمر إضافي
            _respondStatus("تم استقبال الأمر 3: الجهاز في حالة تأهب قصوى");
            break;
        }
      }
    });
  }

  // 4. مراقبة التحرك لمسافة 50 متر (ميزة تلقائية)
  void monitorMovement() {
    _locationSub?.cancel();
    _locationSub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(distanceFilter: 10, accuracy: LocationAccuracy.high)
    ).listen((Position position) {
      if (startLat != null && startLng != null) {
        double distance = Geolocator.distanceBetween(startLat!, startLng!, position.latitude, position.longitude);
        if (distance > 50) {
          _dbRef.child('car_responses').set({
            'type': 'alert',
            'message': '🚨 خطر: السيارة تحركت لمسافة ${distance.toInt()} متر!',
            'timestamp': ServerValue.timestamp,
          });
          FlutterPhoneDirectCaller.callNumber("+963936798549"); // اتصال تلقائي
        }
      }
    });
  }

  // دالة إرسال الموقع عند طلبه من الأدمن
  Future<void> sendLocationReport() async {
    Position p = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
    await _dbRef.child('car_responses').set({
      'type': 'location',
      'lat': p.latitude,
      'lng': p.longitude,
      'message': '📍 موقع السيارة محدث بناءً على طلبك',
      'timestamp': ServerValue.timestamp,
    });
  }

  // دالة إرسال البطارية عند طلبها من الأدمن
  Future<void> sendBatteryReport() async {
    int lvl = await _battery.batteryLevel;
    await _dbRef.child('car_responses').set({
      'type': 'battery',
      'message': '🔋 مستوى البطارية الحالي: $lvl%',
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

  // إيقاف النظام بالكامل
  void stopSecuritySystem() {
    _vibrationSub?.cancel();
    _locationSub?.cancel();
    _adminCmdSub?.cancel();
    isSystemActive = false;
    _respondStatus("🔓 تم إيقاف نظام الحماية");
  }
}