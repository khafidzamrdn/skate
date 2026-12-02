# Skateboard Simulator — Phase 3

Versi saat ini: **0.4.1**

Prototype game skateboard 3D untuk Android menggunakan **Godot 4** dan **GDScript**.
Phase 1 membangun karakter, skateboard, dan arena. Phase 2 menambahkan fisika
gerak, steering, momentum, pengereman, roda berputar, kamera follow, dan kontrol
layar sentuh. Phase 3 menambahkan deteksi tanah empat roda, physics interpolation,
fisika jatuh yang natural, kamera orbit dinamis, reset, pause, serta pipeline
build APK di GitHub Actions.

Belum ada trik (ollie, kickflip, grind) atau sistem skor.

## Status Phase 3

- [x] Skateboard `RigidBody3D` dengan dorongan, pengereman, dan batas kecepatan.
- [x] Momentum dan gesekan: board melambat bertahap saat input dilepas.
- [x] Steering berbasis kecepatan dengan yaw rate yang dibatasi.
- [x] Gerak maju dan mundur (tahan Brake saat berhenti untuk mundur).
- [x] Empat roda berputar sesuai jarak tempuh, tetap menempel di truck.
- [x] Karakter terkunci di atas deck dan ikut orientasi board.
- [x] Pose riding dinamis: badan miring saat belok dan menyesuaikan akselerasi.
- [x] Jatuh natural: board bebas roll/tumble di udara tanpa berubah heading sendiri.
- [x] Kamera third-person orbit di `_process` dengan transform interpolasi.
- [x] Kamera semi-dinamis: kembali ke belakang board saat berjalan, tetap bisa diputar saat diam.
- [x] Zoom kamera (scroll/pinch) dan putar sudut pandang (drag), plus double-tap reset.
- [x] Input abstraction untuk keyboard dan tombol sentuh.
- [x] HUD debug: kecepatan, arah, kontak roda, dan rotasi board.
- [x] Arena 60×60 m dengan ramp landai dan curb pembatas.
- [x] Deteksi tanah satu ray per roda; board dianggap grounded saat ≥ 2 roda kena.
- [x] Physics interpolation dan timestep tetap 60 Hz agar gerak tidak bergetar.
- [x] Tombol/keyboard reset dan pause, plus overlay pause.
- [x] Smoke test headless yang otomatis gagal jika ada regresi.
- [x] Workflow GitHub Actions untuk test dan export APK debug Android.

## Kontrol

| Aksi | Keyboard | Layar sentuh |
| --- | --- | --- |
| Push / maju | `W` atau `↑` | tombol **PUSH** |
| Brake / mundur | `S` atau `↓` | tombol **BRAKE** |
| Belok kiri | `A` atau `←` | tombol **LEFT** |
| Belok kanan | `D` atau `→` | tombol **RIGHT** |
| Putar kamera | klik-kanan + drag | geser satu jari |
| Zoom kamera | scroll mouse | pinch dua jari |
| Reset tampilan kamera | double-click | double-tap |
| Reset board | `R` | tombol **RESET** |
| Pause / resume | `Esc` atau `P` | tombol **PAUSE** |

Tahan **BRAKE** saat board hampir diam untuk bergerak mundur (maks. 2,5 m/s).

## Menjalankan Prototype

1. Pasang **Godot 4.7.2** (versi yang dipakai CI) atau versi 4.x yang kompatibel.
2. Buka `project.godot`, lalu tekan **F5**.
3. Alternatif dari terminal:

   ```bash
   godot --path .
   ```

## Fisika

Skateboard memakai `RigidBody3D` untuk gravitasi dan collision, lalu gaya
dikendalikan lewat script agar terasa arcade-realistic:

- **Push** menambah gaya maju yang mengecil mendekati kecepatan maksimum.
- **Momentum** dijaga dengan damping linear rendah; rolling friction menghentikan
  board secara bertahap.
- **Brake** memberi gaya berlawanan arah gerak, lalu beralih ke mundur saat
  kecepatan hampir nol.
