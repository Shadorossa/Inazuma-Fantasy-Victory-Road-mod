-- ===== EVT Furor hud BEGIN =====
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.Furor = VictoryRoadDeluxe.Furor or {}
VictoryRoadDeluxe.Furor.hud = VictoryRoadDeluxe.Furor.hud or {}
VictoryRoadDeluxe.Furor.hud.KEY = "VictoryRoadDeluxe.furor_gauge"
VictoryRoadDeluxe.Furor.hud.CMD = @crc:CMND_VRFW_TEAM_MOMENTUM@
-- The bars' place: fields of the part's native table (Code/scoreboard_edge.toml), the one source other mods' HUD
-- pieces read too; a bar's crest-side inset = inward reach - REACH[side].max, its middle = middle - RISE[side].max.
VictoryRoadDeluxe.Furor.hud.EDGE_TABLE = "VictoryRoadDeluxe/Hud.ScoreboardEdge"
VictoryRoadDeluxe.Furor.hud.EDGE_MIDDLE = 1
VictoryRoadDeluxe.Furor.hud.EDGE_INWARD = 2
VictoryRoadDeluxe.Furor.hud.LOCATOR_SPAN = 670                  -- x distance from _pos_hp01 to _pos_hp02, layout units
VictoryRoadDeluxe.Furor.hud.FPS = 60                            -- Strikers' animation frames per second
VictoryRoadDeluxe.Furor.hud.STRIPE_FRAMES = 3                   -- Strikers frames per stripe frame (Up_tex / Down_tex IMGY keys)
VictoryRoadDeluxe.Furor.hud.PULSE_FRAMES = 60                   -- the flames' glow and Max's pulse (0 -> top at 30 -> 0 at 60)
VictoryRoadDeluxe.Furor.hud.GLOW_ALPHA = 0.5                    -- Base_eff's top alpha
VictoryRoadDeluxe.Furor.hud.STRIPE_ALPHA = 0.5                  -- Up_tex / Down_tex alpha
VictoryRoadDeluxe.Furor.hud.SPARK_SCALE = 0.3                   -- a sparkle's scale at its start (1 at its end)
VictoryRoadDeluxe.Furor.hud.EASE_SECONDS = 0.15
VictoryRoadDeluxe.Furor.hud.FRAME_SECONDS = VRFW.commands.FRAME_SECONDS          -- this frame's seconds (the retail command)
VictoryRoadDeluxe.Furor.hud.PROBE_STEP = 100
VictoryRoadDeluxe.Furor.hud.PROBE_WAIT = 2
VictoryRoadDeluxe.Furor.hud.SETTLE = 1
VictoryRoadDeluxe.Furor.hud.SNAP = 2
VictoryRoadDeluxe.Furor.hud.LOGS = 0
VictoryRoadDeluxe.Furor.hud.MAX_LOGS = 40                       -- loader.log lines of this block at most
VictoryRoadDeluxe.Furor.hud.FILL_FRAMES = 10                    -- frames after a show or a layer change in which the frame quad's look is set again
-- Layout of the button glyph.
VictoryRoadDeluxe.Furor.hud.PROMPT_INNER = 198
VictoryRoadDeluxe.Furor.hud.PROMPT_SCALE = 0.66
VictoryRoadDeluxe.Furor.hud.PROMPT_TRIES = 8                    -- placements until the glyph sits on its target, else it stays hidden
VictoryRoadDeluxe.Furor.hud.PROBE_TRIES = 6
VictoryRoadDeluxe.Furor.hud.UNIT_TOLERANCE = 0.02               -- relative difference of the x and y units accepted as uniform
-- The start cost preview (Furor/gauge.toml [add.form] preview_*, start_cost_share, asked once per opening of the RB
-- technique menu, whose open and close the Spirit HUD sends as this menu event): the grey twin of the fill windows.
VictoryRoadDeluxe.Furor.hud.TECH_MENU_EVENT = "VictoryRoadDeluxe.technique_menu"
VictoryRoadDeluxe.Furor.hud.PREVIEW_OWNER = "VictoryRoadDeluxe.furor_hud.preview"
VictoryRoadDeluxe.Furor.hud.COST_ATLAS = "#/menu/02_btl/furor_gauge_cost/furor_gauge_cost.g4tx"
-- generated BEGIN
-- by research/tools/InazumaStrikers/furor_owner_textures_build.py (scratch repo); the trough box holds every fill-type piece
VictoryRoadDeluxe.Furor.hud.STEPS = 48
VictoryRoadDeluxe.Furor.hud.ATLASES = {"#/menu/02_btl/furor_gauge/furor_gauge.g4tx", "#/menu/02_btl/furor_gauge_up/furor_gauge_up.g4tx", "#/menu/02_btl/furor_gauge_up2/furor_gauge_up2.g4tx", "#/menu/02_btl/furor_gauge_down/furor_gauge_down.g4tx", "#/menu/02_btl/furor_gauge_down2/furor_gauge_down2.g4tx"}
VictoryRoadDeluxe.Furor.hud.ATLAS_OF = {max = 1, trough = 1, spark = 1, base = 1, glow = 1}
VictoryRoadDeluxe.Furor.hud.STRIPE_ATLAS = {up = {2, 2, 3, 3}, down = {4, 4, 5, 5}}
VictoryRoadDeluxe.Furor.hud.SIZES = {max = {336.0, 66.0}, box = {306.0, 42.0}, spark = {24.0, 24.0}}
-- layout units of crop step k (crest-side gap + k / STEPS of the fill art); fill registered in the box at side 0 (28, 5) px, side 1 (15, 6) px
VictoryRoadDeluxe.Furor.hud.CROP = {[0] = {13.5, 19.5, 25.5, 31.5, 37.5, 43.5, 49.5, 55.5, 61.5, 67.5, 73.5, 79.5, 85.5, 91.5, 97.5, 103.5, 109.5, 115.5, 121.5, 127.5, 133.5, 139.5, 145.5, 151.5, 157.5, 163.5, 169.5, 175.5, 181.5, 187.5, 193.5, 199.5, 205.5, 211.5, 217.5, 223.5, 229.5, 235.5, 241.5, 247.5, 253.5, 259.5, 265.5, 271.5, 277.5, 283.5, 289.5, 295.5}, [1] = {11.625, 17.625, 23.625, 29.625, 35.625, 41.625, 47.625, 53.625, 59.625, 65.625, 71.625, 77.625, 83.625, 89.625, 95.625, 101.625, 107.625, 113.625, 119.625, 125.625, 131.625, 137.625, 143.625, 149.625, 155.625, 161.625, 167.625, 173.625, 179.625, 185.625, 191.625, 197.625, 203.625, 209.625, 215.625, 221.625, 227.625, 233.625, 239.625, 245.625, 251.625, 257.625, 263.625, 269.625, 275.625, 281.625, 287.625, 293.625}}
VictoryRoadDeluxe.Furor.hud.REACH = {[0] = {max = 21.0, box = 7.5}, [1] = {max = 19.5, box = 4.5}}
VictoryRoadDeluxe.Furor.hud.RISE = {[0] = {max = 0.0, box = -1.5}, [1] = {max = 0.0, box = -1.5}}
VictoryRoadDeluxe.Furor.hud.SPRITES = {
  [0] = {max = 4140320618, trough = 1698589636, spark = 3583545707,
    base = {871317724, 2867204454, 3722519024, 1132835923, 880968901, 2911622527, 3666666985, 1244919928, 1026869486, 1576222987, 720662941, 3019710503, 3304722609, 1520338194, 765048196, 3029394494, 3281507496, 1395181881, 607123887, 1994265288, 31007326, 2563797988, 4023862130, 1907611345, 112518727, 2680010749, 3904538475, 2013633274, 251832940, 1875190665, 415372063, 2177581733, 4140593715, 1755899792, 531617542, 2259060412, 4053906986, 1629399995, 370776877, 545568078, 1468237272, 3465204834, 3113084148, 669610327, 1357791681, 3387363451, 3202359533, 777993596},
    glow = {2185861426, 457230472, 1816655902, 4062408125, 2233752875, 472714385, 1797929991, 4220854678, 2358382848, 3965032677, 2605885555, 39582153, 1969015135, 3946339580, 2621402218, 87440848, 1915817286, 3800961239, 2508791873, 3346582310, 2961177520, 695642634, 1584503452, 3222605631, 3071426473, 773549587, 1495031429, 3382919956, 3198448514, 3731094119, 2841955057, 812489547, 1198173149, 3641589374, 2919829224, 922771282, 1074229188, 3501748821, 2814329539, 2434952352, 3861208118, 2133593484, 137051418, 2521802937, 3779631151, 2017577365, 256309507, 2683954322},
    up = {{770142821, 3035505631, 3286831945, 1569556202, 713733756, 3011766214, 3297040208, 1413204673, 591198807, 1140552626, 888947492, 2918519454, 3673301512, 1150728107, 865175357, 2862143111, 3718243857, 1294007168, 975686422, 1758863473, 533795047, 2262319453, 4057952715, 1874584680, 415028478, 2176156996, 4138907090, 1712171075, 285907157, 1909264688, 113910182, 2680385564, 3905175690, 1990251817, 27780543, 2561586181, 4020864147, 2132187394, 135375252, 1049397239, 1233893217, 3498239707, 2810566221, 971064302, 1323725688, 3622773442, 2699563604, 811012037}, {1062395275, 2791017521, 3512515751, 1329080580, 943659410, 2704689192, 3593566398, 1183737135, 831083961, 1364122716, 642378954, 3208691056, 3360132582, 1445140549, 556017875, 3089987945, 3475655167, 1603621998, 680682744, 2053345183, 224706313, 2490232499, 3815431717, 2098088838, 168393488, 2466261674, 3825670716, 1958217645, 62863163, 1668857566, 343903816, 2373378034, 4201770852, 1679129287, 319965777, 2317032427, 4246481789, 1839412972, 446957178, 741943321, 1530796175, 3258403125, 3039852963, 726985728, 1548999830, 3311045932, 2992487866, 585277483}, {2280569582, 518515540, 1776344002, 4152643169, 2156101367, 428486477, 1854742491, 4264690250, 2301965020, 3924998969, 2666892207, 134011413, 1895557763, 4003430176, 2576895926, 9510412, 2006331034, 3878236939, 2418934685, 3269454074, 3050887276, 751929814, 1540798784, 3316788451, 2998213749, 733760975, 1555791193, 3422838984, 3137556574, 3687111099, 2898520365, 902477975, 1120765953, 3702070690, 2880318772, 849837198, 1168133144, 3575599497, 2719506719, 2491764604, 3816980458, 2055941712, 227286726, 2481490789, 3840916467, 2112285257, 182573791, 2589902670}, {439976535, 2201015277, 4097303419, 1783854808, 492062286, 2220693492, 4082771810, 1675967219, 350358117, 1948615552, 52605718, 2586567340, 3979137594, 1934116761, 72316687, 2638620341, 3930134051, 2063469490, 234437412, 1594413123, 672129237, 2970005871, 3321987577, 1483019354, 794961100, 3060495734, 3245098464, 1372805233, 651454695, 1175707906, 823447956, 2820505646, 3743068344, 1098786075, 913905037, 2943370295, 3631707297, 1221093680, 1070553510, 156399557, 2119518035, 3881572073, 2421892735, 239055836, 2033746762, 3761361648, 2536956518, 126484471}},
    down = {{4159873721, 1862005507, 435995541, 2274907702, 4036978336, 1771452186, 512821132, 2385386013, 4180224651, 2582553454, 4008285176, 2011218498, 15200980, 2659411831, 3917764577, 1888290395, 126498509, 2536844124, 3761380298, 2999185581, 3318005819, 1556976001, 734699799, 3048092852, 3265856546, 1537234328, 749167886, 3155720351, 3407824905, 2883109356, 3705663866, 1171693760, 852594774, 2897544693, 3685889379, 1119577305, 901534799, 2768456158, 3523508552, 3835254571, 2476631997, 177681927, 2106590865, 3824456498, 2498995108, 234549790, 2063450760, 3930251033}, {3846638935, 2085510381, 189361275, 2502818264, 3794454862, 2065930484, 203728994, 2627450355, 3952903525, 2338000000, 4233903126, 1700097452, 307387706, 2352400537, 4214355983, 1647880629, 356489507, 2239792306, 4068979748, 2692112195, 3614535637, 1316503151, 964628217, 2803604314, 3491539916, 1226177142, 1041418976, 2930628465, 3651856359, 3110956546, 3463077524, 1466109742, 543440824, 3187714587, 3372718733, 1343146807, 654965665, 3082217008, 3232880294, 4130142405, 2167130195, 404920809, 1864739199, 4047584476, 2252737610, 525295088, 1749577062, 4176965879}, {1576757810, 3304209288, 3019180830, 764518077, 1519824427, 3282042769, 3029913351, 606589590, 1394663936, 870804453, 1155554163, 3723037385, 2867739231, 881504252, 1133354858, 3666136784, 2911108678, 1027400663, 1245434689, 415905830, 1875708080, 4140062986, 2177067420, 531102783, 1755368617, 4054424851, 2259594629, 370257940, 1628864642, 30476647, 1993751025, 4024395851, 2564315357, 113036670, 1908145640, 3904023634, 2679479492, 252346709, 2014163395, 1318100896, 966242102, 2694774412, 3617181210, 1241340857, 1056598831, 2817735317, 3505654275, 1078663058}, {3224130187, 1495597873, 773993383, 2957420036, 3342964370, 1581827880, 693106622, 3119573551, 3472349881, 2922402652, 3644285898, 1077817968, 926483174, 2841483077, 3730483155, 1196684905, 810862335, 2699811694, 3622628344, 2233270431, 4061802505, 1796432307, 471093541, 2188428422, 4118279184, 1820239274, 460952892, 2345044141, 4240554043, 2617651678, 3942711624, 1913147634, 84893796, 2607543751, 3966551377, 1969591531, 40019069, 2464004588, 3856304506, 3544688409, 2755696527, 1028245045, 1246688931, 3559547648, 2737656726, 975438380, 1294152378, 3718000427}}},
  [1] = {max = 689467017, trough = 202328285, spark = 3799611128,
    base = {1475205439, 3471083653, 3118708755, 663170480, 1350573350, 3381218460, 3197008906, 774988187, 1496731917, 972151016, 1324804222, 3623860676, 2700642642, 1050418417, 1234906215, 3499261405, 2811579723, 925520090, 1076715596, 316443435, 1708899261, 4241680903, 2346048145, 363941682, 1656127396, 4223610398, 2360876680, 470221593, 1795175311, 197638762, 2092993276, 3855211334, 2463034320, 212500083, 2074955493, 3802406751, 2510499785, 85733976, 1914372814, 1149643949, 864099387, 2861059457, 3717168407, 1139534004, 887937058, 2917501336, 3672291598, 1247650975},
    glow = {3863675089, 2135052651, 138764797, 2518807646, 3777414344, 2016384370, 254322148, 2677520501, 3901786339, 2287403270, 4283445648, 1717133354, 291393724, 2402993439, 4164810121, 1630839859, 372479141, 2257357108, 4052466082, 2742702789, 3564986963, 1299461097, 980616063, 2753009372, 3541083722, 1243215856, 1025427302, 2913065719, 3668372065, 3126944644, 3446035218, 1416561320, 594031166, 3171723165, 3389757195, 1392690865, 604370471, 3032148918, 3283999520, 4112577859, 2183644629, 456037487, 1814668537, 4065145178, 2236219852, 474173558, 1799643360, 4227562865},
    up = {{1154896252, 3722379462, 2866294864, 884778483, 1136366949, 3669148895, 2914382921, 1024125400, 1242421582, 717901995, 1573740605, 3301192071, 3015901457, 765957298, 1520477220, 3282695582, 3031352584, 605149337, 1394010127, 31916904, 1994404862, 4025049668, 2565755602, 109758321, 1905129447, 3901007453, 2676201163, 255626074, 2017180620, 419181097, 1878721215, 4143076101, 2180342675, 529659440, 1754711718, 4053767964, 2258151306, 371702299, 1629522573, 1472046318, 549098616, 3115566530, 3467965780, 1355833591, 668422241, 3202220507, 3386454349, 1499868380}, {1449393810, 3479875368, 3094192062, 638126621, 1359886987, 3355929393, 3204471719, 801064502, 1488484000, 947912517, 1333317587, 3597770345, 2708909823, 1058159452, 1209338826, 3508296304, 2786814694, 916748151, 1101219809, 324185222, 1683332112, 4250717610, 2321284412, 339699871, 1664636937, 4197517747, 2369141029, 495527092, 1787696162, 172596679, 2102308177, 3829923051, 2470497405, 220486110, 2049141064, 3811195122, 2485979236, 76682741, 1939154275, 1158155008, 839859094, 2869324332, 3691076282, 1113968409, 895680399, 2892738101, 3681328803, 1272152882}, {4007631351, 2010564685, 13760731, 2662690168, 3920780782, 1891306580, 129776834, 2533564755, 3758363077, 2160302112, 4156860598, 1858992396, 432720282, 2276351033, 4037635247, 1772109077, 514264451, 2383941650, 4179566724, 2884553699, 3706321781, 1172351695, 854039129, 2894270458, 3682877292, 1116565206, 898260544, 2771731409, 3526521671, 3002464930, 3321023028, 1559993230, 737979160, 3046653627, 3265203757, 1536581527, 747728641, 3157160592, 3408478726, 4256459877, 2327010547, 330960201, 1690123743, 4208568444, 2380175594, 349686096, 1674639814, 4084196439}, {1929945422, 3925995764, 2634465378, 56776129, 1952802135, 3983291629, 2590704763, 181672426, 2110990716, 487891097, 1779666959, 4078617013, 2216554787, 444163200, 1836995606, 4101440940, 2205168954, 332343467, 1690835005, 909767514, 1094632396, 3627520630, 2939200224, 827602755, 1179846613, 3747239535, 2824693497, 954366824, 1340427262, 790807067, 1478881933, 3240928055, 3056309153, 676267522, 1598568084, 3326175022, 2974177208, 569985577, 1459518143, 1617122524, 392455242, 2389521904, 4184474982, 1729007813, 269066323, 2298540521, 4261921151, 1857608942}},
    down = {{3465876450, 1469858392, 547058382, 3204441965, 3388528635, 1358005825, 670480087, 3075058502, 3226377168, 2693337653, 3616416419, 1317499673, 964707215, 2816792108, 3504596666, 1240119040, 1055754134, 2924648967, 3646270097, 2342797814, 4238569824, 1705648346, 313331788, 2362017263, 4224628089, 1657267395, 364958805, 2239744452, 4068014418, 2462019767, 3854057505, 2091979163, 196485389, 2513613998, 3805643832, 2078070146, 215737620, 2623862917, 3949185043, 3724469872, 2868500198, 871401308, 1157085130, 3667075689, 2912162559, 882721605, 1134195667, 3542445634}, {3693132812, 1160375734, 841932064, 2890549379, 3679287317, 1111763375, 893589817, 2784756904, 3539678270, 2990325211, 3309014349, 1546837239, 724954209, 3042015682, 3260434772, 1532958958, 743975032, 3169269225, 3420456319, 2568089112, 3994476174, 1998556980, 1621922, 2658937345, 3917159063, 1886538541, 125139899, 2546624042, 3771553468, 2148196185, 4144885711, 1845804661, 419663587, 2271681344, 4032834518, 1768520300, 510544634, 2396084075, 4191578109, 3477817758, 3092019464, 558180530, 1447172132, 3357969799, 3206659345, 640216235, 1362091069, 3247489452}, {1688001385, 4254436051, 2324871749, 351678438, 1676746608, 4210577098, 2382331484, 490759117, 1783059291, 176216766, 2106059304, 3834559378, 2475264772, 233643687, 2062167601, 3823337355, 2497990429, 73093772, 1935434266, 565021053, 1454029291, 3483625553, 3097811143, 650136932, 1372028402, 3368954952, 3217628382, 796262735, 1483813337, 951498812, 1337034922, 3602438416, 2713708934, 1071348773, 1222397107, 3520404745, 2798792095, 913125390, 1097466008, 2012688123, 15736429, 2583252951, 4009656129, 1889200866, 127785588, 2660535246, 3918773080, 2032969417}, {4182500304, 1614983786, 390431484, 2300647263, 4263913417, 1731163763, 271075045, 2157402996, 4153437154, 2539119111, 3763393169, 2035909419, 241087421, 2419729950, 3879540360, 2117355314, 154367908, 2576116277, 4002110115, 3162157508, 3413999954, 1383387368, 628351102, 3138876893, 3423618379, 1427707121, 572400743, 2996910582, 3315992928, 2774630533, 3529945107, 1265623465, 1013502271, 2718712988, 3574297610, 1275209136, 990188838, 2881095863, 3703388193, 3927971394, 2636588756, 70154094, 1932085240, 3981300315, 2588598989, 54768503, 1950647265, 3841695344}}},
}
-- generated END
-- ATLAS_OF / STRIPE_ATLAS name an atlas by its place in ATLASES; their ids come from the atlas paths
do
  local hud = VictoryRoadDeluxe.Furor.hud
  local id = {}
  for i, path in ipairs(hud.ATLASES) do id[i] = VRFW.crc32(path) end
  hud.COST_ATLAS_ID = VRFW.crc32(hud.COST_ATLAS)
  hud.ATLAS_ID_OF = {}
  for part, i in pairs(hud.ATLAS_OF) do hud.ATLAS_ID_OF[part] = id[i] end
  hud.STRIPE_ATLAS_ID = {}
  for look, list in pairs(hud.STRIPE_ATLAS) do
    hud.STRIPE_ATLAS_ID[look] = {}
    for f, i in ipairs(list) do hud.STRIPE_ATLAS_ID[look][f] = id[i] end
  end
