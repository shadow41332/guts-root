# ORION DRIFT (OD) - COMPLETE TECHNICAL REFERENCE
## For Project Comp Remake (Exact Copy)

Jolly has rights from Another Axiom (AA) to use all OD assets from the abandoned comp build.
Everything below is from the actual game files. Use as exact source, not reference.

---

## GAME IDENTITY
- **Package**: com.AnotherAxiom.A2 (OD) / com.projectcomp.game (Comp Build)
- **Engine**: Unreal Engine 5 (PAK v11, IoStore)
- **Platform**: Meta Quest (Android ARM64)
- **Audio**: Wwise (Vorbis 0xFFFF, 48kHz stereo)
- **Voice Chat**: Vivox
- **Scripting**: AxLuau (custom Luau)
- **Networking**: EOS (Epic Online Services) + custom replication

---

## STATION LAYOUT (Prime)
The main hub is a space station called "Prime" with districts connected by tram.

### Districts (from map files):
- **TKB** (TackleBall/Driftball District) - Main competitive arena area
  - TKB_Arena_Central, TKB_Arena_East, TKB_Arena_West
  - TKB_AC_Arena_East, TKB_AC_Arena_West (Annex Courts)
  - TKB_AC_BasementArena, TKB_AC_BasementHalfcourt
  - TKB_AC_BasketballCourt_01, TKB_AC_BasketballCourt_01b
  - TKB_SportsBar, TKB_BowlingAlley_East/West
  - TKB_Golf, TKB_Onboarding
  - TKB_TransitStation, TKB_LandingPlatform
  - TKB_UpgradeHive (Tech Tree location)
- **CLB** (Club District)
  - CLB_Annex_East, CLB_Barriers
  - CLB_DrivingRange, CLB_Golf_TEMP
  - CLB_Volleyball
  - CLB_TransitStation
- **PKR** (Parkour District)
  - PKR_Digsite_Alley/Onboarding/Plaza/Shop/Upper
  - PKR_Processing_Loading/QuarriedMountain/StripMine
  - PKR_Quarry_AsteroidMountain/Crystal/LaserDrill/Shipping
  - PKR_CaptureTheBeacon (CTB game mode)
  - PKR_SecretRoom, PKR_USK underground areas
- **SCP** (Scraprun District)
  - SCP_Entrance, SCP_Hangar, SCP_Inner_Entrance
  - SCP_Skeleton, SCP_Gameplay
  - ScrapRun_INT, ScrapRun_Pipes, ScrapRun_Spectators
- **ZDT** (Zero-G Drift Training)
  - ZDT_Arena_01, ZDT_Arena_02, ZDT_Arena_03
  - ZDT_Entrance, ZDT_Tunnels

### Transit Stations (clock positions):
01, 02, 03, 05, 06, 07, 09, 10, 11 o'clock
Plus: TransitStation_Base, TransitStation_Mainframe, TransitStation_LandingPad_Large

### Station Structure:
- Prime_SuperStructure (main hull)
- Prime_Engine, Prime_Cockpit, Prime_Elevator
- Prime_Gravity, Prime_Tram
- Prime_Vista, Prime_Vista_Nebula/Nebula2
- SS_Engine_Thrusters, SS_StrutLanding_01/02/03
- OrionShip_02

---

## DRIFTBALL ARENA SPECS

### Core Assets:
- SM_ArenaFull_4m_01a (main arena shell, 4m grid)
- SM_Hex_1m / SM_Hex_1m_01a (hexagonal floor tiles, 1m)
- SM_ArenaForceFieldC/D/E/F2 (transparent barriers)
- SM_ArenaShutters_03a/b (movable wall segments)
- GoalA, GoalC, GoalD, GoalStaticMesh (goal frame variants)
- BP_ZDriftBall, BP_ZDriftBallRenderer, BP_ZDriftBallSpawner

