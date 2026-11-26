class_name WorldGen
extends RefCounted

const HOUSE_DOOR_SCRIPT := preload("res://scripts/house_door.gd")

# ================= Карта острова (як на згенерованому знімку) =================
# Карта 1400×1400 м: острів неправильної форми з бухтою на півдні,
# скелястими берегами та плавною мережею доріг (велике кільце, петлі, відгалуження).

# РОЗМІР КАРТИ: усе (берег, дороги, рельєф, межі, радар) масштабується пропорційно.
# 1.0 — оригінал. Було 0.6 → тепер 1.8: карта у 3 рази більша (по довжині й ширині).
const MAP_SCALE := 1.8
const MAP_SIZE := 1400.0 * MAP_SCALE
# Берег острова — координати в метрах світу.
const ISLAND_SHORE := 570.0
const ISLAND_WOBBLE := 78.0
const LAKE_CENTER := Vector2(0.0, 270.0)
const LAKE_RADIUS := Vector2(158.0, 54.0)
const LAKE_LEVEL := -1.55
const LAKE_DEPTH := 0.0
const WORLD_SCALE := MAP_SIZE / 640.0
const CELLS := 432              # клітинка землі ~5.8×5.8 м (карта втричі більша, а трикутників — лише ~5×)
static var HILL_HEIGHT := 0.9        # дрібні горбики
static var ROLL_HEIGHT := 2.0        # великі пологі пагорби
# Землю ріжемо на шматки 40×40 м: кожен шматок окремо отримує світло від найближчих ліхтарів
# (у мобільному рендері один об'єкт приймає лише ~8 джерел світла).
const CHUNKS := 12  # ОПТИМІЗАЦІЯ: 144 шматки ~210 м — те, що позаду камери, не малюється
const PLAY_LIMIT := 580.0 * MAP_SCALE       # квадратна межа; справжню межу задає берег (clamp_to_island)

# ---- Відкритий низький рельєф ----
const MOUNTAIN_START := 2000.0   # звідси починаються передгір'я (± хвилястість)
const MOUNTAIN_FULL := 2200.0    # тут уже вершини
const MOUNTAIN_HEIGHT := 0.0
const MOUNTAIN_WOBBLE := 0.0
const SNOW_LINE := 1000.0

# ---- Дальність промальовки (збільшено втричі) ----
const VIEW_DISTANCE := 3000.0    # камера, земля, море (було фактично ~1000 м через туман)
const FAR_DETAIL := 3600.0       # стіни, дахи, дороги (було 1200)
const NEAR_DETAIL := 600.0      # вікна, дошки, двері, колеса (було 200)

# ---- Дороги ----
const ROAD_WIDTH := 10.0
const ROAD_ACROSS := 4
const MAX_HOUSES := 65        # будинки з кімнатами (обмеження для телефонів)
const SAFE_RADIUS := 20.0      # центр карти (точка появи гравців) — без будинків і бочок
const RING := 520.0            # кільцева дорога вздовж підніжжя гір
# Контур і дороги перенесені зі згенерованого знімка острова (1 піксель ≈ 1 м).
# Північ — угорі карти (мінус Z).
const _ISLAND_POLY_SRC := [
	Vector2(-275.8, -474.2), Vector2(-288.2, -471.8), Vector2(-301.2, -468.8), Vector2(-314.6, -465.2), Vector2(-328.4, -461.2), Vector2(-342.6, -456.8),
	Vector2(-357.6, -451.5), Vector2(-373.2, -445.5), Vector2(-389.5, -438.8), Vector2(-406.5, -431.2), Vector2(-423.0, -423.0), Vector2(-439.0, -414.0),
	Vector2(-454.5, -404.2), Vector2(-469.5, -393.8), Vector2(-483.2, -383.4), Vector2(-495.8, -373.1), Vector2(-507.0, -363.0), Vector2(-517.0, -353.0),
	Vector2(-526.5, -343.4), Vector2(-535.5, -334.3), Vector2(-544.0, -325.6), Vector2(-552.0, -317.4), Vector2(-558.6, -308.7), Vector2(-563.9, -299.6),
	Vector2(-567.8, -290.0), Vector2(-570.2, -280.0), Vector2(-573.1, -269.4), Vector2(-576.4, -258.1), Vector2(-580.0, -246.2), Vector2(-584.0, -233.8),
	Vector2(-587.2, -221.6), Vector2(-589.8, -209.7), Vector2(-591.5, -198.1), Vector2(-592.5, -186.9), Vector2(-592.5, -175.6), Vector2(-591.5, -164.4),
	Vector2(-589.5, -153.1), Vector2(-586.5, -141.9), Vector2(-583.2, -130.6), Vector2(-579.8, -119.4), Vector2(-576.0, -108.1), Vector2(-572.0, -96.9),
	Vector2(-569.4, -85.0), Vector2(-568.1, -72.5), Vector2(-568.2, -59.4), Vector2(-569.8, -45.6), Vector2(-570.2, -31.9), Vector2(-569.8, -18.1),
	Vector2(-568.2, -4.4), Vector2(-565.8, 9.4), Vector2(-562.8, 23.4), Vector2(-559.2, 37.8), Vector2(-555.2, 52.5), Vector2(-550.8, 67.5),
	Vector2(-546.1, 82.2), Vector2(-541.4, 96.6), Vector2(-536.5, 110.6), Vector2(-531.5, 124.4), Vector2(-525.8, 137.5), Vector2(-519.2, 150.0),
	Vector2(-512.0, 161.9), Vector2(-504.0, 173.1), Vector2(-496.2, 184.4), Vector2(-488.8, 195.6), Vector2(-481.5, 206.9), Vector2(-474.5, 218.1),
	Vector2(-468.5, 229.4), Vector2(-463.5, 240.6), Vector2(-459.5, 251.9), Vector2(-456.5, 263.1), Vector2(-453.3, 273.8), Vector2(-449.9, 283.8),
	Vector2(-446.4, 293.1), Vector2(-442.6, 301.9), Vector2(-437.3, 309.1), Vector2(-430.4, 314.7), Vector2(-422.0, 318.8), Vector2(-412.0, 321.2),
	Vector2(-401.4, 322.5), Vector2(-390.1, 322.5), Vector2(-378.2, 321.2), Vector2(-365.8, 318.8), Vector2(-355.1, 315.0), Vector2(-346.4, 310.0),
	Vector2(-339.5, 303.8), Vector2(-334.5, 296.2), Vector2(-330.8, 288.4), Vector2(-328.2, 280.3), Vector2(-327.0, 271.9), Vector2(-327.0, 263.1),
	Vector2(-325.1, 254.4), Vector2(-321.4, 245.6), Vector2(-315.8, 236.9), Vector2(-308.2, 228.1), Vector2(-300.1, 220.0), Vector2(-291.4, 212.5),
	Vector2(-282.0, 205.6), Vector2(-272.0, 199.4), Vector2(-261.4, 193.8), Vector2(-250.1, 188.8), Vector2(-238.2, 184.4), Vector2(-225.8, 180.6),
	Vector2(-212.6, 178.8), Vector2(-198.9, 178.8), Vector2(-184.5, 180.6), Vector2(-169.5, 184.4), Vector2(-154.8, 188.9), Vector2(-140.4, 194.3),
	Vector2(-126.4, 200.5), Vector2(-112.6, 207.5), Vector2(-98.6, 214.0), Vector2(-84.2, 220.0), Vector2(-69.5, 225.5), Vector2(-54.5, 230.5),
	Vector2(-39.5, 235.5), Vector2(-24.5, 240.5), Vector2(-9.5, 245.5), Vector2(5.5, 250.5), Vector2(20.0, 256.4), Vector2(34.0, 263.1),
	Vector2(47.5, 270.8), Vector2(60.5, 279.2), Vector2(75.1, 288.6), Vector2(91.4, 298.9), Vector2(109.2, 310.0), Vector2(128.8, 322.0),
	Vector2(145.1, 332.8), Vector2(158.4, 342.2), Vector2(168.5, 350.5), Vector2(175.5, 357.5), Vector2(179.0, 363.8), Vector2(179.0, 369.4),
	Vector2(175.5, 374.4), Vector2(168.5, 378.6), Vector2(167.0, 383.7), Vector2(171.0, 389.6), Vector2(180.5, 396.2), Vector2(195.5, 403.8),
	Vector2(211.1, 411.6), Vector2(227.4, 419.7), Vector2(244.2, 428.1), Vector2(261.8, 436.9), Vector2(279.2, 445.3), Vector2(296.8, 453.4),
	Vector2(314.2, 461.2), Vector2(331.8, 468.8), Vector2(349.2, 476.2), Vector2(366.8, 483.8), Vector2(384.2, 491.2), Vector2(401.8, 498.8),
	Vector2(418.6, 504.7), Vector2(434.9, 509.1), Vector2(450.5, 511.9), Vector2(465.5, 513.1), Vector2(481.0, 513.0), Vector2(497.0, 511.5),
	Vector2(513.5, 508.6), Vector2(530.5, 504.4), Vector2(545.8, 497.6), Vector2(559.2, 488.2), Vector2(571.0, 476.2), Vector2(581.0, 461.8),
	Vector2(589.1, 446.2), Vector2(595.4, 429.6), Vector2(599.8, 411.9), Vector2(602.2, 393.1), Vector2(603.0, 375.3), Vector2(602.0, 358.4),
	Vector2(599.2, 342.5), Vector2(594.8, 327.5), Vector2(589.2, 312.5), Vector2(582.6, 297.5), Vector2(574.9, 282.5), Vector2(566.1, 267.5),
	Vector2(558.5, 252.2), Vector2(552.0, 236.6), Vector2(546.6, 220.6), Vector2(542.4, 204.4), Vector2(538.4, 187.8), Vector2(534.6, 170.9),
	Vector2(531.1, 153.8), Vector2(527.9, 136.2), Vector2(524.5, 118.8), Vector2(521.0, 101.2), Vector2(517.4, 83.8), Vector2(513.6, 66.2),
	Vector2(509.9, 49.1), Vector2(506.1, 32.2), Vector2(502.4, 15.6), Vector2(498.6, -0.6), Vector2(494.6, -15.9), Vector2(490.2, -30.3),
	Vector2(485.5, -43.8), Vector2(480.5, -56.2), Vector2(474.6, -67.2), Vector2(467.7, -76.6), Vector2(459.9, -84.4), Vector2(451.1, -90.6),
	Vector2(443.6, -97.5), Vector2(437.4, -105.0), Vector2(432.4, -113.1), Vector2(428.6, -121.9), Vector2(427.1, -130.6), Vector2(427.7, -139.4),
	Vector2(430.5, -148.1), Vector2(435.5, -156.9), Vector2(442.1, -164.7), Vector2(450.2, -171.6), Vector2(459.9, -177.5), Vector2(471.1, -182.5),
	Vector2(482.1, -187.5), Vector2(492.7, -192.5), Vector2(503.0, -197.5), Vector2(513.0, -202.5), Vector2(522.7, -208.4), Vector2(532.1, -215.3),
	Vector2(541.1, -223.1), Vector2(549.9, -231.9), Vector2(558.0, -241.2), Vector2(565.5, -251.2), Vector2(572.4, -261.9), Vector2(578.6, -273.1),
	Vector2(583.6, -284.4), Vector2(587.4, -295.6), Vector2(589.9, -306.9), Vector2(591.1, -318.1), Vector2(590.5, -329.1), Vector2(588.0, -339.7),
	Vector2(583.6, -350.0), Vector2(577.4, -360.0), Vector2(570.8, -369.4), Vector2(563.9, -378.1), Vector2(556.8, -386.2), Vector2(549.2, -393.8),
	Vector2(540.5, -400.3), Vector2(530.5, -405.9), Vector2(519.2, -410.6), Vector2(506.8, -414.4), Vector2(493.9, -417.5), Vector2(480.8, -420.0),
	Vector2(467.4, -421.9), Vector2(453.6, -423.1), Vector2(439.9, -425.0), Vector2(426.1, -427.5), Vector2(412.4, -430.6), Vector2(398.6, -434.4),
	Vector2(385.2, -438.8), Vector2(372.1, -443.8), Vector2(359.2, -449.4), Vector2(346.8, -455.6), Vector2(333.9, -462.2), Vector2(320.8, -469.1),
	Vector2(307.4, -476.2), Vector2(293.6, -483.8), Vector2(279.9, -490.4), Vector2(266.1, -496.3), Vector2(252.4, -501.4), Vector2(238.6, -505.6),
	Vector2(224.9, -509.0), Vector2(211.1, -511.5), Vector2(197.4, -513.1), Vector2(183.6, -513.9), Vector2(170.6, -513.6), Vector2(158.4, -512.4),
	Vector2(146.9, -510.1), Vector2(136.1, -506.9), Vector2(126.4, -502.4), Vector2(117.6, -496.8), Vector2(109.9, -490.0), Vector2(103.1, -482.0),
	Vector2(95.9, -474.1), Vector2(88.1, -466.4), Vector2(79.9, -458.8), Vector2(71.1, -451.2), Vector2(61.8, -443.4), Vector2(51.8, -435.3),
	Vector2(41.1, -426.9), Vector2(29.9, -418.1), Vector2(18.3, -411.4), Vector2(6.4, -406.6), Vector2(-5.8, -403.9), Vector2(-18.2, -403.1),
	Vector2(-31.7, -403.4), Vector2(-46.1, -404.6), Vector2(-61.4, -406.9), Vector2(-77.6, -410.1), Vector2(-92.8, -414.2), Vector2(-106.9, -419.2),
	Vector2(-120.0, -425.1), Vector2(-132.0, -431.9), Vector2(-144.4, -438.6), Vector2(-157.1, -445.2), Vector2(-170.2, -451.8), Vector2(-183.8, -458.2),
	Vector2(-197.2, -463.8), Vector2(-210.6, -468.2), Vector2(-223.9, -471.8), Vector2(-237.1, -474.2), Vector2(-250.2, -475.5), Vector2(-263.1, -475.5),
]
const _ROADS_SRC := [
	[Vector2(-432.0, -222.0), Vector2(-444.0, -234.6)],
	[Vector2(-444.0, -234.6), Vector2(-460.5, -252.4)],
	[Vector2(-460.5, -252.4), Vector2(-472.0, -270.0)],
	[Vector2(-472.0, -270.0), Vector2(-475.1, -292.4)],
	[Vector2(-475.1, -292.4), Vector2(-467.0, -315.0)],
	[Vector2(-467.0, -315.0), Vector2(-454.6, -331.7)],
	[Vector2(-454.6, -331.7), Vector2(-437.2, -348.9)],
	[Vector2(-437.2, -348.9), Vector2(-417.0, -365.0)],
	[Vector2(-417.0, -365.0), Vector2(-400.2, -376.4)],
	[Vector2(-400.2, -376.4), Vector2(-381.7, -387.4)],
	[Vector2(-381.7, -387.4), Vector2(-362.0, -397.2)],
	[Vector2(-362.0, -397.2), Vector2(-342.0, -405.0)],
	[Vector2(-342.0, -405.0), Vector2(-321.2, -410.6)],
	[Vector2(-321.2, -410.6), Vector2(-299.5, -414.4)],
	[Vector2(-299.5, -414.4), Vector2(-277.8, -416.5)],
	[Vector2(-277.8, -416.5), Vector2(-257.0, -417.0)],
	[Vector2(-257.0, -417.0), Vector2(-229.6, -415.1)],
	[Vector2(-229.6, -415.1), Vector2(-203.3, -410.4)],
	[Vector2(-203.3, -410.4), Vector2(-182.0, -403.0)],
	[Vector2(-182.0, -403.0), Vector2(-161.8, -386.6)],
	[Vector2(-161.8, -386.6), Vector2(-152.0, -365.0)],
	[Vector2(-152.0, -365.0), Vector2(-152.1, -338.2)],
	[Vector2(-152.1, -338.2), Vector2(-160.0, -310.0)],
	[Vector2(-160.0, -310.0), Vector2(-177.1, -282.3)],
	[Vector2(-177.1, -282.3), Vector2(-192.0, -260.0)],
	[Vector2(-192.0, -260.0), Vector2(-182.0, -248.0)],
	[Vector2(-432.0, -222.0), Vector2(-414.8, -232.2)],
	[Vector2(-414.8, -232.2), Vector2(-393.9, -242.0)],
	[Vector2(-393.9, -242.0), Vector2(-370.0, -250.0)],
	[Vector2(-370.0, -250.0), Vector2(-350.1, -254.7)],
	[Vector2(-350.1, -254.7), Vector2(-328.4, -258.6)],
	[Vector2(-328.4, -258.6), Vector2(-305.5, -261.2)],
	[Vector2(-305.5, -261.2), Vector2(-282.0, -262.0)],
	[Vector2(-282.0, -262.0), Vector2(-257.4, -260.5)],
	[Vector2(-257.4, -260.5), Vector2(-231.5, -257.0)],
	[Vector2(-231.5, -257.0), Vector2(-205.9, -252.5)],
	[Vector2(-205.9, -252.5), Vector2(-182.0, -248.0)],
	[Vector2(-182.0, -248.0), Vector2(-153.9, -241.3)],
	[Vector2(-153.9, -241.3), Vector2(-128.1, -234.0)],
	[Vector2(-128.1, -234.0), Vector2(-102.0, -228.0)],
	[Vector2(-102.0, -228.0), Vector2(-74.7, -223.6)],
	[Vector2(-74.7, -223.6), Vector2(-47.3, -220.5)],
	[Vector2(-47.3, -220.5), Vector2(-20.0, -220.0)],
	[Vector2(-20.0, -220.0), Vector2(6.5, -222.6)],
	[Vector2(6.5, -222.6), Vector2(32.8, -227.7)],
	[Vector2(32.8, -227.7), Vector2(60.0, -235.0)],
	[Vector2(60.0, -235.0), Vector2(81.2, -242.5)],
	[Vector2(81.2, -242.5), Vector2(102.8, -251.7)],
	[Vector2(102.8, -251.7), Vector2(125.0, -261.3)],
	[Vector2(125.0, -261.3), Vector2(148.0, -270.0)],
	[Vector2(148.0, -270.0), Vector2(173.2, -278.4)],
	[Vector2(173.2, -278.4), Vector2(200.1, -286.8)],
	[Vector2(200.1, -286.8), Vector2(225.9, -293.8)],
	[Vector2(225.9, -293.8), Vector2(248.0, -298.0)],
	[Vector2(248.0, -298.0), Vector2(280.1, -296.6)],
	[Vector2(280.1, -296.6), Vector2(303.0, -288.0)],
	[Vector2(303.0, -288.0), Vector2(319.1, -275.1)],
	[Vector2(319.1, -275.1), Vector2(330.0, -258.0)],
	[Vector2(330.0, -258.0), Vector2(337.9, -238.7)],
	[Vector2(337.9, -238.7), Vector2(343.0, -215.0)],
	[Vector2(343.0, -215.0), Vector2(344.7, -194.9)],
	[Vector2(344.7, -194.9), Vector2(345.5, -172.3)],
	[Vector2(345.5, -172.3), Vector2(348.0, -150.0)],
	[Vector2(348.0, -150.0), Vector2(352.8, -129.3)],
	[Vector2(352.8, -129.3), Vector2(359.3, -109.0)],
	[Vector2(359.3, -109.0), Vector2(368.0, -88.0)],
	[Vector2(368.0, -88.0), Vector2(380.6, -65.9)],
	[Vector2(380.6, -65.9), Vector2(395.4, -43.0)],
	[Vector2(395.4, -43.0), Vector2(408.0, -20.0)],
	[Vector2(408.0, -20.0), Vector2(417.1, 3.1)],
	[Vector2(417.1, 3.1), Vector2(423.9, 26.4)],
	[Vector2(423.9, 26.4), Vector2(428.0, 50.0)],
	[Vector2(428.0, 50.0), Vector2(429.4, 74.9)],
	[Vector2(429.4, 74.9), Vector2(428.0, 100.1)],
	[Vector2(428.0, 100.1), Vector2(423.0, 122.0)],
	[Vector2(423.0, 122.0), Vector2(408.4, 147.6)],
	[Vector2(408.4, 147.6), Vector2(386.0, 165.0)],
	[Vector2(386.0, 165.0), Vector2(366.1, 170.5)],
	[Vector2(366.1, 170.5), Vector2(342.7, 172.0)],
	[Vector2(342.7, 172.0), Vector2(318.0, 172.0)],
	[Vector2(318.0, 172.0), Vector2(292.2, 171.3)],
	[Vector2(292.2, 171.3), Vector2(265.1, 169.1)],
	[Vector2(265.1, 169.1), Vector2(238.0, 166.0)],
	[Vector2(238.0, 166.0), Vector2(210.6, 161.8)],
	[Vector2(210.6, 161.8), Vector2(183.2, 156.7)],
	[Vector2(183.2, 156.7), Vector2(158.0, 152.0)],
	[Vector2(158.0, 152.0), Vector2(137.3, 149.1)],
	[Vector2(137.3, 149.1), Vector2(118.7, 146.7)],
	[Vector2(118.7, 146.7), Vector2(98.0, 142.0)],
	[Vector2(98.0, 142.0), Vector2(79.9, 135.7)],
	[Vector2(79.9, 135.7), Vector2(60.5, 127.6)],
	[Vector2(60.5, 127.6), Vector2(39.9, 119.3)],
	[Vector2(39.9, 119.3), Vector2(18.0, 112.0)],
	[Vector2(18.0, 112.0), Vector2(-5.6, 106.3)],
	[Vector2(-5.6, 106.3), Vector2(-30.8, 101.4)],
	[Vector2(-30.8, 101.4), Vector2(-56.5, 96.8)],
	[Vector2(-56.5, 96.8), Vector2(-82.0, 92.0)],
	[Vector2(-82.0, 92.0), Vector2(-107.0, 86.4)],
	[Vector2(-107.0, 86.4), Vector2(-132.0, 80.5)],
	[Vector2(-132.0, 80.5), Vector2(-157.0, 75.3)],
	[Vector2(-157.0, 75.3), Vector2(-182.0, 72.0)],
	[Vector2(-182.0, 72.0), Vector2(-207.5, 71.1)],
	[Vector2(-207.5, 71.1), Vector2(-233.4, 71.9)],
	[Vector2(-233.4, 71.9), Vector2(-258.5, 73.7)],
	[Vector2(-258.5, 73.7), Vector2(-282.0, 76.0)],
	[Vector2(-282.0, 76.0), Vector2(-310.0, 81.1)],
	[Vector2(-310.0, 81.1), Vector2(-335.6, 87.3)],
	[Vector2(-335.6, 87.3), Vector2(-360.0, 90.0)],
	[Vector2(-360.0, 90.0), Vector2(-384.1, 87.6)],
	[Vector2(-384.1, 87.6), Vector2(-407.1, 81.6)],
	[Vector2(-407.1, 81.6), Vector2(-427.0, 72.0)],
	[Vector2(-427.0, 72.0), Vector2(-443.3, 58.9)],
	[Vector2(-443.3, 58.9), Vector2(-456.5, 42.2)],
	[Vector2(-456.5, 42.2), Vector2(-467.0, 22.0)],
	[Vector2(-467.0, 22.0), Vector2(-474.6, -3.0)],
	[Vector2(-474.6, -3.0), Vector2(-479.4, -31.6)],
	[Vector2(-479.4, -31.6), Vector2(-482.0, -60.0)],
	[Vector2(-482.0, -60.0), Vector2(-482.3, -87.9)],
	[Vector2(-482.3, -87.9), Vector2(-480.3, -115.6)],
	[Vector2(-480.3, -115.6), Vector2(-477.0, -140.0)],
	[Vector2(-477.0, -140.0), Vector2(-469.9, -168.0)],
	[Vector2(-469.9, -168.0), Vector2(-460.0, -190.0)],
	[Vector2(-460.0, -190.0), Vector2(-448.8, -207.4)],
	[Vector2(-448.8, -207.4), Vector2(-432.0, -222.0)],
	[Vector2(-427.0, -205.0), Vector2(-411.5, -190.1)],
	[Vector2(-411.5, -190.1), Vector2(-390.0, -168.0)],
	[Vector2(-390.0, -168.0), Vector2(-374.6, -149.4)],
	[Vector2(-374.6, -149.4), Vector2(-358.0, -128.4)],
	[Vector2(-358.0, -128.4), Vector2(-342.0, -110.0)],
	[Vector2(-342.0, -110.0), Vector2(-323.5, -88.7)],
	[Vector2(-323.5, -88.7), Vector2(-300.0, -75.0)],
	[Vector2(-300.0, -75.0), Vector2(-281.0, -72.2)],
	[Vector2(-281.0, -72.2), Vector2(-258.4, -71.8)],
	[Vector2(-258.4, -71.8), Vector2(-234.5, -73.8)],
	[Vector2(-234.5, -73.8), Vector2(-212.0, -78.0)],
	[Vector2(-212.0, -78.0), Vector2(-191.2, -85.8)],
	[Vector2(-191.2, -85.8), Vector2(-171.0, -96.8)],
	[Vector2(-171.0, -96.8), Vector2(-151.2, -108.4)],
	[Vector2(-151.2, -108.4), Vector2(-132.0, -118.0)],
	[Vector2(-132.0, -118.0), Vector2(-106.2, -127.9)],
	[Vector2(-106.2, -127.9), Vector2(-81.3, -135.9)],
	[Vector2(-81.3, -135.9), Vector2(-60.0, -140.0)],
	[Vector2(-60.0, -140.0), Vector2(-38.6, -138.1)],
	[Vector2(-38.6, -138.1), Vector2(-20.0, -128.0)],
	[Vector2(-20.0, -128.0), Vector2(-4.4, -115.3)],
	[Vector2(-4.4, -115.3), Vector2(12.2, -99.1)],
	[Vector2(12.2, -99.1), Vector2(30.0, -85.0)],
	[Vector2(30.0, -85.0), Vector2(47.8, -73.9)],
	[Vector2(47.8, -73.9), Vector2(66.7, -64.8)],
	[Vector2(66.7, -64.8), Vector2(90.0, -60.0)],
	[Vector2(90.0, -60.0), Vector2(112.2, -61.4)],
	[Vector2(112.2, -61.4), Vector2(137.6, -66.3)],
	[Vector2(137.6, -66.3), Vector2(164.2, -71.6)],
	[Vector2(164.2, -71.6), Vector2(190.0, -74.0)],
	[Vector2(190.0, -74.0), Vector2(216.9, -72.1)],
	[Vector2(216.9, -72.1), Vector2(245.2, -67.9)],
	[Vector2(245.2, -67.9), Vector2(270.4, -63.2)],
	[Vector2(270.4, -63.2), Vector2(288.0, -60.0)],
	[Vector2(288.0, -60.0), Vector2(294.5, -44.4)],
	[Vector2(294.5, -44.4), Vector2(303.5, -22.2)],
	[Vector2(303.5, -22.2), Vector2(311.0, 0.0)],
	[Vector2(311.0, 0.0), Vector2(315.6, 18.9)],
	[Vector2(315.6, 18.9), Vector2(318.7, 37.8)],
	[Vector2(318.7, 37.8), Vector2(320.0, 60.0)],
	[Vector2(320.0, 60.0), Vector2(319.2, 82.5)],
	[Vector2(319.2, 82.5), Vector2(317.1, 108.8)],
	[Vector2(317.1, 108.8), Vector2(314.6, 133.1)],
	[Vector2(314.6, 133.1), Vector2(313.0, 150.0)],
	[Vector2(288.0, -60.0), Vector2(306.9, -78.1)],
	[Vector2(306.9, -78.1), Vector2(328.0, -100.0)],
	[Vector2(328.0, -100.0), Vector2(346.0, -130.0)],
	[Vector2(-60.0, -140.0), Vector2(-46.9, -157.5)],
	[Vector2(-46.9, -157.5), Vector2(-32.0, -180.0)],
	[Vector2(-32.0, -180.0), Vector2(-23.2, -202.5)],
	[Vector2(-23.2, -202.5), Vector2(-18.0, -220.0)],
	[Vector2(190.0, -74.0), Vector2(194.5, -91.7)],
	[Vector2(194.5, -91.7), Vector2(201.0, -117.0)],
	[Vector2(201.0, -117.0), Vector2(208.5, -146.0)],
	[Vector2(208.5, -146.0), Vector2(216.0, -175.0)],
	[Vector2(216.0, -175.0), Vector2(222.5, -199.7)],
	[Vector2(222.5, -199.7), Vector2(229.9, -227.4)],
	[Vector2(229.9, -227.4), Vector2(237.2, -254.7)],
	[Vector2(237.2, -254.7), Vector2(243.6, -278.4)],
	[Vector2(243.6, -278.4), Vector2(248.0, -295.0)],
	[Vector2(336.0, -255.0), Vector2(351.2, -259.4)],
	[Vector2(351.2, -259.4), Vector2(373.2, -265.6)],
	[Vector2(373.2, -265.6), Vector2(397.1, -273.3)],
	[Vector2(397.1, -273.3), Vector2(418.0, -282.0)],
	[Vector2(418.0, -282.0), Vector2(439.8, -296.2)],
	[Vector2(439.8, -296.2), Vector2(459.2, -312.5)],
	[Vector2(459.2, -312.5), Vector2(478.0, -328.0)],
	[Vector2(478.0, -328.0), Vector2(498.7, -343.0)],
	[Vector2(498.7, -343.0), Vector2(518.9, -357.1)],
	[Vector2(518.9, -357.1), Vector2(533.0, -367.0)],
	[Vector2(-342.0, 92.0), Vector2(-343.5, 109.6)],
	[Vector2(-343.5, 109.6), Vector2(-345.8, 134.7)],
	[Vector2(-345.8, 134.7), Vector2(-349.0, 160.0)],
	[Vector2(-349.0, 160.0), Vector2(-354.0, 185.8)],
	[Vector2(-354.0, 185.8), Vector2(-359.8, 211.8)],
	[Vector2(-359.8, 211.8), Vector2(-364.0, 230.0)],
	[Vector2(-284.0, 80.0), Vector2(-295.8, 93.9)],
	[Vector2(-295.8, 93.9), Vector2(-312.4, 113.9)],
	[Vector2(-312.4, 113.9), Vector2(-327.0, 135.0)],
	[Vector2(-327.0, 135.0), Vector2(-337.6, 158.3)],
	[Vector2(-337.6, 158.3), Vector2(-346.2, 182.8)],
	[Vector2(-346.2, 182.8), Vector2(-352.0, 200.0)],
	[Vector2(386.0, 165.0), Vector2(395.6, 189.0)],
	[Vector2(395.6, 189.0), Vector2(410.0, 218.0)],
	[Vector2(410.0, 218.0), Vector2(427.4, 240.7)],
	[Vector2(427.4, 240.7), Vector2(448.0, 258.0)],
	[Vector2(448.0, 258.0), Vector2(473.0, 264.1)],
	[Vector2(473.0, 264.1), Vector2(498.0, 268.0)],
	[Vector2(498.0, 268.0), Vector2(519.4, 275.9)],
	[Vector2(519.4, 275.9), Vector2(536.0, 290.0)],
	[Vector2(536.0, 290.0), Vector2(543.4, 307.5)],
	[Vector2(543.4, 307.5), Vector2(547.9, 329.2)],
	[Vector2(547.9, 329.2), Vector2(548.0, 350.0)],
	[Vector2(548.0, 350.0), Vector2(538.0, 378.5)],
	[Vector2(538.0, 378.5), Vector2(520.0, 402.0)],
	[Vector2(520.0, 402.0), Vector2(492.2, 415.2)],
	[Vector2(492.2, 415.2), Vector2(468.0, 422.0)],
	[Vector2(448.0, 258.0), Vector2(424.8, 270.2)],
	[Vector2(424.8, 270.2), Vector2(398.0, 290.0)],
	[Vector2(398.0, 290.0), Vector2(384.2, 308.7)],
	[Vector2(384.2, 308.7), Vector2(372.9, 330.4)],
	[Vector2(372.9, 330.4), Vector2(370.0, 350.0)],
	[Vector2(370.0, 350.0), Vector2(380.3, 365.1)],
	[Vector2(380.3, 365.1), Vector2(399.0, 378.0)],
	[Vector2(399.0, 378.0), Vector2(418.0, 390.0)],
	[Vector2(418.0, 390.0), Vector2(446.0, 408.5)],
	[Vector2(446.0, 408.5), Vector2(468.0, 422.0)],
	[Vector2(98.0, 142.0), Vector2(92.2, 167.9)],
	[Vector2(92.2, 167.9), Vector2(88.0, 200.0)],
	[Vector2(88.0, 200.0), Vector2(89.4, 225.6)],
	[Vector2(89.4, 225.6), Vector2(100.0, 250.0)],
	[Vector2(100.0, 250.0), Vector2(117.5, 266.7)],
	[Vector2(117.5, 266.7), Vector2(140.7, 283.3)],
	[Vector2(140.7, 283.3), Vector2(163.0, 298.0)],
	[Vector2(163.0, 298.0), Vector2(181.0, 310.5)],
	[Vector2(181.0, 310.5), Vector2(198.1, 321.2)],
	[Vector2(198.1, 321.2), Vector2(218.0, 330.0)],
	[Vector2(218.0, 330.0), Vector2(243.1, 336.6)],
	[Vector2(243.1, 336.6), Vector2(271.0, 341.4)],
	[Vector2(271.0, 341.4), Vector2(298.0, 345.0)],
	[Vector2(298.0, 345.0), Vector2(325.3, 347.6)],
	[Vector2(325.3, 347.6), Vector2(351.6, 349.1)],
	[Vector2(351.6, 349.1), Vector2(370.0, 350.0)],
]

