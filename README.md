# Skateboard Simulator — Phase 1

Prototype game skateboard 3D untuk Android menggunakan **Godot 4** dan **GDScript**.
Fase ini fokus pada karakter, skateboard, struktur scene modular, dan arena uji.
Belum ada gameplay (ollie, kickflip, grind, kontrol, atau fisika skateboard).

## Status Phase 1

- [x] Karakter humanoid stylized mannequin tanpa wajah, rambut, atau pakaian.
- [x] Material polos netral dengan segmentasi joint yang jelas.
- [x] Rig modular: kepala, torso, lengan, tangan, kaki, dan kaki bawah terpisah.
- [x] Skateboard: deck melengkung, 2 truck, axle, dan 4 roda sebagai node terpisah.
- [x] Arena uji: lantai beton, directional light, sky minimalis, bayangan.
- [x] Kamera third-person yang bisa di-orbit (mouse / sentuhan).
- [x] Target Android: renderer `mobile`, orientasi landscape.
- [x] Tanpa aset eksternal; semua mesh dibuat dari primitive Godot.

## Menjalankan Prototype

1. Pasang **Godot 4.3 atau lebih baru**.
2. Buka `project.godot` di Godot, lalu tekan **F5** (Run Project).
3. Alternatif dari terminal:

   ```bash
   godot --path .
   ```

**Kamera:** drag dengan mouse atau satu jari untuk orbit, scroll untuk zoom.
Karakter dan skateboard hanya dipamerkan; belum ada kontrol gerak.

## Export ke Android

1. Pasang **export templates** Godot dan konfigurasi Android SDK/JDK di
   *Editor Settings → Export → Android*.
2. Buka **Project → Export → Add… → Android**.
3. Isi package name (misalnya `com.khafidzamrdn.skate`), lalu export APK/AAB.

Project sudah disetel ke renderer `mobile` dan orientasi landscape, sehingga
langsung siap untuk build Android setelah toolchain terpasang.

## Struktur Project

```text
res://
├── project.godot
├── icon.svg
├── scenes/
│   ├── main.tscn                      # entry scene: arena + board + skater + HUD
│   ├── characters/
│   │   └── skater.tscn                # mannequin 3D modular
│   ├── skateboard/
│   │   └── skateboard.tscn            # deck, truck, axle, 4 roda
│   └── environment/
│       └── test_arena.tscn            # lantai, cahaya, sky, kamera orbit
├── scripts/
│   ├── main.gd
│   ├── character/
│   │   └── skater_rig.gd              # registry joint + reset pose
│   ├── skateboard/
│   │   └── skateboard.gd              # akses roda + API spin
│   └── environment/
│       └── orbit_camera.gd            # kamera showcase
├── materials/
│   ├── character_skin.tres
│   ├── character_joint.tres
│   ├── deck_wood.tres
│   ├── grip_tape.tres
│   ├── truck_metal.tres
│   ├── wheel_urethane.tres
│   └── concrete_floor.tres
└── assets/                            # disiapkan untuk aset fase berikutnya
```

## Struktur Node Karakter

`Skater` adalah `Node3D` dengan pivot terpisah agar siap dianimasikan:

```text
Skater
└── Hips
    ├── PelvisMesh
    ├── Torso
    │   ├── TorsoMesh
    │   ├── Neck
    │   │   └── Head
    │   │       └── HeadMesh
    │   ├── ShoulderJointL/R
    │   ├── UpperArmL/R
    │   │   ├── UpperArmMesh
    │   │   ├── ElbowJoint
    │   │   └── LowerArm
    │   │       ├── LowerArmMesh
    │   │       └── Hand
    │   │           └── HandMesh
    ├── HipJointL/R
    └── UpperLegL/R
        ├── UpperLegMesh
        ├── KneeJoint
        └── LowerLeg
            ├── LowerLegMesh
            └── Foot
                └── FootMesh
```

Rotasi dilakukan pada pivot (`UpperArm`, `LowerArm`, `UpperLeg`, `LowerLeg`,
`Hand`, `Foot`), bukan pada mesh. Joint sphere memberi penanda visual pada bahu,
siku, pinggul, dan lutut.

### API Rig

```gdscript
var rig: SkaterRig = $Skater

rig.get_joint("head")          # Node3D
rig.get_joint("lower_arm_l")   # Node3D
rig.reset_pose()               # kembali ke A-pose awal
```

Key yang tersedia: `hips`, `torso`, `neck`, `head`, `upper_arm_l/r`,
`lower_arm_l/r`, `hand_l/r`, `upper_leg_l/r`, `lower_leg_l/r`, `foot_l/r`.

## Struktur Node Skateboard

```text
Skateboard
├── Deck
│   ├── DeckCenter / DeckNose / DeckTail
│   └── GripCenter / GripNose / GripTail
├── Trucks
│   ├── FrontTruck → Baseplate, Hanger, Axle
│   └── BackTruck  → Baseplate, Hanger, Axle
└── Wheels
    ├── WheelFrontLeft  → WheelMesh
    ├── WheelFrontRight → WheelMesh
    ├── WheelBackLeft   → WheelMesh
    └── WheelBackRight  → WheelMesh
```

Setiap roda adalah `Node3D` pivot tersendiri dengan mesh silinder yang diputar
90° pada sumbu Z. Rotasi roda di masa depan cukup dilakukan pada pivot `x`.

### API Skateboard

```gdscript
var board: Skateboard = $Skateboard

board.get_wheels()       # Array[Node3D]
board.set_wheel_spin(0.0)
board.add_wheel_spin(0.1)
```

## Catatan Teknis

- **Proporsi:** tinggi karakter ±1.77 m; deck 0.86 m (termasuk nose/tail),
  lebar deck 0.22 m, wheelbase 0.42 m, roda radius 0.035 m.
- **Orientasi:** sumbu panjang skateboard adalah Z. Di `main.tscn`, skater
  diputar -90° pada Y agar berdiri menyamping seperti stance skateboard.
- **Polygon:** semua primitive memakai segmen rendah (10–20) agar ringan di
  perangkat mobile.
- **Tanpa aset eksternal:** seluruh model dan warna dibuat secara prosedural.
- **Fisika & animasi belum ada** sesuai batasan Phase 1.

## Rencana Fase Berikutnya

1. Uji pose rig dan tambahkan idle/riding animation.
2. Pasang `RigidBody3D`/`CharacterBody3D` dan collision shape.
3. Kontrol dasar, kecepatan, dan rotasi roda.
4. Ollie dan trik dasar setelah fisika stabil.