### Arena Blueprints:
- BP_ArenaWall, BP_HalfArenaWall
- BP_ForceFieldA through F, BP_ForceFieldFHalfCourt
- BP_HalfCourt_1v1, BP_HalfCourtPlaceholder
- BP_Goal, BP_GoalHome
- BP_ScoreboardA, BP_ScoreboardAHalfCourt, BP_ScoreboardA_Sideboard
- BP_ArenaSettingsKiosk, BP_ArenaModerationPanel
- BP_DriftballControlPanel, BP_DriftballMatchmaker_Kiosk
- BP_BallSpawner, BP_BallChangeVolume, BP_BallRenderer

### Lighting (TKB style):
- BP_LF_TKB_Hex_08m_01 / BP_LF_TKB_Hex_12m_01 (hex overhead lights)
- BP_LF_TKB_Hex_HF_Blue / Orange / Cool (hex color variants)
- BP_LF_TKB_CeilingLight_01a
- BP_LF_TKB_DetailPillar_01a / 02a
- BP_LF_TKB_Light_Post_01_Warm
- BP_LF_TKB_Tube_01
- BP_LightFixture_Tube_BotFloor

---

## ANNOUNCER SYSTEM (Wwise)

### Announcer Characters:
1. **Crankshaft** - Robot announcer (driftball primary)
   - Cosmetic: SM_COS_CrankshaftHelmetA, ChestA, ForearmA, ShoulderPadA, ClipboardA, MicA
   - Material: MI_COS_Crankshaft
   - Eyes: T_A2RobotC_EyesBlink_Crankshaft
2. **Spark** - Robot announcer (driftball co-commentator)
   - Material: MI_COS_Spark, MI_COS_Spark_Mannequin
   - Runs "Sparky's Supplies" shop
3. **Flux** - Scraprun announcer
   - Mask: T_A2RobotD_Mask_FluxA
   - Has unique Scraprun callouts (FirstRunnerFinished, GetReadyRunners, etc.)
4. **Howard Cosine** - Alternate announcer
5. **Sir Dim Watt** - Alternate announcer
6. **GAIA / Sarah** - Station AI (149 voice events)
   - Community events, challenges, location-based announcements
   - FTUE (first-time user experience)
7. **Dopey** - Construction area NPC (59 events: Crane, Excavators, HaulerDozerForklift)

### Driftball Announcer Events (Play_GameAnnouncer_*):
- ALongHitToOtherSide
- BallPlacedInGameStartRing
- CheckpointOpened
- EspeciallyGoodShot
- FifteenSecondsUntilGameEnds / TenSeconds / ThirtySeconds
- FirstPlayerEnters
- GameEnds / GameStart
- GetReady
- GoalScored / GoalieSave
- LastStand / LastStandRunnersLead / LastStandScrappersLead
- Multiscrap
- Overtime
- PlayResumesAfterGoal
- RunnerDeathGoToCheckpoint / RunnerDeathPermanent / RunnerScrapped
- ShotTakenAtTheGoal
- TenSecondsUntilGameStart
- Turnover
- WaitingForPlayersAfterScore

### GAIA Station Announcements (Play_GAIA_*):
- AnnouncingNewChallenges (13 variants: Parkour, General, Driftball)
- Community events: EventBoards, EventIn5Minutes, EventOver, NextRoundStarting, Welcome
- DriftballTournamentSignupAvailable (4 variants)
- Sarah location-based: Event announcements for each district
- ScraprunIn2/5/10Minutes
- WelcomeBack

### Sparky's Supplies (Play_Sparks_Supplies_Welcome_01 through 16)

---

## GAME MODES

### Driftball
- Primary competitive mode
- 2v2, 3v3, 4v4
- Zero-G ball sport
- Goals at each end, force field barriers
- Announcer: Crankshaft + Spark (or alternates)

### Scraprun
- PvE obstacle course / battle royale hybrid
- Runners vs Scrappers
- Announcer: Flux
- Checkpoints, traps, elimination
- Assets: BP_ScraprunActor, BP_ScraprunTrapManager, BP_ScraprunFXManager