# Берег і дороги в масштабі MAP_SCALE.
static var ISLAND_POLY: Array = _scaled_poly()
static var ROADS: Array = _scaled_roads()

# Підставляє берег і дороги з редактора (вузол Map у res://game.tscn).
# poly — точки берега (Vector2 x,z), roads — масив пар [Vector2, Vector2].
static func set_map(poly: Array, roads: Array) -> void:
	if poly.size() >= 3:
		ISLAND_POLY = poly
	ROADS = roads
	_sdf_n = 0
	_rgrid_n = 0
	_hcache_seed = -2147483648

static func rebuild_grid(layout: Dictionary) -> void:
	_build_grid(layout)

static func _scaled_poly() -> Array:
	var out := []
	for p in _ISLAND_POLY_SRC:
		out.append(p * MAP_SCALE)
	return out

static func _scaled_roads() -> Array:
	var out := []
	for r in _ROADS_SRC:
		out.append([r[0] * MAP_SCALE, r[1] * MAP_SCALE])
	return out

# ---- Старі параметри поселень (не використовуються на чистій карті) ----
const VILLAGES := [
	[Vector2(0.0, 0.0), 95.0 * WORLD_SCALE, 68],        # центральне місто
	[Vector2(150.0 * WORLD_SCALE, 150.0 * WORLD_SCALE), 55.0 * WORLD_SCALE, 22],
	[Vector2(-150.0 * WORLD_SCALE, -150.0 * WORLD_SCALE), 55.0 * WORLD_SCALE, 22],
	[Vector2(-150.0 * WORLD_SCALE, 150.0 * WORLD_SCALE), 48.0 * WORLD_SCALE, 16],
	[Vector2(150.0 * WORLD_SCALE, -150.0 * WORLD_SCALE), 48.0 * WORLD_SCALE, 16],
	[Vector2(-200.0 * WORLD_SCALE, 0.0), 32.0 * WORLD_SCALE, 9],      # хутори на кільцевій
	[Vector2(200.0 * WORLD_SCALE, 0.0), 32.0 * WORLD_SCALE, 9],
	[Vector2(0.0, 200.0 * WORLD_SCALE), 32.0 * WORLD_SCALE, 9],
	[Vector2(0.0, -200.0 * WORLD_SCALE), 32.0 * WORLD_SCALE, 9],
]
const FARM_COUNT := 24         # окремі хати при дорогах серед полів
const CAR_COUNT := 90
const BARREL_COUNT := 140
const BARREL_MAX := 190
const LAMP_SPACING := 30.0

# Сітка для швидкої перевірки «чи вільне місце» (об'єктів тепер сотні).
const GRID_CELL := 16.0
const GRID_PAD := 3.0

static func make_noise(seed_value: int) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 0.00823 / MAP_SCALE # горбики теж зменшуються пропорційно
	noise.fractal_octaves = 3
	noise.fractal_gain = 0.5
	return noise

# ---- Берег за контуром ISLAND_POLY ----
# Один раз будуємо сітку відстаней до берега (10 м), далі — швидке читання з неї.
# Плюс — усередині острова (метри до берега), мінус — у морі.
const SDF_STEP := 12.0  # фіксований крок — берег великої карти лишається чітким
const SDF_HALF := 720.0 * MAP_SCALE
const SDF_BAND := 40.0 * MAP_SCALE
static var _sdf := PackedFloat32Array()
static var _sdf_n := 0

static func _build_sdf() -> void:
	var n := int(SDF_HALF * 2.0 / SDF_STEP) + 1
	var dist := PackedFloat32Array()
	dist.resize(n * n)
	dist.fill(1.0e9)
	var cnt := ISLAND_POLY.size()
	# Точна відстань біля кожного відрізка берега.
	for i in cnt:
		var a: Vector2 = ISLAND_POLY[i]
		var b: Vector2 = ISLAND_POLY[(i + 1) % cnt]
		var x0 := maxi(0, int(floor((minf(a.x, b.x) - SDF_BAND + SDF_HALF) / SDF_STEP)))
		var x1 := mini(n - 1, int(ceil((maxf(a.x, b.x) + SDF_BAND + SDF_HALF) / SDF_STEP)))
		var z0 := maxi(0, int(floor((minf(a.y, b.y) - SDF_BAND + SDF_HALF) / SDF_STEP)))
		var z1 := mini(n - 1, int(ceil((maxf(a.y, b.y) + SDF_BAND + SDF_HALF) / SDF_STEP)))
		for gz in range(z0, z1 + 1):
			for gx in range(x0, x1 + 1):
				var p := Vector2(-SDF_HALF + gx * SDF_STEP, -SDF_HALF + gz * SDF_STEP)
				var d := dist_to_segment(p, a, b)
				var k := gz * n + gx
				if d < dist[k]:
					dist[k] = d
	# Розносимо відстань на всю сітку (два проходи).
	var d1 := SDF_STEP
	var d2 := SDF_STEP * 1.4142136
	for gz in n:
		for gx in n:
			var k := gz * n + gx
			var v := dist[k]
			if gx > 0:
				v = minf(v, dist[k - 1] + d1)
			if gz > 0:
				v = minf(v, dist[k - n] + d1)
				if gx > 0:
					v = minf(v, dist[k - n - 1] + d2)
				if gx < n - 1:
					v = minf(v, dist[k - n + 1] + d2)
			dist[k] = v
	for gz in range(n - 1, -1, -1):
		for gx in range(n - 1, -1, -1):
			var k := gz * n + gx
			var v := dist[k]
			if gx < n - 1:
				v = minf(v, dist[k + 1] + d1)
			if gz < n - 1:
				v = minf(v, dist[k + n] + d1)
				if gx < n - 1:
					v = minf(v, dist[k + n + 1] + d2)
				if gx > 0:
					v = minf(v, dist[k + n - 1] + d2)
			dist[k] = v
	# Знак: рядок за рядком рахуємо перетини з контуром (усередині — плюс).
	for gz in n:
		var z := -SDF_HALF + gz * SDF_STEP
		var xs: Array[float] = []
		for i in cnt:
			var a: Vector2 = ISLAND_POLY[i]
			var b: Vector2 = ISLAND_POLY[(i + 1) % cnt]
			if (a.y > z) != (b.y > z):
				xs.append(a.x + (z - a.y) / (b.y - a.y) * (b.x - a.x))
		xs.sort()
		var ptr := 0
		for gx in n:
			var x := -SDF_HALF + gx * SDF_STEP
			while ptr < xs.size() and xs[ptr] < x:
				ptr += 1
			if ptr % 2 == 0:
				dist[gz * n + gx] = -dist[gz * n + gx]
	_sdf = dist
	_sdf_n = n

# Відстань до берега в метрах: плюс — на суші, мінус — у морі.
static func coast_distance(x: float, z: float) -> float:
	if _sdf_n == 0:
		_build_sdf()
	var gx := clampf((x + SDF_HALF) / SDF_STEP, 0.0, float(_sdf_n) - 1.001)
	var gz := clampf((z + SDF_HALF) / SDF_STEP, 0.0, float(_sdf_n) - 1.001)
	var ix := int(gx)
	var iz := int(gz)
	var fx := gx - ix
	var fz := gz - iz
	var k := iz * _sdf_n + ix
	var top := lerpf(_sdf[k], _sdf[k + 1], fx)
	var bottom := lerpf(_sdf[k + _sdf_n], _sdf[k + _sdf_n + 1], fx)
	return lerpf(top, bottom, fz)

# Дрібна нерівність берегової лінії (±9 м), щоб берег не був надто гладким.
static func _coast_detail(noise: FastNoiseLite, x: float, z: float) -> float:
	return noise.get_noise_2d(x * 0.035 / MAP_SCALE + 177.0, z * 0.035 / MAP_SCALE - 91.0) * 9.0 * MAP_SCALE

# Глибина всередину острова з урахуванням нерівності берега.
static func island_depth(noise: FastNoiseLite, x: float, z: float) -> float:
	return coast_distance(x, z) + _coast_detail(noise, x, z)

static func _edge_distance(x: float, z: float) -> float:
	return Vector2(x, z).length()

static func _inside_island(noise: FastNoiseLite, x: float, z: float, margin: float = 0.0) -> bool:
	return island_depth(noise, x, z) >= margin

