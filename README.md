# terminal_warriors
It's a real time dungeon game, that runs completely inside of powershell 7. no external game engine and dependencies needed. the whole thing is in ANSI escape codes and few C# Win32 hacks. something like Binding of Isaac but in your terminal



## Requirements & How to Run

- **Windows** (uses `user32.dll` for real-time key polling and `[Console]::Beep` for audio)
- **PowerShell 7+** (`pwsh`) — Windows PowerShell 5.1 will not work properly.
- **Windows Terminal** (recommended for 24-bit RGB color and smooth rendering).
- **Terminal size:** At least **96x30** characters (just maximize the window).

```powershell
cd terminal_warriors
pwsh .\Start-Game.ps1
```

---

## How to Play

1. Pick one of 3 warriors on the title screen (**STRIKER**, **BREACHER**, or **GHOST**) and hit `Enter` or `Space`.
2. You spawn in the Entry Node `[S]`. Walk through any green door to start exploring the floor.
3. Entering a combat room locks the doors red. Kill everything inside to unlock them.
4. Hunt down the Treasure Vault `[T]` for a free gun and the Black Market `[$]` to spend Bits on healing or upgrades.
5. Find the Boss Chamber `[B]`, kill the Floor Boss, and press `E` inside the `(O)` portal to descend to the next sector (which scales up enemy HP and spawns tougher enemy types).
6. Keep going until you die. Your high score, deepest floor, and total kills auto-save to `Data/save.json`.

### Controls

| Key | Action |
| :--- | :--- |
| `W` `A` `S` `D` | Move (supports 8-way diagonal movement) |
| `Arrow Keys` | Shoot (hold two arrows for diagonal shots; works while moving) |
| `Space` | Dodge-roll (gives brief invulnerability; lets you dash straight through bullets and acid) |
| `Q` or `Tab` | Swap between your 2 equipped weapons |
| `E` | Pick up weapon / Buy shop item / Enter next-floor portal |
| `P` | Pause / Resume |
| `M` | Mute / Unmute chiptune SFX |
| `Esc` | Quit immediately |

---

## What Everything Means (Symbol & HUD Legend)

### Map & Arena Tiles

| Symbol | What it is |
| :---: | :--- |
| `@` | **You.** Turns yellow during a dodge-roll and blinks while invulnerable after taking a hit. |
| `▓` | **Solid Wall / Pillar.** Blocks movement and bullets (except Ricochet Discs, which bounce off it). |
| `╬` | **Destructible Crate.** Shoot it to break it open. Often drops Bits (`$`) or Hearts (`♥`). |
| `~` | **Memory Leak (Hazard).** Damages you if you walk over it. Safe if you dodge-roll (`Space`) over it. |
| `·` | **Floor Dot.** Purely visual so you can sense movement speed. |
| `▲ ▼ ◄ ►` | **Open Doors (Green).** Walk into them to move to the adjacent room. |
| `═` / `║` | **Locked Doors (Red).** Room still has live enemies. Clear the room to unlock. |
| `$` | **Bits.** Currency dropped by enemies/crates. Automatically magnetizes toward you when nearby. |
| `♥` | **Health Pickup.** Restores +2 HP (Boss drops restore +4 HP). |
| `[!]` | **Weapon Pedestal.** Free in Treasure Vaults, costs Bits in Shops. Walk close and press `E`. |
| `[+]` | **Med-Patch (Shop).** Costs 12 Bits. Restores +4 HP. |
| `[^]` | **Overclock Chip (Shop).** Costs 22 Bits. Permanently adds `+2 DMG` to every shot you fire. |
| `(O)` | **Sector Portal.** Spawns after beating the Floor Boss. Press `E` inside it to go to the next floor (+4 HP heal). |

### Mini-Map Icons (Top-Right Box)