### Capture The Beacon (CTB)
- Team-based capture mode
- PKR_CaptureTheBeacon map
- BP_CTF_GameManager, BP_CTF_Flag, BP_CTF_BaseSocket

### Other Modes:
- **Jakeball** (BP_JakeBall, BP_JakeBallSpawner)
- **Heartball** (BP_HeartBall, BP_HeartballDoor)
- **Golf** (BP_DribbleGolfBall, BP_GolfHole, BP_DiscGolfHole)
- **Volleyball** (BP_SquareVolleyballCourt, BP_VolleyballPanelInstanced)
- **Tennis** (BP_TennisCourt)
- **DeathBall** (BP_BigDeathBall)
- **Chillshot** (BP_ChillshotSnowball, BP_ChillshotBucket)
- **Bowling** (TKB_BowlingAlley_East/West)

---

## PLAYER CHARACTER

### Robot Model: A2RobotD (main playable)
- Skeleton: SK_A2RobotD (assumed)
- Animation BP: ABP_A2RobotC (animation blueprint)
- Hand poses: DT_FullHandPosesRobotD
  - LeftHand: Fist, GrabBall, Neutral, Open, Point, ThumbsUp, HoldObject, HoldWrench
  - RightHand: Same set
  - LookUp, LookDown

### Customization System:
- **Data Tables**: DT_CosmeticMaskMetaData, DT_CosmeticMaterialMetaData, DT_CosmeticMeshMetaData
- **Chassis**: DT_ItemChassisMetadata, DT_ItemChassisEyesMetadata, DT_ItemChassisPatternMetadata
- **Colors**: DT_ItemColorPresetMetadata
- **Wearables**: DT_ItemWearableMetadata, DT_ItemWearableSlotToSocket
- **Badges**: DT_ItemBadgeMetadata
- **Catalog**: DT_ItemCatalogMetadata
- **Teams**: DT_ItemTeamMetadata

### Cosmetic Examples:
- Hats: COS_Hat_BitStream, ChipTune, CircuitBreaker, DiodeDanger, HyperTrace, Voxel
- Sets: COS_SetBlitz_HelmetA01, COS_SetBlitz_ShoulderPadA01
- Special: COS_SM_Aristobot

---

## WIELDABLE ITEMS
- BaseballBat, BoltedBat, CricketBat, GiantMallet
- Badminton, GolfClub, HackWrench, PulseWrench
- HockeyGoalie, NetBreaker, BasicBat, BasicRacket
- BasiliskBroom
- RemoteControlBall + Transmitter
- Spookitty (NonWieldable pet)

---

## KIOSKS & INTERACTABLES
- BP_SharedCustomizationKiosk (cosmetic shop)
- BP_SharedATMKiosk / BP_SharedATMKiosk_Hypercubes (currency)
- BP_SharedIAPKiosk / BP_SharedIAPBundleKiosk (in-app purchases)
- BP_SharedSettingsAndSafetyKiosk
- BP_TrialItemKiosk
- BP_DriftballMatchmaker_Kiosk
- BP_MatchmakingStatusBoard
- BP_ArenaSettingsKiosk
- BP_DriftballControlPanel
- BP_NotificationBoard
- BP_Promoboard_Large_02 / Single_01 / Tri_02
- BP_QuestDisplayKiosk (deprecated)

---

## UI WIDGETS (WBP_*)
- WBP_DriftballMatchmakerWidget
- WBP_ArenaSettings
- WBP_Customization / WBP_CustomizationCategory
- WBP_ChallengeLeaderboard / WBP_ChallengeLeaderboardEntry
- WBP_GameOptions
- WBP_GolfScoreboard / GolfScoreboardNew
- WBP_HUDCanvasPerf
- WBP_MatchStartScreen
- WBP_QuestKiosk / QuestEntry / QuestPage / QuestBeacon
- WBP_Roster
- WBP_Scoreboard_Scraprun_Global
- WBP_Notification
- WBP_PlayerAdmin / WBP_PlayerReport
- WBP_Keyboard_Hideable
- WBP_IAP_Bundle
- WBP_IntegrityTool (anti-cheat)