# Не випускаємо гравця/машину в море: відштовхуємо від берега всередину острова.
static func clamp_to_island(x: float, z: float, margin: float = 8.0) -> Vector2:
	var p := Vector2(x, z)
	var need := 30.0 * MAP_SCALE + margin
	for _i in 8:
		var d := coast_distance(p.x, p.y)
		if d >= need:
			break
		var g := Vector2(
			coast_distance(p.x + 2.0, p.y) - coast_distance(p.x - 2.0, p.y),
			coast_distance(p.x, p.y + 2.0) - coast_distance(p.x, p.y - 2.0)
		)
		if g.length_squared() < 0.000001:
			g = -p
		if g.length_squared() < 0.000001:
			break
		p += g.normalized() * (need - d + 0.5)
	return p

# 0 — рівнина, 1 — самі гори.
static func mountain_factor(noise: FastNoiseLite, x: float, z: float) -> float:
	var wobble := noise.get_noise_2d(x * 0.35 + 913.0, z * 0.35 - 417.0) * MOUNTAIN_WOBBLE
	return smoothstep(MOUNTAIN_START + wobble, MOUNTAIN_FULL, _edge_distance(x, z))

static func _lake_factor(_x: float, _z: float) -> float:
	return 0.0

static func _inside_lake(_x: float, _z: float) -> bool:
	return false

static func _build_water_disk(center: Vector2, radius: Vector2, level: float, material: Material, name: String) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments := 96
	var center3 := Vector3(center.x, level, center.y)
	for i in range(segments):
		var a0 := TAU * float(i) / float(segments)
		var a1 := TAU * float(i + 1) / float(segments)
		var p0 := Vector3(center.x + cos(a0) * radius.x, level, center.y + sin(a0) * radius.y)
		var p1 := Vector3(center.x + cos(a1) * radius.x, level, center.y + sin(a1) * radius.y)
		st.set_normal(Vector3.UP)
		st.add_vertex(center3)
		st.set_normal(Vector3.UP)
		st.add_vertex(p1)
		st.set_normal(Vector3.UP)
		st.add_vertex(p0)
	var mesh := st.commit()
	mesh.surface_set_material(0, material)
	var node := MeshInstance3D.new()
	node.name = name
	node.mesh = mesh
	return node

static func height_at(noise: FastNoiseLite, x: float, z: float) -> float:
	return _height_from_depth(noise, x, z, island_depth(noise, x, z))

# ОПТИМІЗАЦІЯ: глибину до берега рахуємо один раз і передаємо сюди (і в колір землі).
static func _height_from_depth(noise: FastNoiseLite, x: float, z: float, depth: float) -> float:
	var h := noise.get_noise_2d(x, z) * HILL_HEIGHT
	h += noise.get_noise_2d(x * 0.22 + 300.0, z * 0.22 - 150.0) * ROLL_HEIGHT
	var m := mountain_factor(noise, x, z) if MOUNTAIN_HEIGHT > 0.0 else 0.0
	if m > 0.0:
		# Гострі хребти (ridged noise) + кам'яна нерівність.
		var ridge := 1.0 - absf(noise.get_noise_2d(x * 0.9 - 700.0, z * 0.9 + 520.0))
		var peaks := 0.5 + 0.5 * ridge * ridge
		var rough := noise.get_noise_2d(x * 2.6 + 41.0, z * 2.6 - 77.0) * 4.0
		h += pow(m, 1.5) * (MOUNTAIN_HEIGHT * peaks + rough)
	# Природний острів: круті скелясті береги переходять у море.
	var coast := smoothstep(-28.0 * MAP_SCALE, 18.0 * MAP_SCALE, -depth)
	h -= coast * 110.0
	# Заглиблення під центральне південне озеро.
	h -= _lake_factor(x, z) * LAKE_DEPTH
	return h

# Висота саме тієї поверхні, яку бачить гравець (сітка трикутників), — щоб дороги лягали рівно.
# ОПТИМІЗАЦІЯ: висоти вузлів сітки рахуємо ОДИН раз і кешуємо.
# Раніше кожен виклик (зомбі, машини, гравці — щокадру) рахував шум і берег 4 рази.
static var _hcache := PackedFloat32Array()
static var _dcache := PackedFloat32Array()   # глибина до берега у вузлах сітки
static var _hcache_seed := -2147483648

static func _ensure_heights(noise: FastNoiseLite) -> void:
	var n := CELLS + 1
	if _hcache_seed == noise.seed and _hcache.size() == n * n and _dcache.size() == n * n:
		return
	var step := MAP_SIZE / float(CELLS)
	_hcache.resize(n * n)
	_dcache.resize(n * n)
	for z in n:
		var wz := -MAP_SIZE * 0.5 + z * step
		for x in n:
			var wx := -MAP_SIZE * 0.5 + x * step
			var d := island_depth(noise, wx, wz)
			_dcache[z * n + x] = d
			_hcache[z * n + x] = _height_from_depth(noise, wx, wz, d)
	_hcache_seed = noise.seed

static func surface_height(noise: FastNoiseLite, x: float, z: float) -> float:
	_ensure_heights(noise)
	var step := MAP_SIZE / float(CELLS)
	var gx := clampf((x + MAP_SIZE * 0.5) / step, 0.0, CELLS - 0.001)
	var gz := clampf((z + MAP_SIZE * 0.5) / step, 0.0, CELLS - 0.001)
	var ix := int(gx)
	var iz := int(gz)
	var fx := gx - ix
	var fz := gz - iz
	var n := CELLS + 1
	var k := iz * n + ix
	var h00 := _hcache[k]
	var h10 := _hcache[k + 1]
	var h01 := _hcache[k + n]
	var h11 := _hcache[k + n + 1]
	if fx + fz <= 1.0:
		return h00 + (h10 - h00) * fx + (h01 - h00) * fz
	return h11 + (h01 - h11) * (1.0 - fx) + (h10 - h11) * (1.0 - fz)

static func _surface_height_slow(noise: FastNoiseLite, x: float, z: float) -> float:
	var step := MAP_SIZE / float(CELLS)
	var gx := clampf((x + MAP_SIZE * 0.5) / step, 0.0, CELLS - 0.001)
	var gz := clampf((z + MAP_SIZE * 0.5) / step, 0.0, CELLS - 0.001)
	var ix := int(floor(gx))
	var iz := int(floor(gz))
	var fx := gx - ix
	var fz := gz - iz
	var x0 := -MAP_SIZE * 0.5 + ix * step
	var z0 := -MAP_SIZE * 0.5 + iz * step
	var h00 := height_at(noise, x0, z0)
	var h10 := height_at(noise, x0 + step, z0)
	var h01 := height_at(noise, x0, z0 + step)
	var h11 := height_at(noise, x0 + step, z0 + step)
	if fx + fz <= 1.0:
		return h00 + (h10 - h00) * fx + (h01 - h00) * fz
	return h11 + (h01 - h11) * (1.0 - fx) + (h10 - h11) * (1.0 - fz)

static func _normal_at(noise: FastNoiseLite, x: float, z: float) -> Vector3:
	var hl := surface_height(noise, x - 1.0, z)
	var hr := surface_height(noise, x + 1.0, z)
	var hu := surface_height(noise, x, z - 1.0)
	var hd := surface_height(noise, x, z + 1.0)
	return Vector3(hl - hr, 2.0, hu - hd).normalized()

# ---------- Земля ----------

# Колір землі: відкрита трава та піщана берегова смуга.
static func _ground_color(noise: FastNoiseLite, x: float, z: float, _h: float, _n: Vector3) -> Color:
	return _ground_color_d(noise, x, z, island_depth(noise, x, z))

static func _ground_color_d(noise: FastNoiseLite, x: float, z: float, depth: float) -> Color:
	# Відкрита острівна місцевість: трава, сухі ділянки та піщана смуга біля берега.
	var patch := noise.get_noise_2d(x * 0.035 + 55.0, z * 0.035 - 90.0)
	var grass := Color(0.38, 0.43, 0.25)
	var dry := Color(0.53, 0.48, 0.32)
	var c := grass.lerp(dry, clampf(patch * 0.9 + 0.18, 0.0, 0.72))
	var beach := smoothstep(-72.0 * MAP_SCALE, -18.0 * MAP_SCALE, -depth)
	c = c.lerp(Color(0.66, 0.59, 0.43), beach)
	# Скелі біля самої води (як кам'янисті береги на знімку).
	var cliff := smoothstep(-14.0 * MAP_SCALE, 6.0 * MAP_SCALE, -depth)
	c = c.lerp(Color(0.36, 0.35, 0.32), cliff * 0.85)
	return c

static func build_ground(seed_value: int) -> Node3D:
	# ОПТИМІЗАЦІЯ: земля будується одразу з упакованих масивів з індексами (ArrayMesh),
	# а не трикутник за трикутником через SurfaceTool. Вершини не дублюються (у ~6 разів
	# менше пам'яті відеокарти) і світ завантажується значно швидше.
	var noise := make_noise(seed_value)
	var step := MAP_SIZE / float(CELLS)
	var n := CELLS + 1
	_ensure_heights(noise)

	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	verts.resize(n * n)
	normals.resize(n * n)
	colors.resize(n * n)
	var sea_color := Color(0.36, 0.35, 0.32)
	var skip_depth := -step * 2.0
	for z in n:
		var zu := maxi(z - 1, 0) * n
		var zd := mini(z + 1, CELLS) * n
		var wz := -MAP_SIZE * 0.5 + z * step
		for x in n:
			var k := z * n + x
			var wx := -MAP_SIZE * 0.5 + x * step
			var hl := _hcache[z * n + maxi(x - 1, 0)]
			var hr := _hcache[z * n + mini(x + 1, CELLS)]
			var hu := _hcache[zu + x]
			var hd := _hcache[zd + x]
			normals[k] = Vector3(hl - hr, 2.0 * step, hu - hd).normalized()
			verts[k] = Vector3(wx, _hcache[k], wz)
			var d := _dcache[k]
			# Вершини далеко в морі жоден трикутник не використовує — колір не рахуємо.
			colors[k] = sea_color if d < skip_depth else _ground_color_d(noise, wx, wz, d)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1, 1, 1)
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var ground := Node3D.new()
	ground.name = "Ground"
	# Море навколо острова — до самого горизонту промальовки.
	var ocean_mat := StandardMaterial3D.new()
	ocean_mat.albedo_color = Color(0.025, 0.16, 0.22)
	ocean_mat.roughness = 0.28
	ocean_mat.metallic = 0.12
	var ocean_mesh := PlaneMesh.new()
	var ocean_side := MAP_SIZE + VIEW_DISTANCE * 2.0
	ocean_mesh.size = Vector2(ocean_side, ocean_side)
	ocean_mesh.material = ocean_mat
	var ocean := MeshInstance3D.new()
	ocean.name = "Ocean"
	ocean.mesh = ocean_mesh
	ocean.position.y = -14.0
	ocean.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ground.add_child(ocean)

	var per_chunk := CELLS / CHUNKS
	var cn := per_chunk + 1
	for cz in CHUNKS:
		for cx in CHUNKS:
			var x0 := cx * per_chunk
			var z0 := cz * per_chunk
			var idx := PackedInt32Array()
			for lz in per_chunk:
				for lx in per_chunk:
					var k := (z0 + lz) * n + (x0 + lx)
					# ВАЖЛИВО: поза контуром острова геометрії землі взагалі немає.
					var dc := (_dcache[k] + _dcache[k + 1] + _dcache[k + n] + _dcache[k + n + 1]) * 0.25
					if dc < 0.0:
						continue
					var a := lz * cn + lx
					# Порядок вершин за годинниковою стрілкою (якщо дивитися зверху) —
					# так у Godot лицьова сторона дивиться вгору і гравець не провалюється.
					idx.push_back(a)
					idx.push_back(a + 1)
					idx.push_back(a + cn)
					idx.push_back(a + 1)
					idx.push_back(a + cn + 1)
					idx.push_back(a + cn)
			if idx.size() < 3:
				continue
			# Копіюємо рядки шматка цілими зрізами (швидко, без циклу по кожній вершині).
			var cverts := PackedVector3Array()
			var cnorm := PackedVector3Array()
			var ccol := PackedColorArray()
			for lz in cn:
				var row := (z0 + lz) * n + x0
				cverts.append_array(verts.slice(row, row + cn))
				cnorm.append_array(normals.slice(row, row + cn))
				ccol.append_array(colors.slice(row, row + cn))
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = cverts
			arrays[Mesh.ARRAY_NORMAL] = cnorm
			arrays[Mesh.ARRAY_COLOR] = ccol
			arrays[Mesh.ARRAY_INDEX] = idx
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			mesh.surface_set_material(0, mat)
			var piece := MeshInstance3D.new()
			piece.name = "Chunk_%d_%d" % [cx, cz]
			piece.mesh = mesh
			piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF # пологий рельєф — тінь від землі не потрібна
			piece.visibility_range_end = VIEW_DISTANCE
			ground.add_child(piece)

	# ОПТИМІЗАЦІЯ: зіткнення з землею — карта висот (HeightMapShape3D) замість сотень тисяч
	# окремих трикутників. Фізика зомбі, гравців і машин на ній значно швидша,
	# а трикутники ділиться так само, як у видимій землі (і в surface_height).
	# Висоти ділимо на крок сітки, а саму форму рівномірно масштабуємо на цей крок.
	var body := StaticBody3D.new()
	body.name = "GroundBody"
	var shape := CollisionShape3D.new()
	var hm := HeightMapShape3D.new()
	hm.map_width = n
	hm.map_depth = n
	var hdata := PackedFloat32Array()
	hdata.resize(n * n)
	var inv := 1.0 / step
	for k in n * n:
		hdata[k] = _hcache[k] * inv
	hm.map_data = hdata
	shape.shape = hm
	shape.scale = Vector3(step, step, step)
	body.add_child(shape)
	ground.add_child(body)
	return ground

# ---------- План світу (однаковий у всіх гравців, бо залежить лише від seed) ----------

static func dist_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t)

static func road_distance(x: float, z: float) -> float:
	var best := INF
	for r in ROADS:
		best = minf(best, dist_to_segment(Vector2(x, z), r[0], r[1]))
	return best

static func _other_road_distance(p: Vector2, skip: int) -> float:
	var best := INF
	for i in ROADS.size():
		if i == skip:
			continue
		best = minf(best, dist_to_segment(p, ROADS[i][0], ROADS[i][1]))
	return best

static func _axis_x(yaw: float) -> Vector2:
	return Vector2(cos(yaw), -sin(yaw))

static func _axis_z(yaw: float) -> Vector2:
	return Vector2(sin(yaw), cos(yaw))

# Чи всередині якогось поселення (extra — запас у метрах).
static func in_village(p: Vector2, extra := 0.0) -> bool:
	for v in VILLAGES:
		if p.distance_to(v[0]) < float(v[1]) + extra:
			return true
	return false

# Чи зайняте місце будинком, машиною, бочкою чи ліхтарем (margin — запас у метрах).
static func is_blocked(layout: Dictionary, x: float, z: float, margin: float) -> bool:
	# Море та скелі біля води теж вважаємо зайнятими — щоб ніхто не з'являвся у воді.
	if coast_distance(x, z) < 24.0 * MAP_SCALE:
		return true
	if layout.has("grid") and margin <= GRID_PAD:
		var cell := Vector2i(floori(x / GRID_CELL), floori(z / GRID_CELL))
		var bucket: Dictionary = layout["grid"].get(cell, {})
		if bucket.is_empty():
			return false
		return _blocked_in(bucket, x, z, margin)
	return _blocked_in(layout, x, z, margin)

static func _blocked_in(lists: Dictionary, x: float, z: float, margin: float) -> bool:
	var p := Vector2(x, z)
	for h in lists.get("houses", []):
		var c := Vector2(h["x"], h["z"])
		var yaw: float = h["yaw"]
		var d := p - c
		var lx := absf(d.dot(_axis_x(yaw)))
		var lz := absf(d.dot(_axis_z(yaw)))
		if lx < float(h["w"]) * 0.5 + 0.3 + margin and lz < float(h["d"]) * 0.5 + 0.6 + margin:
			return true
	for car in lists.get("cars", []):
		if p.distance_to(Vector2(car["x"], car["z"])) < 2.4 + margin:
			return true
	for v in lists.get("vehicles", []):
		if p.distance_to(Vector2(v["x"], v["z"])) < 2.6 + margin:
			return true
	for b in lists.get("barrels", []):
		var bp: Vector3 = b
		if p.distance_to(Vector2(bp.x, bp.z)) < 0.45 + margin:
			return true
	for l in lists.get("lamps", []):
		if p.distance_to(Vector2(l["x"], l["z"])) < 0.3 + margin:
			return true
	# Стовбури дерев (додаються в build_props).
	for t in lists.get("trees", []):
		if p.distance_to(Vector2(t["x"], t["z"])) < float(t["r"]) + 0.4 + margin:
			return true
	return false

static func _grid_put(grid: Dictionary, kind: String, item, pos: Vector2, radius: float) -> void:
	var r := radius + GRID_PAD
	for gx in range(floori((pos.x - r) / GRID_CELL), floori((pos.x + r) / GRID_CELL) + 1):
		for gz in range(floori((pos.y - r) / GRID_CELL), floori((pos.y + r) / GRID_CELL) + 1):
			var cell := Vector2i(gx, gz)
			if not grid.has(cell):
				grid[cell] = { "houses": [], "cars": [], "vehicles": [], "barrels": [], "lamps": [], "trees": [] }
			if not grid[cell].has(kind):
				grid[cell][kind] = []
			grid[cell][kind].append(item)

static func _build_grid(layout: Dictionary) -> void:
	var grid := {}
	for h in layout["houses"]:
		var w: float = h["w"]
		var d: float = h["d"]
		_grid_put(grid, "houses", h, Vector2(h["x"], h["z"]), 0.5 * sqrt(w * w + d * d) + 0.7)
	for car in layout["cars"]:
		_grid_put(grid, "cars", car, Vector2(car["x"], car["z"]), 2.4)
	for v in layout["vehicles"]:
		_grid_put(grid, "vehicles", v, Vector2(v["x"], v["z"]), 2.6)
	for b in layout["barrels"]:
		var bp: Vector3 = b
		_grid_put(grid, "barrels", b, Vector2(bp.x, bp.z), 0.45)
	for l in layout["lamps"]:
		_grid_put(grid, "lamps", l, Vector2(l["x"], l["z"]), 0.3)
	layout["grid"] = grid

static func _house_ok(layout: Dictionary, c: Vector2, yaw: float, w: float, d: float) -> bool:
	if c.length() < SAFE_RADIUS + 8.0:
		return false
	var ax := _axis_x(yaw) * (w * 0.5 + 0.6)
	var az_back := _axis_z(yaw) * (d * 0.5 + 1.4)
	var az_front := _axis_z(yaw) * (d * 0.5 + 3.2) # запас під ґанок і сходи спереду
	var points := [
		c,
		c + ax + az_front, c - ax + az_front, c + az_front,
		c + ax - az_back, c - ax - az_back, c - az_back,
		c + ax, c - ax,
	]
	for p in points:
		var q: Vector2 = p
		if _inside_lake(q.x, q.y):
			return false
		if coast_distance(q.x, q.y) < 42.0:
			return false
		if road_distance(q.x, q.y) < ROAD_WIDTH * 0.5 + 1.4:
			return false
	var r := 0.5 * sqrt(w * w + (d + 3.0) * (d + 3.0))
	for h in layout["houses"]:
		var r2 := 0.5 * sqrt(float(h["w"]) * float(h["w"]) + (float(h["d"]) + 3.0) * (float(h["d"]) + 3.0))
		if c.distance_to(Vector2(h["x"], h["z"])) < r + r2 + 2.8:
			return false
	for l in layout["lamps"]:
		var lp := Vector2(l["x"], l["z"])
		var dd := lp - c
		if absf(dd.dot(_axis_x(yaw))) < w * 0.5 + 1.2 and absf(dd.dot(_axis_z(yaw))) < d * 0.5 + 3.2:
			return false
	for v in layout["vehicles"]:
		if c.distance_to(Vector2(v["x"], v["z"])) < r + 4.0:
			return false
	return true

# Ставимо будиночок фасадом до дороги ri, на відстані along від її початку.
static func _try_house(layout: Dictionary, rng: RandomNumberGenerator, ri: int, along: float) -> Dictionary:
	var a: Vector2 = ROADS[ri][0]
	var b: Vector2 = ROADS[ri][1]
	var dir := (b - a).normalized()
	var side := Vector2(-dir.y, dir.x) * (1.0 if rng.randf() < 0.5 else -1.0)
	var style := rng.randi() % 4
	var w := rng.randf_range(11.4, 13.8) if style == 3 else rng.randf_range(10.2, 12.8)
	var d := rng.randf_range(9.2, 11.0) if style == 3 else rng.randf_range(8.6, 10.4)
	var c := a + dir * along + side * (ROAD_WIDTH * 0.5 + rng.randf_range(4.4, 6.4) + d * 0.5)
	var front := -side
	var yaw := atan2(front.x, front.y)
	if not _house_ok(layout, c, yaw, w, d):
		return {}
	return {
		"x": c.x, "z": c.y, "yaw": yaw, "w": w, "d": d,
		"style": style,
		"wall": rng.randi() % 8, "roof": rng.randi() % 4, "seed": rng.randi(),
	}

