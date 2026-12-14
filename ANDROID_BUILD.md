# Build PADMA PAWUKON dari HP Android

1. Buka repository GitHub: https://github.com/edcbat/padma-pawukon
2. Buka tab **Actions**.
3. Pilih workflow **Build PADMA PAWUKON APK**.
4. Tekan **Run workflow** pada branch `main`.
5. Pilih `testing` untuk APK uji (sertifikat debug) atau `production` hanya setelah empat GitHub Actions secrets sertifikat rilis dikonfigurasi.
6. Setelah workflow selesai dengan status **Success**, unduh artifact `padma-pawukon-testing-arm64` atau `padma-pawukon-production-arm64`.
7. Ekstrak ZIP, lalu instal APK ARM64 pada perangkat Android.

Workflow menjalankan `flutter pub get`, `flutter analyze --no-fatal-infos`, `flutter test`, membuat Android wrapper dan ikon, menambahkan izin mikrofon serta jembatan pembuka Radio Samsung, lalu membangun APK release ARM64.

## Status & batasan

PADMA EVP LAB memiliki monitor accelerometer, gyroscope, magnetometer, log CSV, rekaman mikrofon WAV setelah izin eksplisit, dan pembuka aplikasi Radio Samsung bila terdeteksi. Aplikasi belum melakukan scan/tune FM secara langsung karena integrasi FM SDK Samsung belum tersedia/diaktifkan. Tombol S Pen Air Actions juga belum terintegrasi.

APK `testing` memakai sertifikat debug yang dapat berubah antar-build. APK `production` memerlukan signing secrets milik PADMA. Sebelum menghapus aplikasi lama, ekspor file sesi dan rekaman yang masih diperlukan karena file berada di penyimpanan privat aplikasi.