---

## AUDIO STATS
- **Total audio files**: 2,323 Wwise WEM files
- **Total size**: 209MB
- **Format**: Wwise Vorbis (codec 0xFFFF), 48kHz stereo
- **613 named Play_ events** broken down by category:
  - GAIA (station AI): 149 events
  - Dopey (construction): 59 events
  - CTB (capture the beacon): 38 events
  - GameAnnouncer (driftball): 34 events
  - Scraprun: 23 events
  - Sparks Supplies: 20 events
  - Skybox: 19 events
  - Player: 19 events
  - Plus: Cat, Ball, Amb, ODR, MakeshipPlushie, PledgeCore, BaseballBat, TowBot, Tackleball, Rocket, Quest, PulseWrench

---

## REPLAY FILES (77 total)
- **MeetTheDevs** (9 replays): AA_Franz, AA_Kazznaz, AA_RoxTytan, AA_Trick, AA_Zac, ElectronicWall, SealableAA, ender- (x2)
- **Quests** (68 replays): Various quest completion recordings
- Format: .a2replay (custom UE5 replay format)

---

## TECH TREE
- DT_TechTreeLayoutData
- DT_TechTree_FreeplayNodes
- DA_TechTree_KeyComponents
- TKB_UpgradeHive (physical location)
- TKB_TechTree_Entrance / EastEntrance / Testing

---

## SPECTATOR API (from game code analysis)
- **HTTP REST** on port **5420**
- Endpoint: `/state`
- Uses same player replication fields as game networking
- ReplayPlayer schema has: position, velocity, rotation, health, team, score, etc.

---

## FILE COUNTS
- **Total assets in PAK**: 10,399
- **Maps (.umap)**: 236
- **Audio events (Play_)**: 613
- **Blueprints (BP_)**: ~400+
- **Static Meshes (SM_)**: ~200+
- **Materials (MI_/M_)**: ~500+
- **Textures (T_)**: ~300+
- **Data Tables (DT_)**: 30
- **Widgets (WBP_)**: ~40

---

## NOTES FOR EXACT COPY
1. Use Wwise for audio (or convert WEM to OGG/WAV with vgmstream)
2. Hex tile floor pattern is consistent across all arenas (1m hexes)
3. Force fields use emissive blue/orange materials
4. Arena walls are dark metal with mechanical trim details
5. Scoreboards use cyan/teal emissive screens
6. Lighting uses warm (orange) and cool (blue) hex fixtures
7. The driftball is orange with emission glow
8. Center line glows white
9. Station uses a space backdrop with nebula
10. All robots are "A2RobotD" base model with cosmetic slots

---

## SPARKY'S SUPPLIES (SHOP SYSTEM)

### Shop District Maps:
- SHP_Exterior (main shop exterior)
- SHP_December2025 (holiday-themed interior)
- PKR_Digsite_Shop / PKR_Digsite_Shop_INT (Digsite shop in Parkour)

### Shop Static Meshes:
- SM_SHP_Bundle01A/B/C/E (purchasable bundle display stands)
- SM_SHP_PurchaseWithDriftium (Driftium purchase display)
- SM_SHP_VerticalBanner01A/B (store banners)
- SM_TKB_SparkySuppliesLogo (animated logo mesh)
- SM_TKB_SparkySuppliesLogo_Animated2 (animated v2)
- SM_IAPKioskA (IAP kiosk physical mesh)
- SM_DriftiumKioskA (Driftium ATM mesh)
- SM_PKR_Store_01a (Parkour shop building)
- SM_MediaPlateScreen (screen for media display)