- **Steering** memakai torsi Y yang skala dengan kecepatan; yaw rate dibatasi
  agar tidak berputar liar. Steering hanya aktif saat board menyentuh tanah.
- **Deteksi tanah** memakai empat `RayCast3D`, satu di bawah tiap roda. Board
  dianggap grounded jika minimal dua roda menyentuh permukaan dan arah ray masih
  menghadap ke tanah; ini mencegah board yang sudah miring dianggap berdiri.
- **Stabilizer** hanya aktif saat grounded. Ia mengoreksi roll dan pitch relatif
  normal tanah tanpa menambah torsi yaw, jadi board tidak otomatis belok saat
  jatuh dan ramp tetap bisa dilewati.
- **Saat airborne**, roll dan tumble dibiarkan bebas. Batas kecepatan, batas yaw,
  dan steering tidak dipaksakan sampai roda menyentuh tanah lagi.
- **Landing** menyerap sebagian spin (`landing_spin_absorb`) supaya tumble tidak
  berlanjut liar setelah mendarat.
- **Roda** hanya visual: rotasi dihitung dari kecepatan maju / radius roda.
- **Physics interpolation** aktif dengan timestep tetap 60 Hz, sehingga gerak
  board tetap halus di layar 90/120 Hz tanpa menaikkan beban fisika.
- **Kamera** berjalan di `_process` dan membaca transform interpolasi board,
  bukan transform fisika mentah. Heading kamera ikut board saat grounded dan
  dibekukan saat airborne agar tumble tidak memutar layar.
- **Kamera semi-dinamis**: setelah pemain memutar kamera, tampilan bertahan
  selama board diam. Saat board berjalan di atas kecepatan minimum, kamera
  menunggu jeda singkat lalu perlahan kembali ke belakang board dan pitch awal.
  Zoom yang dipilih pemain tetap dipertahankan.
- **Reset** mengembalikan board ke titik spawn, menghapus kecepatan, dan
  menyinkronkan ulang kamera.

Parameter utama ada di `Skateboard` (Inspector):

| Parameter | Default | Fungsi |
| --- | --- | --- |
| `push_force` | 34.0 | Gaya dorong |
| `brake_force` | 42.0 | Gaya pengereman |
| `max_speed` | 8.5 m/s | Batas kecepatan maju |
| `reverse_max_speed` | 2.5 m/s | Batas kecepatan mundur |
| `steer_torque` | 3.2 | Kekuatan belok |
| `max_yaw_rate` | 1.5 rad/s | Batas putaran yaw |
| `ground_friction` | 1.8 | Gesekan saat hampir berhenti |
| `rolling_friction` | 0.35 | Perlambatan saat meluncur |
| `air_angular_damp` | 0.08 | Redaman rotasi saat di udara |
| `landing_spin_absorb` | 0.45 | Fraksi spin yang hilang saat mendarat |

Parameter kamera ada di `TestArena/Camera3D` (script `FollowCamera`):

| Parameter | Default | Fungsi |
| --- | --- | --- |
| `follow_distance` | 4.6 m | Jarak orbit default |
| `min_distance` / `max_distance` | 2.2 / 9.0 m | Batas zoom in/out |
| `default_pitch_degrees` | 26° | Sudut elevasi awal |
| `min_pitch_degrees` / `max_pitch_degrees` | -8° / 70° | Batas putaran vertikal |
| `heading_smooth` | 4.0 | Kecepatan kamera mengikuti heading board |
| `auto_recenter` | true | Aktifkan kembali otomatis saat berjalan |
| `auto_recenter_delay` | 1.2 s | Jeda sebelum kamera kembali |
| `auto_recenter_smooth` | 2.2 | Kecepatan kamera kembali ke default |
| `auto_recenter_min_speed` | 0.7 m/s | Kecepatan minimum untuk recenter |
| `auto_recenter_pitch` | true | Ikut mengembalikan pitch ke default |
| `mouse_orbit_sensitivity` | 0.007 | Sensitivitas drag mouse |
| `touch_orbit_sensitivity` | 0.01 | Sensitivitas geser satu jari |

