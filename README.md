# Skateboard Simulator — Sunset Plaza (Phase 4)

Versi saat ini: **0.5.0**

Prototype game skateboard 3D untuk Android menggunakan **Godot 4** dan **GDScript**.
Phase 1 membangun karakter, skateboard, dan arena. Phase 2 menambahkan fisika
gerak, steering, momentum, pengereman, roda berputar, kamera follow, dan kontrol
layar sentuh. Phase 3 menambahkan deteksi tanah empat roda, physics interpolation,
fisika jatuh yang natural, kamera third-person berbasis **Phantom Camera v0.12**,
reset, pause, serta pipeline build APK di GitHub Actions. Phase 4 memperluas dunia
menjadi **Sunset Plaza**: plaza 130×100 m dengan zona Bowlpark dan Warehouse
modular, collider trimesh otomatis, rail dekoratif, serta ollie dan kickflip
sederhana.

Grind, sistem skor, dan combo belum ada.

## Status Phase 4

- [x] Skateboard `RigidBody3D` dengan dorongan, pengereman, dan batas kecepatan.
- [x] Momentum dan gesekan: board melambat bertahap saat input dilepas.
- [x] Steering berbasis kecepatan dengan yaw rate yang dibatasi.
- [x] Gerak maju dan mundur (tahan Brake saat berhenti untuk mundur).
- [x] Empat roda berputar sesuai jarak tempuh, tetap menempel di truck.
- [x] Karakter terkunci di atas deck dan ikut orientasi board.
- [x] Pose riding dinamis: badan miring saat belok dan menyesuaikan akselerasi.
- [x] Jatuh natural: board bebas roll/tumble di udara tanpa berubah heading sendiri.
- [x] CameraRig terpisah berbasis Phantom Camera v0.12: follow, look-at, collision, dan shake.
- [x] Follow dinamis berdasarkan posisi dan kecepatan, plus look-ahead momentum.
- [x] Jarak kamera membesar saat cepat dan mengecil saat berhenti.
- [x] Heading halus mengikuti arah perjalanan, dibekukan saat airborne.
- [x] Jump follow dengan damping vertikal dan landing recovery yang halus.
- [x] Shake ringan saat landing keras, dengan trauma yang mereda otomatis.
- [x] Kamera semi-dinamis: kembali ke belakang board saat berjalan, tetap bisa diputar saat diam.
- [x] Zoom kamera (scroll/pinch) dan putar sudut pandang (drag), plus double-tap reset.
- [x] Kamera collision agar tidak menembus lantai, ramp, atau dinding arena.
- [x] Input abstraction untuk keyboard dan tombol sentuh.
- [x] HUD debug: kecepatan, arah, kontak roda, dan rotasi board.
- [x] Peta modular **Sunset Plaza** 130×100 m dengan bowl, street section, pad,
  bank, dan dinding pembatas.
- [x] Zona Bowlpark dan Warehouse dari `3deric/godot-skateboarding-game` (MIT),
  dengan collider trimesh yang dibuat saat runtime dari mesh `_Col_*`.
- [x] Rail dekoratif dari mesh `_Rail_*` memakai `Path3D` + `CSGPolygon3D`.
- [x] Spawn point peta lewat grup `board_spawn`, dipakai saat start dan reset.
- [x] Ollie saat grounded dan kickflip sekali per lompatan saat airborne.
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
| Ollie / kickflip | `Space` | tombol **OLLIE** |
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

## Peta Skatepark — Sunset Plaza

Peta aktif ada di `scenes/maps/skatepark.tscn` dan dibangun oleh
`scripts/map/skatepark_map.gd`. Semua ukuran dan posisi fitur diatur dari satu
tempat agar layout mudah diubah.

- **Plaza** 130×100 m (`x` −65..65, `z` −50..50) dengan dinding pembatas rendah
  0,9 m. Lantai plaza diberi lubang persegi mengikuti batas lantai Bowlpark,
  jadi bowl tetap bisa dimasuki tanpa z-fighting.
