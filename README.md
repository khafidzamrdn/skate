# Skateboard Simulator — Phase 2

Prototype game skateboard 3D untuk Android menggunakan **Godot 4** dan **GDScript**.
Phase 1 membangun karakter, skateboard, dan arena. Phase 2 menambahkan fisika
gerak, steering, momentum, pengereman, roda berputar, kamera follow, dan kontrol
layar sentuh.

Belum ada trik (ollie, kickflip, grind) atau sistem skor.

## Status Phase 2

- [x] Skateboard `RigidBody3D` dengan dorongan, pengereman, dan batas kecepatan.
- [x] Momentum dan gesekan: board melambat bertahap saat input dilepas.
- [x] Steering berbasis kecepatan dengan yaw rate yang dibatasi.
- [x] Gerak maju dan mundur (tahan Brake saat berhenti untuk mundur).
- [x] Empat roda berputar sesuai jarak tempuh, tetap menempel di truck.
- [x] Karakter terkunci di atas deck dan ikut orientasi board.
- [x] Pose riding dinamis: badan miring saat belok dan menyesuaikan akselerasi.
- [x] Kamera third-person follow yang halus tanpa getaran.
- [x] Input abstraction untuk keyboard dan tombol sentuh.
- [x] HUD debug: kecepatan, arah, grounded, dan rotasi board.
- [x] Arena diperluas 60×60 m dengan ramp landai dan curb pembatas.

## Kontrol

| Aksi | Keyboard | Layar sentuh |
| --- | --- | --- |
| Push / maju | `W` atau `↑` | tombol **PUSH** |
| Brake / mundur | `S` atau `↓` | tombol **BRAKE** |
| Belok kiri | `A` atau `←` | tombol **LEFT** |
| Belok kanan | `D` atau `→` | tombol **RIGHT** |

Tahan **BRAKE** saat board hampir diam untuk bergerak mundur (maks. 2,5 m/s).

## Menjalankan Prototype

1. Pasang **Godot 4.3 atau lebih baru**.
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
  agar tidak berputar liar.
- **Stabilizer** menjaga board tetap tegak tanpa menghilangkan kemiringan ramp.
- **Roda** hanya visual: rotasi dihitung dari kecepatan maju / radius roda.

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

## Struktur Project

```text
res://
├── project.godot                  # input actions, physics, mobile renderer
├── scenes/
│   ├── main.tscn                  # arena + board + skater + HUD/touch controls
│   ├── characters/skater.tscn     # mannequin modular Phase 1
│   ├── skateboard/skateboard.tscn # RigidBody3D, deck, truck, 4 roda
│   └── environment/test_arena.tscn# lantai 60×60, ramp, cahaya, kamera
├── scripts/
│   ├── main.gd                    # wiring kamera, HUD, tombol sentuh, pose
│   ├── character/skater_rig.gd    # joint rig + pose riding
│   ├── skateboard/skateboard.gd   # fisika, steering, roda, debug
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
│   ├── GroundRay (RayCast3D)
│   ├── SkaterMount (Marker3D)
│   │   └── Skater
│   ├── Deck / Trucks / Wheels
└── HUD (Title, Hint, DebugLabel, Controls)
```

Karakter adalah child dari `Skateboard/SkaterMount`, sehingga selalu mengikuti
posisi dan rotasi board tanpa physics constraint tambahan. Pivot joint dari
Phase 1 tetap dipakai untuk pose, sehingga animasi penuh bisa ditambahkan nanti.

### API berguna

```gdscript
var board: Skateboard = $Skateboard
board.get_debug_data()      # speed, direction, grounded, rotation_y, velocity
board.get_wheels()          # Array[Node3D]
board.set_wheel_spin(0.0)
```

## Pengujian

Divalidasi headless dengan **Godot 4.7.2** (Linux/Termux):

- Import project dan main scene berjalan tanpa error.
- `gdlint` bersih.
- Smoke test fisika: dorongan, momentum, steering, brake, roda, rider, kamera.
- Reverse test: mundur mencapai 2,2 m/s dan melambat setelah input dilepas.
- Ramp test: board naik ke ±0,46 m, pitch ±7,8°, kembali ke lantai, tidak terbalik.

Hasil numerik utama:

```text
speed after push:   5.17 m/s
speed after coast:  4.38 m/s   (1 detik tanpa input)
heading delta:      60.0°      (1 detik belok)
max rider offset:   0.000 m
camera distance:    4.88–6.06 m
```

## Export ke Android

1. Pasang export templates Godot dan konfigurasi Android SDK/JDK.
2. **Project → Export → Add… → Android**.
3. Isi package name, lalu export APK/AAB.

Project sudah memakai renderer `mobile`, orientasi landscape, collision shape
sederhana, dan update HUD debug 10×/detik agar ringan di perangkat menengah.

## Batasan Phase 2

- Belum ada ollie, kickflip, grind, atau skor.
- Roda memakai rotasi visual, bukan simulasi suspensi/roda fisik terpisah.
- Belum ada reset otomatis jika board keluar arena.