static func build_layout(seed_value: int) -> Dictionary:
	var layout := {
		"houses": [],
		"cars": [],
		"lamps": [],
		"barrels": [],
		"vehicles": [
			# Одна наша машина поруч із точкою появи гравців (центр карти).
			{ "x": 12.0, "z": 4.0, "yaw": 0.6, "color": 0 },
		],
	}
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 7919 + 13
	# Кілька затишних будинків неподалік від стартової галявини (різних стилів),
	# щоб гравець одразу міг оцінити нові реалістичні будинки й відкривні двері.
	var starter_spots := [
		[Vector2(-38.0, -34.0), 0.72, 12.2, 9.6, 0],
		[Vector2(42.0, -30.0), -0.82, 11.6, 9.2, 1],
		[Vector2(36.0, 38.0), -2.35, 12.4, 9.8, 2],
		[Vector2(-44.0, 34.0), 2.25, 13.0, 10.2, 3],
	]
	for sp in starter_spots:
		var pos: Vector2 = sp[0]
		var syaw: float = sp[1]
		var sw: float = sp[2]
		var sd: float = sp[3]
		var sstyle: int = sp[4]
		if _house_ok(layout, pos, syaw, sw, sd):
			layout["houses"].append({
				"x": pos.x, "z": pos.y, "yaw": syaw, "w": sw, "d": sd,
				"style": sstyle,
				"wall": sstyle * 2, "roof": sstyle, "seed": rng.randi(),
			})
	# Будинки, в які можна зайти, — вздовж усіх доріг острова.
	for ri in ROADS.size():
		var a: Vector2 = ROADS[ri][0]
		var b: Vector2 = ROADS[ri][1]
		var length := a.distance_to(b)
		var along := rng.randf_range(15.0, 38.0)
		while along < length - 12.0 and layout["houses"].size() < MAX_HOUSES:
			if rng.randf() < 0.58:
				var h := _try_house(layout, rng, ri, along)
				if not h.is_empty():
					layout["houses"].append(h)
			along += rng.randf_range(28.0, 58.0)
	_build_grid(layout)
	return layout

# ---------- Світ: дороги, будинки, машини, ліхтарі ----------

