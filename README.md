# Skateboard Simulator — Sunset Plaza (0.7.3)

Versi saat ini: **0.7.3**

Prototype game skateboard 3D untuk Android menggunakan **Godot 4** dan **GDScript**.
Peta **Sunset Plaza** dipertahankan, tetapi karakter manusia sudah **dihapus
total**; yang bermain dan tampil hanya papan skateboard. Fisika papan memakai
player subsystem dari
[`3deric/godot-skateboarding-game`](https://github.com/3deric/godot-skateboarding-game)
(MIT, `Copyright (c) 2024 Eric Schubert`): `CharacterBody3D` dengan state machine,
tricks, grind, animasi skeleton, dan ragdoll.

Kamera third-person berbasis **Phantom Camera v0.12**, HUD, tombol sentuh, reset,
pause, dan pipeline build APK Android tetap dikelola oleh project ini.

## Perubahan 0.6.x

- Fisika papan `RigidBody3D` lama diganti dengan controller skater dari
  `3deric/godot-skateboarding-game`.
- State machine lengkap: `Player_Reset`, `Player_Setup`, `Player_Ground`,
  `Player_Air`, `Player_Fall`, `Player_Grind`, `Player_Lip`, `Player_Pipe`,
  `Player_Pipesnap`, dan `Player_Manual`.
- Ollie, kickflip/heelflip, grab, grind, lip stall, combo, dan skor memakai
  implementasi asli repo tersebut.
- Animasi skeleton, ragdoll saat jatuh, serta kustomisasi papan ikut diporting
  ke `Assets/Characters/` dan `Scripts/Player/`.
- Rail `_Rail_*` dari peta sekarang punya collision layer 8 dan grup `rampRail`,
  sehingga bisa dipakai untuk grind.
- Collider peta dikelompokkan menjadi `floor`, `wall`, dan `pipe` agar controller
  bisa membedakan permukaan.
- Kamera, tombol mobile, debug HUD, reset, dan pause diadaptasi ke API skater baru.
- Smoke test ditulis ulang untuk fisika baru: **107 check**.
- Layar loading dengan progress bar panjang dan persentase, plus splash screen
  yang tampil saat engine masih boot (0.6.1).
- Karakter manusia dihapus total (0.6.3): mesh tubuh, pakaian, sepatu, rambut,
  helm, dan kacamata tidak lagi ada di scene maupun di GLB. Tekstur, material,
  dan file mesh manusia juga dihapus dari project. Yang tersisa hanya
  `char_board`, skeleton, animasi, physical bone, fisika, dan ragdoll.

## Perubahan 0.7.2

- Menambahkan mekanik "Push": mengextremkan board dengan menekan tombol Push
  saat grounded untuk mendapatkan momentum awal.
- Fisika tetap ditunjang 4 modifier dari 0.7.1: drag percepatan, schale penguraman,
  rolling friction proporsional, dan carving.
- Semua 107 check smoke test tetap lulus.

## Perubahan 0.7.1

- Visual papan sekarang mengikuti `get_global_transform_interpolated()` milik
  body, jadi papan dan kamera memakai jam interpolasi yang sama. Interpolasi
  fisika pada `Character_Visual` dan `Skeleton3D` dimatikan agar tidak ada lag
  ganda.
- Probe ground memfilter collision dinding dan memilih normal terbaik, ditambah
  coyote window `0.1` detik supaya state Ground/Air tidak berkedip di sambungan
  atau tepi ramp.
- Kendali gerak dirapikan: `Up` untuk dorong, `Down` untuk pengereman progresif,
  rolling friction saat meluncur, dan kecepatan maju di-clamp ke `max_vel`.
- Collider utama diganti box sesuai footprint papan (`0.2 × 0.12 × 0.78 m`),
  Area3D rail dan ShapeCast depan diperkecil agar tidak menyentuh objek jauh.
- Kontak visual papan dikompensasi saat grounded, dan blend animasi
  `GroundBreak` dibatasi agar tail tidak menembus tanah saat mengerem.
- Smoke test bertambah menjadi **107 check**, termasuk sinkronisasi visual,
  bentuk collider, dan pengereman.

## Status

- [x] Player lengkap dari `3deric/godot-skateboarding-game` (MIT).
- [x] `CharacterBody3D` dengan surface check, alignment, dan wall bounce.
- [x] Push, brake, steering, dan momentum lewat state `Player_Ground`.
- [x] Ollie saat tombol Jump dilepas; tahan Jump untuk menambah dorongan.
- [x] Flip dan grab di udara, termasuk pemilihan trick dari input buffer.
- [x] Grind dan lip stall pada rail `rampRail` serta pipa.
- [x] Fall/ragdoll, reset otomatis ke ground terakhir, dan recovery.
- [x] Skeleton dan visual balance tetap aktif untuk menggerakkan papan; tidak
  ada mesh manusia di scene.
- [x] Kustomisasi papan (warna wheels/accent/metal dan decal) tersedia lewat
  autoload `CustomizationManager` dan `BoardCustomization`.
- [x] Peta modular **Sunset Plaza** 130×100 m dengan bowl, street section, pad,
  bank, dan dinding pembatas.
- [x] Zona Bowlpark dan Warehouse dari repo yang sama, dengan collider trimesh
  yang dibuat saat runtime dari mesh `_Col_*`.
- [x] Rail dari mesh `_Rail_*` memakai `Path3D` + `CSGPolygon3D` dan bisa digrind.
- [x] Spawn point peta lewat grup `board_spawn`, dipakai saat start dan reset.
- [x] Kamera Phantom third-person: follow, look-at, collision, look-ahead, dan shake.
- [x] Jarak kamera membesar saat cepat dan mengecil saat berhenti.
- [x] Kamera semi-dinamis: kembali ke belakang skater saat berjalan, tetap bisa
  diputar saat diam.
- [x] Zoom kamera (scroll/pinch), orbit (drag), dan double-tap reset tampilan.
- [x] Tombol/keyboard reset dan pause, plus overlay pause.
- [x] HUD trick/combo/skor dari repo asli (`IngameHud`).
- [x] Smoke test headless yang otomatis gagal jika ada regresi.
- [x] Workflow GitHub Actions untuk test dan export APK debug Android.
- [x] Workflow rilis bertanda tangan untuk tag `v*`.

## Kontrol

| Aksi | Keyboard | Layar sentuh |
| --- | --- | --- |
| Push / maju | `W` atau `↑` | tombol **PUSH** |
| Brake / mundur | `S` atau `↓` | tombol **BRAKE** |
| Belok kiri | `A` atau `←` | tombol **LEFT** |
| Belok kanan | `D` atau `→` | tombol **RIGHT** |
| Push + ollie | tahan lalu lepas `Space` | tombol **JUMP** |
| Flip (kickflip/heelflip) | `F` | tombol **FLIP** |
| Grab (melon/indy) | `G` | tombol **GRAB** |
| Grind / lip stall | `X` | tombol **GRIND** |
| Putar kamera | klik + drag | geser satu jari |
| Zoom kamera | scroll mouse | pinch dua jari |
| Reset tampilan kamera | double-click | double-tap |
| Reset skater | `R` | tombol **RESET** |
| Pause / resume | `Esc` atau `P` | tombol **PAUSE** |

Tahan **Jump** di tanah untuk menambah dorongan, lalu lepas untuk ollie. Di udara,
**Flip** dan **Grab** memilih trick berdasarkan input buffer; arahkan dengan
**Left**/**Right** untuk memutar badan.

## Layar Loading

Game tidak langsung membuka scene utama. `scenes/loading.tscn` menjadi scene
pertama, lalu memuat `scenes/main.tscn` di worker thread sambil menampilkan:

- progress bar panjang (84% lebar layar) dengan animasi isi,
- persentase besar di bawah bar,
- status teks: menyiapkan, memuat papan dan taman, menyelesaikan tekstur,
  lalu siap masuk.

Saat engine masih boot, splash screen `assets/loading_splash.png` tampil lebih
dulu. Setelah loading mencapai 100%, game baru berpindah ke Sunset Plaza.
Pemuatan pertama setelah instalasi biasanya lebih lama karena APK harus
diekstrak; peluncuran berikutnya lebih cepat.

## Permainan Papan Tanpa Karakter

Sejak 0.6.3, karakter manusia tidak ada lagi di project. Ini bukan sekadar
menyembunyikan mesh:

- GLB `SK_char.glb` dipangkas menjadi hanya `char_board`, skeleton, dan
  animasi. Node `char_body`, `char_top`, `char_bottom`, `char_shoes`,
  `char_hair`, `char_helmet`, dan `char_headwear` sudah tidak ada.
- `CharacterCustomization` diganti dengan `BoardCustomization`; tidak ada lagi
  kode body, pakaian, rambut, helm, atau kacamata.
- Tekstur `Textures/Body`, `Textures/Clothes`, `Textures/Hair`, material manusia,
  dan file mesh pakaian/rambut/tubuh dihapus. `Assets/Characters/` turun dari
  sekitar 103 MB menjadi sekitar 13 MB.
- Autoload `CustomizationManager` sekarang hanya menyimpan `BoardData`:
  warna wheels, accent, metal, dan decal papan.

Yang tetap dipertahankan:

- `CharacterBody3D`, collision, dan seluruh fisika papan.
- State machine, ollie, flip, grab, grind, lip, dan ragdoll.
- Skeleton, physical bone, dan animasi yang menggerakkan papan.
- HUD trick/combo/balance dan kontrol yang sama.

Kamera juga disesuaikan agar papan berada di tengah layar: jarak default
4,2 m, tinggi orbit 0,45 m, titik pandang 0,30 m, dan pitch awal 22°.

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
- **SpawnPoint** di `(2.5, 0.02, -38)` menghadap +Z. Skater membaca marker ini
  lewat grup `board_spawn` saat start dan reset.

Collider dibuat saat runtime: setiap mesh `_Col_Floor`, `_Col_Wall`, dan
`_Col_Pipe` diubah menjadi `StaticBody3D` + `CollisionShape3D` trimesh, lalu mesh
collider aslinya disembunyikan. Body tersebut masuk grup `floor`, `wall`, atau
`pipe` sesuai nama mesh. Mesh `_Rail_*` diubah menjadi rail tipis dengan
`Path3D`, collision layer 8, dan grup `rampRail` supaya bisa digrind.

Aset peta berasal dari
[`3deric/godot-skateboarding-game`](https://github.com/3deric/godot-skateboarding-game)
dengan lisensi MIT (`Copyright (c) 2024 Eric Schubert`). Teks lisensi lengkap ada
di `assets/maps/LICENSE-3deric-godot-skateboarding-game.txt`.

## Fisika Skater

Skater adalah `CharacterBody3D` yang dijalankan oleh state machine. Transform
terakhir yang valid disimpan sebagai titik reset, sehingga ragdoll atau jatuh
bisa dikembalikan ke ground terakhir.

- **Ground** memakai `move_and_slide()` dengan dorongan `acc`, batas
  `max_vel`, dan rotasi `rot`/`rot_kickturn`. Kecepatan ortogonal terhadap
  permukaan dibuang agar papan mengikuti kontur ramp.
- **Surface check** memakai `ShapeCast3D` dan grup `floor`/`wall`/`pipe`.
  Pipa memindahkan skater ke state `Player_Pipe`, sedangkan kehilangan kontak
  memindahkan ke `Player_Air`.
- **Jump/Ollie** memberi `jump_vel` ke atas saat input Jump dilepas. Menahan
  Jump di tanah menambah dorongan maju.
- **Air** menerapkan gravitasi `GlobalSettings.GRAVITY`, rotasi `rot_jump`, dan
  alignment bertahap ke `Vector3.UP`. Mendarat kembali ke `Player_Ground`.
- **Fall/ragdoll** aktif saat skater keluar batas, kehilangan keseimbangan saat
  grind, atau mendarat dengan orientasi buruk. `Player_Fall` mengaktifkan
  simulasi physical bone, lalu `Player_Reset` mematikan simulasi dan memulihkan
  transform terakhir.
- **Grind** memakai `railing`/`rampRail` dengan `Path3D`: kecepatan diproyeksikan
  ke tangent kurva, keseimbangan dikelola `balance_angle`, dan input Jump
  melepaskan skater dari rail.
- **Lip stall** dipilih otomatis saat dekat ujung pipa/rail yang cocok.
- **Tricks** (ollie, kickflip, heelflip, melon, indy, fifty-fifty, boardslide,
  frontside, backside, axlestall, blunt, nosestall) memiliki skor dan combo
  cooldown. Hasilnya muncul di `TrickOverlay`.
- **Animasi** mengikuti state dan kecepatan lewat `AnimationTree`; balance meter
  muncul saat grind.
- **Physics interpolation** tetap aktif dengan timestep 60 Hz.

Parameter gerak ada di `Scripts/Settings/player_settings_default.tres` dan
`Scripts/Player/player_settings.gd`:

| Parameter | Default | Fungsi |
| --- | --- | --- |
| `acc` | 0.1 | Dorongan per frame saat push |
| `jump_vel` | 5.0 m/s | Kecepatan vertikal ollie |
| `rot` | 4.0 | Kecepatan belok normal |
| `rot_setup` | 3.0 | Kecepatan belok saat setup |
| `rot_kickturn` | 6.0 | Kecepatan belok saat brake/kickturn |
| `rot_jump` | 7.0 | Rotasi badan di udara |
| `max_vel` | 12.0 m/s | Batas kecepatan |
| `balance_threshold` | 4.0 | Batas keseimbangan grind |

Konstanta global (gravitasi, alignment, kekuatan grind, dan lain-lain) ada di
`Scripts/global_settings.gd`.

## Kamera

Kamera memakai **Phantom Camera v0.12** untuk follow third-person, collision
`ShapeCast3D`, look-at, dan noise/shake. `SkateCameraRig` menambahkan logika
skateboard di atasnya dan membaca transform interpolasi skater, bukan transform
fisika mentah.

- **Heading kamera** mengikuti arah perjalanan saat grounded, lalu dibekukan
  saat airborne agar rotasi badan tidak memutar layar.
- **Jarak dinamis**: kamera menarik diri saat kecepatan naik dan kembali dekat
  saat skater melambat atau berhenti mendadak.
- **Landing**: hard landing memicu shake ringan dan recovery jarak yang mereda
  otomatis.
- **Kamera semi-dinamis**: setelah pemain memutar kamera, tampilan bertahan
  selama skater diam. Saat berjalan di atas kecepatan minimum, kamera menunggu
  jeda singkat lalu perlahan kembali ke belakang skater dan pitch awal. Zoom yang
  dipilih pemain tetap dipertahankan.
- **Reset** mengembalikan skater ke titik spawn, menghapus kecepatan, dan
  menyinkronkan ulang kamera.

Parameter kamera ada di `CameraRig` (script `SkateCameraRig`):

| Parameter | Default | Fungsi |
| --- | --- | --- |
| `follow_distance` | 4.2 m | Jarak orbit default |
| `min_distance` / `max_distance` | 1.8 / 8.0 m | Batas zoom in/out |
| `follow_height` | 0.45 m | Titik orbit di atas papan |
| `look_height` | 0.30 m | Titik yang dijaga di tengah layar |
| `horizontal_damping` / `vertical_damping` | 0.10 / 0.17 s | Damping follow Phantom |
| `heading_smooth` | 4.0 | Kecepatan heading mengikuti arah gerak |
| `follow_lookahead_time` | 0.12 s | Look-ahead posisi dari kecepatan |
| `look_at_lookahead_time` | 0.10 s | Look-ahead titik pandang |
| `speed_distance_gain` | 1.1 m | Tambahan jarak pada kecepatan puncak |
| `speed_distance_max` | 8.5 m/s | Kecepatan normalisasi jarak |
| `default_pitch_degrees` | 22° | Sudut elevasi awal |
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

Sinyal `landing_impact(impact_speed, strength)` dipancarkan setiap kali skater
mendarat cukup keras, sehingga efek lain (audio, partikel) bisa ditambahkan
tanpa mengubah rig.

### Phantom Camera

Rig memakai [Phantom Camera](https://github.com/ramokz/phantom-camera) **v0.12**
(tag `v0.12`, commit `0094dde`, lisensi MIT) yang disalin ke
`addons/phantom_camera/`. Folder contoh addon dihapus agar build Android tetap
ringan. Addon terdaftar sebagai autoload `PhantomCameraManager` dan editor plugin
di `project.godot`.

## Struktur Project

```text
res://
├── project.godot                  # autoload, input actions, physics, Phantom plugin
├── export_presets.cfg             # preset export Android
├── .github/workflows/ci.yml       # test + build APK debug
├── .github/workflows/release.yml  # APK rilis bertanda tangan
├── addons/phantom_camera/         # Phantom Camera v0.12 (MIT, tanpa contoh)
├── tests/
│   ├── smoke_test.gd              # smoke test headless (exit code 1 jika gagal)
│   └── loading_flow.gd            # memastikan loading scene pindah ke main
├── scenes/
│   ├── loading.tscn               # progress bar + persentase saat boot
│   ├── main.tscn                  # Skatepark + Player + CameraRig + HUD
│   ├── maps/skatepark.tscn        # plaza, zona GLB, environment, sun, spawn
│   ├── camera/skate_camera_rig.tscn # Camera3D + PhantomCameraHost + PhantomCamera3D
│   ├── characters/player_character.tscn # papan + skeleton + state machine
│   └── ui/ingame_hud.tscn         # trick/combo/balance overlay
├── scripts/
│   ├── loading.gd                 # threaded load main scene + progress
│   ├── main.gd                    # wiring player, kamera, HUD, tombol, reset, pause
│   ├── map/skatepark_map.gd       # builder plaza, collider, rail, dan fitur
│   └── camera/skate_camera_rig.gd # logika kamera skateboard di atas Phantom
├── Scripts/
│   ├── Player/                    # controller, state, input, animasi, ragdoll
│   ├── Tricks/                    # definisi trick (ollie, flip, grab, grind, lip)
│   ├── UI/                        # ingame HUD, trick overlay, balance overlay
│   ├── Settings/                  # player settings default
│   ├── customization_manager.gd   # autoload kustomisasi papan (BoardData)
│   ├── character_states.gd        # autoload enum state
│   ├── character_fall.gd          # logika fall/ragdoll
│   ├── global_settings.gd         # konstanta fisika global
│   ├── skate_trick.gd             # base class trick + skor
│   └── skategame_helpers.gd       # helper physics/curve
├── Assets/
│   ├── Characters/                # papan, tekstur papan, animasi skeleton
│   └── UI/                        # ikon input, balance view, layar fail
├── materials/                     # material plaza dan rail
└── assets/
    ├── loading_splash.png         # splash boot (wajib PNG)
    ├── loading_splash.svg         # sumber editable splash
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
├── Player (player_character.tscn)
│   ├── Character (CharacterBody3D)
│   │   ├── CollisionShape3D
│   │   ├── Area3D (deteksi grind, layer/mask 8)
│   │   ├── Area3DRBD (deteksi ragdoll)
│   │   └── ShapeCast3D / ShapeCast3DGround
│   ├── Character_Visual (skeleton, mesh, AnimationTree)
│   └── Systems (state machine, animation, tricks, input, customization, fall)
├── CameraRig (Node3D, SkateCameraRig)
│   ├── Camera3D
│   │   └── PhantomCameraHost
│   └── PhantomCamera3D (dipindah ke ShapeCast3D saat runtime)
├── HUD (Title, Hint, DebugLabel, PauseLabel, Controls)
└── IngameHUDLayer / IngameHUD (trick, combo, balance, fail view)
```

`Main` memakai `process_mode = ALWAYS` agar tombol pause dan input keyboard tetap
bekerja saat tree di-pause. Skatepark, player, kamera, dan HUD diatur `PAUSABLE`
sehingga simulasi benar-benar berhenti saat pause.

### API berguna

```gdscript
var character: CharacterController = $Player/Character
character.is_grounded()            # wrapper is_on_floor()
character.velocity                 # kecepatan CharacterBody3D
character.balance_angle            # sudut keseimbangan saat grind
character.Char_Statemachine.current_state.name
character.Char_Tricks.current_trick

var park: SkateparkMap = $Skatepark
park.get_spawn_transform()         # Transform3D spawn untuk skater
park.has_zone("BowlparkZone")
park.has_zone("StreetZone")
park.collider_count                # jumlah StaticBody3D trimesh yang dibuat
park.rail_count                    # jumlah rail yang dibuat

var camera: SkateCameraRig = $CameraRig
camera.get_camera()                # Camera3D aktif
camera.get_phantom_camera()        # PhantomCamera3D
camera.snap_to_target()
```

## Pengujian

Smoke test headless dijalankan otomatis di CI dan bisa dijalankan lokal:

```bash
godot --headless --path . --import
godot --headless --path . --script res://tests/smoke_test.gd
godot --headless --path . --script res://tests/loading_flow.gd
```

Test akan keluar dengan kode `1` jika ada yang gagal. Cakupannya:

- Loading scene memuat progress bar + label persentase dan menjadi scene boot.
- Loading scene benar-benar berpindah ke `Main` setelah selesai.
- Main scene, player, `CharacterBody3D`, CameraRig, dan peta berhasil dimuat.
- Mesh papan tetap terlihat; node manusia sudah tidak ada di scene.
- Tekstur tubuh/pakaian manusia dan data kustomisasi karakter sudah dihapus.
- Autoload kustomisasi hanya menyediakan `BoardData`.
- Semua input action baru (`Up`, `Down`, `Left`, `Right`, `Jump`, `Flip`,
  `Grind`, `Grab`, reset, pause) terdaftar.
- Peta Sunset Plaza memuat zona Bowlpark/Street, spawn di grup `board_spawn`,
  plaza, features, collider trimesh, dan rail.
- Collider peta masuk grup `floor`/`wall`/`pipe`; rail punya path dan layer 8.
- Skater mulai di spawn, masuk `Player_Reset`, dan terlihat kamera.
- Push menambah kecepatan, arah maju benar, dan skater tetap grounded.
- Coasting mempertahankan momentum dan steering mengubah heading.
- Ollie masuk `Player_Air`, menambah ketinggian, lalu mendarat kembali ke
  `Player_Ground`.
- Input Flip memulai air trick.
- Reset mengembalikan posisi, kecepatan, state, dan kamera.
- Pause menghentikan skater/kamera serta mengubah overlay/tombol.
- Zoom, orbit, recenter otomatis, dan reset tampilan kamera bekerja.
- Jarak kamera membesar saat cepat dan mengecil setelah berhenti.
- Kamera mengikuti lompatan dan tetap menjaga skater di frustum.
- Hard landing memancarkan `landing_impact`, menambah recovery kamera, lalu
  mereda.

Validasi lokal dengan **Godot 4.7.2** (Linux/Termux): import bersih,
**96/96** smoke check lulus, dan loading flow test lulus. Hasil numerik utama:

```text
map colliders:       40
grind rails:         24
floor/wall/pipe:     29 / 16 / 9
speed after push:    1.52 m/s
speed after coast:   1.52 m/s
heading delta:       176.7°     (0,8 detik belok)
cruise speed:        2.38 m/s
effective distance:  4.20 -> 4.35 m  (diam -> cepat)
camera distance:     4.39 -> 4.52 m  (diam -> cepat)
jump camera Y:       2.02 -> 4.49 m
ollie height:        0.00 -> 0.60 m
```

## Build Android lewat GitHub Actions

Build dilakukan di GitHub, bukan di HP, agar perangkat tidak panas. Workflow
`.github/workflows/ci.yml` melakukan:

1. Import project dengan Godot 4.7.2.
2. Menjalankan smoke test dan loading flow test headless.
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
git tag v0.7.0
git push origin v0.7.0
```

Workflow juga bisa dijalankan manual dari tab **Actions → Release → Run
workflow**, dengan mengisi tag misalnya `v0.7.0`. Langkahnya:

1. Decode keystore dari secret.
2. Isi konfigurasi signing dan versi ke `export_presets.cfg` hanya di runner.
3. Import, jalankan smoke test + loading flow test, lalu export APK release.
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

## Kredit dan Lisensi

Player subsystem, mesh/tekstur papan, animasi, trick, dan zona peta berasal
dari [`3deric/godot-skateboarding-game`](https://github.com/3deric/godot-skateboarding-game)
dengan lisensi MIT:

```text
MIT License

Copyright (c) 2024 Eric Schubert
```

Teks lisensi lengkap ada di
`assets/maps/LICENSE-3deric-godot-skateboarding-game.txt` dan berlaku untuk
`Scripts/Player/`, `Scripts/Tricks/`, `Scripts/UI/`, `Assets/Characters/`,
`Assets/UI/`, `scenes/characters/player_character.tscn`, serta zona peta yang
dipotong dari repo tersebut.

Phantom Camera memakai lisensi MIT dari
[`ramokz/phantom-camera`](https://github.com/ramokz/phantom-camera).

## Batasan 0.7.0

- Tidak ada karakter manusia dan tidak akan ada kustomisasi karakter; game
  memang dirancang sebagai permainan papan.
- Belum ada menu utama atau pemilihan level.
- Kustomisasi papan tersedia lewat API/autoload, belum lewat UI.
- Skor dan combo tampil di HUD, tetapi belum disimpan atau dijadikan tantangan.
- Reset masih manual; `Player_Fall` menangani keluar arena dan jatuh, tetapi
  belum ada tombol "respawn" terpisah.
- Belum ada audio atau penyimpanan progres.