end
-- The Strikers sparkle of a full gauge (frozen data of furor_strikers_build): UNIT = layout units per sparkle unit.
VictoryRoadDeluxe.Furor.hud.UNIT = 1.5
VictoryRoadDeluxe.Furor.hud.MAX_TO_CREST = {[0] = 210, [1] = 211}
VictoryRoadDeluxe.Furor.hud.MAX_MIDDLE = 22
VictoryRoadDeluxe.Furor.hud.SPARK_SLOTS = 13
VictoryRoadDeluxe.Furor.hud.SPARK_LIFE = 30
VictoryRoadDeluxe.Furor.hud.SPARKS = {
  {slot = 1, start = 0, x0 = 192, y0 = 31, x1 = 192, y1 = -1},
  {slot = 2, start = 10, x0 = 184, y0 = 39, x1 = 176, y1 = 7},
  {slot = 3, start = 20, x0 = 192, y0 = 31, x1 = 184, y1 = -1},
  {slot = 1, start = 30, x0 = 176, y0 = 15, x1 = 160, y1 = -25},
  {slot = 4, start = 0, x0 = 160, y0 = 23, x1 = 152, y1 = -9},
  {slot = 5, start = 10, x0 = 208, y0 = 23, x1 = 208, y1 = -17},
  {slot = 6, start = 20, x0 = 200, y0 = 31, x1 = 200, y1 = 15},
  {slot = 4, start = 30, x0 = 136, y0 = 15, x1 = 128, y1 = -33},
  {slot = 7, start = 0, x0 = 64, y0 = 31, x1 = 56, y1 = -1},
  {slot = 8, start = 10, x0 = 88, y0 = 23, x1 = 88, y1 = -9},
  {slot = 9, start = 20, x0 = 120, y0 = 31, x1 = 120, y1 = 7},
  {slot = 7, start = 30, x0 = 96, y0 = 23, x1 = 72, y1 = -33},
  {slot = 10, start = 0, x0 = 32, y0 = 23, x1 = 16, y1 = -1},
  {slot = 11, start = 10, x0 = 48, y0 = 39, x1 = 48, y1 = 7},
  {slot = 12, start = 20, x0 = 32, y0 = 23, x1 = 24, y1 = -17},
  {slot = 10, start = 30, x0 = 16, y0 = 7, x1 = 8, y1 = -41},
  {slot = 13, start = 0, x0 = 136, y0 = 39, x1 = 128, y1 = -17},
}