- **BowlparkZone** di `(-27, 0, -3)`: plaza besar dengan figure-8 bowl.
- **StreetZone** di `(30, 0.02, 0)`: section street dari Warehouse yang berisi
  kicker, funbox, rail, dan pipa. Shell dinding luar `WarehouseWallA_*`
  disembunyikan agar bangunan menjadi area terbuka yang menyambung ke plaza.
- **Features** tambahan: tiga pad, tiga bank miring, dan dinding batas.
- **SpawnPoint** di `(2.5, 0.12, -38)` menghadap +Z. Skateboard membaca marker
  ini lewat grup `board_spawn` saat start dan reset.

Collider dibuat saat runtime: setiap mesh `_Col_Floor`, `_Col_Wall`, dan
`_Col_Pipe` diubah menjadi `StaticBody3D` + `CollisionShape3D` trimesh, lalu mesh
collider aslinya disembunyikan. Mesh `_Rail_*` diubah menjadi rail tipis
dekoratif. Rail saat ini **tidak punya collision** karena sistem grind belum ada.

Aset peta berasal dari
[`3deric/godot-skateboarding-game`](https://github.com/3deric/godot-skateboarding-game)
dengan lisensi MIT (`Copyright (c) 2024 Eric Schubert`). Teks lisensi lengkap ada
di `assets/maps/LICENSE-3deric-godot-skateboarding-game.txt`.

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
- **Ollie** memberi impuls ke atas mengikuti normal tanah saat tombol trick
  ditekan dan minimal dua roda menyentuh tanah.
- **Kickflip** memberi angular impulse di sumbu panjang deck. Satu flip tersedia
  per masa udara; menyentuh tanah lagi mengembalikan kesempatan flip berikutnya.
- **Roda** hanya visual: rotasi dihitung dari kecepatan maju / radius roda.
- **Physics interpolation** aktif dengan timestep tetap 60 Hz, sehingga gerak
  board tetap halus di layar 90/120 Hz tanpa menaikkan beban fisika.
- **Kamera** memakai **Phantom Camera v0.12** untuk follow, look-at, collision,
  dan noise/shake. `SkateCameraRig` menambahkan logika skateboard di atasnya dan
  membaca transform interpolasi board, bukan transform fisika mentah.
- **Heading kamera** mengikuti arah perjalanan saat grounded, lalu dibekukan
  saat airborne agar tumble tidak memutar layar.
- **Jarak dinamis**: kamera menarik diri saat kecepatan naik dan kembali dekat
  saat board melambat atau berhenti mendadak.
- **Landing**: hard landing memicu shake ringan dan recovery jarak yang mereda
  otomatis. Lompatan diikuti dengan damping vertikal agar tidak terasa kaku.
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
| `ollie_impulse` | 15.0 N·s | Impuls lompat saat grounded |
| `flip_torque_impulse` | 0.22 | Angular impulse kickflip saat airborne |

Parameter kamera ada di `CameraRig` (script `SkateCameraRig`):

| Parameter | Default | Fungsi |
| --- | --- | --- |
| `follow_distance` | 4.8 m | Jarak orbit default |
| `min_distance` / `max_distance` | 2.2 / 9.0 m | Batas zoom in/out |
| `follow_height` | 0.95 m | Titik orbit di atas board |
| `look_height` | 0.85 m | Titik yang dijaga di tengah layar |
| `horizontal_damping` / `vertical_damping` | 0.10 / 0.17 s | Damping follow Phantom |
| `heading_smooth` | 4.0 | Kecepatan heading mengikuti arah gerak |
| `follow_lookahead_time` | 0.12 s | Look-ahead posisi dari kecepatan |
| `look_at_lookahead_time` | 0.10 s | Look-ahead titik pandang |
| `speed_distance_gain` | 1.1 m | Tambahan jarak pada kecepatan puncak |
| `speed_distance_max` | 8.5 m/s | Kecepatan normalisasi jarak |
| `default_pitch_degrees` | 24° | Sudut elevasi awal |
| `min_pitch_degrees` / `max_pitch_degrees` | -6° / 68° | Batas putaran vertikal |
| `hard_landing_speed` | 4.5 m/s | Ambang landing keras untuk shake |
| `shake_strength` / `shake_decay` | 0.8 / 1.8 | Kekuatan dan redaman shake |
| `auto_recenter` | true | Aktifkan kembali otomatis saat berjalan |
| `auto_recenter_delay` | 1.2 s | Jeda sebelum kamera kembali |
| `auto_recenter_min_speed` | 0.7 m/s | Kecepatan minimum untuk recenter |
| `mouse_orbit_sensitivity` | 0.007 | Sensitivitas drag mouse |
| `touch_orbit_sensitivity` | 0.01 | Sensitivitas geser satu jari |

API kamera yang berguna: `zoom_by()`, `set_zoom_distance()`, `orbit_by()`,
`reset_view()`, `snap_to_target()`, `get_zoom_distance()`, `get_orbit_yaw()`,
`get_pitch()`, `get_effective_distance()`, `get_shake_trauma()`, dan
`get_phantom_camera()`.

Sinyal `landing_impact(impact_speed, strength)` dipancarkan setiap kali board
mendarat cukup keras, sehingga efek lain (audio, partikel) bisa ditambahkan
tanpa mengubah rig.

### Phantom Camera

Rig memakai [Phantom Camera](https://github.com/ramokz/phantom-camera) **v0.12**
(tag `v0.12`, commit `0094dde`, lisensi MIT) yang disalin ke
`addons/phantom_camera/`. Folder contoh addon dihapus agar build Android tetap
ringan. Addon terdaftar sebagai autoload `PhantomCameraManager` dan editor plugin
di `project.godot`. Phantom menangani follow third-person, collision ShapeCast3D,
look-at, dan noise; `SkateCameraRig` mengatur parameter dan perilaku skateboard.

## Struktur Project

```text
res://
├── project.godot                  # input actions, physics, Phantom autoload/plugin
├── export_presets.cfg             # preset export Android debug
├── .github/workflows/ci.yml       # test + build APK di GitHub Actions
├── addons/phantom_camera/         # Phantom Camera v0.12 (MIT, tanpa contoh)
├── tests/smoke_test.gd            # smoke test headless (exit code 1 jika gagal)
├── scenes/
│   ├── main.tscn                  # Skatepark + board + skater + CameraRig + HUD
│   ├── maps/skatepark.tscn        # plaza, zona GLB, environment, sun, spawn
│   ├── camera/skate_camera_rig.tscn # Camera3D + PhantomCameraHost + PhantomCamera3D
│   ├── characters/skater.tscn     # mannequin modular Phase 1
│   ├── skateboard/skateboard.tscn # RigidBody3D, deck, truck, 4 roda + 4 ray
│   └── environment/test_arena.tscn# arena lama 60×60 (legacy, tidak dipakai main)
├── scripts/
│   ├── main.gd                    # wiring kamera, HUD, tombol, reset, pause
│   ├── map/skatepark_map.gd       # builder plaza, collider, rail, dan fitur
│   ├── camera/skate_camera_rig.gd # logika kamera skateboard di atas Phantom
│   ├── character/skater_rig.gd    # joint rig + pose riding
│   └── skateboard/skateboard.gd   # fisika, steering, roda, ground rays, trick
├── materials/                     # 7 material polos
└── assets/
    └── maps/
        ├── bowlpark.glb           # zona bowl (MIT, 3deric)
        ├── warehouse.glb          # zona street (MIT, 3deric)
        └── LICENSE-3deric-godot-skateboarding-game.txt
```

### Node penting

```text
Main
├── Skatepark (Node3D, SkateparkMap)
│   ├── WorldEnvironment + Sun
│   ├── BowlparkZone (bowlpark.glb, collider runtime)
│   ├── StreetZone (warehouse.glb, collider runtime)
│   ├── SpawnPoint (Marker3D, grup board_spawn)
│   ├── Plaza (slab + dinding pembatas)
│   └── Features (pad + bank)
├── Skateboard (RigidBody3D)
│   ├── CollisionShape3D
│   ├── GroundRays (FrontLeft, FrontRight, BackLeft, BackRight)
│   ├── SkaterMount (Marker3D)
│   │   └── Skater
│   ├── Deck / Trucks / Wheels
├── CameraRig (Node3D, SkateCameraRig)
│   ├── Camera3D
│   │   └── PhantomCameraHost
│   └── PhantomCamera3D (dipindah ke ShapeCast3D saat runtime)
└── HUD (Title, Hint, DebugLabel, PauseLabel, Controls)
```

`Main` memakai `process_mode = ALWAYS` agar tombol pause dan input keyboard tetap
bekerja saat tree di-pause. Skatepark, kamera, dan skateboard diatur `PAUSABLE`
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

var park: SkateparkMap = $Skatepark
park.get_spawn_transform()   # Transform3D spawn untuk board
park.has_zone("BowlparkZone")
park.has_zone("StreetZone")
park.collider_count          # jumlah StaticBody3D trimesh yang dibuat
park.rail_count              # jumlah rail dekoratif yang dibuat
```

## Pengujian

Smoke test headless dijalankan otomatis di CI dan bisa dijalankan lokal:

```bash
godot --headless --path . --import
godot --headless --path . --script res://tests/smoke_test.gd
```

Test akan keluar dengan kode `1` jika ada yang gagal. Cakupannya:

- Main scene, board, CameraRig, Phantom Camera, dan rider berhasil dimuat.
- Peta Sunset Plaza memuat zona Bowlpark/Street, spawn di grup `board_spawn`,
  plaza, features, collider trimesh, dan rail dekoratif.
- Board mulai dan kembali ke spawn point peta setelah reset.
- Phantom memakai third-person follow, target board, collision, dan look-ahead.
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
- Skenario idle, pelan, cepat, belok kiri/kanan, lompat, mendarat, dan berhenti
  mendadak diperiksa langsung terhadap posisi/heading kamera.
- Jarak kamera membesar saat cepat dan mengecil setelah berhenti.
- Kamera mengikuti lompatan dan tetap menjaga board di frustum.
- Hard landing memancarkan `landing_impact`, memulai shake, lalu mereda.
- Kamera collision menarik diri di dekat dinding dan pulih setelah dinding hilang.
- Board yang jatuh tidak terkunci roll dan tidak berubah heading sendiri.
- Ollie mengangkat board dari tanah dan menambah ketinggian.
- Trick saat airborne memulai spin di sumbu panjang deck dan memutar deck.

Validasi lokal dengan **Godot 4.7.2** (Linux/Termux): import bersih, `gdlint`
bersih, `gdformat --check` bersih, dan **96/96** smoke check lulus. Hasil numerik
utama:

```text
map colliders:       40
decorative rails:    24
speed after push:    5.17 m/s
speed after coast:   4.69 m/s   (0,6 detik tanpa input)
heading delta:       52.9°      (0,8 detik belok)
cruise speed:        6.11 m/s
effective distance:  4.80 -> 5.53 m  (diam -> cepat)
camera distance:     5.26 -> 6.01 m  (diam -> cepat)
jump camera Y:       3.00 -> 5.01 m
collision distance:  5.26 -> 2.92 m  (dekat dinding)
hard landing impact: 8.47 m/s
shake trauma:        0.58
ollie height:        0.09 -> 0.53 m
flip angular speed:  7.89 rad/s
grounded wheels:     4/4
ground normal Y:     1.000
fall heading turn:   0.00°      (0,5 detik di udara)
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
git tag v0.5.0
git push origin v0.5.0
```

Workflow juga bisa dijalankan manual dari tab **Actions → Release → Run
workflow**, dengan mengisi tag misalnya `v0.5.0`. Langkahnya:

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

## Batasan Phase 4

- Belum ada grind, skor, combo, atau variasi flip selain satu kickflip per lompatan.
- Rail hanya dekoratif dan belum punya collision sampai sistem grind dibuat.
- Roda memakai rotasi visual, bukan simulasi suspensi/roda fisik terpisah.
- Reset masih manual; belum ada deteksi otomatis jika board keluar arena.
- Belum ada audio, menu, atau penyimpanan progres.