API kamera yang berguna: `zoom_by()`, `set_zoom_distance()`, `orbit_by()`,
`reset_view()`, `get_zoom_distance()`, `get_orbit_yaw()`, dan `get_pitch()`.

## Struktur Project

```text
res://
├── project.godot                  # input actions, physics, mobile renderer
├── export_presets.cfg             # preset export Android debug
├── .github/workflows/ci.yml       # test + build APK di GitHub Actions
├── tests/smoke_test.gd            # smoke test headless (exit code 1 jika gagal)
├── scenes/
│   ├── main.tscn                  # arena + board + skater + HUD/touch controls
│   ├── characters/skater.tscn     # mannequin modular Phase 1
│   ├── skateboard/skateboard.tscn # RigidBody3D, deck, truck, 4 roda + 4 ray
│   └── environment/test_arena.tscn# lantai 60×60, ramp, cahaya, kamera
├── scripts/
│   ├── main.gd                    # wiring kamera, HUD, tombol, reset, pause
│   ├── character/skater_rig.gd    # joint rig + pose riding
│   ├── skateboard/skateboard.gd   # fisika, steering, roda, ground rays, debug
│   └── environment/follow_camera.gd
├── materials/                     # 7 material polos
└── assets/                        # disiapkan untuk fase berikutnya
```

### Node penting

```text
Main
├── TestArena (floor, ramp, sun, Camera3D)
├── Skateboard (RigidBody3D)
│   ├── CollisionShape3D
│   ├── GroundRays (FrontLeft, FrontRight, BackLeft, BackRight)
│   ├── SkaterMount (Marker3D)
│   │   └── Skater
│   ├── Deck / Trucks / Wheels
└── HUD (Title, Hint, DebugLabel, PauseLabel, Controls)
```

`Main` memakai `process_mode = ALWAYS` agar tombol pause dan input keyboard tetap
bekerja saat tree di-pause. Arena, kamera, dan skateboard diatur `PAUSABLE`
sehingga simulasi benar-benar berhenti saat pause.

Karakter adalah child dari `Skateboard/SkaterMount`, sehingga selalu mengikuti
posisi dan rotasi board tanpa physics constraint tambahan. Pivot joint dari
Phase 1 tetap dipakai untuk pose, sehingga animasi penuh bisa ditambahkan nanti.

### API berguna

```gdscript
var board: Skateboard = $Skateboard
board.get_debug_data()       # speed, direction, grounded, grounded_wheels, ...
board.get_wheels()           # Array[Node3D]
board.get_ground_rays()      # Array[RayCast3D]
board.get_grounded_wheels()  # 0..4
board.is_grounded()          # true jika minimal 2 roda menyentuh tanah
board.get_ground_normal()    # normal rata-rata permukaan
board.reset_board()          # teleport ke spawn + hapus momentum
board.set_wheel_spin(0.0)
```

## Pengujian

Smoke test headless dijalankan otomatis di CI dan bisa dijalankan lokal:

```bash
godot --headless --path . --import
godot --headless --path . --script res://tests/smoke_test.gd
```

Test akan keluar dengan kode `1` jika ada yang gagal. Cakupannya:

- Main scene, board, kamera, dan rider berhasil dimuat.
- Empat ray tanah aktif dan keempat roda menyentuh lantai.
- Push menambah kecepatan, batas kecepatan dipatuhi, dan arah maju benar.
- Coasting melambat tetapi mempertahankan momentum.
- Steering mengubah heading.
- Reset mengembalikan posisi, kecepatan, spin roda, dan kamera.
- Pause menghentikan simulasi dan overlay/ tombol berubah status.
- Rider tetap menempel di `SkaterMount`.
- Zoom kamera berubah, dibatasi min/max, dan reset tampilan mengembalikan default.
- Orbit kamera mengubah yaw/pitch dan bisa dikembalikan ke belakang board.
- Kamera kembali otomatis ke belakang board saat berjalan, tetapi orbit manual
  tetap bertahan saat board diam.