### Shop Materials/Textures:
- MI_SHP_SparkysSuppliesLogo (logo material)
- MI_CLB_SparkysSuppliesLogo_Annimated1 (club district animated logo)
- MI_TKB_SparkysSuppliesLogo_Annimated (TKB animated logo)
- MI_SHP_BuildingMessages/B (rotating store messages)
- MI_SHP_BuildingMessages_Halloween2025 / December2025 / November2025
- MI_SHP_Wall_December2025 / Halloween2025
- MI_SHP_Wall_Tile_02_CS / MI_SHP_Shop_Trim_Mech_03_CS
- MI_SHP_Monitor_DriftiumA (Driftium price display)
- MI_CosmeticsKioskIAP (IAP kiosk screen)
- MI_Monitor_VegasShop (Vegas themed shop screen)
- MI_Emissive_Store (generic store emissive)
- MI_Signs_GenericStore01a / MI_Signage_Hypercube / MI_Signage_Quest
- M_ShopMessage through M_ShopMessageK (10 shop message variants)
- MI_ShopMessageDecember2025 / MI_ShopMessagePermanent
- T_SparksSupplies_Logo (logo texture)
- T_TKB_SparkysSuppliesLogo_ALB (albedo texture)

### Shop Audio:
- Play_Sparks_Supplies_Welcome_01 through _20 (20 Spark greeting variants!)
- Play_Amb_SparksSupplies (ambient shop audio)
- Stop_Spark_SparksSupplies (stop shop ambient)
- Play_GAIA_Sarah_Announcements_SparksSupplies_NewEyes_01 through _04 (new eyes available)

### Shop Kiosks:
- BP_SharedCustomizationKiosk (cosmetic browser)
- BP_SharedATMKiosk (Driftium ATM)
- BP_SharedATMKiosk_Hypercubes (Hypercube ATM)
- BP_SharedIAPKiosk (IAP purchase kiosk)
- BP_SharedIAPBundleKiosk (bundle purchase kiosk)
- BP_TrialItemKiosk (try-before-you-buy)
- BP_SharedSettingsAndSafetyKiosk (settings/safety)

### Shop UI Widgets:
- WBP_SharedHypercubeATM (ATM interface)
- WBP_IAP_Bundle (bundle purchase UI)
- WBP_UniversalRewardEntry (reward display)
- WBP_Customization / WBP_CustomizationCategory (customization browser)

---

## CURRENCY SYSTEM

### Three Currencies:
1. **Driftium** (soft currency, earned in-game)
   - Icon: T_Driftium_Icon
   - UI Logo: T_UI_DriftiumLogo, SM_UI_DriftiumLogoA
   - Kiosk: SM_DriftiumKioskA, MI_DriftiumKioskA
   - Purchase buttons: T_DriftiumButton_1000, T_DriftiumButton_2200, T_DriftiumButton_11000
   - Reward shower: MI_SPS_Driftium_RewardShower, Play_Reward_Shower_Driftium
   - SHP Display: SM_SHP_PurchaseWithDriftium

2. **Hypercubes** (hard/premium currency)
   - Icon: T_Hypercubes_Icon
   - Buttons: T_Hypercube_ButtonA through D
   - Kiosk: BP_SharedATMKiosk_Hypercubes
   - Reward shower: MI_SPS_HyperCubes_RewardShower, Play_Reward_Shower_Hypercubes
   - Signage: MI_Signage_Hypercube
   - Tech Tree icon: SM_TechTree_HypercubeIcon
   - UI: WBP_SharedHypercubeATM

3. **Joules** (XP/progression currency)
   - Icon: T_Joules_Icon
   - Reward shower: MI_SPS_Joules_RewardShower, Play_Reward_Shower_Joules

### Audio:
- Play_Reward_Shower_Driftium/Hypercubes/Joules (reward collection SFX)
- Play_UI_CurrencyError (insufficient funds)
- Play_UI_In_App_Purchase (purchase confirmation)

---

## RANKED/COMPETITIVE SYSTEM