static func build_town(seed_value: int, _layout: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Town"
	var noise := make_noise(seed_value)
	root.add_child(_build_roads(noise))
	var mats := _town_materials()
	var doors := []
	var house_spawns := []
	for h in _layout.get("houses", []):
		var house := _build_house(noise, h, mats, doors, house_spawns)
		root.add_child(house)
	root.set_meta("lamps", [])
	root.set_meta("windows", mats["window_lit"])
	root.set_meta("doors", doors)
	root.set_meta("house_spawns", house_spawns)
	return root

static func _mat(color: Color, roughness := 0.9, metallic := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	return m

static func _tex_mat(tex: Texture2D, tint: Color, roughness := 0.92, metallic := 0.0, uv_scale := 0.38) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.albedo_texture = tex
	m.roughness = roughness
	m.metallic = metallic
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return m

static func _glow_mat(color: Color) -> StandardMaterial3D:
	var m := _mat(color, 0.3)
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = 1.6
	return m

# ---- Похмурі постапокаліптичні текстури для закинутих будинків ----

static func _make_tex(img: Image) -> ImageTexture:
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func _tex_brick_ruined(base: Color, mortar: Color, seed_v: int) -> ImageTexture:
	var img := Image.create_empty(64, 64, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var rh := 8
	var cw := 16
	var shades := []
	for i in 32:
		shades.append(rng.randf_range(-0.11, 0.07))
	for y in 64:
		var row := y / rh
		var ly := y % rh
		var off := (cw / 2) if (row % 2 == 1) else 0
		var damp := -0.08 * clampf(sin(float(y) * 0.14) * 0.5 + 0.5, 0.0, 1.0)
		for x in 64:
			var sx := (x + off) % 64
			var col := sx / cw
			var lx := sx % cw
			var grime := sin(float(x) * 0.18 + float(y) * 0.09) * 0.045
			var c: Color
			if ly == 0 or lx == 0:
				var mn := rng.randf_range(-0.04, 0.02) + damp * 0.5
				c = Color(clampf(mortar.r + mn, 0.0, 1.0), clampf(mortar.g + mn, 0.0, 1.0), clampf(mortar.b + mn, 0.0, 1.0))
			else:
				var s: float = shades[(row * 4 + col) % shades.size()] + rng.randf_range(-0.035, 0.035) + damp + grime
				# Інколи темна кіптява або мох на цеглі
				var moss := 0.04 if (grime < -0.025 and rng.randf() < 0.35) else 0.0
				c = Color(clampf(base.r + s - moss * 0.6, 0.0, 1.0), clampf(base.g + s * 0.9 + moss, 0.0, 1.0), clampf(base.b + s * 0.8 - moss * 0.5, 0.0, 1.0))
			img.set_pixel(x, y, c)
	return _make_tex(img)

static func _tex_stucco_ruined(base: Color, seed_v: int) -> ImageTexture:
	var img := Image.create_empty(64, 64, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	for y in 64:
		for x in 64:
			var stain := sin(float(x) * 0.15 + sin(float(y) * 0.1) * 2.0) * 0.075
			var crack := -0.14 if (absf(sin(float(x) * 0.22 + float(y) * 0.17)) > 0.985) else 0.0
			var peel := -0.10 if (sin(float(x) * 0.11) * cos(float(y) * 0.13) > 0.55) else 0.0
			var g := rng.randf_range(-0.05, 0.04) + stain + crack + peel
			img.set_pixel(x, y, Color(clampf(base.r + g, 0.0, 1.0), clampf(base.g + g * 0.98, 0.0, 1.0), clampf(base.b + g * 0.92, 0.0, 1.0)))
	return _make_tex(img)

static func _tex_planks_rotten(base: Color, groove: Color, rows: int, seed_v: int) -> ImageTexture:
	var img := Image.create_empty(64, 64, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var rh := maxi(4, 64 / rows)
	var row_shift := []
	for r in rows + 1:
		row_shift.append(rng.randf_range(-0.09, 0.05))
	for y in 64:
		var row := mini(rows - 1, y / rh)
		var ly := y % rh
		var rsh: float = row_shift[row]
		for x in 64:
			var c: Color
			if ly == 0:
				c = groove
			else:
				var grain := sin(float(x) * 0.38 + float(row) * 2.5 + sin(float(y) * 0.9)) * 0.04
				var rot_spot := -0.08 if (sin(float(x) * 0.12 + float(row) * 1.7) > 0.6) else 0.0
				var n := rng.randf_range(-0.03, 0.025) + rsh + grain + rot_spot
				c = Color(clampf(base.r + n, 0.0, 1.0), clampf(base.g + n * 0.92, 0.0, 1.0), clampf(base.b + n * 0.80, 0.0, 1.0))
			img.set_pixel(x, y, c)
	return _make_tex(img)

static func _tex_rust_roof(base: Color, rust: Color, seed_v: int) -> ImageTexture:
	var img := Image.create_empty(64, 64, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	for y in 64:
		for x in 64:
			var rib := sin(float(x) * TAU / 8.0) * 0.05
			var rust_mask := clampf(sin(float(x) * 0.14 + float(y) * 0.11) * 0.65 + cos(float(y) * 0.23 - float(x) * 0.08) * 0.45, 0.0, 1.0)
			var c := base.lerp(rust, rust_mask * 0.85)
			var n := rng.randf_range(-0.03, 0.03) + rib
			img.set_pixel(x, y, Color(clampf(c.r + n, 0.0, 1.0), clampf(c.g + n, 0.0, 1.0), clampf(c.b + n, 0.0, 1.0)))
	return _make_tex(img)

static func _tex_stone_grimy(base: Color, mortar: Color, seed_v: int) -> ImageTexture:
	var img := Image.create_empty(64, 64, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var row_h := [11, 10, 12, 10, 11, 10]
	var y := 0
	for ri in row_h.size():
		var h: int = row_h[ri]
		var x := 0
		while x < 64:
			var bw := rng.randi_range(12, 22)
			var shade := rng.randf_range(-0.10, 0.06)
			for py in range(y, mini(64, y + h)):
				for px in range(x, mini(64, x + bw)):
					if py == y or px == x:
						img.set_pixel(px, py, mortar)
					else:
						var n := rng.randf_range(-0.03, 0.03) + shade
						var moss := 0.035 if (py > 44 and rng.randf() < 0.4) else 0.0
						img.set_pixel(px, py, Color(clampf(base.r + n - moss * 0.5, 0.0, 1.0), clampf(base.g + n + moss, 0.0, 1.0), clampf(base.b + n - moss * 0.4, 0.0, 1.0)))
			x += bw
		y += h
	return _make_tex(img)

static func _town_materials() -> Dictionary:
	var lit := _mat(Color(0.85, 0.72, 0.42), 0.5)
	lit.emission_enabled = true
	lit.emission = Color(0.9, 0.68, 0.30)
	lit.emission_energy_multiplier = 0.0 # слабке нічне світло

	var brick_dark := _tex_brick_ruined(Color(0.38, 0.18, 0.14), Color(0.28, 0.27, 0.24), 201)
	var brick_moss := _tex_brick_ruined(Color(0.42, 0.34, 0.26), Color(0.25, 0.26, 0.22), 202)
	var stucco_dirty := _tex_stucco_ruined(Color(0.62, 0.60, 0.55), 203)
	var timber_rot := _tex_planks_rotten(Color(0.30, 0.22, 0.15), Color(0.11, 0.08, 0.05), 6, 204)
	var timber_gray := _tex_planks_rotten(Color(0.32, 0.31, 0.27), Color(0.12, 0.11, 0.10), 6, 205)
	var stone_tex := _tex_stone_grimy(Color(0.34, 0.34, 0.32), Color(0.16, 0.16, 0.15), 206)
	var roof_rust := _tex_rust_roof(Color(0.22, 0.23, 0.25), Color(0.42, 0.20, 0.11), 207)
	var roof_dark := _tex_rust_roof(Color(0.17, 0.18, 0.19), Color(0.29, 0.19, 0.12), 208)
	var roof_moss := _tex_rust_roof(Color(0.21, 0.24, 0.19), Color(0.34, 0.20, 0.12), 209)
	var floor_dirty := _tex_planks_rotten(Color(0.31, 0.23, 0.16), Color(0.12, 0.08, 0.05), 8, 210)
	var door_old := _tex_planks_rotten(Color(0.29, 0.20, 0.13), Color(0.12, 0.08, 0.05), 5, 211)

	return {
		"walls": [
			_tex_mat(brick_dark, Color(1.0, 1.0, 1.0), 0.96, 0.0, 0.45),
			_tex_mat(brick_moss, Color(1.0, 1.0, 1.0), 0.96, 0.0, 0.45),
			_tex_mat(stucco_dirty, Color(0.84, 0.80, 0.72), 0.96, 0.0, 0.36),
			_tex_mat(stucco_dirty, Color(0.68, 0.72, 0.65), 0.96, 0.0, 0.36),
			_tex_mat(stucco_dirty, Color(0.72, 0.64, 0.58), 0.96, 0.0, 0.36),
			_tex_mat(stucco_dirty, Color(0.62, 0.65, 0.69), 0.96, 0.0, 0.36),
			_tex_mat(timber_rot, Color(1.0, 1.0, 1.0), 0.94, 0.0, 0.44),
			_tex_mat(timber_gray, Color(1.0, 1.0, 1.0), 0.94, 0.0, 0.44),
		],
		"brick_dark": _tex_mat(brick_dark, Color(1.0, 1.0, 1.0), 0.96, 0.0, 0.45),
		"brick_moss": _tex_mat(brick_moss, Color(1.0, 1.0, 1.0), 0.96, 0.0, 0.45),
		"timber_rot": _tex_mat(timber_rot, Color(1.0, 1.0, 1.0), 0.94, 0.0, 0.44),
		"timber_gray": _tex_mat(timber_gray, Color(1.0, 1.0, 1.0), 0.94, 0.0, 0.44),
		"roofs": [
			_tex_mat(roof_rust, Color(1.0, 1.0, 1.0), 0.86, 0.20, 0.45),
			_tex_mat(roof_dark, Color(1.0, 1.0, 1.0), 0.88, 0.16, 0.45),
			_tex_mat(roof_moss, Color(1.0, 1.0, 1.0), 0.90, 0.12, 0.45),
			_tex_mat(roof_rust, Color(0.85, 0.76, 0.72), 0.88, 0.18, 0.45),
		],
		"stone": _tex_mat(stone_tex, Color(1.0, 1.0, 1.0), 0.97, 0.0, 0.42),
		"concrete": _tex_mat(stucco_dirty, Color(0.50, 0.49, 0.46), 0.97, 0.0, 0.4),
		"inner_walls": [
			_tex_mat(stucco_dirty, Color(0.68, 0.65, 0.58), 0.96, 0.0, 0.36),
			_tex_mat(stucco_dirty, Color(0.58, 0.62, 0.57), 0.96, 0.0, 0.36),
			_tex_mat(stucco_dirty, Color(0.64, 0.58, 0.54), 0.96, 0.0, 0.36),
		],
		"floor": _tex_mat(floor_dirty, Color(1.0, 1.0, 1.0), 0.90, 0.0, 0.5),
		"ceiling": _mat(Color(0.56, 0.55, 0.51), 0.96),
		"trim_dark": _mat(Color(0.18, 0.15, 0.12), 0.92),
		"rust_metal": _mat(Color(0.32, 0.20, 0.14), 0.78, 0.45),
		"door_ext": _tex_mat(door_old, Color(0.92, 0.86, 0.80), 0.88, 0.0, 0.6),
		"door_int": _tex_mat(door_old, Color(1.02, 0.96, 0.88), 0.88, 0.0, 0.6),
		"door_panel": _tex_mat(door_old, Color(0.70, 0.64, 0.58), 0.90, 0.0, 0.6),
		"door_frame": _mat(Color(0.19, 0.14, 0.10), 0.92),
		"fabric": [
			_mat(Color(0.24, 0.28, 0.32), 0.96), _mat(Color(0.34, 0.20, 0.18), 0.96),
			_mat(Color(0.25, 0.30, 0.22), 0.96),
		],
		"blood": _mat(Color(0.26, 0.04, 0.03), 0.55),
		"sheet": _mat(Color(0.58, 0.56, 0.50), 0.96),
		"counter": _mat(Color(0.28, 0.24, 0.20), 0.88),
		"wood": _tex_mat(door_old, Color(0.90, 0.85, 0.78), 0.90, 0.0, 0.6),
		"plank": _tex_mat(timber_rot, Color(1.15, 1.06, 0.92), 0.94, 0.0, 0.55),
		"frame": _mat(Color(0.24, 0.21, 0.18), 0.92),
		"window_lit": lit,
		"window_dark": _mat(Color(0.08, 0.10, 0.11), 0.35, 0.2),
		"window_inside": _mat(Color(0.18, 0.22, 0.24), 0.35, 0.2),
		"metal": _mat(Color(0.17, 0.18, 0.19), 0.60, 0.55),
		"tire": _mat(Color(0.06, 0.06, 0.06), 0.95),
		"glass": _mat(Color(0.07, 0.09, 0.1), 0.15, 0.4),
		"cars": [
			_mat(Color(0.45, 0.25, 0.15), 0.8, 0.3), _mat(Color(0.25, 0.35, 0.5), 0.6, 0.4),
			_mat(Color(0.75, 0.74, 0.7), 0.6, 0.3), _mat(Color(0.12, 0.11, 0.1), 1.0, 0.1),
			_mat(Color(0.55, 0.12, 0.1), 0.6, 0.4),
		],
	}

static func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, shadows := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = mat
	mi.position = pos
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

static func _collider(parent: Node3D, size: Vector3, pos: Vector3) -> void:
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	col.position = pos
	body.add_child(col)
	parent.add_child(body)

# Далекі дрібниці не малюємо: великі частини видно до FAR_DETAIL, дрібні — до NEAR_DETAIL.
static func _set_lod(node: Node, big_size: float) -> void:
	for child in node.get_children():
		if child is GeometryInstance3D:
			var gi: GeometryInstance3D = child
			gi.visibility_range_end = FAR_DETAIL if gi.get_aabb().size.length() > big_size else NEAR_DETAIL

# ---- Дороги: асфальт по рельєфу, жовта переривчаста по центру, білі краї ----

static func _road_point(noise: FastNoiseLite, a: Vector2, dir: Vector2, side: Vector2, u: float, v: float, lift: float) -> Vector3:
	var p := a + dir * u + side * v
	return Vector3(p.x, surface_height(noise, p.x, p.y) + lift, p.y)

static func _quad(st: SurfaceTool, p: Array, n: Array) -> void:
	for i in [0, 1, 2, 1, 3, 2]:
		st.set_normal(n[i])
		st.add_vertex(p[i])

# Точка на вже порахованому поперечному ряді дороги (v — зсув від осі, м).
static func _row_at(row: Array, v: float, lift: float) -> Vector3:
	var f := (v / ROAD_WIDTH + 0.5) * ROAD_ACROSS
	var j := clampi(int(floor(f)), 0, ROAD_ACROSS - 1)
	var a: Vector3 = row[j]
	var b: Vector3 = row[j + 1]
	var p := a.lerp(b, f - j)
	p.y += lift
	return p

static func _build_roads(noise: FastNoiseLite) -> Node3D:
	var root := Node3D.new()
	root.name = "Roads"
	var asphalt := _mat(Color(0.16, 0.16, 0.17), 0.92)
	asphalt.cull_mode = BaseMaterial3D.CULL_DISABLED
	const PIECE := 30.0
	const STEP := 2.5
	# ОПТИМІЗАЦІЯ: усі дороги в ОДНІЙ сітці (було ~400 окремих об'єктів).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for ri in ROADS.size():
		var a: Vector2 = ROADS[ri][0]
		var b: Vector2 = ROADS[ri][1]
		var lift := 0.08 + 0.02 * (ri % 12) # різна висота — щоб на перехрестях не мерехтіло
		var dir := (b - a).normalized()
		var side := Vector2(-dir.y, dir.x)
		var length := a.distance_to(b)
		var pieces := int(ceil(length / PIECE))
		for pi in pieces:
			var s0 := pi * PIECE
			var s1 := minf(length, s0 + PIECE)
			var steps := maxi(1, int(ceil((s1 - s0) / STEP)))
			# Спершу рахуємо всі поперечні ряди точок один раз (так швидше на телефоні).
			var rows := []
			var row_normals := []
			for i in steps + 1:
				var u := lerpf(s0, s1, float(i) / steps)
				var row := []
				var nrow := []
				for j in ROAD_ACROSS + 1:
					var v := (float(j) / ROAD_ACROSS - 0.5) * ROAD_WIDTH
					var p := _road_point(noise, a, dir, side, u, v, lift)
					row.append(p)
					nrow.append(_normal_at(noise, p.x, p.z))
				rows.append(row)
				row_normals.append(nrow)

			for i in steps:
				var r0: Array = rows[i]
				var r1: Array = rows[i + 1]
				var n0: Array = row_normals[i]
				var n1: Array = row_normals[i + 1]
				for j in ROAD_ACROSS:
					_quad(st, [r0[j], r1[j], r0[j + 1], r1[j + 1]], [n0[j], n1[j], n0[j + 1], n1[j + 1]])
	var mesh := st.commit()
	mesh.surface_set_material(0, asphalt)
	var node := MeshInstance3D.new()
	node.name = "RoadsMesh"
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(node)
	return root

# ---- Закинутий зруйнований будинок (батчінг по матеріалах — ~7 draw calls і 1 StaticBody3D на будинок!) ----

static func _st_add_box(st: SurfaceTool, size: Vector3, pos: Vector3, rot := Vector3.ZERO) -> void:
	var hx := size.x * 0.5
	var hy := size.y * 0.5
	var hz := size.z * 0.5
	var basis := Basis.from_euler(rot)
	var faces := [
		[Vector3(0, 0, 1), Vector3(-hx, -hy, hz), Vector3(hx, -hy, hz), Vector3(hx, hy, hz), Vector3(-hx, hy, hz)],
		[Vector3(0, 0, -1), Vector3(hx, -hy, -hz), Vector3(-hx, -hy, -hz), Vector3(-hx, hy, -hz), Vector3(hx, hy, -hz)],
		[Vector3(1, 0, 0), Vector3(hx, -hy, hz), Vector3(hx, -hy, -hz), Vector3(hx, hy, -hz), Vector3(hx, hy, hz)],
		[Vector3(-1, 0, 0), Vector3(-hx, -hy, -hz), Vector3(-hx, -hy, hz), Vector3(-hx, hy, hz), Vector3(-hx, hy, -hz)],
		[Vector3(0, 1, 0), Vector3(-hx, hy, hz), Vector3(hx, hy, hz), Vector3(hx, hy, -hz), Vector3(-hx, hy, -hz)],
		[Vector3(0, -1, 0), Vector3(-hx, -hy, -hz), Vector3(hx, -hy, -hz), Vector3(hx, -hy, hz), Vector3(-hx, -hy, hz)],
	]
	for f in faces:
		var n: Vector3 = basis * (f[0] as Vector3)
		var p0: Vector3 = pos + basis * (f[1] as Vector3)
		var p1: Vector3 = pos + basis * (f[2] as Vector3)
		var p2: Vector3 = pos + basis * (f[3] as Vector3)
		var p3: Vector3 = pos + basis * (f[4] as Vector3)
		for p in [p0, p2, p1, p0, p3, p2]:
			st.set_normal(n)
			st.add_vertex(p)

static func _b_box(batches: Dictionary, size: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO, cast_shadow := false) -> void:
	var key := "%d_%d" % [mat.get_instance_id(), 1 if cast_shadow else 0]
	var st: SurfaceTool
	if batches.has(key):
		st = batches[key][2]
	else:
		st = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		batches[key] = [mat, cast_shadow, st]
	_st_add_box(st, size, pos, rot)

static func _b_col(body: StaticBody3D, size: Vector3, pos: Vector3, rot := Vector3.ZERO) -> void:
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	col.position = pos
	if rot != Vector3.ZERO:
		col.rotation = rot
	body.add_child(col)

static func _b_solid(batches: Dictionary, body: StaticBody3D, size: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO, cast_shadow := false) -> void:
	_b_box(batches, size, pos, mat, rot, cast_shadow)
	_b_col(body, size, pos, rot)

static func _commit_batches(parent: Node3D, batches: Dictionary) -> void:
	for key in batches:
		var entry: Array = batches[key]
		var mat: Material = entry[0]
		var cast_sh: bool = entry[1]
		var st: SurfaceTool = entry[2]
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 900.0 if cast_sh else 190.0
		parent.add_child(mi)

static func _build_house(noise: FastNoiseLite, h: Dictionary, mats: Dictionary, doors: Array, house_spawns: Array) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(h["seed"])
	var w: float = h["w"]
	var d: float = h["d"]
	var yaw: float = h["yaw"]
	var style: int = int(h.get("style", rng.randi() % 4))
	var c := Vector2(h["x"], h["z"])
	var ax := _axis_x(yaw) * (w * 0.5)
	var az := _axis_z(yaw) * (d * 0.5)
	var min_h := INF
	var max_h := -INF
	for p in [c, c + ax + az, c + ax - az, c - ax + az, c - ax - az]:
		var q: Vector2 = p
		var hh := surface_height(noise, q.x, q.y)
		min_h = minf(min_h, hh)
		max_h = maxf(max_h, hh)
	var floor_y := max_h + 0.36

	var house := Node3D.new()
	house.name = "House_%d" % style
	house.position = Vector3(c.x, floor_y, c.y)
	house.rotation.y = yaw

	var batches := {}
	var body := StaticBody3D.new()
	body.name = "HouseBody"
	house.add_child(body)

	const WALL_H := 3.1
	const T := 0.24
	const DOOR_W := 1.24
	const DOOR_H := 2.26
	const WIN_BOT := 0.94
	const WIN_TOP := 2.16
	const F := 0.12

	var wall_mat: Material
	var roof_mat: Material
	var roof_h := 2.2
	match style:
		0: # Обшарпана цегляна руїна
			wall_mat = mats["brick_dark"] if rng.randf() < 0.6 else mats["brick_moss"]
			roof_mat = mats["roofs"][0]
			roof_h = 2.15
		1: # Погнила дерев'яна хата
			wall_mat = mats["timber_rot"] if rng.randf() < 0.6 else mats["timber_gray"]
			roof_mat = mats["roofs"][2]
			roof_h = 2.45
		2: # Закинутий бетонний/оштукатурений дім
			wall_mat = mats["walls"][2 + (int(h["wall"]) % 4)]
			roof_mat = mats["roofs"][1]
			roof_h = 1.45
		_: # Стара напівзруйнована садиба
			wall_mat = mats["walls"][int(h["wall"]) % 6]
			roof_mat = mats["roofs"][int(h["roof"]) % 4]
			roof_h = 2.3

	var inner_wall: Material = mats["inner_walls"][rng.randi() % mats["inner_walls"].size()]
	var trim_mat: Material = mats["trim_dark"]
	var fh := floor_y - min_h + 0.95

	# ---- Тріснутий кам'яний цоколь, брудна підлога і стеля ----
	_b_solid(batches, body, Vector3(w + 0.30, fh, d + 0.30), Vector3(0.0, F - fh * 0.5, 0.0), mats["stone"], Vector3.ZERO, true)
	_b_box(batches, Vector3(w - T * 2.0, 0.025, d - T * 2.0), Vector3(0.0, F + 0.012, 0.0), mats["floor"])
	# Пошкоджена стеля (інколи проломлена частина під дахом)
	if rng.randf() < 0.45:
		_b_box(batches, Vector3(w * 0.58, 0.14, d), Vector3(-w * 0.21, F + WALL_H + 0.07, 0.0), mats["ceiling"])
		_b_box(batches, Vector3(w * 0.28, 0.14, d), Vector3(w * 0.36, F + WALL_H + 0.07, 0.0), mats["ceiling"])
	else:
		_b_box(batches, Vector3(w, 0.14, d), Vector3(0.0, F + WALL_H + 0.07, 0.0), mats["ceiling"])

	var hx := w * 0.5 - T * 0.5
	var hz := d * 0.5 - T * 0.5
	var door_x := rng.randf_range(-w * 0.1, w * 0.1)
	var has_back_door := rng.randf() < 0.78
	var back_door_x := w * 0.27 if door_x <= 0.0 else -w * 0.27
	var zp := -d * 0.06
	var xp := rng.randf_range(-w * 0.06, w * 0.06)
	var bed_on_left := back_door_x > 0.0

	# ---- Зовнішні стіни з розбитими / забитими вікнами і дверними прорізами ----
	var win_w := 1.45 if style == 2 else 1.32
	var front_ops := [{ "c": door_x, "w": DOOR_W, "bot": 0.0, "top": DOOR_H, "kind": "door" }]
	for fw in [-w * 0.34, w * 0.34]:
		if absf(fw - door_x) > (DOOR_W + win_w) * 0.5 + 0.35:
			front_ops.append({ "c": fw, "w": win_w, "bot": WIN_BOT, "top": WIN_TOP, "kind": "window" })
	_wall_openings_b(batches, body, true, hz, -w * 0.5, w * 0.5, front_ops, WALL_H, F, T, wall_mat, 1.0, mats, trim_mat, rng)

	var back_ops := []
	if has_back_door:
		back_ops.append({ "c": back_door_x, "w": 1.12, "bot": 0.0, "top": DOOR_H, "kind": "door" })
	var bw_other := -w * 0.28 if back_door_x > 0.0 else w * 0.28
	back_ops.append({ "c": bw_other, "w": win_w, "bot": WIN_BOT, "top": WIN_TOP, "kind": "window" })
	_wall_openings_b(batches, body, true, -hz, -w * 0.5, w * 0.5, back_ops, WALL_H, F, T, wall_mat, -1.0, mats, trim_mat, rng)

	var side_ops := [
		{ "c": (zp + d * 0.5) * 0.5, "w": win_w, "bot": WIN_BOT, "top": WIN_TOP, "kind": "window" },
		{ "c": (zp - d * 0.5) * 0.5, "w": 1.25, "bot": WIN_BOT, "top": WIN_TOP, "kind": "window" },
	]
	_wall_openings_b(batches, body, false, hx, -hz + T * 0.5, hz - T * 0.5, side_ops, WALL_H, F, T, wall_mat, 1.0, mats, trim_mat, rng)
	_wall_openings_b(batches, body, false, -hx, -hz + T * 0.5, hz - T * 0.5, side_ops, WALL_H, F, T, wall_mat, -1.0, mats, trim_mat, rng)

	# Обшарпані кутові підпори
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_b_box(batches, Vector3(0.26, WALL_H, 0.26), Vector3(sx * (w * 0.5 - 0.03), F + WALL_H * 0.5, sz * (d * 0.5 - 0.03)), mats["stone"] if style == 0 else trim_mat)

	# ---- Внутрішні перегородки ----
	var hall_door_x := clampf(door_x, -w * 0.26, w * 0.26)
	if absf(hall_door_x - xp) < 0.95:
		hall_door_x = xp + (1.1 if xp < 0.0 else -1.1)
	_wall_run_b(batches, body, true, zp, -w * 0.5 + T, w * 0.5 - T, hall_door_x, 1.14, DOOR_H, WALL_H, F, 0.14, inner_wall)
	var mid_door_z := zp - 1.35
	_wall_run_b(batches, body, false, xp, -d * 0.5 + T, zp - 0.07, mid_door_z, 1.06, DOOR_H, WALL_H, F, 0.14, inner_wall)

	# ---- Інтерактивні пошарпані двері (вхідні, задні, міжкімнатні) ----
	_spawn_door(house, doors, mats, Vector3(door_x, F, hz), 0.0, DOOR_W, DOOR_H, T, true, 1.0, rng.randf() < 0.25, rng.randf() < 0.55)
	if has_back_door:
		_spawn_door(house, doors, mats, Vector3(back_door_x, F, -hz), PI, 1.12, DOOR_H, T, true, 1.0, rng.randf() < 0.2, false)
	_spawn_door(house, doors, mats, Vector3(hall_door_x, F, zp), 0.0, 1.14, DOOR_H, 0.14, false, 1.0, rng.randf() < 0.45, false)
	_spawn_door(house, doors, mats, Vector3(xp, F, mid_door_z), PI * 0.5, 1.06, DOOR_H, 0.14, false, 1.0, rng.randf() < 0.45, false)

	# ---- Напівзруйнований дах із дірками, кроквами, іржавою ринвою й битим димарем ----
	_build_ruined_roof(house, batches, w, d, F + WALL_H + 0.12, roof_h, style, wall_mat, roof_mat, trim_mat, mats, rng)

	# ---- Похилений ґанок, сходи до землі (з плавним пандусом) ----
	_build_ruined_porch(batches, body, noise, floor_y, yaw, house.position, w, d, F, door_x, style, mats, roof_mat, trim_mat, fh, rng)
	if has_back_door:
		_build_back_steps_b(batches, body, noise, floor_y, yaw, house.position, d, F, back_door_x, mats)

	# ---- Розгромлений постапокаліптичний інтер'єр ----
	_furnish_ruined(batches, body, rng, mats, w, d, zp, xp, F, T, door_x, hall_door_x, bed_on_left)

	# ---- Збираємо всі статичні сітки будинку по матеріалах (усього ~7 об'єктів замість 150!) ----
	_commit_batches(house, batches)

	# ---- Точки спавну зомбі ВСЕРЕДИНІ кімнат цього будинку ----
	var living_x := (door_x + (1.4 if door_x < 0.0 else -1.4)) * 0.5
	var living_local := Vector3(clampf(living_x, -w * 0.3, w * 0.3), F + 0.15, (zp + d * 0.5) * 0.5)
	var rear_l_local := Vector3((-w * 0.5 + T + xp) * 0.5, F + 0.15, (-d * 0.5 + T + zp) * 0.5 + 0.45)
	var rear_r_local := Vector3((xp + w * 0.5 - T) * 0.5, F + 0.15, (-d * 0.5 + T + zp) * 0.5 + 0.45)
	for lp in [living_local, rear_l_local, rear_r_local]:
		var wp := house.position + (lp as Vector3).rotated(Vector3.UP, yaw)
		house_spawns.append(wp)

	return house

static func _spawn_door(house: Node3D, doors: Array, mats: Dictionary, pos: Vector3, rot_y: float, w: float, h: float, wall_t: float, exterior: bool, swing_dir: float, start_open: bool, with_glass: bool) -> void:
	var door = HOUSE_DOOR_SCRIPT.new()
	door.door_id = doors.size()
	door.name = "Door_%d" % door.door_id
	door.position = pos
	door.rotation.y = rot_y
	house.add_child(door)
	door.build(mats, w, h, wall_t, exterior, swing_dir, start_open, with_glass)
	doors.append(door)

static func _wall_openings_b(batches: Dictionary, body: StaticBody3D, along_x: bool, fixed: float, a: float, b: float, openings: Array, wall_h: float, base: float, t: float, mat: Material, out_sign: float, mats: Dictionary, trim_mat: Material, rng: RandomNumberGenerator) -> void:
	var sorted := openings.duplicate()
	sorted.sort_custom(func(u, v): return float(u["c"]) < float(v["c"]))
	var cur := a
	for op in sorted:
		var oc: float = op["c"]
		var ow: float = op["w"]
		var obot: float = op["bot"]
		var otop: float = op["top"]
		var s0 := clampf(oc - ow * 0.5, a, b)
		var s1 := clampf(oc + ow * 0.5, a, b)
		if s0 - cur > 0.05:
			_wall_piece_b(batches, body, along_x, fixed, cur, s0, base, base + wall_h, t, mat)
		if obot > 0.04:
			_wall_piece_b(batches, body, along_x, fixed, s0, s1, base, base + obot, t, mat)
		if wall_h - otop > 0.04:
			_wall_piece_b(batches, body, along_x, fixed, s0, s1, base + otop, base + wall_h, t, mat)
		if str(op.get("kind", "")) == "window":
			_build_ruined_window_b(batches, body, along_x, fixed, oc, s1 - s0, base + obot, base + otop, t, out_sign, mats, trim_mat, rng)
		cur = maxf(cur, s1)
	if b - cur > 0.05:
		_wall_piece_b(batches, body, along_x, fixed, cur, b, base, base + wall_h, t, mat)

static func _wall_piece_b(batches: Dictionary, body: StaticBody3D, along_x: bool, fixed: float, s0: float, s1: float, y0: float, y1: float, t: float, mat: Material) -> void:
	var seg_len := s1 - s0
	var h := y1 - y0
	if seg_len < 0.04 or h < 0.04:
		return
	var mid := (s0 + s1) * 0.5
	var ym := (y0 + y1) * 0.5
	var size := Vector3(seg_len, h, t) if along_x else Vector3(t, h, seg_len)
	var pos := Vector3(mid, ym, fixed) if along_x else Vector3(fixed, ym, mid)
	_b_solid(batches, body, size, pos, mat, Vector3.ZERO, true)

static func _wall_run_b(batches: Dictionary, body: StaticBody3D, along_x: bool, fixed: float, a: float, b: float, door_c: float, door_w: float, door_h: float, wall_h: float, base: float, t: float, mat: Material) -> void:
	var segs := []
	if door_w > 0.0:
		segs.append([a, door_c - door_w * 0.5])
		segs.append([door_c + door_w * 0.5, b])
	else:
		segs.append([a, b])
	for sg in segs:
		var s0: float = sg[0]
		var s1: float = sg[1]
		if s1 - s0 < 0.05:
			continue
		var mid := (s0 + s1) * 0.5
		var seg_len := s1 - s0
		var size := Vector3(seg_len, wall_h, t) if along_x else Vector3(t, wall_h, seg_len)
		var pos := Vector3(mid, base + wall_h * 0.5, fixed) if along_x else Vector3(fixed, base + wall_h * 0.5, mid)
		_b_solid(batches, body, size, pos, mat)
	if door_w > 0.0:
		var lh := wall_h - door_h
		var lsize := Vector3(door_w, lh, t) if along_x else Vector3(t, lh, door_w)
		var lpos := Vector3(door_c, base + door_h + lh * 0.5, fixed) if along_x else Vector3(fixed, base + door_h + lh * 0.5, door_c)
		_b_solid(batches, body, lsize, lpos, mat)

static func _build_ruined_window_b(batches: Dictionary, body: StaticBody3D, along_x: bool, fixed: float, c: float, w: float, y0: float, y1: float, t: float, out_sign: float, mats: Dictionary, trim_mat: Material, rng: RandomNumberGenerator) -> void:
	var h := y1 - y0
	var ym := (y0 + y1) * 0.5
	var center := Vector3(c, ym, fixed) if along_x else Vector3(fixed, ym, c)
	var rot_y := 0.0
	if not along_x:
		rot_y = PI * 0.5 if out_sign > 0.0 else -PI * 0.5
	elif out_sign < 0.0:
		rot_y = PI
	var wb := Basis(Vector3.UP, rot_y)

	var ft := 0.065
	var fd := t + 0.04
	# Темна облуплена рама (4 боки) і підвіконник
	_b_box(batches, Vector3(w, ft, fd), center + wb * Vector3(0.0, h * 0.5 - ft * 0.5, 0.0), trim_mat, Vector3(0.0, rot_y, 0.0))
	_b_box(batches, Vector3(w + 0.16, 0.08, t + 0.16), center + wb * Vector3(0.0, -h * 0.5, 0.03), mats["concrete"], Vector3(0.0, rot_y, 0.0))
	_b_box(batches, Vector3(ft, h, fd), center + wb * Vector3(-w * 0.5 + ft * 0.5, 0.0, 0.0), trim_mat, Vector3(0.0, rot_y, 0.0))
	_b_box(batches, Vector3(ft, h, fd), center + wb * Vector3(w * 0.5 - ft * 0.5, 0.0, 0.0), trim_mat, Vector3(0.0, rot_y, 0.0))
	# Напівзламана палітурка
	if rng.randf() < 0.7:
		_b_box(batches, Vector3(0.04, h - ft, 0.05), center, trim_mat, Vector3(0.0, rot_y, rng.randf_range(-0.08, 0.08)))
	# Колізія віконного отвору (щоб не проходили крізь раму, а проглядати наскрізь можна)
	_b_col(body, Vector3(w, h, 0.14), center, Vector3(0.0, rot_y, 0.0))

	# 62% вікон криво забиті старими дошками (між дошками є щілини, щоб виглядати зомбі!)
	var roll := rng.randf()
	if roll < 0.62:
		var planks := rng.randi_range(2, 3)
		for k in planks:
			var py := lerpf(-h * 0.32, h * 0.32, float(k) / float(maxi(1, planks - 1))) + rng.randf_range(-0.06, 0.06)
			var tilt := rng.randf_range(-0.22, 0.22)
			_b_box(batches, Vector3(w + 0.28, 0.15, 0.045), center + wb * Vector3(0.0, py, t * 0.5 + 0.04), mats["plank"], Vector3(0.0, rot_y, tilt))
	elif roll < 0.85:
		# Залишок розбитого брудного скла в кутку рами
		_b_box(batches, Vector3(w * 0.42, h * 0.36, 0.025), center + wb * Vector3(-w * 0.24, -h * 0.26, 0.0), mats["window_dark"], Vector3(0.0, rot_y, 0.0))
	# Крива напіввідірвана віконниця на одному боці
	if rng.randf() < 0.5:
		var sx := -1.0 if rng.randf() < 0.5 else 1.0
		var hang := rng.randf_range(0.14, 0.32) * sx
		_b_box(batches, Vector3(0.34, h, 0.045), center + wb * Vector3(sx * (w * 0.5 + 0.20), -0.05, t * 0.5 + 0.04), mats["door_frame"], Vector3(0.0, rot_y, hang))

static func _build_ruined_roof(house: Node3D, batches: Dictionary, w: float, d: float, y_top: float, roof_h: float, style: int, wall_mat: Material, roof_mat: Material, trim_mat: Material, mats: Dictionary, rng: RandomNumberGenerator) -> void:
	var eave_x := 0.52
	var eave_z := 0.58
	var half_z := d * 0.5 + eave_z
	var slope_len := sqrt(half_z * half_z + roof_h * roof_h) + 0.1
	var slope_ang := atan2(roof_h, half_z)
	var roof_w := w + eave_x * 2.0

	# Фронтони
	var gable := PrismMesh.new()
	gable.size = Vector3(d, roof_h, w)
	var gable_node := MeshInstance3D.new()
	gable_node.mesh = gable
	gable_node.material_override = wall_mat
	gable_node.position = Vector3(0.0, y_top + roof_h * 0.5, 0.0)
	gable_node.rotation.y = PI * 0.5
	gable_node.visibility_range_end = FAR_DETAIL
	house.add_child(gable_node)

	# Схили даху: на половині будинків дах пробитий/прогнилий з оголеними кроквами!
	var mid_y := y_top + roof_h * 0.5 + 0.03
	var damaged_roof := rng.randf() < 0.58
	if damaged_roof:
		# Передній схил із діркою та оголеними балками
		_b_box(batches, Vector3(roof_w * 0.44, 0.15, slope_len), Vector3(-roof_w * 0.28, mid_y, half_z * 0.5), roof_mat, Vector3(slope_ang, 0.0, 0.0), true)
		_b_box(batches, Vector3(roof_w * 0.34, 0.15, slope_len), Vector3(roof_w * 0.33, mid_y, half_z * 0.5), roof_mat, Vector3(slope_ang, 0.0, 0.0), true)
		for rx in [-0.10, 0.02, 0.14]:
			_b_box(batches, Vector3(0.11, 0.12, slope_len * 0.96), Vector3(roof_w * rx, mid_y - 0.03, half_z * 0.5), trim_mat, Vector3(slope_ang, 0.0, 0.0))
	else:
		_b_box(batches, Vector3(roof_w, 0.15, slope_len), Vector3(0.0, mid_y, half_z * 0.5), roof_mat, Vector3(slope_ang, 0.0, 0.0), true)
	_b_box(batches, Vector3(roof_w, 0.15, slope_len), Vector3(0.0, mid_y, -half_z * 0.5), roof_mat, Vector3(-slope_ang, 0.0, 0.0), true)
	# Іржавий коньок і перекошена ринва
	_b_box(batches, Vector3(roof_w + 0.08, 0.16, 0.24), Vector3(0.0, y_top + roof_h + 0.07, 0.0), mats["rust_metal"])
	_b_box(batches, Vector3(roof_w * 0.72, 0.08, 0.10), Vector3(-roof_w * 0.10, y_top - 0.18, half_z + 0.05), mats["rust_metal"], Vector3(0.0, 0.0, rng.randf_range(-0.08, 0.06)))

	# Напівзруйнований цегляний димар
	var chim_x := w * (0.28 if rng.randf() < 0.5 else -0.28)
	var chim_z := -d * 0.18
	var chim_h := rng.randf_range(1.5, 2.2)
	var chim_y := y_top + roof_h * 0.5 + chim_h * 0.42
	_b_box(batches, Vector3(0.66, chim_h, 0.66), Vector3(chim_x, chim_y, chim_z), mats["stone"] if style == 1 else mats["brick_dark"], Vector3(0.0, 0.0, rng.randf_range(-0.05, 0.05)), true)

static func _build_ruined_porch(batches: Dictionary, body: StaticBody3D, noise: FastNoiseLite, floor_y: float, yaw: float, hpos: Vector3, w: float, d: float, f: float, door_x: float, style: int, mats: Dictionary, roof_mat: Material, trim_mat: Material, fh: float, rng: RandomNumberGenerator) -> void:
	var porch_d := 2.0 if style == 1 else 1.75
	var porch_w := (w - 0.8) if style == 1 else minf(w * 0.58, 4.2)
	var px := 0.0 if style == 1 else clampf(door_x, -(w * 0.5 - porch_w * 0.5 - 0.2), w * 0.5 - porch_w * 0.5 - 0.2)
	var pz := d * 0.5 + porch_d * 0.5
	var deck_mat: Material = mats["plank"] if style == 1 else mats["concrete"]

	_b_solid(batches, body, Vector3(porch_w, fh, porch_d), Vector3(px, f - fh * 0.5, pz), mats["stone"])
	_b_box(batches, Vector3(porch_w + 0.1, 0.07, porch_d + 0.08), Vector3(px, f - 0.02, pz), deck_mat)

	# Похилі стовпи й старий прогнилий навіс
	var col_h := 2.68
	var col_z := d * 0.5 + porch_d - 0.16
	for cx in [px - porch_w * 0.5 + 0.16, px + porch_w * 0.5 - 0.16]:
		var lean := rng.randf_range(-0.04, 0.04)
		_b_box(batches, Vector3(0.14, col_h, 0.14), Vector3(cx, f + col_h * 0.5, col_z), trim_mat, Vector3(0.0, 0.0, lean))
	_b_box(batches, Vector3(porch_w + 0.4, 0.12, porch_d + 0.4), Vector3(px, f + col_h + 0.1, pz + 0.06), roof_mat, Vector3(0.18, 0.0, rng.randf_range(-0.04, 0.04)))

	# Поламані поруччя (частина дощок відсутня або криво висить)
	var p_left := px - porch_w * 0.5 + 0.16
	var p_right := px + porch_w * 0.5 - 0.16
	var gap_l := door_x - 0.95
	var gap_r := door_x + 0.95
	if gap_l - p_left > 0.4 and rng.randf() < 0.75:
		_b_box(batches, Vector3(gap_l - p_left, 0.07, 0.07), Vector3((p_left + gap_l) * 0.5, f + 0.86, col_z), trim_mat, Vector3(0.0, 0.0, rng.randf_range(-0.09, 0.05)))
	if p_right - gap_r > 0.4 and rng.randf() < 0.75:
		_b_box(batches, Vector3(p_right - gap_r, 0.07, 0.07), Vector3((gap_r + p_right) * 0.5, f + 0.86, col_z), trim_mat, Vector3(0.0, 0.0, rng.randf_range(-0.05, 0.09)))

	# Сходи до реального рівня землі + гладкий пандус
	var stair_w := 1.75
	var foot_local := Vector3(door_x, 0.0, d * 0.5 + porch_d + 1.1)
	var foot_world := hpos + foot_local.rotated(Vector3.UP, yaw)
	var ground_y := surface_height(noise, foot_world.x, foot_world.z)
	var drop := clampf(floor_y + f - ground_y + 0.12, 0.32, 2.2)
	var steps := clampi(int(ceil(drop / 0.24)), 2, 7)
	var step_h := drop / float(steps)
	var step_d := 0.32
	for i in steps:
		var sz := d * 0.5 + porch_d + step_d * (float(i) + 0.5)
		var h_fill := step_h * float(steps - i) + 0.35
		_b_box(batches, Vector3(stair_w, h_fill, step_d), Vector3(door_x, f - step_h * float(i) - h_fill * 0.5, sz), deck_mat)
	var run := step_d * float(steps)
	var ramp_len := sqrt(run * run + drop * drop)
	_b_col(body, Vector3(stair_w, 0.24, ramp_len + 0.16), Vector3(door_x, f - drop * 0.5 - 0.08, d * 0.5 + porch_d + run * 0.5), Vector3(atan2(drop, run), 0.0, 0.0))

	# Інколи тьмяний ліхтар біля дверей (15% будинків ще жевріють вночі)
	if rng.randf() < 0.18:
		var lx := door_x + (0.9 if door_x < w * 0.2 else -0.9)
		_b_box(batches, Vector3(0.14, 0.20, 0.14), Vector3(lx, f + 2.05, d * 0.5 + 0.14), mats["window_lit"])

static func _build_back_steps_b(batches: Dictionary, body: StaticBody3D, noise: FastNoiseLite, floor_y: float, yaw: float, hpos: Vector3, d: float, f: float, door_x: float, mats: Dictionary) -> void:
	var plat_d := 0.92
	var foot_local := Vector3(door_x, 0.0, -d * 0.5 - plat_d - 0.9)
	var foot_world := hpos + foot_local.rotated(Vector3.UP, yaw)
	var ground_y := surface_height(noise, foot_world.x, foot_world.z)
	var drop := clampf(floor_y + f - ground_y + 0.12, 0.32, 2.2)
	var fh := drop + 0.5
	_b_solid(batches, body, Vector3(1.5, fh, plat_d), Vector3(door_x, f - fh * 0.5, -d * 0.5 - plat_d * 0.5), mats["concrete"])
	var steps := clampi(int(ceil(drop / 0.25)), 2, 6)
	var step_h := drop / float(steps)
	var step_d := 0.30
	for i in steps:
		var sz := -d * 0.5 - plat_d - step_d * (float(i) + 0.5)
		var h_fill := step_h * float(steps - i) + 0.35
		_b_box(batches, Vector3(1.38, h_fill, step_d), Vector3(door_x, f - step_h * float(i) - h_fill * 0.5, sz), mats["concrete"])
	var run := step_d * float(steps)
	var ramp_len := sqrt(run * run + drop * drop)
	_b_col(body, Vector3(1.38, 0.24, ramp_len + 0.16), Vector3(door_x, f - drop * 0.5 - 0.08, -d * 0.5 - plat_d - run * 0.5), Vector3(-atan2(drop, run), 0.0, 0.0))

# Погромлений інтер'єр: перевернуті столи, стільці, розбиті ящики, брудні ліжка, плями крові й уламки дощок.
static func _furnish_ruined(batches: Dictionary, body: StaticBody3D, rng: RandomNumberGenerator, mats: Dictionary, w: float, d: float, zp: float, xp: float, f: float, t: float, door_x: float, hall_door_x: float, bed_on_left: bool) -> void:
	var in_l := -w * 0.5 + t
	var in_r := w * 0.5 - t
	var in_f := d * 0.5 - t
	var in_b := -d * 0.5 + t
	var fabric: Material = mats["fabric"][rng.randi() % mats["fabric"].size()]

	# ---- Вітальня ----
	var living_left := door_x >= 0.0
	var sofa_x := (in_l + 0.65) if living_left else (in_r - 0.65)
	var face := 1.0 if living_left else -1.0
	var sofa_z := (zp + in_f) * 0.5
	var sofa_yaw := rng.randf_range(-0.18, 0.18)
	_b_solid(batches, body, Vector3(0.88, 0.42, 2.15), Vector3(sofa_x, f + 0.21, sofa_z), fabric, Vector3(0.0, sofa_yaw, 0.0))
	_b_box(batches, Vector3(0.22, 0.50, 2.15), Vector3(sofa_x - face * 0.34, f + 0.64, sofa_z), fabric, Vector3(0.0, sofa_yaw, 0.0))

	# Перевернутий або кривий столик + розкидані дошки й ящики
	var tbl_x := sofa_x + face * 1.45
	if rng.randf() < 0.6:
		_b_solid(batches, body, Vector3(0.72, 0.44, 1.2), Vector3(tbl_x, f + 0.36, sofa_z), mats["wood"], Vector3(0.0, rng.randf_range(-0.4, 0.4), PI * 0.48))
	else:
		_b_solid(batches, body, Vector3(0.72, 0.38, 1.2), Vector3(tbl_x, f + 0.19, sofa_z), mats["wood"], Vector3(0.0, rng.randf_range(-0.25, 0.25), 0.0))
	# Старі ящики в кутку
	var crate_x := (in_r - 0.55) if living_left else (in_l + 0.55)
	if absf(crate_x - door_x) > 1.35:
		_b_solid(batches, body, Vector3(0.72, 0.68, 0.72), Vector3(crate_x, f + 0.34, sofa_z - 0.3), mats["plank"], Vector3(0.0, rng.randf_range(-0.3, 0.3), 0.0))
		_b_box(batches, Vector3(0.56, 0.52, 0.56), Vector3(crate_x, f + 0.94, sofa_z - 0.24), mats["wood"], Vector3(0.0, 0.45, 0.0))

	# Повалена шафа або обідрана полиця біля перегородки
	var shelf_x := (in_l + 1.15) if hall_door_x > 0.0 else (in_r - 1.15)
	if absf(shelf_x - hall_door_x) > 1.45:
		_b_solid(batches, body, Vector3(1.35, 1.95, 0.40), Vector3(shelf_x, f + 0.98, zp + 0.30), mats["wood"], Vector3(0.0, rng.randf_range(-0.12, 0.12), 0.0))

	# Плями крові й уламки дощок на підлозі
	for i in rng.randi_range(2, 4):
		var dx := rng.randf_range(in_l + 0.8, in_r - 0.8)
		var dz := rng.randf_range(in_b + 0.8, in_f - 0.8)
		_b_box(batches, Vector3(rng.randf_range(0.55, 1.1), 0.04, 0.14), Vector3(dx, f + 0.04, dz), mats["plank"], Vector3(0.0, rng.randf() * TAU, 0.0))
	if rng.randf() < 0.75:
		_b_box(batches, Vector3(rng.randf_range(0.6, 1.3), 0.015, rng.randf_range(0.5, 1.1)), Vector3(rng.randf_range(-w * 0.25, w * 0.25), f + 0.032, rng.randf_range(zp + 0.4, in_f - 0.9)), mats["blood"], Vector3(0.0, rng.randf() * TAU, 0.0))

	# ---- Спальня ----
	var bx0 := in_l if bed_on_left else xp + 0.09
	var bx1 := xp - 0.09 if bed_on_left else in_r
	var bmid := (bx0 + bx1) * 0.5
	_b_solid(batches, body, Vector3(1.65, 0.44, 2.08), Vector3(bmid, f + 0.22, in_b + 1.12), mats["wood"], Vector3(0.0, rng.randf_range(-0.12, 0.12), 0.0))
	_b_box(batches, Vector3(1.52, 0.16, 1.92), Vector3(bmid + 0.06, f + 0.50, in_b + 1.14), mats["sheet"], Vector3(0.0, 0.09, 0.0))
	_b_box(batches, Vector3(1.45, 0.18, 1.15), Vector3(bmid - 0.05, f + 0.54, in_b + 1.48), fabric, Vector3(0.0, -0.14, 0.0))
	var ward_x := (bx0 + 0.36) if bed_on_left else (bx1 - 0.36)
	_b_solid(batches, body, Vector3(0.62, 2.1, 1.25), Vector3(ward_x, f + 1.05, zp - 0.85), mats["door_frame"])

	# ---- Кухня ----
	var kx0 := xp + 0.09 if bed_on_left else in_l
	var kx1 := in_r if bed_on_left else xp - 0.09
	var k_wall_x := (kx1 - 0.36) if bed_on_left else (kx0 + 0.36)
	var k_center_z := (in_b + zp) * 0.5
	var k_len := clampf((zp - in_b) - 1.5, 1.8, 2.9)
	_b_solid(batches, body, Vector3(0.62, 0.88, k_len), Vector3(k_wall_x, f + 0.44, k_center_z), mats["counter"])
	_b_box(batches, Vector3(0.66, 0.05, k_len + 0.04), Vector3(k_wall_x, f + 0.90, k_center_z), mats["concrete"])
	_b_box(batches, Vector3(0.54, 0.04, 0.60), Vector3(k_wall_x, f + 0.94, k_center_z - k_len * 0.24), mats["rust_metal"])
	# Іржавий холодильник (інколи нахилений)
	var fr_z := zp - 0.52
	_b_solid(batches, body, Vector3(0.70, 1.90, 0.70), Vector3(k_wall_x, f + 0.95, fr_z), mats["concrete"], Vector3(0.0, rng.randf_range(-0.18, 0.18), 0.0))
	# Перекинутий стілець у кухні
	_b_box(batches, Vector3(0.44, 0.44, 0.44), Vector3((kx0 + kx1) * 0.5, f + 0.22, k_center_z + 0.35), mats["wood"], Vector3(0.4, rng.randf() * TAU, 1.35))

# Меблі з колізією (залишено для сумісності)
static func _solid(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	_box(parent, size, pos, mat)
	_collider(parent, size, pos)

# ---- Покинута машина ----

static func _build_car(noise: FastNoiseLite, car: Dictionary, mats: Dictionary) -> Node3D:
	var x: float = car["x"]
	var z: float = car["z"]
	var node := Node3D.new()
	node.name = "Car"
	node.position = Vector3(x, surface_height(noise, x, z) + 0.05, z)
	node.rotation.y = car["yaw"]
	var paint: Material = mats["cars"][int(car["color"]) % 5]
	_box(node, Vector3(1.9, 0.7, 4.3), Vector3(0, 0.68, 0), paint)
	_box(node, Vector3(1.7, 0.62, 2.2), Vector3(0, 1.34, 0.2), paint)
	_box(node, Vector3(1.74, 0.46, 2.0), Vector3(0, 1.36, 0.2), mats["glass"], false)
	_box(node, Vector3(1.95, 0.18, 0.2), Vector3(0, 0.45, -2.18), mats["metal"])
	_box(node, Vector3(1.95, 0.18, 0.2), Vector3(0, 0.45, 2.18), mats["metal"])
	var wheel_mesh := CylinderMesh.new()
	wheel_mesh.top_radius = 0.37
	wheel_mesh.bottom_radius = 0.37
	wheel_mesh.height = 0.26
	wheel_mesh.radial_segments = 12
	for sx in [-0.92, 0.92]:
		for sz in [-1.35, 1.35]:
			var wheel := MeshInstance3D.new()
			wheel.mesh = wheel_mesh
			wheel.material_override = mats["tire"]
			wheel.position = Vector3(sx, 0.37, sz)
			wheel.rotation.z = PI * 0.5
			node.add_child(wheel)
	_collider(node, Vector3(2.0, 1.7, 4.4), Vector3(0, 0.85, 0))
	return node

# ---- Вуличний ліхтар (вмикається вночі) ----

static func _build_lamp(noise: FastNoiseLite, l: Dictionary, mats: Dictionary) -> Node3D:
	var x: float = l["x"]
	var z: float = l["z"]
	var lamp := Node3D.new()
	lamp.name = "StreetLamp"
	lamp.position = Vector3(x, surface_height(noise, x, z), z)
	lamp.rotation.y = atan2(-float(l["tx"]), -float(l["tz"])) # локальна -Z дивиться на дорогу

	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.06
	pole_mesh.bottom_radius = 0.1
	pole_mesh.height = 5.6
	pole_mesh.radial_segments = 8
	var pole := MeshInstance3D.new()
	pole.mesh = pole_mesh
	pole.material_override = mats["metal"]
	pole.position.y = 2.8
	lamp.add_child(pole)
	_box(lamp, Vector3(0.08, 0.08, 1.5), Vector3(0, 5.5, -0.7), mats["metal"])
	_box(lamp, Vector3(0.45, 0.14, 0.7), Vector3(0, 5.42, -1.4), mats["metal"])

	var glow := _mat(Color(0.95, 0.9, 0.75), 0.3)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.78, 0.45)
	glow.emission_energy_multiplier = 0.0
	_box(lamp, Vector3(0.36, 0.04, 0.56), Vector3(0, 5.33, -1.4), glow, false)

	var light := SpotLight3D.new()
	light.position = Vector3(0, 5.28, -1.4)
	light.rotation_degrees.x = -90.0
	light.light_color = Color(1.0, 0.8, 0.52)
	light.light_energy = 0.0
	light.spot_range = 13.0
	light.spot_angle = 58.0
	light.spot_attenuation = 0.8
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = 45.0
	light.distance_fade_length = 15.0
	light.visible = false
	lamp.add_child(light)

	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.14
	shape.height = 5.6
	col.shape = shape
	col.position.y = 2.8
	body.add_child(col)
	lamp.add_child(body)

	lamp.set_meta("light", light)
	lamp.set_meta("mat", glow)
	lamp.set_meta("threshold", l["threshold"])
	lamp.set_meta("flicker", l["flicker"])
	lamp.set_meta("level", 0.0)
	return lamp

# =================== РОСЛИННІСТЬ: дерева, кущі, трава ===================
# Усе розставляється лише від seed — у всіх гравців ліс однаковий.
# Нічого не ставимо на дорогу (з запасом на крону), на пляж і біля точки появи.
# Ті самі дерева малює радар (WorldGen.foliage_map).

static var TREE_TOTAL := 6000
static var BUSH_TOTAL := 3200
static var GRASS_CLUMPS := 2600       # трава мінімальна: невеликі кущики лише на галявинах
const TREE_NEAR := 145.0         # детальні дерева (з тінями та вітром)
const TREE_FAR := 900.0          # далі — спрощені дерева, ще далі туман
const BUSH_VIEW := 95.0
const GRASS_VIEW := 45.0
const TREE_CELL := 160.0
const BUSH_CELL := 80.0
const GRASS_CELL := 40.0

# Види дерев: 0 ялина, 1 сосна, 2 дуб, 3 береза, 4 клен, 5 осінній клен.
# Кущі на радарі мають вид 10 + тип.
const TREE_KINDS := 6
const KIND_NAMES := ["Spruce", "Pine", "Oak", "Birch", "Maple", "AutumnMaple"]
const KIND_COLOR := [
	Color(0.13, 0.28, 0.15), Color(0.18, 0.32, 0.17), Color(0.25, 0.41, 0.14),
	Color(0.47, 0.62, 0.25), Color(0.30, 0.48, 0.16), Color(0.82, 0.47, 0.13),
]
const KIND_TRUNK_R := [0.32, 0.32, 0.55, 0.24, 0.45, 0.45]
const KIND_CROWN_R := [3.4, 2.8, 3.8, 2.1, 3.3, 3.3]

static var foliage_map: Array = []   # [Vector2 позиція, int вид, float радіус крони, м]
# Для погоди (weather.gd): матеріали рослин (вітер) і список дерев, які може зламати буря.
static var foliage_materials: Array = []   # [листя/дерева, трава]
static var tree_list: Array = []           # див. build_props
static var tree_meshes: Array = []         # детальні сітки за видом дерева
static var foliage_version := 0

# ---- Швидка відстань до дороги (сітка 4 м, рахується один раз) ----
const RGRID_STEP := 4.0
const RGRID_FAR := 24.0
static var _rgrid := PackedFloat32Array()
static var _rgrid_n := 0

static func _build_road_grid() -> void:
	var n := int(MAP_SIZE / RGRID_STEP) + 1
	var half := MAP_SIZE * 0.5
	var g := PackedFloat32Array()
	g.resize(n * n)
	g.fill(RGRID_FAR)
	for r in ROADS:
		var a: Vector2 = r[0]
		var b: Vector2 = r[1]
		var x0 := maxi(0, int(floor((minf(a.x, b.x) - RGRID_FAR + half) / RGRID_STEP)))
		var x1 := mini(n - 1, int(ceil((maxf(a.x, b.x) + RGRID_FAR + half) / RGRID_STEP)))
		var z0 := maxi(0, int(floor((minf(a.y, b.y) - RGRID_FAR + half) / RGRID_STEP)))
		var z1 := mini(n - 1, int(ceil((maxf(a.y, b.y) + RGRID_FAR + half) / RGRID_STEP)))
		for gz in range(z0, z1 + 1):
			for gx in range(x0, x1 + 1):
				var k := gz * n + gx
				var d := dist_to_segment(Vector2(-half + gx * RGRID_STEP, -half + gz * RGRID_STEP), a, b)
				if d < g[k]:
					g[k] = d
	_rgrid = g
	_rgrid_n = n

# Відстань до найближчої дороги (до 24 м; далі — просто 24).
static func road_distance_fast(x: float, z: float) -> float:
	if _rgrid_n == 0:
		_build_road_grid()
	var half := MAP_SIZE * 0.5
	var gx := clampf((x + half) / RGRID_STEP, 0.0, float(_rgrid_n) - 1.001)
	var gz := clampf((z + half) / RGRID_STEP, 0.0, float(_rgrid_n) - 1.001)
	var ix := int(gx)
	var iz := int(gz)
	var fx := gx - ix
	var fz := gz - iz
	var k := iz * _rgrid_n + ix
	var top := lerpf(_rgrid[k], _rgrid[k + 1], fx)
	var bottom := lerpf(_rgrid[k + _rgrid_n], _rgrid[k + _rgrid_n + 1], fx)
	return lerpf(top, bottom, fz) - 1.5 # запас на похибку сітки

# ---- Розстановка ----

static func _spot_taken(spots: Dictionary, x: float, z: float, r: float) -> bool:
	var cx := floori(x / 8.0)
	var cz := floori(z / 8.0)
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var key := Vector2i(cx + dx, cz + dz)
			if not spots.has(key):
				continue
			for s in spots[key]:
				var v: Vector3 = s
				var ddx := v.x - x
				var ddz := v.y - z
				var rr := v.z + r
				if ddx * ddx + ddz * ddz < rr * rr:
					return true
	return false

static func _spot_put(spots: Dictionary, x: float, z: float, r: float) -> void:
	var key := Vector2i(floori(x / 8.0), floori(z / 8.0))
	if not spots.has(key):
		spots[key] = []
	spots[key].append(Vector3(x, z, r))

static func _pick_tree_kind(rng: RandomNumberGenerator, b: float) -> int:
	var r := rng.randf()
	if b < -0.12: # хвойний ліс
		if r < 0.55:
			return 0
		if r < 0.88:
			return 1
		return 3
	if b > 0.12: # листяний гай
		if r < 0.38:
			return 2
		if r < 0.62:
			return 4
		if r < 0.78:
			return 5
		return 3
	# мішаний ліс
	if r < 0.24:
		return 0
	if r < 0.4:
		return 1
	if r < 0.6:
		return 2
	if r < 0.8:
		return 3
	if r < 0.92:
		return 4
	return 5

static func _tint(rng: RandomNumberGenerator, spread: float) -> Color:
	var v := rng.randf_range(1.0 - spread, 1.0 + spread)
	return Color(
		v * rng.randf_range(0.94, 1.06),
		v * rng.randf_range(0.96, 1.04),
		v * rng.randf_range(0.92, 1.06),
		rng.randf() # фаза вітру
	)

static func _plan_foliage(seed_value: int, layout: Dictionary, noise: FastNoiseLite) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 7919 + 1013
	var forest := FastNoiseLite.new()
	forest.seed = seed_value + 501
	forest.frequency = 1.0 / 380.0
	forest.fractal_octaves = 3
	var biome := FastNoiseLite.new()
	biome.seed = seed_value + 777
	biome.frequency = 1.0 / 650.0
	biome.fractal_octaves = 2
	var meadow := FastNoiseLite.new()
	meadow.seed = seed_value + 909
	meadow.frequency = 1.0 / 140.0
	var half := MAP_SIZE * 0.5 - 30.0
	var spots := {}
	var road_half := ROAD_WIDTH * 0.5

	# Дерева: густі ліси й гаї там, де шум лісу високий, поодинокі — всюди.
	var trees := []
	var tries := TREE_TOTAL * 40
	while trees.size() < TREE_TOTAL and tries > 0:
		tries -= 1
		var x := rng.randf_range(-half, half)
		var z := rng.randf_range(-half, half)
		var roll := rng.randf()
		var dens := maxf(clampf((forest.get_noise_2d(x, z) + 0.02) * 2.6, 0.0, 1.0), 0.05)
		if roll > dens:
			continue
		if x * x + z * z < 40.0 * 40.0:
			continue
		if coast_distance(x, z) < 75.0:
			continue
		var kind := _pick_tree_kind(rng, biome.get_noise_2d(x, z))
		var s := rng.randf_range(0.8, 1.25)
		var crown: float = float(KIND_CROWN_R[kind]) * s
		if road_distance_fast(x, z) < road_half + crown + 2.0:
			continue
		var r := crown * 0.55
		if _spot_taken(spots, x, z, r):
			continue
		if not layout.is_empty() and is_blocked(layout, x, z, crown):
			continue
		_spot_put(spots, x, z, r)
		trees.append({
			"x": x, "z": z, "kind": kind, "s": s, "sy": s * rng.randf_range(0.9, 1.12),
			"yaw": rng.randf() * TAU, "tint": _tint(rng, 0.1),
		})

	# Кущі: біля лісів частіше, але трохи є всюди.
	var bushes := []
	tries = BUSH_TOTAL * 30
	while bushes.size() < BUSH_TOTAL and tries > 0:
		tries -= 1
		var x := rng.randf_range(-half, half)
		var z := rng.randf_range(-half, half)
		var roll := rng.randf()
		var dens := maxf(clampf((forest.get_noise_2d(x, z) + 0.12) * 1.8, 0.0, 0.8), 0.1)
		if roll > dens:
			continue
		if x * x + z * z < 26.0 * 26.0:
			continue
		if coast_distance(x, z) < 60.0:
			continue
		var s := rng.randf_range(0.7, 1.3)
		var r := 1.2 * s
		if road_distance_fast(x, z) < road_half + r + 1.2:
			continue
		if _spot_taken(spots, x, z, r * 0.8):
			continue
		if not layout.is_empty() and is_blocked(layout, x, z, r):
			continue
		_spot_put(spots, x, z, r * 0.8)
		bushes.append({
			"x": x, "z": z, "kind": rng.randi() % 3, "s": s, "sy": s * rng.randf_range(0.85, 1.15),
			"yaw": rng.randf() * TAU, "tint": _tint(rng, 0.1),
		})

	# Трава: мінімально — маленькі купки тільки на галявинах.
	var grass := []
	var clumps := 0
	tries = GRASS_CLUMPS * 25
	while clumps < GRASS_CLUMPS and tries > 0:
		tries -= 1
		var x := rng.randf_range(-half, half)
		var z := rng.randf_range(-half, half)
		var roll := rng.randf()
		var dens := clampf(meadow.get_noise_2d(x, z) * 2.5, 0.0, 1.0) * 0.8 + 0.04
		if roll > dens:
			continue
		if x * x + z * z < 8.0 * 8.0:
			continue
		if coast_distance(x, z) < 90.0:
			continue
		if road_distance_fast(x, z) < road_half + 2.4:
			continue
		clumps += 1
		var dry := noise.get_noise_2d(x * 0.035 + 55.0, z * 0.035 - 90.0) > 0.22
		var count := rng.randi_range(3, 6)
		for i in count:
			var gx := x + rng.randf_range(-1.6, 1.6)
			var gz := z + rng.randf_range(-1.6, 1.6)
			var kind := 2 if dry else (1 if rng.randf() < 0.2 else 0)
			var s := rng.randf_range(0.75, 1.35)
			grass.append({
				"x": gx, "z": gz, "kind": kind, "s": s, "sy": s * rng.randf_range(0.8, 1.2),
				"yaw": rng.randf() * TAU, "tint": _tint(rng, 0.12),
			})
	return { "trees": trees, "bushes": bushes, "grass": grass }

# ---- Матеріал рослин: колір вершин + легке гойдання на вітрі ----
# UV.x — наскільки вершина гойдається (0 — біля землі), UV.y = 1 — листя (його відтінок
# береться з INSTANCE_CUSTOM.rgb, щоб дерева одного виду не були однаковими).

const _FOLIAGE_SHADER := """
shader_type spatial;
render_mode %s;
uniform float wind = 0.1;
uniform float speed = 1.2;
uniform vec2 lean = vec2(0.0);   // нахил під сильним вітром (світові осі X/Z, метри на верхівці)
varying vec3 tint;
varying float mask;
void vertex() {
	tint = INSTANCE_CUSTOM.rgb;
	mask = UV.y;
	float t = TIME * speed + INSTANCE_CUSTOM.a * 6.2831;
	float s = sin(t) * 0.7 + sin(t * 2.17 + 1.3) * 0.3;
	float w = UV.x * wind;
	VERTEX.x += s * w;
	VERTEX.z += cos(t * 0.83 + 0.5) * w * 0.6;
	// Сильний вітер гне всі дерева в один бік (переводимо світовий напрямок у локальний).
	vec3 l = inverse(mat3(MODEL_MATRIX)) * vec3(lean.x, 0.0, lean.y);
	VERTEX += l * UV.x * (0.8 + 0.2 * s);
}
void fragment() {
	ALBEDO = COLOR.rgb * mix(vec3(1.0), tint, mask);
	ROUGHNESS = 0.95;
	SPECULAR = 0.12;
	%s
}
"""

static func _foliage_material(grass: bool) -> ShaderMaterial:
	var sh := Shader.new()
	if grass:
		# Трава двостороння і освітлюється як земля під нею.
		sh.code = _FOLIAGE_SHADER % ["cull_disabled", "NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);"]
	else:
		sh.code = _FOLIAGE_SHADER % ["cull_back", ""]
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("wind", 0.09 if grass else 0.11)
	m.set_shader_parameter("speed", 2.1 if grass else 1.1)
	return m

# ---- Будівельні блоки сіток ----

static func _vtx(st: SurfaceTool, p: Vector3, n: Vector3, c: Color, uv: Vector2) -> void:
	st.set_color(c)
	st.set_normal(n)
	st.set_uv(uv)
	st.add_vertex(p)

# Трикутник, який сам розвертається лицьовою стороною назовні (за нормалями).
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, ca: Color, cb: Color, cc: Color, ua: Vector2, ub: Vector2, uc: Vector2) -> void:
	if (b - a).cross(c - a).dot(na + nb + nc) > 0.0:
		_vtx(st, a, na, ca, ua)
		_vtx(st, c, nc, cc, uc)
		_vtx(st, b, nb, cb, ub)
	else:
		_vtx(st, a, na, ca, ua)
		_vtx(st, b, nb, cb, ub)
		_vtx(st, c, nc, cc, uc)

static func _sway(y: float, h_total: float) -> float:
	var t := clampf(y / h_total, 0.0, 1.0)
	return t * t

static var _ico_cache := {}

static func _ico_mid(verts: PackedVector3Array, mids: Dictionary, i: int, j: int) -> int:
	var key := Vector2i(mini(i, j), maxi(i, j))
	if mids.has(key):
		return mids[key]
	verts.append(((verts[i] + verts[j]) * 0.5).normalized())
	var idx := verts.size() - 1
	mids[key] = idx
	return idx

# Ікосфера: level 0 — 20 граней (далекі дерева), 1 — 80 граней (крони поблизу).
static func _icosphere(level: int) -> Array:
	if _ico_cache.has(level):
		return _ico_cache[level]
	var t := (1.0 + sqrt(5.0)) * 0.5
	var verts := PackedVector3Array([
		Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1),
	])
	for i in verts.size():
		verts[i] = verts[i].normalized()
	var faces: Array = [
		Vector3i(0, 11, 5), Vector3i(0, 5, 1), Vector3i(0, 1, 7), Vector3i(0, 7, 10), Vector3i(0, 10, 11),
		Vector3i(1, 5, 9), Vector3i(5, 11, 4), Vector3i(11, 10, 2), Vector3i(10, 7, 6), Vector3i(7, 1, 8),
		Vector3i(3, 9, 4), Vector3i(3, 4, 2), Vector3i(3, 2, 6), Vector3i(3, 6, 8), Vector3i(3, 8, 9),
		Vector3i(4, 9, 5), Vector3i(2, 4, 11), Vector3i(6, 2, 10), Vector3i(8, 6, 7), Vector3i(9, 8, 1),
	]
	for _l in level:
		var mids := {}
		var nf: Array = []
		for f in faces:
			var fi: Vector3i = f
			var a := _ico_mid(verts, mids, fi.x, fi.y)
			var b := _ico_mid(verts, mids, fi.y, fi.z)
			var c := _ico_mid(verts, mids, fi.z, fi.x)
			nf.append(Vector3i(fi.x, a, c))
			nf.append(Vector3i(fi.y, b, a))
			nf.append(Vector3i(fi.z, c, b))
			nf.append(Vector3i(a, b, c))
		faces = nf
	var res := [verts, faces]
	_ico_cache[level] = res
	return res

# Стовбур або гілка: трубка через точки pts (радіуси radii). marks — шанс темної плями (береза).
static func _tube(st: SurfaceTool, pts: PackedVector3Array, radii: PackedFloat32Array, segs: int, c0: Color, c1: Color, h_total: float, rng: RandomNumberGenerator, marks := 0.0, mark_col := Color(0.1, 0.1, 0.1)) -> void:
	var cnt := pts.size()
	var ring_p: Array = []
	var ring_n: Array = []
	for i in cnt:
		var axis := (pts[mini(i + 1, cnt - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var u := axis.cross(Vector3.FORWARD)
		if u.length_squared() < 0.01:
			u = axis.cross(Vector3.RIGHT)
		u = u.normalized()
		var w := axis.cross(u).normalized()
		var rp := PackedVector3Array()
		var rn := PackedVector3Array()
		for j in segs + 1:
			var a := TAU * float(j) / float(segs)
			var dir := u * cos(a) + w * sin(a)
			rp.append(pts[i] + dir * radii[i])
			rn.append(dir)
		ring_p.append(rp)
		ring_n.append(rn)
	for i in cnt - 1:
		var col0 := c0.lerp(c1, float(i) / float(cnt - 1))
		var col1 := c0.lerp(c1, float(i + 1) / float(cnt - 1))
		var uv0 := Vector2(_sway(pts[i].y, h_total), 0.0)
		var uv1 := Vector2(_sway(pts[i + 1].y, h_total), 0.0)
		var p0: PackedVector3Array = ring_p[i]
		var p1: PackedVector3Array = ring_p[i + 1]
		var n0: PackedVector3Array = ring_n[i]
		var n1: PackedVector3Array = ring_n[i + 1]
		for j in segs:
			var ca := col0
			var cb := col1
			if marks > 0.0 and rng.randf() < marks:
				ca = mark_col
				cb = mark_col
			var la := ca.srgb_to_linear()
			var lb := cb.srgb_to_linear()
			_tri(st, p0[j], p0[j + 1], p1[j], n0[j], n0[j + 1], n1[j], la, la, lb, uv0, uv0, uv1)
			_tri(st, p0[j + 1], p1[j + 1], p1[j], n0[j + 1], n1[j + 1], n1[j], la, lb, lb, uv0, uv1, uv1)

# Купка листя: горбкувата ікосфера, світліша зверху, темніша знизу (як справжня крона).
static func _blob(st: SurfaceTool, center: Vector3, rad: Vector3, level: int, dark: Color, light: Color, h_total: float, rng: RandomNumberGenerator, lumpy := 0.2, mask := 1.0) -> void:
	var ico: Array = _icosphere(level)
	var verts: PackedVector3Array = ico[0]
	var faces: Array = ico[1]
	var o1 := rng.randf() * 10.0
	var o2 := rng.randf() * 10.0
	var o3 := rng.randf() * 10.0
	var pos := PackedVector3Array()
	var nor := PackedVector3Array()
	pos.resize(verts.size())
	nor.resize(verts.size())
	for i in verts.size():
		var d := verts[i]
		var bump := 1.0 + lumpy * 1.6 * sin(d.x * 4.7 + o1) * sin(d.y * 3.9 + o2) * sin(d.z * 4.3 + o3) + rng.randf_range(-0.07, 0.07) * lumpy * 4.0
		var dy := d.y * (0.72 if d.y < 0.0 else 1.0) # пласкіший низ крони
		pos[i] = center + Vector3(d.x * rad.x, dy * rad.y, d.z * rad.z) * bump
		nor[i] = (d + Vector3(0.0, 0.3, 0.0)).normalized()
	for f in faces:
		var fi: Vector3i = f
		var t := clampf((verts[fi.x].y + verts[fi.y].y + verts[fi.z].y) / 3.0 * 0.5 + 0.5, 0.0, 1.0)
		var c := dark.lerp(light, t)
		var j := rng.randf_range(-0.05, 0.05)
		c = Color(clampf(c.r + j, 0.0, 1.0), clampf(c.g + j * 1.2, 0.0, 1.0), clampf(c.b + j * 0.6, 0.0, 1.0))
		var lc := c.srgb_to_linear()
		var a := pos[fi.x]
		var b := pos[fi.y]
		var cc := pos[fi.z]
		_tri(st, a, b, cc, nor[fi.x], nor[fi.y], nor[fi.z], lc, lc, lc,
			Vector2(_sway(a.y, h_total), mask), Vector2(_sway(b.y, h_total), mask), Vector2(_sway(cc.y, h_total), mask))

# Ярус ялинки: конус з «зубчастим» краєм, кінчики гілок трохи звисають.
static func _tier(st: SurfaceTool, base_y: float, top_y: float, r: float, segs: int, inner: Color, tip: Color, apex_col: Color, under: Color, h_total: float, rng: RandomNumberGenerator) -> void:
	var apex := Vector3(rng.randf_range(-0.08, 0.08), top_y, rng.randf_range(-0.08, 0.08))
	var ring := PackedVector3Array()
	var a0 := rng.randf() * TAU
	for j in segs:
		var a := a0 + TAU * float(j) / float(segs)
		var outer := j % 2 == 0
		var rr := r * (1.0 if outer else 0.74) * rng.randf_range(0.92, 1.06)
		var y := base_y - (r * 0.16 if outer else -r * 0.04)
		ring.append(Vector3(cos(a) * rr, y, sin(a) * rr))
	var centre := Vector3(0.0, base_y + (top_y - base_y) * 0.22, 0.0)
	var la := apex_col.srgb_to_linear()
	var lu := under.srgb_to_linear()
	var uva := Vector2(_sway(apex.y, h_total), 1.0)
	var uvc := Vector2(_sway(centre.y, h_total), 1.0)
	for j in segs:
		var k := (j + 1) % segs
		var p0 := ring[j]
		var p1 := ring[k]
		var n0 := Vector3(p0.x, r * 0.9, p0.z).normalized()
		var n1 := Vector3(p1.x, r * 0.9, p1.z).normalized()
		var c0 := (tip if j % 2 == 0 else inner).srgb_to_linear()
		var c1 := (tip if k % 2 == 0 else inner).srgb_to_linear()
		var u0 := Vector2(_sway(p0.y, h_total), 1.0)
		var u1 := Vector2(_sway(p1.y, h_total), 1.0)
		_tri(st, apex, p0, p1, Vector3.UP, n0, n1, la, c0, c1, uva, u0, u1)
		_tri(st, centre, p1, p0, Vector3.DOWN, Vector3.DOWN, Vector3.DOWN, lu, lu, lu, uvc, u1, u0)

static func _branch(st: SurfaceTool, from: Vector3, to: Vector3, r0: float, r1: float, c0: Color, c1: Color, h_total: float, rng: RandomNumberGenerator) -> void:
	_tube(st, PackedVector3Array([from, from.lerp(to, 0.5) + Vector3(0.0, 0.15, 0.0), to]), PackedFloat32Array([r0, (r0 + r1) * 0.5, r1]), 5, c0, c1, h_total, rng)

# ---- Дерева ----

static func _mesh_spruce(rng: RandomNumberGenerator) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const H := 11.5
	_tube(st, PackedVector3Array([Vector3(0, -0.5, 0), Vector3(0, 1.6, 0), Vector3(0, H * 0.5, 0)]), PackedFloat32Array([0.36, 0.28, 0.14]), 7, Color(0.3, 0.21, 0.14), Color(0.43, 0.31, 0.2), H, rng)
	var tiers := 6
	for i in tiers:
		var f := float(i) / float(tiers - 1)
		var base_y := lerpf(1.5, H * 0.74, f)
		var r := lerpf(3.4, 0.85, f) * rng.randf_range(0.93, 1.07)
		var top := base_y + lerpf(3.4, 2.7, f)
		var shade := rng.randf_range(0.92, 1.08)
		_tier(st, base_y, top, r, 12,
			Color(0.09, 0.22, 0.12) * shade, Color(0.17, 0.36, 0.19) * shade,
			Color(0.28, 0.47, 0.24) * shade, Color(0.05, 0.12, 0.07), H, rng)
	return st.commit()

static func _mesh_pine(rng: RandomNumberGenerator) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const H := 13.0
	var bark0 := Color(0.27, 0.2, 0.15)
	var bark1 := Color(0.66, 0.38, 0.22) # рудувата кора сосни вгорі
	_tube(st, PackedVector3Array([Vector3(0, -0.5, 0), Vector3(0.12, H * 0.3, 0.05), Vector3(0.3, H * 0.58, -0.08), Vector3(0.22, H * 0.8, 0.06), Vector3(0.15, H * 0.93, 0.0)]),
		PackedFloat32Array([0.38, 0.29, 0.22, 0.16, 0.07]), 7, bark0, bark1, H, rng)
	var dark := Color(0.08, 0.21, 0.12)
	var light := Color(0.27, 0.44, 0.24)
	_blob(st, Vector3(0.15, H * 0.94, 0.0), Vector3(2.3, 1.05, 2.3), 1, dark, light, H, rng, 0.24)
	var a0 := rng.randf() * TAU
	for k in 3:
		var a := a0 + TAU * float(k) / 3.0 + rng.randf_range(-0.3, 0.3)
		var base := Vector3(0.26, H * lerpf(0.64, 0.8, float(k) / 2.0), 0.0)
		var end := base + Vector3(cos(a) * 2.1, 1.0, sin(a) * 2.1)
		_branch(st, base, end, 0.13, 0.06, bark1, bark1, H, rng)
		var sc := rng.randf_range(0.85, 1.1)
		_blob(st, end + Vector3(0.0, 0.35, 0.0), Vector3(1.8, 0.85, 1.8) * sc, 1, dark, light, H, rng, 0.24)
	return st.commit()

static func _mesh_oak(rng: RandomNumberGenerator) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const H := 9.5
	var bark0 := Color(0.3, 0.24, 0.18)
	var bark1 := Color(0.43, 0.35, 0.26)
	_tube(st, PackedVector3Array([Vector3(0, -0.5, 0), Vector3(0.1, 1.5, 0.05), Vector3(0.05, H * 0.42, 0.12)]),
		PackedFloat32Array([0.62, 0.45, 0.34]), 8, bark0, bark1, H, rng)
	var dark := Color(0.16, 0.3, 0.1)
	var light := Color(0.43, 0.6, 0.22)
	_blob(st, Vector3(0.0, H * 0.7, 0.0), Vector3(2.9, 2.3, 2.9), 1, dark, light, H, rng)
	var a0 := rng.randf() * TAU
	for k in 3:
		var a := a0 + TAU * float(k) / 3.0 + rng.randf_range(-0.35, 0.35)
		var base := Vector3(0.05, H * 0.38, 0.12)
		var end := Vector3(cos(a) * 2.3, H * 0.6, sin(a) * 2.3)
		_branch(st, base, end, 0.24, 0.11, bark1, bark1, H, rng)
		var sc := rng.randf_range(0.9, 1.1)
		_blob(st, end + Vector3(0.0, 0.5, 0.0), Vector3(2.1, 1.7, 2.1) * sc, 1, dark, light, H, rng)
	_blob(st, Vector3(0.4, H * 0.88, -0.3), Vector3(1.9, 1.5, 1.9), 1, dark, light, H, rng)
	return st.commit()

static func _mesh_birch(rng: RandomNumberGenerator) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const H := 10.5
	var pts := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in 7:
		var t := float(i) / 6.0
		pts.append(Vector3(0.25 * sin(t * 2.2), lerpf(-0.4, H * 0.86, t), 0.12 * sin(t * 3.1)))
		radii.append(lerpf(0.25, 0.06, t))
	# Біла кора з чорними смужками, темніша біля землі.
	_tube(st, pts, radii, 6, Color(0.58, 0.56, 0.52), Color(0.93, 0.92, 0.88), H, rng, 0.28, Color(0.12, 0.11, 0.1))
	var dark := Color(0.31, 0.46, 0.14)
	var light := Color(0.68, 0.8, 0.34)
	var bark := Color(0.85, 0.84, 0.8)
	for k in 4:
		var t := float(k) / 3.0
		var y := H * lerpf(0.56, 0.9, t)
		var side := -1.0 if k % 2 == 0 else 1.0
		var c := Vector3(0.25 * sin(y / H * 0.86 * 2.2) + side * 0.75 * (1.0 - t * 0.6), y, rng.randf_range(-0.6, 0.6))
		if k < 3:
			_branch(st, Vector3(c.x * 0.2, y - 0.9, c.z * 0.2), c, 0.07, 0.03, bark, bark, H, rng)
		var sc := 1.0 - t * 0.25
		_blob(st, c, Vector3(1.35, 1.85, 1.35) * sc, 1, dark, light, H, rng, 0.22)
	return st.commit()

static func _mesh_maple(rng: RandomNumberGenerator, autumn: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const H := 8.8
	var bark0 := Color(0.33, 0.27, 0.21)
	var bark1 := Color(0.46, 0.39, 0.3)
	_tube(st, PackedVector3Array([Vector3(0, -0.5, 0), Vector3(0.08, 1.6, 0.0), Vector3(0.0, H * 0.5, 0.08)]),
		PackedFloat32Array([0.5, 0.37, 0.26]), 8, bark0, bark1, H, rng)
	var palettes: Array = []
	if autumn:
		palettes = [[Color(0.6, 0.3, 0.09), Color(0.94, 0.6, 0.2)], [Color(0.62, 0.45, 0.11), Color(0.98, 0.8, 0.3)]]
	else:
		palettes = [[Color(0.14, 0.31, 0.1), Color(0.47, 0.63, 0.22)], [Color(0.17, 0.34, 0.1), Color(0.52, 0.67, 0.25)]]
	var p0: Array = palettes[0]
	_blob(st, Vector3(0.0, H * 0.68, 0.0), Vector3(3.0, 2.5, 3.0), 1, p0[0], p0[1], H, rng)
	var a0 := rng.randf() * TAU
	for k in 3:
		var a := a0 + TAU * float(k) / 3.0
		var pal: Array = palettes[(k + 1) % 2]
		var c := Vector3(cos(a) * 1.8, H * rng.randf_range(0.6, 0.74), sin(a) * 1.8)
		if k < 2:
			_branch(st, Vector3(0.0, H * 0.45, 0.08), c, 0.2, 0.1, bark1, bark1, H, rng)
		_blob(st, c, Vector3(2.0, 1.7, 2.0) * rng.randf_range(0.9, 1.1), 1, pal[0], pal[1], H, rng)
	_blob(st, Vector3(0.0, H * 0.9, 0.0), Vector3(1.7, 1.4, 1.7), 1, p0[0], p0[1], H, rng)
	return st.commit()

# Спрощені дерева для далини (колір крони задає INSTANCE_CUSTOM).
static func _mesh_far(shape: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99 + shape
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bark0 := Color(0.24, 0.18, 0.13)
	var bark1 := Color(0.34, 0.26, 0.18)
	var g0 := Color(0.72, 0.72, 0.72)
	var g1 := Color(1.0, 1.0, 1.0)
	match shape:
		0: # ялина
			_tube(st, PackedVector3Array([Vector3(0, -0.5, 0), Vector3(0, 2.2, 0)]), PackedFloat32Array([0.32, 0.22]), 4, bark0, bark1, 11.5, rng)
			_tier(st, 1.5, 11.2, 3.3, 8, g0, Color(0.85, 0.85, 0.85), g1, Color(0.4, 0.4, 0.4), 11.5, rng)
		1: # сосна
			_tube(st, PackedVector3Array([Vector3(0, -0.5, 0), Vector3(0.2, 11.8, 0)]), PackedFloat32Array([0.34, 0.1]), 4, bark0, Color(0.6, 0.36, 0.22), 13.0, rng)
			_blob(st, Vector3(0.15, 12.0, 0.0), Vector3(2.6, 1.2, 2.6), 0, g0, g1, 13.0, rng, 0.1)
			_blob(st, Vector3(0.6, 10.4, 0.5), Vector3(1.8, 0.9, 1.8), 0, g0, g1, 13.0, rng, 0.1)
		_: # листяні
			_tube(st, PackedVector3Array([Vector3(0, -0.5, 0), Vector3(0, 5.0, 0)]), PackedFloat32Array([0.45, 0.26]), 4, bark0, bark1, 9.5, rng)
			_blob(st, Vector3(0.0, 6.6, 0.0), Vector3(3.1, 2.6, 3.1), 0, g0, g1, 9.5, rng, 0.1)
			_blob(st, Vector3(0.6, 8.2, -0.3), Vector3(2.0, 1.6, 2.0), 0, g0, g1, 9.5, rng, 0.1)
	return st.commit()

# ---- Кущі: 0 — звичайний, 1 — з червоними ягодами, 2 — квітучий ----

static func _mesh_bush(rng: RandomNumberGenerator, kind: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const H := 2.0
	var dark := Color(0.1, 0.24, 0.08)
	var light := Color(0.33, 0.5, 0.18)
	if kind == 1:
		dark = Color(0.08, 0.2, 0.09)
		light = Color(0.26, 0.42, 0.17)
	elif kind == 2:
		dark = Color(0.14, 0.3, 0.12)
		light = Color(0.42, 0.58, 0.24)
	var centres: Array = []
	var rads: Array = []
	var n := 4
	var a0 := rng.randf() * TAU
	for i in n:
		var a := a0 + TAU * float(i) / float(n)
		var off := 0.0 if i == 0 else 0.55
		var c := Vector3(cos(a) * off, rng.randf_range(0.5, 0.75) + (0.15 if i == 0 else 0.0), sin(a) * off)
		var r := Vector3(0.85, 0.72, 0.85) * rng.randf_range(0.75, 1.05)
		centres.append(c)
		rads.append(r)
		_blob(st, c, r, 1, dark, light, H, rng, 0.24)
	if kind != 0:
		var cols := [Color(0.8, 0.08, 0.1), Color(0.65, 0.05, 0.12)] if kind == 1 else [Color(0.98, 0.84, 0.92), Color(1.0, 0.95, 0.62), Color(0.98, 0.98, 0.95)]
		for i in 14:
			var bi := rng.randi() % n
			var c: Vector3 = centres[bi]
			var r: Vector3 = rads[bi]
			var d := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(0.0, 1.0), rng.randf_range(-1.0, 1.0)).normalized()
			var p := c + Vector3(d.x * r.x, d.y * r.y, d.z * r.z) * 1.04
			var col: Color = cols[rng.randi() % cols.size()]
			var sz := 0.09 if kind == 1 else 0.11
			_blob(st, p, Vector3(sz, sz * (1.0 if kind == 1 else 0.55), sz), 0, col * 0.8, col, H, rng, 0.0, 0.0)
	return st.commit()

# ---- Трава: 0 — зелена, 1 — з квіточками, 2 — суха ----

static func _mesh_grass(rng: RandomNumberGenerator, kind: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base := Color(0.22, 0.3, 0.12)
	var tip := Color(0.5, 0.6, 0.27)
	if kind == 2:
		base = Color(0.36, 0.34, 0.2)
		tip = Color(0.74, 0.66, 0.4)
	var lb := base.srgb_to_linear()
	var lm := base.lerp(tip, 0.55).srgb_to_linear()
	var lt := tip.srgb_to_linear()
	var up := Vector3.UP
	var tips: Array = []
	for i in 8:
		var a := rng.randf() * TAU
		var b := Vector3(cos(a), 0.0, sin(a)) * rng.randf_range(0.0, 0.22)
		var face := rng.randf() * TAU
		var side := Vector3(cos(face), 0.0, sin(face)) * rng.randf_range(0.025, 0.04)
		var h := rng.randf_range(0.35, 0.7)
		var bend := Vector3(cos(a), 0.0, sin(a)) * rng.randf_range(0.08, 0.22)
		var bl := b - side
		var br := b + side
		var ml := b + bend * 0.35 + Vector3(0.0, h * 0.55, 0.0) - side * 0.6
		var mr := b + bend * 0.35 + Vector3(0.0, h * 0.55, 0.0) + side * 0.6
		var t := b + bend + Vector3(0.0, h, 0.0)
		var u0 := Vector2(0.0, 1.0)
		var u1 := Vector2(0.4, 1.0)
		var u2 := Vector2(1.0, 1.0)
		_tri(st, bl, br, ml, up, up, up, lb, lb, lm, u0, u0, u1)
		_tri(st, br, mr, ml, up, up, up, lb, lm, lm, u0, u1, u1)
		_tri(st, ml, mr, t, up, up, up, lm, lm, lt, u1, u1, u2)
		tips.append(t)
	if kind == 1:
		var cols := [Color(1.0, 0.86, 0.25), Color(0.97, 0.97, 0.94), Color(0.66, 0.5, 0.9)]
		for i in 3:
			var c: Vector3 = tips[i] + Vector3(0.0, 0.03, 0.0)
			var lc: Color = (cols[rng.randi() % cols.size()] as Color).srgb_to_linear()
			var uv := Vector2(1.0, 0.0)
			for p in 5:
				var a0 := TAU * float(p) / 5.0
				var a1 := TAU * (float(p) + 0.5) / 5.0
				var e0 := c + Vector3(cos(a0), 0.0, sin(a0)) * 0.07
				var e1 := c + Vector3(cos(a1), 0.0, sin(a1)) * 0.07
				_tri(st, c, e0, e1, up, up, up, lc, lc, lc, uv, uv, uv)
	return st.commit()

# ---- Групування в MultiMesh по клітинках (далекі клітинки не малюються) ----

static func _add_cells(root: Node3D, name: String, mesh: Mesh, mat: Material, items: Array, cell: float, range_begin: float, range_end: float, shadows: bool) -> void:
	var cells := {}
	for it in items:
		var p: Vector3 = it[0]
		var key := Vector2i(floori(p.x / cell), floori(p.z / cell))
		if not cells.has(key):
			cells[key] = []
		cells[key].append(it)
	for key in cells:
		var k: Vector2i = key
		var list: Array = cells[key]
		var avg_y := 0.0
		for it in list:
			var p: Vector3 = it[0]
			avg_y += p.y
		var center := Vector3((k.x + 0.5) * cell, avg_y / list.size(), (k.y + 0.5) * cell)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true # без цього на деяких відеокартах рослини стають чорними
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = list.size()
		for i in list.size():
			var it: Array = list[i]
			var p: Vector3 = it[0]
			var yaw: float = it[1]
			var sc: Vector3 = it[2]
			var b := Basis(Vector3.UP, yaw) * Basis.from_scale(sc)
			mm.set_instance_transform(i, Transform3D(b, p - center))
			mm.set_instance_color(i, Color.WHITE)
			mm.set_instance_custom_data(i, it[3])
		var node := MultiMeshInstance3D.new()
		node.name = "%s_%d_%d" % [name, k.x, k.y]
		node.multimesh = mm
		node.material_override = mat
		node.position = center
		node.visibility_range_begin = range_begin
		node.visibility_range_end = range_end
		node.visibility_range_end_margin = 8.0
		if range_begin > 0.0:
			node.visibility_range_begin_margin = 8.0
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(node)
		# Запам'ятовуємо, де лежить кожен екземпляр — щоб буря могла «прибрати» зламане дерево.
		for i in list.size():
			var it: Array = list[i]
			it.resize(4)
			it.append(node)
			it.append(i)

static func build_props(seed_value: int, layout: Dictionary = {}) -> Node3D:
	var root := Node3D.new()
	root.name = "Props"
	var noise := make_noise(seed_value)
	var plan := _plan_foliage(seed_value, layout, noise)

	# Форма дерев однакова у всіх гравців (фіксований seed).
	var mrng := RandomNumberGenerator.new()
	mrng.seed = 424242
	var leaf_mat := _foliage_material(false)
	var grass_mat := _foliage_material(true)
	foliage_materials = [leaf_mat, grass_mat]
	tree_list = []
	var near_meshes := [_mesh_spruce(mrng), _mesh_pine(mrng), _mesh_oak(mrng), _mesh_birch(mrng), _mesh_maple(mrng, false), _mesh_maple(mrng, true)]
	var far_meshes := [_mesh_far(0), _mesh_far(1), _mesh_far(2)]
	var far_of := [0, 1, 2, 2, 2, 2]
	var far_scale := [Vector3.ONE, Vector3.ONE, Vector3.ONE, Vector3(0.62, 1.08, 0.62), Vector3(0.95, 0.9, 0.95), Vector3(0.95, 0.9, 0.95)]
	tree_meshes = near_meshes

	var near_items: Array = []
	for i in TREE_KINDS:
		near_items.append([])
	var far_items: Array = [[], [], []]
	var trunk_shapes: Array = []
	for kind in TREE_KINDS:
		var cs := CylinderShape3D.new()
		cs.radius = KIND_TRUNK_R[kind]
		cs.height = 4.5
		trunk_shapes.append(cs)
	var bodies := {}
	foliage_map = []
	var has_grid := layout.has("grid")
	if has_grid and not layout.has("trees"):
		layout["trees"] = []

	for t in plan["trees"]:
		var x: float = t["x"]
		var z: float = t["z"]
		var kind: int = t["kind"]
		var s: float = t["s"]
		var sy: float = t["sy"]
		var yaw: float = t["yaw"]
		var tint: Color = t["tint"]
		var pos := Vector3(x, surface_height(noise, x, z) - 0.25, z)
		var near_item := [pos, yaw, Vector3(s, sy, s), tint]
		near_items[kind].append(near_item)
		var fs: Vector3 = far_scale[kind]
		var kc: Color = (KIND_COLOR[kind] as Color).srgb_to_linear()
		var far_item := [pos, yaw, Vector3(s * fs.x, sy * fs.y, s * fs.z), Color(kc.r * tint.r, kc.g * tint.g, kc.b * tint.b, tint.a)]
		far_items[far_of[kind]].append(far_item)
		# Стовбур — справжня перешкода для гравців, зомбі й машин.
		var key := Vector2i(floori(x / TREE_CELL), floori(z / TREE_CELL))
		if not bodies.has(key):
			var nb := StaticBody3D.new()
			nb.name = "Trunks_%d_%d" % [key.x, key.y]
			root.add_child(nb)
			bodies[key] = nb
		var body: StaticBody3D = bodies[key]
		var col := CollisionShape3D.new()
		col.shape = trunk_shapes[kind]
		col.position = pos + Vector3(0.0, 2.25, 0.0)
		body.add_child(col)
		tree_list.append({
			"pos": pos, "kind": kind, "yaw": yaw, "s": s, "sy": sy, "tint": tint,
			"near": near_item, "far": far_item, "col": col, "fallen": false,
		})
		var crown: float = float(KIND_CROWN_R[kind]) * s
		foliage_map.append([Vector2(x, z), kind, crown])
		if has_grid:
			var item := { "x": x, "z": z, "r": float(KIND_TRUNK_R[kind]) * s }
			layout["trees"].append(item)
			_grid_put(layout["grid"], "trees", item, Vector2(x, z), float(item["r"]))

	for kind in TREE_KINDS:
		_add_cells(root, "Trees" + KIND_NAMES[kind], near_meshes[kind], leaf_mat, near_items[kind], TREE_CELL, 0.0, TREE_NEAR, true)
	for f in 3:
		_add_cells(root, "FarTrees%d" % f, far_meshes[f], leaf_mat, far_items[f], TREE_CELL, TREE_NEAR, TREE_FAR, false)

	var bush_items: Array = [[], [], []]
	for b in plan["bushes"]:
		var x: float = b["x"]
		var z: float = b["z"]
		var kind: int = b["kind"]
		var s: float = b["s"]
		var sy: float = b["sy"]
		var pos := Vector3(x, surface_height(noise, x, z) - 0.12, z)
		bush_items[kind].append([pos, float(b["yaw"]), Vector3(s, sy, s), b["tint"]])
		foliage_map.append([Vector2(x, z), 10 + kind, 1.1 * s])
	for kind in 3:
		_add_cells(root, "Bushes%d" % kind, _mesh_bush(mrng, kind), leaf_mat, bush_items[kind], BUSH_CELL, 0.0, BUSH_VIEW, false)

	var grass_items: Array = [[], [], []]
	for g in plan["grass"]:
		var x: float = g["x"]
		var z: float = g["z"]
		var kind: int = g["kind"]
		var s: float = g["s"]
		var sy: float = g["sy"]
		var pos := Vector3(x, surface_height(noise, x, z) - 0.04, z)
		grass_items[kind].append([pos, float(g["yaw"]), Vector3(s, sy, s), g["tint"]])
	for kind in 3:
		_add_cells(root, "Grass%d" % kind, _mesh_grass(mrng, kind), grass_mat, grass_items[kind], GRASS_CELL, 0.0, GRASS_VIEW, false)

	foliage_version += 1
	return root