- Board yang jatuh tidak terkunci roll dan tidak berubah heading sendiri.

Validasi lokal dengan **Godot 4.7.2** (Linux/Termux): import bersih, `gdlint`
bersih, `gdformat --check` bersih, dan 46/46 smoke check lulus. Hasil numerik
utama:

```text
speed after push:   5.17 m/s
speed after coast:  4.69 m/s   (0,6 detik tanpa input)
heading delta:      52.9°      (0,8 detik belok)
grounded wheels:    4/4
ground normal Y:    1.000
fall heading turn:  0.00°      (0,5 detik di udara)
camera distance:    < 8 m setelah reset
```

## Build Android lewat GitHub Actions

Build dilakukan di GitHub, bukan di HP, agar perangkat tidak panas. Workflow
`.github/workflows/ci.yml` melakukan:

1. Import project dengan Godot 4.7.2.
2. Menjalankan smoke test headless.
3. Export APK debug untuk `arm64-v8a`.
4. Mengunggah artifact `skateboard-android-debug`.

Cara mengambil APK:

1. Buka tab **Actions** di repository GitHub.
2. Pilih run workflow **CI** yang berhasil.
3. Unduh artifact **skateboard-android-debug**.
4. Ekstrak ZIP artifact, lalu pasang `skateboard-debug.apk` di Android
   (izinkan instalasi dari sumber tidak dikenal).

Package name: `com.khafidzamrdn.skate`.

Project memakai renderer `mobile`, orientasi landscape, MSAA 2×, collision shape
sederhana, dan update HUD debug 10×/detik agar ringan di perangkat menengah.

## Rilis Android bertanda tangan

APK rilis resmi dibuat oleh `.github/workflows/release.yml`, ditandatangani
dengan release keystore, lalu ditempel ke **GitHub Releases**. Karena selalu
memakai key yang sama, versi baru bisa dipasang sebagai update tanpa uninstall.

Rilis terbaru: <https://github.com/khafidzamrdn/skate/releases/latest>

> APK debug dan APK release memakai signing key berbeda. Jika sebelumnya sudah
> memasang APK debug, uninstall dulu sebelum memasang APK release. Setelah itu,
> update release berikutnya cukup dipasang langsung di atas versi release lama.

Cara membuat rilis:

```bash
# versi diambil dari tag, version code diambil dari nomor run Actions
git tag v0.4.1
git push origin v0.4.1
```

Workflow juga bisa dijalankan manual dari tab **Actions → Release → Run
workflow**, dengan mengisi tag misalnya `v0.4.1`. Langkahnya:

1. Decode keystore dari secret.
2. Isi konfigurasi signing dan versi ke `export_presets.cfg` hanya di runner.
3. Import, jalankan smoke test, lalu export APK release.
4. Verifikasi signature dengan `apksigner` dan package dengan `aapt`.
5. Upload artifact dan publish GitHub Release.

Secret repository yang dipakai:

| Secret | Isi |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | Keystore release yang di-encode base64 |
| `ANDROID_KEY_ALIAS` | Alias key, saat ini `skate-release` |
| `ANDROID_KEYSTORE_PASSWORD` | Password keystore/key |

Keystore dan password **tidak pernah masuk repository**. Backup lokal ada di
`~/.config/skate-release/` (keystore, password, dan catatan). Simpan backup itu
di tempat aman: kalau keystore hilang, update dengan package name yang sama
tidak bisa ditimpa di perangkat.

## Batasan Phase 3

- Belum ada ollie, kickflip, grind, atau skor.
- Roda memakai rotasi visual, bukan simulasi suspensi/roda fisik terpisah.
- Reset masih manual; belum ada deteksi otomatis jika board keluar arena.
- Belum ada audio, menu, atau penyimpanan progres.