-- one local for the whole block (the chunk's local budget is shared)
local furor_hud = {
  -- Layers from bottom to top.
  LAYERS = {
    {id = @crc:furor_trough@, kind = "trough", per_side = 1},
    {id = @crc:furor_cost@, kind = "cost", per_side = 1},
    {id = @crc:furor_gauge@, kind = "base", per_side = 1},
    {id = @crc:furor_glow@, kind = "glow", per_side = 1},
    {id = @crc:furor_stripes@, kind = "stripes", per_side = 1},
    {id = @crc:furor_max@, kind = "max", per_side = 1},
    {id = @crc:furor_spark@, kind = "spark", per_side = VictoryRoadDeluxe.Furor.hud.SPARK_SLOTS},
  },
  KEEPER_BARS = @crc:soccer00_01_kp_scoreboard_kp@,
  MESH_FRAME = @crc:_hp_base01@,
  TEXTURE_SLOT = @crc:hp_base01@, -- the frame's texture slot
  DRAW_NODE = @crc:_hp_base01@, -- the frame quad that draws the sprite
  LOCATORS = {@crc:_pos_hp01@, @crc:_pos_hp02@},
  GLOBAL_POS = @crc:CMND_GET_MESH_GLOBAL_POSITION@,
  SET_POS = @crc:CMND_SET_LAYER_LOCAL_POS@,
  SET_SCALE = @crc:CMND_SET_LAYER_LOCAL_SCALE@,
  PRIM_ALPHA = @crc:CMND_SET_PRIM_ALPHA@ --[[CMND_SET_PRIM_ALPHA: (layer, instance, mesh, alpha)]],
  MESH_VISIBLE = @crc:CMND_SET_MESH_VISIBLE@,
  PRIM_COLOR = @crc:CMND_SET_PRIM_COLOR@ --[[CMND_SET_PRIM_COLOR: (layer, instance, mesh, r, g, b)]],
  PREVIEW = @crc:CMND_VRFW_RESOURCE_FORM_PREVIEW@,
  LAYER_VISIBLE = @crc:CMND_SET_LAYER_VISIBLE@,
  -- Layout of the button glyph.
  PROMPT = {
    LAYER = @crc:furor_prompt@, TEXT_NODE = @crc:_text_btn01@, ORIGIN_NODE = @crc:_dmy01@, TEXT_ROW = @crc:furor_phase_key@,
    SET_TEXT = @crc:CMND_SET_MENU_TEXT_STRING@, STYLE = @crc:fs_36_cc_2d0_btn@,
  },
  prompt = {},                                -- the glyph's state: open, shown, settled, px, py, x, y, wait, tries
  -- The source gauge's frame quad _hp_base01.
  SOURCE_X = 94, SOURCE_Y = -816, SOURCE_W = 476, SOURCE_H = 44,
  slots = nil,                                -- built on the first step: {layer, instance, side, kind, index}
  slot_of = nil,                              -- kind -> side -> index -> slot
  -- per slot
  ready = {}, shown = {}, sprite = {}, mapping = {}, probe = {}, place = {},
  fill = {}, fill_logged = {},
  layers_version = nil,                       -- VRFW.host.layers.version() after the last step's own commands
  tries = {},                                 -- probes made
  lit = {},
  alpha = {},                                 -- the alpha last set
  tint = {},                                  -- the colour last set ({r, g, b})
  preview = nil,                              -- while the technique menu is open: {share, rgb, blink_s, since}
  drawn = {},
  sides = {[0] = {}, [1] = {}},               -- per side: last drawn ratio, the clock when the gauge became full
  tick = 0,
  clock = 0,
  dt = 1 / 60,
  locators = nil, locators_tick = -1,
  bars = {},                                  -- per side: {inner, middle} read from EDGE_TABLE (once)
  PAINT = "VictoryRoadDeluxe.furor_hud",       -- the id of the atlases' waits (VRFW.paint.texture)
  texture_asked = false,                      -- True once the furor atlases were requested.
  logged = {},
  init = {},                                  -- per layer: its instances hidden once after it opened
  why = nil,                                  -- the last reason the step stopped early (logged on a change)
  -- The gauge's menu feed (VRFW's team_momentum.lua): per side (own, rival) share, phase, full; no numbers = no gauge.
  FEED = "VRFW.feed:VRFW.team_momentum." .. VictoryRoadDeluxe.Furor.hud.KEY,
  FEED_FIELDS = 3,
  feed = {},                                  -- the last delivered numbers
  heard = false,                              -- a delivery came: the gauge is read from it, not asked
  listened = false,                           -- the feed subscription was asked (once per VM)
}

