--[[
  MurkyJourney - Core/Config.lua

  Tuning constants for the game. Everything in Core/ is plain Lua 5.1 and
  never touches the WoW API, so the engine can be simulated outside the game.

  Units: world pixels (the play field is FIELD_W x FIELD_H pixels at scale 1).
  World Y grows upward; y = 0 is the bottom of the snow ground.
  Times are in seconds, speeds in px/s, accelerations in px/s^2.
]]
local _, MJ = ...

MJ.Config = {
  -- Play field (logical size, independent of the UI scale)
  FIELD_W = 580,
  FIELD_H = 628,

  -- Simulation: fixed step for frame-rate independent physics
  STEP = 1 / 120,          -- physics step (s)
  MAX_FRAME = 0.25,        -- longest frame we simulate (avoids a spiral after a hitch)

  -- Physics
  -- Floaty arcs that are high enough to skip a target and long enough to cross
  -- the whole field in a single bounce when a target is on the other side.
  GRAVITY = 560,
  -- The height of every bounce (targets and whelps) is chosen so Murky
  -- can reach the JUMP_TARGETS-th target above it, but never the next one:
  -- skipping one target is possible, skipping two is not, however close the
  -- targets are. TARGET_BOUNCE_V is the strongest bounce allowed.
  JUMP_TARGETS = 2,
  JUMP_MARGIN = 22,        -- px Murky rises above the landing height of that target
  JUMP_CAP_MARGIN = 14,    -- and it always stays this far below touching the next one
  SIBLING_DY = 30,         -- targets less than this above the one hit do not count (fork siblings)
  TARGET_BOUNCE_V = 540,   -- strongest bounce (apex ~335 px)
  GROUND_HOP_V = 370,      -- jump from the ground (on click) before the first target
  MAX_FALL_V = 650,        -- terminal velocity
  -- Soft launch: a bounce does not set the vertical speed at once. It starts at
  -- LAUNCH_START of the bounce speed and ramps up to it over LAUNCH_TIME seconds
  -- (no gravity during the ramp), so Murky takes off smoothly instead of
  -- being shot up.
  LAUNCH_TIME = 0.18,
  LAUNCH_START = 0.3,
  -- Hang time at the top of every jump: while |vy| is below APEX_HANG_V gravity is
  -- scaled by APEX_HANG_GRAVITY, so Murky lingers before it starts to fall
  -- (~0.55 s around the apex instead of ~0.34 s).
  APEX_HANG_V = 110,
  APEX_HANG_GRAVITY = 0.45,
  -- Losing: Murky keeps falling all the way down to the start, speeding up.
  -- The fall takes FALL_TIME_BASE + height / FALL_TIME_PER_PX seconds, between
  -- FALL_TIME_MIN and FALL_TIME_MAX.
  FALL_TIME_BASE = 0.8,
  FALL_TIME_PER_PX = 12000,
  FALL_TIME_MIN = 0.9,
  FALL_TIME_MAX = 5,
  FALL_ZONE_FADE = 700,    -- on the way down each zone fades into the one below over this many px
  FALL_CAMERA = 0.45,      -- while falling Murky is kept at this fraction of the field
  -- The landing (seconds since it hit the ground): flat on it, pushing up, dizzy on
  -- its feet, then the run ends and Murky follows the mouse again.
  SPLAT_TIME = 0.55,
  PUSH_TIME = 0.9,
  LAND_TIME = 1.25,
  -- With Pepe along (engine.rescue) he catches Murky this high instead (px over the
  -- ground); seconds since then: a dip, a rebound, down on its feet, Pepe on its head.
  RESCUE_H = 120,
  RESCUE_DIP_H = 25,
  RESCUE_BOB_H = 70,
  RESCUE_DIP_TIME = 0.2,
  RESCUE_BOB_TIME = 0.55,
  RESCUE_DOWN_TIME = 1.45,
  RESCUE_TIME = 1.75,
  -- Once per run he also saves it from the first miss (engine.saving, seconds since
  -- then): Murky falls until SAVE_CATCH_TIME, a dip of SAVE_DIP_TIME, and up in
  -- SAVE_RISE_TIME to SAVE_OVER px over the second target above, where it jumps on.
  SAVE_CATCH_TIME = 0.45,
  SAVE_DIP_TIME = 0.2,
  SAVE_DIP_H = 24,
  SAVE_RISE_TIME = 1.15,
  SAVE_OVER = 34,
  SAVE_LEAVE_TIME = 1.3,   -- Pepe flying off afterwards
  -- And one of his feathers shows up every FEATHER_TARGETS targets hit
  -- (TEST_ZONE_TARGETS in test mode); each one is an extra jump.
  FEATHER_TARGETS = 200,
  FEATHER_BOX = 46,        -- hitbox: near is enough
  GROUND_Y = 45,           -- height of the snow surface in the world

  -- Horizontal control (Murky chases the cursor)
  FOLLOW_RATE = 3.0,       -- 1/s, how fast it closes the distance to the cursor (lower = smoother)
  MAX_SPEED_X = 347,       -- still enough to cross the field during one bounce

  -- Murky hitbox (centered on its position) and sprite
  MURKY_W = 17,
  MURKY_H = 20,
  MURKY_SPRITE = 39,      -- on-screen size of the 128x128 sprite
  MURKY_SPRITE_OFFSET_Y = 3,

  -- Camera
  CAMERA_BASE = 0.22,      -- the last target hit is kept at this fraction of the field height
  CAMERA_ANCHOR = 0.36,    -- before the first target, Murky is kept here
  CAMERA_FOLLOW = 3,       -- 1/s, smoothing
  CAMERA_TOP_MARGIN = 0.86,-- Murky never goes above this fraction of the field
  CAMERA_MAX_DROP = 0.22,  -- the camera may drop at most this fraction of the field below its highest point

  -- Targets (platforms)
  TARGET_W = 15,           -- hitbox at scale 1
  TARGET_H = 15,
  TARGET_SPRITE = 23,      -- sprite size at scale 1 (the circle fills ~2/3 of it)
  TARGET_SCALE_EASY = 1.0,
  TARGET_SCALE_HARD = 0.65,
  -- Vertical distance between targets. A bounce always reaches two of the
  -- largest gaps in a row, so you can skip a target (tests check it).
  TARGET_GAP_MIN = 58,
  TARGET_GAP_EASY = 88,    -- largest gap at the start...
  TARGET_GAP_HARD = 123,   -- ...and at full difficulty
  TARGET_DX_MIN_EASY = 60, -- minimum horizontal offset: you always have to steer
  TARGET_DX_MIN_HARD = 110,
  TARGET_SWAY_EASY = 4,    -- horizontal sway amplitude
  TARGET_SWAY_HARD = 14,
  TARGET_HIT_TIME = 0.35,  -- length of the hit animation
  TARGET_FORK_CHANCE = 0.14, -- chance of an optional extra target beside the main one
  REACH_SAFETY = 0.82,     -- fraction of the theoretical horizontal reach the generator uses
  SPAWN_AHEAD = 320,       -- targets exist up to this height above the top of the view
  -- Targets are recycled this far below the bottom of the view. It must be more
  -- than the camera can still drop (CAMERA_MAX_DROP * FIELD_H = 138 px), or a
  -- target Murky is falling onto could disappear.
  DESPAWN_BELOW = 220,
  DIFFICULTY_HEIGHT = 36000, -- height at which the difficulty reaches its maximum

  -- Placement patterns (see PlatformManager): relative weights at difficulty 0 and 1
  PATTERNS = {
    --         weightEasy weightHard  minLen maxLen
    scatter = { 1.0,       1.0,        3,     6 }, -- anywhere in the field
    zigzag  = { 0.5,       1.0,        3,     5 }, -- alternating sides
    stairs  = { 0.8,       0.5,        3,     6 }, -- short steps drifting one way
    wide    = { 0.12,      0.4,        1,     1 }, -- to the far side: a full-width arc
  },
  -- A wide jump is low, and the target after it is high: the bounce aims two
  -- targets up, so it is tall and long enough to cross the field.
  WIDE_GAP_MIN = 80,
  WIDE_GAP_MAX = 100,
  WIDE_NEXT_GAP_MIN = 135, -- smallest gap after a wide target (<= PlatformManager.MaxGap)

  -- Whelps: baby dragons, the x2 bonus
  WHELP_FPS = 9,           -- wing flap frames per second
  WHELP_FPS_HIT = 16,      -- faster flap when caught
  WHELP_W = 24,
  WHELP_H = 18,
  WHELP_SPRITE = 40,
  WHELP_MIN_TARGETS = 6,      -- no whelps until this many targets were hit
  WHELP_INTERVAL_MIN = 5,   -- seconds between whelps
  WHELP_INTERVAL_MAX = 9,
  WHELP_SPEED_MIN = 110,
  WHELP_SPEED_MAX = 175,
  WHELP_SPEED_HARD_BONUS = 70,
  WHELP_MAX_ACTIVE = 2,

  -- Zones: the background changes every ZONE_TARGETS targets. Each faction
  -- has its own route (the first zones differ, then they are shared).
  -- The ids map to textures and names in UI/Zones.lua.
  ZONE_TARGETS = 50,
  TEST_ZONE_TARGETS = 10,  -- test mode (Options > AddOns): a new zone every 10 targets
  ZONE_FADE_TIME = 1.6,    -- cross-fade between two zone skies (s)
  ZONE_ROUTES = {
    Alliance = { "elwynn", "westfall", "duskwood", "stranglethorn", "tanaris",
                 "ungoro", "burningsteppes", "winterspring", "plaguelands", "onyxia" },
    Horde = { "durotar", "barrens", "thousandneedles", "stranglethorn", "tanaris",
              "ungoro", "burningsteppes", "winterspring", "plaguelands", "onyxia" },
  },

  -- Story mode: one chapter per zone of the route. The path of a chapter has
  -- STORY_TARGETS targets (TEST_ZONE_TARGETS in test mode); the last one is
  -- the goal: Pepe's feather, or his cage in the last chapter.
  STORY_TARGETS = 200,
  -- A bit harder than Arcade: chapter n plays as if it started n times this
  -- high (px). Arcade reaches zone n + 1 about 4200 px higher than zone n, so a
  -- chapter starts harder than its zone in Arcade, and goes up from there.
  STORY_LEAD = 4700,
  GOAL_W = 30,             -- hitbox of the goal (it does not sway)
  GOAL_H = 30,
  FEATHER_SPRITE = 34,
  CAGE_SPRITE = 64,

  -- Score
  HIGH_SCORES_MAX = 10,      -- games kept in the High Scores list
  TARGET_POINTS_STEP = 10,   -- the n-th target is worth n * 10 points (like the original)
  PEARL_COST = 1000000,      -- points of the first pearl
  PEARL_COST_STEP = 250000,  -- each pearl costs this much more than the one before
  HEIGHT_UNIT = 32,        -- world pixels per displayed "yard"

  -- Murky animation
  -- A jump (seconds since the bounce): crouched on the target, stretched (longer when
  -- there is no somersault), and the somersault until JUMP_FLIP_TIME. Whelps always
  -- give a somersault, targets only now and then.
  JUMP_CROUCH_TIME = 0.08,
  JUMP_LEAP_TIME = 0.24,
  JUMP_LEAP_LONG = 0.42,
  JUMP_FLIP_TIME = 0.72,
  JUMP_FLIP_CHANCE = 0.05,
  RUN_ANIM_MIN_VX = 60,    -- horizontal speed that switches to the run cycle
  APEX_VY = 160,           -- |vy| below this shows the apex frame
  RUN_FPS_MIN = 3,         -- run cycle frames per second when it starts moving...
  RUN_FPS_MAX = 9,         -- ...and at full horizontal speed
  RUN_FPS_ACCEL = 2.5,     -- 1/s: how quickly the cycle speeds up / slows down (gradual)
  IDLE_BREATH_TIME = 0.7,  -- seconds per breathing frame while standing on the snow
  IDLE_BLINK_EVERY = 3.2,  -- a blink every few seconds...
  IDLE_BLINK_TIME = 0.14,  -- ...this long
}