### Ranked Tiers (from badge textures):
1. Bronze (T_A2RobotC_Badge_RankedBronzeWeekly)
2. Silver (T_A2RobotC_Badge_RankedSilverWeekly)
3. Gold (T_A2RobotC_Badge_RankedGoldWeekly)
4. Diamond (T_A2RobotC_Badge_RankedDiamondWeekly)
5. Celestial (T_A2RobotC_Badge_RankedCelestialWeekly)
6. Vela (T_A2RobotC_Badge_RankedVelaWeekly) - highest tier

### Tournament:
- Play_GAIA_DriftballTournamentSignupAvailable_01 through _04

---

## TEAMS (Competitive Driftball)

### Named Teams (from FoamHand wieldables):
1. Big Bacs
2. Circuit Samurais
3. Cobbs
4. IVI
5. Ignite
6. Nova
7. Pixel Punks
8. Rapid
9. Rust Runners
10. Specter
11. Tactical Nerds
12. Vicious

### Team Assets:
- DT_ItemTeamMetadata (team data table)
- T_TeamLogos / T_2DArray_TeamLogos / T_A2RobotC_TeamLogosA (logos)
- T_TeamPattern (team-themed body pattern)
- MI_TeamLogos / M_TeamLogos (logo materials)
- M_TeamArena (arena team color material)
- MF_Arena_BaseTeamColors (team color function)
- MF_Character_TeamVFX (player team VFX)
- BP_TeamChangeActor (team swap interactable)
- BP_TeamDisplay (team display panel)
- BP_TeamKickOutVolume (arena team zone)
- MI_MVP_Team_Roster / SM_MVP_Team_Roster_Origin (MVP display)

---

## COMPLETE EYE VARIANTS (97 unique eyes!)

Default, 67, Aetheron, Angry, AperatureA, Azurite, BeaconPrime, BloodByte, Breakaway,
Chompers, Crankshaft, CyclopsA, Decoluxe, Devault, DropA, EqualizerA/B/C/D,
ExclamationA, FaceFace, FlameA, Flannelfied, Florabyte, Frostline, GammaVeil, GearA,
Gingerglaze, GlowForIt, GraphA, HappyA/B, HeartA, HollowFrameB, Icelock, Karat,
KlausBreaker, LightningBolt, Makeship, Matchpoint, MidnightMistle, MintCondition,
NoteA, OvalA, PaleHeart, PixelPunks, PlaidToTheBone, Plus, Polaris, PongA,
QuantumCleats, QuestionA, RebarRunner, Ricochet, Ronin, RustGutA, SandScript, Shades,
ShadesB, ShuckNorris, SigmaKlaus, Skelexe, Skull, Sleepy, Snowmageddon, Spark, SquintA,
StarA, Striker, Sunburst, SunburstB, SwirlA, TigerA, V, VehicleEyes, Vermidion,
VoidMancer, Vortex, WaveA, WifiA, Wink, X, Yeet
Plus: EyesBeam02, BlinkB/C/D variants

---

## BODY PATTERN SETS (Chassis Customization)
- 67 (default variant)
- Celestique
- CrimsonGale
- CrimsonLace
- DustGlyph
- EventPurrizon
- Gingerglaze
- Glowforit
- KnitHappens
- MidnightMistle
- SnowShadow
- SprinkleStorm
- Venomatrix
- Witherwood

---

## COMPLETE COSMETIC SETS (Head + Shoulder + Forearm + Chest/Cape)
Full armor sets (each has Helmet, ShoulderPad, ForearmA + sometimes ChestA/CapeA):
- Aetheon, BloodByte, CircuitSpryte, Cornelius, Crankshaft (announcer),
  Devault, Equinox, FloraByte, Frostline, GammaVeil, HollowFrame,
  KlausBreaker, MatchPoint, PaleHeart, Pixel, Polaris, Ricochet,
  Ronin, RustGut, SandScript, Skelexe, Spark (announcer), Striker,
  Vermidion, VoidMancer