local Hud = {}                    -- this graft's functions

-- Builds the slot table.
function Hud.Slots()
  local slots, slot_of = {}, {}
  for index, layer in ipairs(furor_hud.LAYERS) do
    layer.first = #slots + 1
    slot_of[layer.kind] = {[0] = {}, [1] = {}}
    for side = 0, 1 do
      for k = 1, layer.per_side do
        slots[#slots + 1] = {layer = layer.id, instance = side * layer.per_side + k - 1, side = side, kind = layer.kind,
          layer_index = index}
        slot_of[layer.kind][side][k] = #slots
      end
    end
    layer.last = #slots
  end
  furor_hud.slots, furor_hud.slot_of = slots, slot_of
end

-- slot -> layer, instance, side
function Hud.Slot(slot)
  local s = furor_hud.slots[slot]
  return s.layer, s.instance, s.side
end

function Hud.Log(...)
  if VictoryRoadDeluxe.Furor.hud.LOGS >= VictoryRoadDeluxe.Furor.hud.MAX_LOGS or type(funcLuaCommand) ~= "function" then
    return
  end
  VictoryRoadDeluxe.Furor.hud.LOGS = VictoryRoadDeluxe.Furor.hud.LOGS + 1
  VictoryRoadDeluxe.Furor.hud.logger = VictoryRoadDeluxe.Furor.hud.logger or VRFW.logger.new("FUROR")
  VictoryRoadDeluxe.Furor.hud.logger.debug(...)
end

-- The feed's delivery: the gauges changed (no numbers: no gauge).
function Hud.Feed(...)
  local feed, n = furor_hud.feed, select("#", ...)
  for i = 1, n do
    feed[i] = select(i, ...)
  end
  for i = #feed, n + 1, -1 do
    feed[i] = nil
  end
  furor_hud.heard = true
end

-- Subscribes this VM to the gauge feed once; until a delivery comes (or in a VM no feed reaches) the gauge is asked.
function Hud.ListenGauge()
  furor_hud.listened = true
  local events = VRFW.menu_event
  local owner = "VictoryRoadDeluxe.furor_hud@" .. tostring(furor_hud):gsub("^table: ", "")
  local ok, why = false, nil
  if events ~= nil then
    ok, why = events.on(furor_hud.FEED, 0, owner, Hud.Feed)
  end
  if not ok and why ~= (events ~= nil and events.LATER or nil) then
    Hud.Log("no menu feed reaches this menu: the gauge is asked every frame")
  end
end

-- Reads the value of a side (0 own, 1 rival).
function Hud.Value(side)
  if type(funcLuaCommand) ~= "function" then
    return nil
  end
  if not furor_hud.listened then
    Hud.ListenGauge()
  end
  if furor_hud.heard then
    local at = side * furor_hud.FEED_FIELDS
    local ratio = furor_hud.feed[at + 1]
    if ratio == nil then
      return nil
    end
    return ratio, furor_hud.feed[at + 2] == 1, furor_hud.feed[at + 3] == 1
  end
  local has, ratio, phase, _, _, _, full = VRFW.host.command(VictoryRoadDeluxe.Furor.hud.CMD, VictoryRoadDeluxe.Furor.hud.KEY, side == 0 and -1 or -2)
  if has ~= true or type(ratio) ~= "number" then
    return nil
  end
  return math.max(0, math.min(1, ratio)), phase == 1, full == 1
