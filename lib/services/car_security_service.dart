import 'package:firebase_database/firebase_database.dart';
import 'package:geolocator/geolocator.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:battery_plus/battery_plus.dart';
import 'package:flutter_phone_direct_caller/flutter_phone_direct_caller.dart';

class CarSecurityService {
  final DatabaseReference _dbRef = FirebaseDatabase.instance.ref("car_status");
  final Battery _battery = Battery();

  void initSecuritySystem() {
    listenToVibration();
    listenToAdminCommands();
  }

  // 1. مراقبة الاهتزاز (كسر زجاج أو فتح باب)
  void listenToVibration() {
    accelerometerEvents.listen((AccelerometerEvent event) {
      // إذا حدث اهتزاز مفاجئ بقوة أكبر من 15 (يمكنك تعديل الحساسية)
      if (event.x.abs() > 15 || event.y.abs() > 15) {
        _dbRef.update({"alert": "Intrusion Detected!", "timestamp": ServerValue.timestamp});
      }
    });
  }

  // 2. الاستماع لأوامر الأدمن (رقم 1)
  void listenToAdminCommands() {
    _dbRef.child("command").onValue.listen((event) async {
      if (event.snapshot.value == "1") {
        sendReport();
      }
    });
  }

  // 3. إرسال الموقع والبطارية
  Future<void> sendReport() async {
    Position position = await Geolocator.getCurrentPosition();
    int batteryLevel = await _battery.batteryLevel;
    
    await _dbRef.update({
      "location": "${position.latitude},${position.longitude}",
      "battery": "$batteryLevel%",
      "command": "0" // إعادة التصفير بعد التنفيذ
    });
  }

  // 4. الاتصال التلقائي عند تحرك السيارة
  void monitorMovement(double startLat, double startLng) {
    Geolocator.getPositionStream().listen((Position position) {
      double distance = Geolocator.distanceBetween(startLat, startLng, position.latitude, position.longitude);
      if (distance > 50) { // إذا تحركت أكثر من 50 متر
        FlutterPhoneDirectCaller.callNumber("+963936798549"); // رقم الأدمن
      }
    });
  }
}

