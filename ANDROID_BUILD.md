# Build PADMA PAWUKON dari HP Android

1. Buka repository GitHub dan tab **Actions**.
2. Pilih workflow **Build Android APK**.
3. Tekan **Run workflow** pada branch `main`.
4. Tunggu sampai proses selesai dengan status sukses.
5. Buka hasil workflow dan unduh artifact `padma-pawukon-debug-apk`.
6. Ekstrak artifact ZIP lalu instal APK di Android.

Workflow melakukan `flutter pub get`, `flutter analyze`, `flutter test`, dan `flutter build apk --debug`.

## Status
Repository berisi source Flutter. APK belum tersedia sampai workflow berhasil dijalankan. Tabel Pawukon 210 posisi dan tabel neptu berbasis sumber primer masih perlu diverifikasi sebelum aplikasi dinyatakan akurat penuh.