end

-- A side's bar place from its locator (crest-side inset, middle height), read once from the scoreboard edge table;
-- nil while it has no answer.
function Hud.Bar(side)
  local bar = furor_hud.bars[side]
  if bar == nil then
    local hud = VictoryRoadDeluxe.Furor.hud
    local get = @crc:CMND_VRFW_NATIVE_TABLE_GET@
    local inward = VRFW.host.command(get, hud.EDGE_TABLE, side, hud.EDGE_INWARD)
    local middle = VRFW.host.command(get, hud.EDGE_TABLE, side, hud.EDGE_MIDDLE)
    if type(inward) ~= "number" or type(middle) ~= "number" then
      Hud.Log("side", side, "no bar place in", hud.EDGE_TABLE)
      return nil
    end
    bar = {inner = inward - hud.REACH[side].max, middle = middle - hud.RISE[side].max}
    furor_hud.bars[side] = bar
  end
  return bar.inner, bar.middle
end

function Hud.Global(layer, index, node)
  local x, y = VRFW.host.menu_command(furor_hud.GLOBAL_POS, layer, index, node)
  if type(x) ~= "number" or type(y) ~= "number" then
    return nil
  end
  return x, y
end

-- Reads the keeper bar locators' screen positions once per frame.
function Hud.Locators()
  if furor_hud.locators_tick ~= furor_hud.tick then
    furor_hud.locators_tick = furor_hud.tick
    local own_x, own_y = Hud.Global(furor_hud.KEEPER_BARS, 0, furor_hud.LOCATORS[1])
    local rival_x, rival_y = Hud.Global(furor_hud.KEEPER_BARS, 0, furor_hud.LOCATORS[2])
    furor_hud.locators = (own_x ~= nil and rival_x ~= nil) and {own_x, own_y, rival_x, rival_y} or nil
  end
  local l = furor_hud.locators
  if l == nil then
    return nil
  end
  return l[1], l[2], l[3], l[4]
end

-- Measures a slot's mapping.
function Hud.Probe(slot)
  if furor_hud.mapping[slot] ~= nil then
    return furor_hud.mapping[slot] ~= false
  end
  local layer, i = Hud.Slot(slot)
  local p = furor_hud.probe[slot]
  if p == nil then
    furor_hud.probe[slot] = {stage = 1, wait = VictoryRoadDeluxe.Furor.hud.PROBE_WAIT}
    VRFW.host.menu_command(furor_hud.SET_SCALE, layer, 1, 1, 1, i)
    VRFW.host.menu_command(furor_hud.SET_POS, layer, 0, 0, 0, i)
    return false
  end
  if p.wait > 0 then
    p.wait = p.wait - 1
    return false
  end
  local x, y = Hud.Global(layer, i, furor_hud.DRAW_NODE)
  if x == nil then
    furor_hud.mapping[slot] = false
    Hud.Log("slot", slot, "no global position for the frame node: hidden")
    return false
  end
  local step = VictoryRoadDeluxe.Furor.hud.PROBE_STEP
  if p.stage == 1 then
    p.x1, p.y1, p.stage, p.wait = x, y, 2, VictoryRoadDeluxe.Furor.hud.PROBE_WAIT
    VRFW.host.menu_command(furor_hud.SET_POS, layer, step, step, 0, i)
    return false
  end
  if p.stage == 2 then
    p.x2, p.y2, p.stage, p.wait = x, y, 3, VictoryRoadDeluxe.Furor.hud.PROBE_WAIT
    VRFW.host.menu_command(furor_hud.SET_POS, layer, 0, 0, 0, i)
    VRFW.host.menu_command(furor_hud.SET_SCALE, layer, 2, 2, 1, i)
    return false
  end
  local unit_x, unit_y = (p.x2 - p.x1) / step, (p.y2 - p.y1) / step
  if math.abs(unit_x) < 0.05 or math.abs(unit_y) < 0.05 then
    furor_hud.mapping[slot] = false
    Hud.Log("slot", slot, "position does not move the frame node: hidden")
    return false
  end
  -- An open animation (the scoreboard's, the gauge's) still moving the node shows as x and y units that differ.
  local tries = (furor_hud.tries[slot] or 0) + 1
  furor_hud.tries[slot] = tries
  if math.abs(unit_x - unit_y) > VictoryRoadDeluxe.Furor.hud.UNIT_TOLERANCE * math.max(math.abs(unit_x), math.abs(unit_y))
      and tries < VictoryRoadDeluxe.Furor.hud.PROBE_TRIES then
    Hud.Log("slot", slot, "probe", tries, "units differ", string.format("%.3f %.3f", unit_x, unit_y), "measuring again")
    furor_hud.probe[slot] = nil
    return false
  end
  local node_x, node_y = x - p.x1, y - p.y1
  furor_hud.mapping[slot] = {unit_x = unit_x, unit_y = unit_y, node_x = node_x, node_y = node_y,
    origin_x = p.x1 - node_x, origin_y = p.y1 - node_y}
  if slot <= 2 then
    Hud.Log("slot", slot, "frame node point", string.format("%.1f %.1f", node_x / unit_x, node_y / unit_y))
    Hud.Log("slot", slot, "mapping unit", string.format("%.3f %.3f", unit_x, unit_y), "origin",
      string.format("%.1f %.1f", p.x1 - node_x, p.y1 - node_y))
  end
  return true
end

-- Computes a slot's local position and scale for a quad `width` x `height` layout units whose crest-side end lies on the locator.
function Hud.Target(side, width, height, map, inner, rise)
  local own_x, own_y, rival_x, rival_y = Hud.Locators()
  local bar_inner, bar_middle
  if own_x ~= nil then
    bar_inner, bar_middle = Hud.Bar(side)
  end
  if bar_inner == nil then
    return nil
  end
  local board_x = (rival_x - own_x) / VictoryRoadDeluxe.Furor.hud.LOCATOR_SPAN
  if math.abs(board_x) < 0.05 then
    return nil
  end
  local board_y = board_x * map.unit_y / map.unit_x
  local top = bar_middle + (rise or 0) + height / 2
  local target_x, target_y
  inner = bar_inner + (inner or 0)
  if side == 0 then
    target_x = own_x + (inner - width) * board_x
    target_y = own_y + top * board_y
  else
    target_x = rival_x - inner * board_x
    target_y = rival_y + top * board_y
  end
  local sx = width * board_x / (map.unit_x * furor_hud.SOURCE_W)
  local sy = height * board_y / (map.unit_y * furor_hud.SOURCE_H)
  local px = (target_x - map.origin_x) / map.unit_x - sx * furor_hud.SOURCE_X
  local py = (target_y - map.origin_y) / map.unit_y - sy * furor_hud.SOURCE_Y
  return px, py, sx, sy
end