Individual head items: ATOD, Ape-xA, Aristobot, BlightVisorA, BreakawayHelmetA,
  CinderCrown, FaceBreatherA, FaceFaceHelmetA, FaceHelmetGlassesA, FaceMaskGuardA,
  FaceMonocleA, FaceVisageA, FaceVisorA, GlassesFlaredA, HelmetEva_A01,
  HatDriftA, HatEnergizerA, IonFangA/B, Nanadome, PhazeBeard, Scoped, Sunburst,
  SunglassesA, TopHatA, UrsaCap, Visor

Hats: BitStream, ChipTune, CircuitBreaker, DiodeDanger, HyperTrace, Voxel,
  DriftBeanie, MerryMaker, PeppermintPunisher, RedNoseProtocol, FestiveFist,
  FrostReign, TinselTote, StarlightFur

Antenna toppers: AntennaBat, Bow, CosmoCat, FaceFace, Flower, HeartBall

Wieldable cosmetics: BaseballBatA, BasiliskBroomA, Chillshot, ChocoCharge,
  CrumbUnit, DriftFlag, FoamHand (12 team variants + generic + VRML),
  GoldenMicB, HackTrickA, IntegrityToolB, CreatorMic, MakeshipRobotA,
  PickleballPaddle A/B/C + VRML, RC_Ship/B, RocketeerMic, SpinalServe, SpookittyB,
  Sticker_Dispenser (5 variants), WandA

---

## MOVEMENT & PHYSICS

### Boost System:
- BP_BoostPad_Omnidirectional (floor boost pad)
- BP_DeployableBoostPad (player-deployed boost)
- BP_SmallBoostPickup / BP_LargeBoostPickup / BP_LargestBoostPickupNoCooldown
- BP_BoostTank_World (boost tank pickup)
- A_BigBooster, A_MKBBigBoost (boost animations)
- A_LeftThruster, A_RightThruster (hand thruster anims)

### Grab System:
- BP_GrabConfig_Default (standard grab settings)
- BP_GrabConfig_Rift (Rift-style grab)
- BP_GrabConfig_Quest / QuestLink (Quest controller grab)
- A_MKBGrab (MKB grab animation)
- BP_Rail_GrabConveyor / LongGrabConveyor (rail grab traversal)
- BP_Trap_GrabHandles (grab handles in obstacle courses)

### Hand Poses (DT_FullHandPosesRobotD):
Left/Right: Fist, GrabBall, Neutral, Open, Point, ThumbsUp, HoldObject, HoldWrench
Plus: LookUp, LookDown

---

## ONBOARDING / FTUE (First Time User Experience)

### Maps:
- FTUE_EntranceArea (initial entry zone)
- PKR_Digsite_Onboarding / _Climb / _INT (parkour tutorial)
- TKB_Onboarding (driftball tutorial area)

### Blueprints:
- BP_TackleballTraining / Training Ball / BallSpawner (tutorial mode)
- BP_CompleteRookieQuests (rookie quest completion tracker)
- BP_Audio_GAIA_FTUE (FTUE voice guidance)

### Posters/Visuals:
- MI_FTUE_Poster1-2 through 9-10 (5 tutorial poster sets)

### Badges:
- Rookie, RookieCadet, RookieGraduate, RookieHoliday, RookieWitchsApprentice

---

## MODERATION / SAFETY

### Kiosks:
- BP_SharedSettingsAndSafetyKiosk / BP_SettingsAndSafetyKiosk
- BP_ArenaModerationPanel (arena-level mod tools)

### UI:
- WBP_SettingsAndSafety (settings panel)
- WBP_ModerationPanelWidget (mod controls)
- WBP_PlayerAdmin / WBP_AdminPlayerListEntry (admin tools)
- WBP_PlayerReport / WBP_ReportPlayerListEntry (player reporting)
- WBP_IntegrityTool / IntegrityGallery / IntegrityPopupView/Delete (anti-cheat)
- WBP_Integrity_ActorCapture / WBP_Integrity_Interface