| Icon | Meaning |
| :---: | :--- |
| `[S]` | Starting room of the floor |
| `[·]` | Visited combat room |
| `[T]` | Treasure Vault (1 free random weapon) |
| `[$]` | Black Market Shop (Heal, Damage upgrade, Weapon) |
| `[B]` | Boss Chamber |
| `[?]` | Unexplored room connected to a room you visited |
| *Cyan Highlight* | The room you are currently standing in |

### Enemies

| Symbol | Name | Behavior |
| :---: | :--- | :--- |
| `m` | **Bit-Mite** | Fast melee rusher. No gun, just tries to ram you. |
| `T` | **Turret Node** | Slow mover. Stops at medium range and fires aimed red shots. |
| `S` | **Split-Worm** | Fires aimed shots and explodes into a 4-way bullet cross when killed. |
| `W` | **Phase-Wraith** | Appears on Floor 2+. Teleports around the room and fires 3-way spreads. |
| `╔▲╗`<br>`◄◈►`<br>`╚▼╝` | **Floor Boss** | Cycles through *Firewall Titan*, *Hydra Daemon*, and *Kernel Overlord*. Alternates between aimed 3-way spreads and radial bullet rings. Below 50% HP, enters **Phase 2** (faster movement, 12-spoke bullet novas, shorter cooldowns). |

### Playable Warriors & Weapons

**Warriors:**
- **STRIKER** — 12 HP, balanced speed (24), 1.05s dash cooldown. Starts with *Pulse Blaster*.
- **BREACHER** — 16 HP, slower (20.5), 1.35s dash cooldown. Starts with *Scatter Bus*.
- **GHOST** — 8 HP, very fast (28.5), 0.70s dash cooldown. Starts with *Twin-Thread SMG*.

**Weapons (you can hold 2 at once; picking up a 3rd swaps your active slot and leaves the old gun behind):**
- **Pulse Blaster (`*`)** — 6 DMG, reliable all-rounder.
- **Scatter Bus (`o`)** — 5 DMG x 3 pellets, close-range spread shotgun.
- **Twin-Thread SMG (`-`)** — 3 DMG, 0.10s fire rate, bullet hose with slight spread.
- **Rail Compiler (`=`)** — 12 DMG, high velocity, pierces straight through multiple enemies.
- **Ricochet Disc (`O`)** — 7 DMG, bounces off walls up to 2 times.
- **Plasma Cannon (`@`)** — 15 DMG, slow projectile that explodes on impact for AoE damage.

### Sidebar HUD Terms

- **HP:** Health points. Each full heart `♥` equals 2 HP.
- **DASH:** Cooldown bar for your `Space` dodge-roll. Full cyan bar = ready.
- **BITS:** Cash for the `[$]` shop.
- **+DMG:** Flat bonus damage stacked from Overclock Chips. Applies to *every* pellet (so it scales hard on the Shotgun and SMG).
- **LOADOUT:** Shows your 2 weapon slots. `►` marks the gun currently equipped.

### 1. Project Layout
```text
TerminalWarriors/
├── Start-Game.ps1         
├── Engine/
│   ├── Renderer.ps1        
│   ├── Input.ps1          
│   ├── Audio.ps1          
│   └── SaveManager.ps1     
├── Game/
│   ├── Weapons.ps1         
│   ├── DungeonGen.ps1      
│   └── DungeonEngine.ps1   
└── Data/
    └── save.json           
```

here are a few pictures of how the game actually looks:
### Main Menu
<img width="757" height="469" alt="mainmenu" src="https://github.com/user-attachments/assets/b140b537-27e9-4230-bab0-d35783906a54" />

### User Interface
<img width="782" height="479" alt="interface" src="https://github.com/user-attachments/assets/23104672-a231-4b21-851f-fffefc729c6d" />

### combat

<img width="778" height="476" alt="combat" src="https://github.com/user-attachments/assets/06cc7c6c-3d70-4819-abed-c3328aaf4755" />

### DeathMenu

<img width="652" height="393" alt="GameOverMenu" src="https://github.com/user-attachments/assets/80e9aa83-6fc2-4415-9f34-f3b0a0927a7a" />