-- Places a slot.
function Hud.Place(slot, look)
  local layer, i, side = Hud.Slot(slot)
  local map = furor_hud.mapping[slot]
  local place = furor_hud.place[slot]
  if not look.moving then
    if place and place.wait > 0 then
      place.wait = place.wait - 1
      return place.settled
    end
    if place then
      local x, y = Hud.Global(layer, i, furor_hud.DRAW_NODE)
      if x ~= nil then
        local origin_x = x - map.unit_x * place.px - place.sx * map.node_x
        local origin_y = y - map.unit_y * place.py - place.sy * map.node_y
        local error_x, error_y = origin_x - map.origin_x, origin_y - map.origin_y
        if math.abs(error_x) <= VictoryRoadDeluxe.Furor.hud.SNAP and math.abs(error_y) <= VictoryRoadDeluxe.Furor.hud.SNAP then
          place.settled = true
        end
        if math.abs(error_x) > 0.5 or math.abs(error_y) > 0.5 then
          map.origin_x, map.origin_y = origin_x, origin_y
        end
      end
    end
  end
  local px, py, sx, sy = Hud.Target(side, look.width, look.height, map, look.inner, look.rise)
  if px == nil then
    return false
  end
  if not furor_hud.logged[slot] and slot <= 2 then
    furor_hud.logged[slot] = true
    local own_x, own_y, rival_x, rival_y = Hud.Locators()
    Hud.Log("slot", slot, "locators", string.format("%.1f %.1f / %.1f %.1f", own_x or 0, own_y or 0, rival_x or 0, rival_y or 0))
    Hud.Log("slot", slot, "size", string.format("%.1f %.1f", look.width, look.height), "pos scale",
      string.format("%.1f %.1f / %.3f %.3f", px, py, sx, sy))
  end
  if place == nil or math.abs(place.px - px) > 0.05 or math.abs(place.py - py) > 0.05 or math.abs(place.sx - sx) > 0.0005
      or math.abs(place.sy - sy) > 0.0005 then
    VRFW.host.menu_command(furor_hud.SET_SCALE, layer, sx, sy, 1, i)
    VRFW.host.menu_command(furor_hud.SET_POS, layer, px, py, 0, i)
    place = {px = px, py = py, sx = sx, sy = sy, wait = look.moving and 0 or VictoryRoadDeluxe.Furor.hud.SETTLE,
      settled = look.moving or (place ~= nil and place.settled)}
    furor_hud.place[slot] = place
  end
  return place.settled
end

function Hud.Hide(slot)
  if furor_hud.shown[slot] then
    local layer, i = Hud.Slot(slot)
    furor_hud.shown[slot] = false
    VRFW.host.menu_command(furor_hud.LAYER_VISIBLE, layer, i, false)
  end
  furor_hud.lit[slot], furor_hud.alpha[slot] = nil, nil
end

function Hud.Prepare(slot)
  local layer, i = Hud.Slot(slot)
  furor_hud.ready[slot] = true
  furor_hud.shown[slot] = false
  furor_hud.sprite[slot] = nil
  furor_hud.tint[slot] = nil
  VRFW.host.menu_command(furor_hud.LAYER_VISIBLE, layer, i, false)    -- hidden until placed
  Hud.Fill(slot)
end

-- Sets a slot's frame quad look again (the gauge's material tracks can change it while an animation runs); the gauge's
-- other quads stay off screen by the frame-only layout (VRFW hud_frame_layout.toml).
function Hud.Fill(slot)
  local layer, i = Hud.Slot(slot)
  VRFW.host.menu_command(furor_hud.MESH_VISIBLE, layer, furor_hud.MESH_FRAME, furor_hud.lit[slot] ~= false, i)
  furor_hud.alpha[slot] = nil
  if furor_hud.shown[slot] and not furor_hud.fill_logged[slot] and slot <= 2 then
    furor_hud.fill_logged[slot] = true
    Hud.Log("slot", slot, "frame quad drawn after the show")
  end
end

-- a shown slot's frame quad drawn or not (only on a change)
function Hud.Lit(slot, on)
  if furor_hud.lit[slot] ~= on then
    local layer, i = Hud.Slot(slot)
    furor_hud.lit[slot] = on
    VRFW.host.menu_command(furor_hud.MESH_VISIBLE, layer, furor_hud.MESH_FRAME, on, i)
  end
end

-- a shown slot's alpha (only on a change)
function Hud.Alpha(slot, alpha)
  if furor_hud.alpha[slot] == nil or math.abs(furor_hud.alpha[slot] - alpha) > 0.004 then
    local layer, i = Hud.Slot(slot)
    furor_hud.alpha[slot] = alpha
    VRFW.host.menu_command(furor_hud.PRIM_ALPHA, layer, i, furor_hud.MESH_FRAME, alpha)
  end
end

-- Returns whether the furor atlases (their own G4TX files, built by research/tools/InazumaStrikers/furor_owner_textures_build.py in the scratch repo, tracked in Features/Furor/Images/gauge) are in memory.
-- Each atlas is asked for once (VRFW.paint.texture); the frame code reads whether all came in.
function Hud.TextureReady()
  if not furor_hud.texture_asked then
    furor_hud.texture_asked = true
    for _, path in ipairs(Hud.Atlases()) do
      VRFW.paint.texture(path, furor_hud.PAINT, function(path)
        Hud.Log("atlas in", path)
      end)
    end
  end
  for _, path in ipairs(Hud.Atlases()) do
    if not VRFW.paint.texture_in(path) then
      return false
    end
  end
  return true
end

-- Every atlas the bars draw from: the generated ones and the cost preview's twin.
function Hud.Atlases()
  local hud = VictoryRoadDeluxe.Furor.hud
  hud.ALL_ATLASES = hud.ALL_ATLASES or {hud.COST_ATLAS, table.unpack(hud.ATLASES)}
  return hud.ALL_ATLASES
end

-- swaps a slot's sprite (of the atlas `atlas`) only on a change
function Hud.Sprite(slot, sprite, atlas)
  if furor_hud.sprite[slot] ~= sprite then
    local layer, i = Hud.Slot(slot)
    furor_hud.sprite[slot] = sprite
    VRFW.host.menu_command(VRFW.commands.SET_SPRITE, layer, atlas, sprite, furor_hud.TEXTURE_SLOT, 0, i)
  end
end

-- Computes this frame's seconds.
function Hud.Clock()
  local dt = 1 / 60
  if type(funcLuaCommand) == "function" then
    local s = VRFW.host.command(VictoryRoadDeluxe.Furor.hud.FRAME_SECONDS)
    if type(s) == "number" and s > 0 and s < 0.25 then
      dt = s
    end
  end
  furor_hud.dt = dt
  furor_hud.clock = furor_hud.clock + dt
end

-- Returns the ratio a side draws this frame.
function Hud.Drawn(side, ratio)
  local drawn = furor_hud.drawn[side]
  if drawn == nil then
    furor_hud.drawn[side] = ratio
    return ratio
  end
  drawn = drawn + (ratio - drawn) * (1 - math.exp(-furor_hud.dt / VictoryRoadDeluxe.Furor.hud.EASE_SECONDS))
  if math.abs(ratio - drawn) < 0.0005 then
    drawn = ratio
  end
  furor_hud.drawn[side] = drawn
  return drawn
end

-- The crop step nearest to share `share` (0 = nothing drawn).
function Hud.CropStep(share)
  return math.min(VictoryRoadDeluxe.Furor.hud.STEPS, math.floor(share * VictoryRoadDeluxe.Furor.hud.STEPS + 0.5))
end

