# Praktikum 12B: Flutter + PHP REST API

1. Pastikan server API notebook 12A berjalan pada `http://127.0.0.1:8000/barang.php`.
2. `flutter create inventaris_flutter` lalu `cd inventaris_flutter` dan `flutter pub add http`.
3. Salin **isi** file `tahap/Tahap_N_main.dart` ke `inventaris_flutter/lib/main.dart`.
4. Jalankan `flutter run -d chrome --web-port=3000`.
5. Tahap 0–1 adalah eksplorasi kerangka dan model; tahap 2 GET; tahap 3 POST; tahap 4 PUT; tahap 5 PATCH; tahap 6 DELETE.
6. Server berjalan di port 8000 dan Flutter Web di port 3000 karena kebijakan CORS pada contoh PHP.
7. Flutter Web dibuka di Mac yang sama dengan server PHP. Jika browser berada di perangkat lain, `127.0.0.1` menunjuk perangkat itu, bukan Mac server.
