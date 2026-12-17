# Nitro Rush (Unity 6, Android, offline, free-to-play)

Port dari versi Unreal. Target: Infinix Hot 9 Play (Android 10, PowerVR GE8320). Grafik: OpenGL ES 3.0+ (utama) dengan Vulkan cadangan, ARM64, Built-in RP, tanpa shadow.

## Isi
- 6 area x 50 level = 300 lintasan prosedural (area 1 terbuka, area 2-6 tertutup; area berikutnya buka setelah 50 level area sebelumnya selesai).
- Mode Balap / Sprint / Time Attack, boss tiap level ke-10.
- 15 mobil, 12 mesin (I4/V6/V8/Rotary/Diesel/Listrik), 4 tier oli (aus tiap balapan), 17 slot part x 4 tier (spion, bumper, spoiler, velg, ban, knalpot, lampu, rem, dst. - tampil di mobil), 13 cat.
- Koin + diamond, tukar diamond->koin, hadiah harian, toko/garasi, pengaturan, main menu, HUD sentuh + minimap. 100% offline, tanpa IAP.
- Shader: `Assets/Resources/Shaders/NitroSurface.shader` (cel 3 tingkat, rim light, pantulan langit palsu, fog, neon emissive), `NitroSky.shader`. Overlay speed-lines prosedural.
- Semua aset dibuat dari kode/skrip: tekstur & audio (Tools/gen_*.py -> sudah ada di Assets/Resources), UI uGUI dari kode, mobil dari primitif, scene kosong dibuat otomatis saat build.

## Build di GitHub Actions
Workflow: `.github/workflows/build-android.yml` (Run workflow). Butuh secrets Unity Personal (gratis):
`UNITY_LICENSE`, `UNITY_EMAIL`, `UNITY_PASSWORD` (cara ambil `UNITY_LICENSE`: https://game.ci/docs/github/activation). Hasil: artifact `NitroRush-Android-APK` (APK debug-signed, bisa langsung dipasang).

## Build lokal
Buka folder ini dengan Unity 6000.0.87f1 (modul Android), menu `NitroRush > Konfigurasi project`, lalu File > Build Settings > Android > Build.

## Kontrol
Sentuh: < > (atau miring HP di Pengaturan), GAS, REM, NITRO, DRIFT. Keyboard (editor): panah/WASD, Space drift, Shift nitro.

## Status verifikasi (jujur)
- Belum dikompilasi/dijalankan di Unity (Unity tidak ada di workspace pembuat). Kemungkinan ada error kompilasi kecil di build pertama; kirim log CI untuk diperbaiki.
- Generator lintasan sama logikanya dengan port JS yang sudah divalidasi 300/300 (`Tools/preview`, di repo versi Unreal).
- Perlu dicek di HP: sumbu miring HP, performa, skala UI.