-- Is the preview in the shown half of its blink (it starts shown at the menu's opening)?
function Hud.BlinkShown(preview)
  return math.floor((furor_hud.clock - preview.since) / (preview.blink_s / 2)) % 2 == 0
end

-- The technique menu opened (1) or closed (0): the start cost preview is asked once, or dropped.
function Hud.TechMenu(open)
  furor_hud.preview = nil
  if open ~= 1 then
    return
  end
  local ok, on, share, r, g, b, blink_s = VRFW.host.try_command(furor_hud.PREVIEW, VictoryRoadDeluxe.Furor.hud.KEY)
  if ok and on == true and type(share) == "number" and share > 0 and type(blink_s) == "number" and blink_s > 0 then
    furor_hud.preview = {share = share, rgb = {(r or 255) / 255, (g or 255) / 255, (b or 255) / 255}, blink_s = blink_s,
      since = furor_hud.clock}
  end
end

-- Hears the technique menu's open and close (the subscription ends with the menu; asked again then, no game call).
function Hud.Listen()
  local hud = VictoryRoadDeluxe.Furor.hud
  local by_owner = VRFW.menu_event.handlers[hud.TECH_MENU_EVENT]
  if by_owner ~= nil and by_owner[hud.PREVIEW_OWNER] ~= nil then
    return
  end
  local ok, why = VRFW.menu_event.on(hud.TECH_MENU_EVENT, 0, hud.PREVIEW_OWNER, Hud.TechMenu)
  if not ok and why ~= VRFW.menu_event.LATER then
    Hud.Log("technique menu event not heard: no start cost preview")
  end
end

-- a shown slot's colour (only on a change)
function Hud.Tint(slot, rgb)
  local t = furor_hud.tint[slot]
  if t == nil or t[1] ~= rgb[1] or t[2] ~= rgb[2] or t[3] ~= rgb[3] then
    local layer, i = Hud.Slot(slot)
    furor_hud.tint[slot] = rgb
    VRFW.host.menu_command(furor_hud.PRIM_COLOR, layer, i, furor_hud.MESH_FRAME, rgb[1], rgb[2], rgb[3])
  end
end

-- 0 -> 1 -> 0 over u = 0..1 (Strikers' linear TRAN keys at 0, 30 and 60)
function Hud.Pulse(u)
  return 1 - math.abs(2 * u - 1)
end

function Hud.Looks(side, ratio, phase, full)
  local st = furor_hud.sides[side]
  local sprites = VictoryRoadDeluxe.Furor.hud.SPRITES[side]
  local atlas = VictoryRoadDeluxe.Furor.hud.ATLAS_ID_OF
  local sizes = VictoryRoadDeluxe.Furor.hud.SIZES
  local reach = VictoryRoadDeluxe.Furor.hud.REACH[side]
  local slot_of = furor_hud.slot_of
  local frame = furor_hud.clock * VictoryRoadDeluxe.Furor.hud.FPS
  local looks = {}
  local off = {off = true}
  local box_rise = VictoryRoadDeluxe.Furor.hud.RISE[side].box
  looks[slot_of.trough[side][1]] = {sprite = sprites.trough, atlas = atlas.trough, width = sizes.box[1],
    height = sizes.box[2], inner = reach.box, rise = box_rise}
  local maxed = full and not phase and ratio >= 0.995
  if maxed then
    st.full_since = st.full_since or furor_hud.clock
  else
    st.full_since = nil
  end
  local delta = ratio - (st.last or ratio)
  st.last = ratio
  local share = maxed and 1 or ratio
  -- the start cost preview of the own bar, in its shown half-period: the fill ends where a start would leave it and the
  -- cost segment shows the paid part above it; a fill below the cost keeps its length and the segment shows the missing part
  local cost = off
  local preview = furor_hud.preview
  if side == 0 and preview ~= nil and not phase and Hud.BlinkShown(preview) then
    local top = math.max(share, preview.share)
    local k = Hud.CropStep(top)
    if k >= 1 then
      cost = {sprite = sprites.base[k], atlas = VictoryRoadDeluxe.Furor.hud.COST_ATLAS_ID, width = VictoryRoadDeluxe.Furor.hud.CROP[side][k],
        height = sizes.box[2], inner = reach.box, rise = box_rise, rgb = preview.rgb}
    end
    if share >= preview.share then
      share = share - preview.share
    end
  end
  looks[slot_of.cost[side][1]] = cost
  -- the nearest crop step; every fill-type piece is drawn at its crop's own width in the trough's box (never stretched)
  local step = Hud.CropStep(share)
  local base, glow, stripes = off, off, off
  if step >= 1 then
    local width, height = VictoryRoadDeluxe.Furor.hud.CROP[side][step], sizes.box[2]
    base = {sprite = sprites.base[step], atlas = atlas.base, width = width, height = height, inner = reach.box,
      rise = box_rise}
    local pulse = VictoryRoadDeluxe.Furor.hud.GLOW_ALPHA * Hud.Pulse((frame % VictoryRoadDeluxe.Furor.hud.PULSE_FRAMES) / VictoryRoadDeluxe.Furor.hud.PULSE_FRAMES)
    if pulse > 0.004 then
      glow = {sprite = sprites.glow[step], atlas = atlas.glow, width = width, height = height, inner = reach.box,
        rise = box_rise, alpha = pulse}
    end
    local look = nil
    if not maxed and delta > 1e-6 then
      look = "up"
    elseif not maxed and delta < -1e-6 then
      look = "down"
    end
    if look ~= nil then
      local frames = sprites[look]
      local f = math.floor(frame / VictoryRoadDeluxe.Furor.hud.STRIPE_FRAMES) % #frames + 1
      stripes = {sprite = frames[f][step], atlas = VictoryRoadDeluxe.Furor.hud.STRIPE_ATLAS_ID[look][f], width = width,
        height = height, inner = reach.box, rise = box_rise, alpha = VictoryRoadDeluxe.Furor.hud.STRIPE_ALPHA}
    end
  end
  looks[slot_of.base[side][1]] = base
  looks[slot_of.glow[side][1]] = glow
  looks[slot_of.stripes[side][1]] = stripes
  looks[slot_of.max[side][1]] = off
  for k = 1, VictoryRoadDeluxe.Furor.hud.SPARK_SLOTS do
    looks[slot_of.spark[side][k]] = off
  end
  if maxed then
    local g = ((furor_hud.clock - st.full_since) * VictoryRoadDeluxe.Furor.hud.FPS) % VictoryRoadDeluxe.Furor.hud.PULSE_FRAMES
    looks[slot_of.max[side][1]] = {sprite = sprites.max, atlas = atlas.max, width = sizes.max[1], height = sizes.max[2],
      inner = reach.max, rise = VictoryRoadDeluxe.Furor.hud.RISE[side].max, alpha = Hud.Pulse(g / VictoryRoadDeluxe.Furor.hud.PULSE_FRAMES)}
    for _, spark in ipairs(VictoryRoadDeluxe.Furor.hud.SPARKS) do
      if g >= spark.start and g < spark.start + VictoryRoadDeluxe.Furor.hud.SPARK_LIFE then
        local u = (g - spark.start) / VictoryRoadDeluxe.Furor.hud.SPARK_LIFE
        local scale = VictoryRoadDeluxe.Furor.hud.SPARK_SCALE + (1 - VictoryRoadDeluxe.Furor.hud.SPARK_SCALE) * u
        local w, h = sizes.spark[1] * scale, sizes.spark[2] * scale
        -- the centre past the flames' crest-side end and above their middle (texture pixels -> layout units)
        local past = (spark.x0 + (spark.x1 - spark.x0) * u - VictoryRoadDeluxe.Furor.hud.MAX_TO_CREST[side]) * VictoryRoadDeluxe.Furor.hud.UNIT
        local above = (VictoryRoadDeluxe.Furor.hud.MAX_MIDDLE - (spark.y0 + (spark.y1 - spark.y0) * u)) * VictoryRoadDeluxe.Furor.hud.UNIT
        looks[slot_of.spark[side][spark.slot]] = {sprite = sprites.spark, atlas = atlas.spark, width = w, height = h,
          inner = past + w / 2, rise = above, alpha = 1 - u, moving = true}
      end
    end
  end
  return looks
end

-- the step's state, one line per change (why it stops early, or "drawing")
function Hud.Why(why)
  if furor_hud.why ~= why then
    furor_hud.why = why
    Hud.Log("step", why)
  end
end

function Hud.HideAll()
  if furor_hud.slots ~= nil then
    for slot = 1, #furor_hud.slots do
      Hud.Hide(slot)
    end
  end
  Hud.PromptHide()
end

-- Runs when the glyph's layer opened (the game's call, with the scoreboard).
function Hud.PromptOpened()
  local P = furor_hud.PROMPT
  furor_hud.prompt = {}
  VRFW.host.menu_command(furor_hud.LAYER_VISIBLE, P.LAYER, 0, false)
  local text = VRFW.host.text(P.TEXT_ROW)
  if text == "" then
    return
  end
  VRFW.host.menu_command(VRFW.commands.TEXT_STYLE, P.LAYER, 0, P.TEXT_NODE, P.STYLE)
  VRFW.host.menu_command(P.SET_TEXT, P.LAYER, P.TEXT_NODE, text, 0)
  VRFW.host.menu_command(furor_hud.SET_SCALE, P.LAYER, VictoryRoadDeluxe.Furor.hud.PROMPT_SCALE, VictoryRoadDeluxe.Furor.hud.PROMPT_SCALE, 1, 0)
  VRFW.host.menu_command(furor_hud.SET_POS, P.LAYER, 0, 0, 0, 0)
  furor_hud.prompt = {open = true, px = 0, py = 0, wait = VictoryRoadDeluxe.Furor.hud.SETTLE, tries = 0}
end

function Hud.PromptHide()
  local p = furor_hud.prompt
  if p.shown then
    p.shown = false
    VRFW.host.menu_command(furor_hud.LAYER_VISIBLE, furor_hud.PROMPT.LAYER, 0, false)
  end
end

-- Makes the prompt follow the own trough.
function Hud.Prompt()
  local p = furor_hud.prompt
  if not p.open then
    return
  end
  local trough = furor_hud.slot_of.trough[0][1]
  local map = furor_hud.mapping[trough]
  local own_x, own_y, rival_x = Hud.Locators()
  local _, bar_middle
  if own_x ~= nil then
    _, bar_middle = Hud.Bar(0)
  end
  if not furor_hud.shown[trough] or not map or bar_middle == nil then
    Hud.PromptHide()
    return
  end
  local board_x = (rival_x - own_x) / VictoryRoadDeluxe.Furor.hud.LOCATOR_SPAN
  local x = own_x + VictoryRoadDeluxe.Furor.hud.PROMPT_INNER * board_x
  local y = own_y + bar_middle * board_x * map.unit_y / map.unit_x
  if p.settled and math.abs(x - p.x) <= 0.5 and math.abs(y - p.y) <= 0.5 then
    if not p.shown then
      p.shown = true
      VRFW.host.menu_command(furor_hud.LAYER_VISIBLE, furor_hud.PROMPT.LAYER, 0, true)
    end
    return
  end
  if p.settled then
    p.settled, p.tries = false, 0
  end
  if p.wait > 0 then
    p.wait = p.wait - 1
    return
  end
  local at_x, at_y = Hud.Global(furor_hud.PROMPT.LAYER, 0, furor_hud.PROMPT.ORIGIN_NODE)
  if at_x == nil or p.tries >= VictoryRoadDeluxe.Furor.hud.PROMPT_TRIES then
    Hud.PromptHide()
    return
  end
  local error_x, error_y = x - at_x, y - at_y
  if math.abs(error_x) <= 0.5 and math.abs(error_y) <= 0.5 then
    p.settled, p.x, p.y = true, x, y
    return
  end
  p.tries = p.tries + 1
  p.px, p.py = p.px + error_x / map.unit_x, p.py + error_y / map.unit_y
  p.wait = VictoryRoadDeluxe.Furor.hud.SETTLE
  VRFW.host.menu_command(furor_hud.SET_POS, furor_hud.PROMPT.LAYER, p.px, p.py, 0, 0)
end

function Hud.Step()
  if VictoryRoadDeluxe.Furor.hud.SPRITES == nil or VRFW.host.layers.open(furor_hud.KEEPER_BARS, 0) ~= true then
    Hud.Why("keeper bar layer closed")
    Hud.HideAll()
    return
  end
  if furor_hud.slots == nil then
    Hud.Slots()
  end
  Hud.Listen()
  furor_hud.tick = furor_hud.tick + 1
  Hud.Clock()
  local looks = {}
  local any = false
  for side = 0, 1 do
    local ratio, phase, full = Hud.Value(side)
    if ratio ~= nil then
      any = true
      for slot, look in pairs(Hud.Looks(side, Hud.Drawn(side, ratio), phase, full)) do
        looks[slot] = look
      end
    end
  end
  if not any then
    Hud.Why("no gauge answer (no match / module off)")
    furor_hud.drawn = {}
    furor_hud.sides = {[0] = {}, [1] = {}}
    Hud.HideAll()
    return
  end
  for index, layer in ipairs(furor_hud.LAYERS) do
    if VRFW.host.layers.open(layer.id) ~= true then
      for slot = layer.first, layer.last do
        furor_hud.ready[slot], furor_hud.shown[slot], furor_hud.sprite[slot] = false, false, nil
        furor_hud.mapping[slot], furor_hud.probe[slot], furor_hud.place[slot] = nil, nil, nil
        furor_hud.tries[slot], furor_hud.lit[slot], furor_hud.alpha[slot], furor_hud.tint[slot] = nil, nil, nil, nil
      end
      furor_hud.init[index] = false
      VRFW.host.menu_command(@crc:CMND_OPEN_LAYER_ARRAY@, layer.id)
      Hud.Why("opening layer " .. index)
      return
    end
    -- the load is asked only until the layer's first set-up: an open layer stays loaded (asked every frame before,
    -- owner log 2026-12-09: ~208,000 asks in two hours of matches)
    if not furor_hud.init[index] and VRFW.host.menu_command(@crc:CMND_IS_LOADING_LAYER@, layer.id) == true then
      Hud.Why("layer " .. index .. " loading")
      return
    end
    if not furor_hud.init[index] then
      furor_hud.init[index] = true
      for slot = layer.first, layer.last do
        local _, i = Hud.Slot(slot)
        VRFW.host.menu_command(furor_hud.LAYER_VISIBLE, layer.id, i, false)
        furor_hud.shown[slot] = false
      end
      Hud.Log("layer", index, "open: instances hidden")
    end
  end
  -- a layer of the menu changed (an open, show or animation another script started): the shown slots set their frame
  -- quad's look again for FILL_FRAMES frames
  local version = VRFW.host.layers.version()
  if version == nil or version ~= furor_hud.layers_version then
    for slot in pairs(furor_hud.fill) do
      furor_hud.fill[slot] = 0
    end
  end
  if not Hud.TextureReady() then
    Hud.Why("furor atlas loading")
    Hud.HideAll()
    return
  end
  Hud.Why("drawing")
  for slot = 1, #furor_hud.slots do
    local look = looks[slot]
    if look == nil then
      Hud.Hide(slot)
    else
      if not furor_hud.ready[slot] then
        Hud.Prepare(slot)
      end
      if look.off then
        Hud.Probe(slot)                  -- measured ahead, so it draws on its first frame
        if furor_hud.shown[slot] then
          Hud.Lit(slot, false)
        end
      else
        Hud.Sprite(slot, look.sprite, look.atlas)
        if Hud.Probe(slot) and Hud.Place(slot, look) then
          if not furor_hud.shown[slot] then
            local layer, i = Hud.Slot(slot)
            furor_hud.shown[slot] = true
            furor_hud.fill[slot] = 0
            furor_hud.lit[slot] = true
            VRFW.host.menu_command(furor_hud.LAYER_VISIBLE, layer, i, true)
            if slot <= 2 then
              local x, y = Hud.Global(layer, i, furor_hud.DRAW_NODE)
              Hud.Log("shown", slot, "frame node at", string.format("%.1f %.1f", x or 0, y or 0))
            end
          end
          local frames = furor_hud.fill[slot] or 0
          furor_hud.fill[slot] = frames + 1
          if frames < VictoryRoadDeluxe.Furor.hud.FILL_FRAMES then
            Hud.Fill(slot)
          end
          Hud.Lit(slot, true)
          if look.alpha ~= nil then
            Hud.Alpha(slot, look.alpha)
          end
          if look.rgb ~= nil then
            Hud.Tint(slot, look.rgb)
          end
        end
      end
    end
  end
  Hud.Prompt()
  furor_hud.layers_version = VRFW.host.layers.version()
end

-- Runs every frame of the match HUD.
-- frame-calls: loop left: the gauges change every frame of a match (fill, stripes, sparks), read and drawn here; the
-- glow's and Max's alpha pulse ride on it through CMND_SET_PRIM_ALPHA, whose prim lookup is the
-- CMenuCreatePrimitiveComponent getter 0xAE7B0 (no unique pattern), so VRFW.layer_pulse cannot take them
@HUD_FRAME@
VRFW.hud_frame.on(function() Hud.Step() end)
-- The glyph's layer opens with the scoreboard.
if type(OnOpenSoccerConstantMenuLayer) == "function" then
  Hud.GameOpenLayer = OnOpenSoccerConstantMenuLayer
  OnOpenSoccerConstantMenuLayer = function(layer, index, ...)
    if layer == furor_hud.PROMPT.LAYER then
      pcall(Hud.PromptOpened)
    end
    return Hud.GameOpenLayer(layer, index, ...)
  end
end
-- ===== EVT Furor hud END =====