### Assets:
- SM_COS_IntegrityToolB (physical integrity tool mesh)
- SM_SafetySettingsKioskB (safety kiosk mesh)
- M_IntegrityPledgeIcon / M_IntegrityScreen / RT_IntegrityScreen
- Play_IntegrityTool_Reset (SFX)

### Badges:
- Mute badge (T_Badge_mute)
- Mature badge (T_A2RobotC_Badge_Mature)
- Deaf badge (T_Badge_Deaf)

---

## QUEST SYSTEM

### Quest Types:
- Red Coin Timed Quest (BP_RedCoinTimedQuest/Manager)
- Golf Holes Quest (BP_CompleteGolfHolesQuest)
- Corn Quest (BP_CornQuest)
- Scraprun Quests (BP_ScraprunQuests)
- Tackleball Quests (BP_TackleballQuests)
- Rookie Quests (BP_CompleteRookieQuests)
- Rock Wall Quest (LE_BP_RockWallQuestManager)

### Quest Ranks:
- Bronze, Silver, Gold (incomplete variants for each)

### Quest Glyphs (12 unique):
- Generic: 01-04, 07-10
- Specific: CLB_Intro, CLB_Pro, DribbleGolf, Golf, Nut, PKR_Climb, TKB_Player, TKB_Training

### Quest Kiosk:
- BP_UniversalQuestKiosk (modern quest kiosk)
- BP_DEPRECATED_QuestDisplayKiosk (old version)
- WBP_QuestKiosk / QuestEntry / QuestPage / QuestBeacon

### Quest Audio:
- Play_Quest_Kiosk_Found / Nearby_Loop (kiosk discovery)
- Play_Quest_MusicAndTickTocks (quest timer music)
- Play_Quest_RedCoinTimed_Collected / Complete / TickTock
- Play_Challenge_Start
- Quest_Music_Switch_Group variants (Normal, Urgent, Last 5-12 seconds, Fail, Success)

---

## TECH TREE

### Structure:
- DT_TechTreeLayoutData (layout)
- DT_TechTree_Graphs (progression graphs)
- DT_TechTree_FreeplayNodes / PVPNodes / SportsNodes / Winter25Nodes
- DT_TechTree_Rewards (unlock rewards)
- DA_TechTree_KeyComponents (key items)

### Key Tiers: T1, T2, T3, PVP
- Each has: Locked, Unlocked, Enabled states
- SM_TechTree_KeyNode_[Tier]_[State] meshes
- SM_TechTree_Key_T1/T2/T3/PVP (key items)

### Physical Location:
- TKB_UpgradeHive (main tech tree area)
- TKB_TechTree_Entrance / EastEntrance / Testing
- BP_TechTreeBoard / TechTreeComponent / TechTreeNodeActor / TechTreeSlotActor
- SM_TechTree_Display (display panel)
- SM_TechTree_UnlockingTool

---

## COMPLETE DATA TABLE LIST (29 tables)

### Item/Cosmetic Tables:
- DT_ItemBadgeMetadata
- DT_ItemCatalogMetadata
- DT_ItemChassisMetadata / ChassisEyesMetadata / ChassisPatternMetadata
- DT_ItemColorPresetMetadata
- DT_ItemHardCurrencyMetadata
- DT_ItemHeartBallColorPresetMetadata / HeartballMeshMetadata / HeartballPatternMetadata
- DT_ItemOnlineBundleMetadata
- DT_ItemTeamMetadata
- DT_ItemWearableMetadata / WearableSlotToSocket
- DT_CosmeticMaskMetaData / MaterialMetaData / MeshMetaData

### Progression Tables:
- DT_Quests
- DT_TechTreeLayoutData / Graphs / FreeplayNodes / PVPNodes / SportsNodes / Winter25Nodes / Rewards

### Character Tables:
- DT_FullHandPosesRobotD

### Other:
- DT_PSOCacheRegister
- DT_RichTextA / DT_RosterRichTextStyles
