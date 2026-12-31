-- Legacy Motors: what is fitted to a bought car, so it comes back as the player left it. Taken from
-- Ultimate Driver Jobs' Ryde Me (ryde_capture and ryde_vehicles), which does this for its cabs: every
-- mod slot the game has is read a few at a time, a change is kept once it is seen twice, and when
-- the car is brought the parts go on first, then the paints, then the liveries.

local Specs = {}

Specs.SLOTS = {
    { 0x1324C9DA, "Performance: Engine" },
    { 0x3A25339A, "Performance: Brakes" },
    { 0x03BC4FB4, "Performance: Transmission" },
    { 0xE6DE018F, "Performance: Suspension" },
    { 0xCF237743, "Performance: Nitrous / Boost" },
    { 0xFB1F80FF, "Performance: Engine Tune" },
    { 0x76694229, "Performance: Body Armour" },
    { 0xC496B855, "Performance: Tyre Armour" },
    { 0x9C0E774C, "Performance: Weight" },
    { 0x473253EA, "Performance: Drivetrain" },
    { 0xDA2AA669, "Performance: Induction" },
    { 0xBA5DEDEE, "Performance: Air Intakes" },
    { 0x8A4A3454, "Performance: Race Prep" },
    { 0x46E7A30F, "Performance: Pro Builds" },
    { 0x235E97C9, "Performance: Air Filter" },
    { 0x3BE36A74, "Performance: Camshafts" },
    { 0x21637767, "Performance: Cooling" },
    { 0x895FE9CB, "Performance: Cylinder Head" },
    { 0x3850B474, "Performance: Performance Exhaust" },
    { 0x8A9ADBB6, "Performance: Exhaust Manifold" },
    { 0x53964537, "Performance: Fuel System" },
    { 0x6D5207FA, "Performance: Ignition" },
    { 0x845694EE, "Performance: Intake Manifold" },
    { 0x2B3E2378, "Performance: Pistons" },
    { 0xEFF9F698, "Performance: Valves" },
    { 0x975AC445, "Wheels & Tires: Rims" },
    { 0x70CC453C, "Wheels & Tires: Wheel Size" },
    { 0x011A656D, "Wheels & Tires: Wheel Size (Front)" },
    { 0xF58F0E57, "Wheels & Tires: Wheel Size (Rear)" },
    { 0x39D5E253, "Wheels & Tires: Rim Size" },
    { 0xC603838C, "Wheels & Tires: Rim Size (Front)" },
    { 0x8CBB1281, "Wheels & Tires: Rim Size (Rear)" },
    { 0xAFF34718, "Wheels & Tires: Wheel Width" },
    { 0x5B3D6626, "Wheels & Tires: Wheel Width (Front)" },
    { 0x3E67C803, "Wheels & Tires: Wheel Width (Rear)" },
    { 0x22102152, "Wheels & Tires: Camber" },
    { 0xF75A745A, "Wheels & Tires: Camber (Front)" },
    { 0x96C92330, "Wheels & Tires: Camber (Rear)" },
    { 0x2709D15C, "Wheels & Tires: Track Width" },
    { 0x45331854, "Wheels & Tires: Track Width (Front)" },
    { 0x7C20A488, "Wheels & Tires: Track Width (Rear)" },
    { 0x6132676B, "Wheels & Tires: Rim Offset" },
    { 0x53C722E4, "Wheels & Tires: Rim Offset (Front)" },
    { 0x3DB98196, "Wheels & Tires: Rim Offset (Rear)" },
    { 0x8B99C9BC, "Wheels & Tires: Wheel Spacing" },
    { 0xE2CC7268, "Wheels & Tires: Wheel Spacing (Front)" },
    { 0x79259AC6, "Wheels & Tires: Wheel Spacing (Rear)" },
    { 0x5DABD1FE, "Wheels & Tires: Ride Height (Front)" },
    { 0xD2BA6A19, "Wheels & Tires: Ride Height (Rear)" },
    { 0x90C4FF07, "Wheels & Tires: Tires" },
    { 0x113E14BB, "Wheels & Tires: Tires (Rear)" },
    { 0x17937B6A, "Wheels & Tires: Tire Sidewall" },
    { 0x892F1B11, "Wheels & Tires: Tire Tread" },
    { 0x40665BB5, "Wheels & Tires: Tire Grip" },
    { 0xBCBDA116, "Wheels & Tires: Tire Removal" },
    { 0x1E262ED5, "Wheels & Tires: Tire Lettering" },
    { 0x07BE9004, "Wheels & Tires: Center Caps" },
    { 0x9A861297, "Wheels & Tires: Rim Cap Stickers" },
    { 0x607F6345, "Wheels & Tires: Rim Livery" },
    { 0xE3BFB1AC, "Wheels & Tires: Rim Colorway" },
    { 0x9377C44B, "Wheels & Tires: Factory Rims" },
    { 0x69916BD7, "Wheels & Tires: Rim Paint Type" },
    { 0x814A6407, "Wheels & Tires: Brake Discs" },
    { 0xE2F7859B, "Wheels & Tires: Calipers" },
    { 0xDDB76582, "Wheels & Tires: Caliper Stickers" },
    { 0xEC1EC086, "Wheels & Tires: Caliper Angle (Front)" },
    { 0x13A1A102, "Wheels & Tires: Caliper Angle (Rear)" },
    { 0x7280F71F, "Wheels & Tires: Brake Sets" },
    { 0xFDB508CB, "Paint & Wraps: Primary Paint" },
    { 0x96853611, "Paint & Wraps: Secondary Paint" },
    { 0x5A3D8325, "Paint & Wraps: Pearlescent / Third Paint" },
    { 0xE2A9482F, "Paint & Wraps: Fourth Paint" },
    { 0xCA4430C4, "Paint & Wraps: Fifth Paint" },
    { 0x6111A819, "Paint & Wraps: Primary Premix" },
    { 0x0EE0D415, "Paint & Wraps: Secondary Premix" },
    { 0xAF7C31EC, "Paint & Wraps: Third Premix" },
    { 0x6B7CD98D, "Paint & Wraps: Fourth Premix" },
    { 0xFCC27E2B, "Paint & Wraps: Fifth Premix" },
    { 0x45080836, "Paint & Wraps: Factory Paint" },
    { 0x1B060A0C, "Paint & Wraps: Paint Type" },
    { 0x805D8F10, "Paint & Wraps: Livery / Wrap" },
    { 0x46268FEE, "Paint & Wraps: Livery Layer 2" },
    { 0xD2D6ADDC, "Paint & Wraps: Trim" },
    { 0xCA4AD6F8, "Paint & Wraps: Stickers" },
    { 0x22C10B34, "Paint & Wraps: Sticker" },
    { 0xFA976E8F, "Paint & Wraps: Partner Tags" },
    { 0x316CE5E1, "Paint & Wraps: Boat Name" },
    { 0x1A98695D, "Paint & Wraps: Boat Number" },
    { 0xCBA0B672, "Paint & Wraps: Boat Number Removal" },
    { 0x578DE5E6, "Paint & Wraps: Sign Colour" },
    { 0x0DE015EA, "Paint & Wraps: Emergency Number" },
    { 0xD73595A6, "Paint & Wraps: Flight Number" },
    { 0x2F888063, "Paint & Wraps: Taxi Number" },
    { 0x9DC13F7C, "Paint & Wraps: Train Number" },
    { 0x62193769, "Paint & Wraps: Bus Route Signs" },
    { 0x87367F06, "Paint & Wraps: Dealer Window Banner" },
    { 0x6C5A65DF, "Paint & Wraps: Dealer Price Sticker" },
    { 0x0E13A5CB, "Paint & Wraps: Dealer Window Sticker" },
    { 0xA8729566, "Paint & Wraps: Headlight Stickers" },
    { 0x39352203, "Paint & Wraps: Outboard Stickers" },
    { 0x7FB0F9CC, "Paint & Wraps: Train Route Signs" },
    { 0x655AFDAE, "Paint & Wraps: Truck Back Stickers" },
    { 0x573F2FF0, "Paint & Wraps: Warning Stickers" },
    { 0x5D86BFB4, "Paint & Wraps: L Plate" },
    { 0xB341236F, "Paint & Wraps: Side Window Stickers" },
    { 0xAE6293FD, "Paint & Wraps: Windscreen Stickers" },
    { 0x574AC2CD, "Paint & Wraps: Rear Window Stickers" },
    { 0x6AE72F96, "Paint & Wraps: Sun Strip" },
    { 0x9128A436, "Paint & Wraps: Rear Window Decal (Pickup)" },
    { 0x12E67559, "Paint & Wraps: Rear Window Decal (Small)" },
    { 0x9D8534A4, "Paint & Wraps: Rear Window Decal (Medium)" },
    { 0x90F3C780, "Paint & Wraps: Rear Window Decal (Large)" },
    { 0x24976C6B, "Paint & Wraps: Rear Window Decal (Full)" },
    { 0x129C95B7, "Paint & Wraps: Bike Colorway" },
    { 0xF7BA2819, "Paint & Wraps: Bike Engine Colorway" },
    { 0xA111027A, "Paint & Wraps: Bike Exhaust Colorway" },
    { 0x19B52CA7, "Paint & Wraps: Bike Trim Colorway" },
    { 0xEE4632B2, "Paint & Wraps: Boat Paint Layout" },
    { 0x32E44EFB, "Paint & Wraps: Aero Cover Stickers" },
    { 0x2B768E01, "Paint & Wraps: Badge Stickers" },
    { 0x97B2584C, "Paint & Wraps: Spoiler Stickers" },
    { 0xD1588A4A, "Paint & Wraps: Sticker Pack" },
    { 0x659DA09B, "Body: Hood" },
    { 0xB55E9119, "Body: Trunk" },
    { 0xE7A4B1F5, "Body: Front Bumper" },
    { 0x8D48FD33, "Body: Rear Bumper" },
    { 0xA0E3AB7F, "Body: Side Skirts" },
    { 0x8CB81681, "Body: Spoiler" },
    { 0xEF9F3DC2, "Body: Fenders" },
    { 0xBC96A7E5, "Body: Roof" },
    { 0x87C4912B, "Body: Doors" },
    { 0xF6A0EA1C, "Body: Aero" },
    { 0xEE6777A4, "Body: Aerials" },
    { 0x7057084C, "Body: Bull Bars" },
    { 0x661831AD, "Body: Snorkel" },
    { 0x8D608FF1, "Body: Towing" },
    { 0x1C9DD6FE, "Body: Truck Bed" },
    { 0xD450D996, "Body: Cargo" },
    { 0x6A3DB192, "Body: Curb Feelers" },
    { 0x3F7F3587, "Body: Badges" },
    { 0xA49E0F7D, "Body: Plaques" },
    { 0x80116E55, "Body: Exhaust" },
    { 0x2A1B3FE0, "Body: Exhaust Flames" },
    { 0x232D2B5F, "Body: Exterior Props" },
    { 0x63E56DDF, "Body: Bodywork" },
    { 0xA657751C, "Body: Chassis" },
    { 0x11AF89BA, "Body: Styling" },
    { 0xBF7DCC43, "Body: Windows" },
    { 0xE03DFE17, "Body: Factory Suspension" },
    { 0x5A6D7716, "Body: Factory Truck Bed" },
    { 0x1E614435, "Lights: Headlights" },
    { 0x439FDDAC, "Lights: Rim Lights" },
    { 0x253270AB, "Lights: Roof Lights" },
    { 0x4149E54F, "Lights: Bed Lights" },
    { 0x1EAD7C99, "Lights: Headlight Tint" },
    { 0x95786AEB, "Lights: Tail Light Tint" },
    { 0xA3F3538A, "Lights: Searchlight" },
    { 0x75139CD6, "Windows & Interior: Window Tint (Front)" },
    { 0x1466F110, "Windows & Interior: Windscreen Tint" },
    { 0x312AAB15, "Windows & Interior: Window Tint (Rear)" },
    { 0x40C38113, "Windows & Interior: Rear Windscreen Tint" },
    { 0x8148C386, "Windows & Interior: Window Tint Layout" },
    { 0xA008B82C, "Windows & Interior: Window Tint 1" },
    { 0x8ECA95B0, "Windows & Interior: Window Tint 2" },
    { 0xA6C3459D, "Windows & Interior: Window Tint 3" },
    { 0x8FA5BFC6, "Windows & Interior: Factory Window Tint" },
    { 0x216993EA, "Windows & Interior: Interior" },
    { 0xF977AF0D, "Windows & Interior: Seats" },
    { 0x74D5E091, "Windows & Interior: Steering Wheel" },
    { 0x6EFC5677, "Windows & Interior: Steering Wheel Stickers" },
    { 0x4C41A65E, "Windows & Interior: Steering Rack" },
    { 0x172FEB5A, "Windows & Interior: Speakers" },
    { 0x6E24E5B7, "Windows & Interior: Radio" },
    { 0xAC89920D, "Windows & Interior: Interior Props" },
    { 0xFC3062EC, "Windows & Interior: Door Props" },
    { 0x3C382D35, "Windows & Interior: Engine Bay Colorway" },
    { 0xFB653F49, "Windows & Interior: Engine Bay Layout" },
    { 0x7E462AEC, "Windows & Interior: Interior Colorway" },
    { 0x3957BE3F, "Windows & Interior: Interior Layout" },
    { 0x8C570222, "Police & Emergency: Tracker" },
    { 0x290F4879, "Police & Emergency: Sirens" },
    { 0x89FF4ACF, "Police & Emergency: Interior Sirens" },
    { 0x3DF45510, "Police & Emergency: Light Bar" },
    { 0x6BB95519, "Police & Emergency: Siren Sound" },
    { 0xA622A940, "Plates: Plate Text" },
    { 0x5F2AC772, "Plates: Plate Style" },
    { 0xDCCA0177, "Advanced: Animscript Boat Radar" },
    { 0x6DA00764, "Advanced: Animscript Boat Wind" },
    { 0xEEBEF1A2, "Advanced: Damage Scale" },
    { 0x18824E6B, "Advanced: Dirt" },
    { 0x3BA81545, "Advanced: Flag" },
    { 0x3BE4D2CC, "Advanced: Rental" },
    { 0xF634926D, "Advanced: Spec Level" },
    { 0xC120C701, "Advanced: Taxi Ads Anim" },
    { 0xC6475E18, "Advanced: Taxi Ads Disable Slots" },
    { 0xD71712C2, "Advanced: Taxi Ads Static" },
    { 0x75939B79, "Advanced: Wear" },
    { 0x5F826643, "Advanced: Wear Lock" },
    -- the slots only the GTA 5 cars have (gta5cars_parts.luau); the names are what those cars keep there
    { 0x15C4CA9B, "GTA 5 cars: Fenders" },
    { 0x32418394, "GTA 5 cars: Light Glass" },
    { 0x473DDC0C, "GTA 5 cars: Splitter" },
    { 0x4F76BD87, "GTA 5 cars: Headlight Glass" },
    { 0x5A4394AB, "GTA 5 cars: Skirts" },
    { 0x75705483, "GTA 5 cars: Roll Cage" },
    { 0xA44B452A, "GTA 5 cars: Roof Scoop" },
    { 0xB32AEA33, "GTA 5 cars: Side Blades" },
    { 0xE646752C, "GTA 5 cars: Diffuser" },
    { 0xF7DF3BD4, "GTA 5 cars: Grille" },
} :: { any }
-- Every other slot the game has, which it gives no name: the rims, the finish of the paint and much more are
-- in these. Found on 2026-12-30 by asking the game for the slot of each of its 39172 parts.
local UNNAMED = [[
    00137DC6 00C20479 0151FE4D 029692A6 02C719AD 04060F02 04266861 050257B2 05271C29 053B12E3 058F495F
    05B54C9B 06601B00 06DEF7CD 075AE741 078F7B8F 0796D948 07A2ACF0 07E6C5F6 07FD5385 080C1E2A 082BEB2B
    086FAB61 08C08BC7 09A929C8 0A36E558 0A914213 0AB3D718 0B6BE600 0C11AE5A 0C3AE2F2 0D18AAB9 0D66E508
    1010AFC8 10374E1A 10D5FCF9 112391D1 11480FE5 11E06EAD 128AD272 12B3C14C 138849D7 138DFF3F 139A5752
    142F3ECC 1467A9B0 14BE37BC 15C9EA96 15CEB2AA 160C0F75 166CA9CA 170C3D78 1713BFAF 18729F39 18ACF659
    18EC47FB 1966440B 1ACE9851 1B5879F1 1B69FD33 1BFB7787 1C85A733 1D2D47B8 1D62311D 1FA08033 1FD596CB
    2012E970 20DF7F59 228A800E 24CA341C 24CFF432 257F3440 25A87527 25CAFAF4 2618A3D2 26C6462D 278DD8A3
    283E14F5 28474417 284D228F 287B46B3 2964C66A 29653E61 29D37C44 2A69584D 2A8F6816 2AA9244F 2AE1E728
    2B81A780 2BA6699F 2BDD3A10 2C1F40EC 2C29EA96 2C78798F 2D2757FB 2D2F5CAB 2E3ACCE1 2EB1F5C8 2FBB0D9A
    3101A733 31168094 3125CF57 3140AEBB 314A8679 315DDFC7 32A87BF6 32B9A4E1 32BD6AE3 33AA7C14 33DBDD21
    33E73700 341C88CA 34396D26 349B3AB8 3555AC1C 357978A1 35BE9654 35C7E31D 35C96218 369585AA 36B46B15
    36CEDDE9 36F56C5C 3715E740 378B60FA 37BFAFD8 37F76518 384C3AFF 3932473B 3997FAD5 39CB466B 3B15E7E2
    3B8F9DA8 3C1EC8FF 3CD412B5 3D40B0E3 3DAFD9EE 3DB70C13 3E34681F 3E6B7CF0 3E822AAF 3EA0A2CD 3F0A25F1
    3F2BD4EE 3F347673 3FF7D4B1 3FFE47CA 405525E9 40F88895 411ED897 41504F3F 41727B85 41842DC9 41B9EDE0
    41D16C7E 4240F27E 4244D62E 428C78D4 42E78D49 433CC704 46029AC1 471A2AC0 47F43D92 47F5FA25 487B1907
    48C6959E 49761481 4ACFF0EB 4AD94F0D 4B9516FD 4BA8C802 4C023413 4D2E23EA 4D873B26 4E618BCE 4F7BD2FB
    4FD7AD01 4FDCEC19 5016C2C5 511B683B 5247AAE2 52572AAD 526BDF44 52B492A1 52DB7BF0 53993351 53A49CE6
    53FC9B85 5405652C 5421DE2E 542B6530 54376A3C 55B394D5 55D7632D 55EC5A10 562E47CD 568C4DC1 56E673E1
    576A6977 578961CD 57B0400E 57F3C1F7 58236DA8 582E3D32 584A4212 58EBCB76 59635323 59682587 59F17AF5
    5B2D3E8A 5BF3AA11 5C58C50C 5C667635 5C752A1D 5C7C3767 5D32DCEC 5D7B0C1C 5DCF79C3 5DD71156 5DEA4CAC
    5E915549 5EA03F6E 5F0DF297 5FBD8E4D 608B6C57 610A5726 612A663C 613DC7F2 6141E232 622AF853 624C7A83
    624E5DB0 626A2997 632B6F33 6333473D 635872AA 6387AEDF 63C2F84C 64D54871 656609AA 65FD05FF 66B04BCF
    66E18121 673756C7 675A0206 6791DBB5 68DBE4F2 690DC8AD 69D2023B 6AA21B5A 6B020859 6C83DBDB 6D7226E5
    6D856DCA 6DDF749B 6DE8311A 6E5E9918 6E603220 6F176FAC 6F306FBD 6F3BF3CB 6F642B5A 7029E21B 707A6C65
    70E9B2A7 71101F81 72C8FC3A 7312665E 731D1927 7325A050 737522EC 73807192 73CEB82F 748CD311 74AD8E42
    7570E9F7 758B5C65 76CB71B7 76EA25FC 77246EEA 77AA845A 77EB1976 7845C833 785EDA9F 792725AC 794FFFD3
    795A553B 7B77A566 7BD41E6F 7C3FF8E7 7C4F4786 7CBF2DCE 7DD7899C 7E6C1601 7EB78BC5 7F520968 7F8A045B
    8148D888 815F9AAD 830F093E 83133978 833768C3 838441F1 8408DE6E 84FC20A8 85BCBEED 85BE39BE 8632C92C
    864E173B 866BE5DA 86795AFC 8753C8C4 88084838 884C42EB 8965696C 8A121327 8A28644C 8A2D1486 8A376729
    8A632329 8A6E4EE1 8AC08784 8BE1DC83 8CE406CA 8D0CF489 8DBD8531 8DC31EFA 8DE64860 8DEEC911 906239ED
    90BB6343 9184B469 9233BA5E 924525B6 93574412 93F3DCEF 93F5716C 94E5E692 95143768 960A3BB8 96E85435
    971DA1A1 977B3A4E 9783690B 9791C476 97AE3DC1 981B6345 983BA8FD 9896084E 98B9B49A 98C53C77 99998905
    9A9019BC 9ACA4C08 9AFF25D8 9B4EA8B2 9B6AAAAC 9BBFB64C 9CA144B6 9CCCECF7 9E0B14C2 9E5F49F1 9E63D3EB
    9F20AA3F 9FF02482 A00E9BB6 A065F82A A16C65A6 A179E2A2 A228DD7A A236078C A239AC32 A23F3B0D A2489F08
    A308CA35 A352D2D2 A4148D12 A41A8945 A4A1D57E A72352C8 A8002722 A87D9C47 A8C0C98E A90BDA68 A9F7760A
    AACE9DA3 AAFBAEAB AB67274F AC70878E AC7FB019 ACE68306 AD04B881 AE14C0C5 AE325B2A AE729CC4 AF7C4358
    AF8116C5 B05E2751 B0F5BDDC B145A2D2 B19577AF B19D1D1C B2B56355 B3749B39 B3D79042 B484E92B B4DB8520
    B4E0AA5F B50F45C4 B53D0901 B5E4332E B60B7D76 B8ED7590 B93C5532 B99A4692 B9C3D96F BA158183 BA841972
    BB36E0EE BC4F2490 BD76CDAD BE7E6E4D BE7EF588 BE94AF7F BFE03518 C057654A C08740AD C183FDE2 C22B0BD3
    C2DC6608 C4B2FB37 C56221AC C62A212A C687896E C6DF8239 C8027E7E C97615DD C98DBEA6 CB17B540 CC310145
    CC6118FA CCA81837 CCFD18D5 CD3C05E8 CD9DE464 CDAC6FC5 CDAD26D9 CE34FE6B CE8BAA69 CEDA968E CFEE8114
    CFF57158 D0085517 D0A6F538 D0A80A29 D0FABDA3 D1181C95 D18BE0E5 D1B174EA D24D2E65 D2EAE9D0 D318B641
    D3E631B2 D3EB6F9D D418625E D489479D D491099D D4C4E6B3 D50A60DF D56EB2A0 D57F5359 D5EAF751 D628C6AD
    D630E498 D663824D D6CE2887 D76A707F D8E5283B D9E0E552 D9F8C9BF DA3A9A24 DA607094 DAC61157 DAF5042E
    DB0D6047 DBA01671 DBAA018F DC11DF63 DC1CC282 DD2C2B3B DD31E7F9 DD63A61F DD9E4400 DDF53267 DE13880B
    DE43A4A7 DE5C25CA DF2C750A DF31EC9D E07D65E0 E114E59A E176C1C8 E1E4BC6B E2067662 E2D1FCB7 E30A7B55
    E3285A0D E6190438 E6379DDC E68E11F7 E6C55472 E709E2D2 E74062BD E741F608 E7D30D73 E8CB93ED E8EA14FC
    E8EA93AA E91087D1 E9E16D84 EB5804E9 ED820980 ED919164 EDCEDD22 EE1BBDF0 EE557CC2 EE7D5D51 EF0E2FA3
    EFB569F5 F0C79F47 F1010AE0 F1EA1F74 F225A922 F28477CE F301BB67 F3A7176C F3B1D1AB F3BD038D F49F3C7D
    F4CE9BF2 F50312CD F55A8915 F5EF783F F665AA7A F6D94904 F7474015 F77D2A3E F8451DD4 F898A14E F8B27977
    F9391309 F9468234 F9CD9857 FA5BC941 FA7D6115 FA8D87CE FAD87EE4 FADD2CD0 FB87B9B9 FC3B839F FCA9414C
    FCC8E95D FCFD9326 FD12DC55 FD5446D9 FD903EB7 FDE34AD2 FEE28844 FF4FB4A6 FFAA811F FFC32560
]]
for hex in string.gmatch(UNNAMED, "%x+") do
    table.insert(Specs.SLOTS, { tonumber(hex, 16), "slot " .. hex })
end

-- Not kept: tracker, dirt, damage scale, rental, spec level.
local NOT_KEPT = { [0x8C570222] = true, [0x18824E6B] = true,
    [0xEEBEF1A2] = true, [0x3BE4D2CC] = true, [0xF634926D] = true }
-- Marks a record that says what is in every slot above, so a slot it does not name was empty. Raise it
-- when slots are added: older records are then only added to the car, and made whole when it is out.
Specs.WHOLE = 3
Specs.PRIMARY_PAINT = 0xFDB508CB
-- The slots of the paints (1) and of what lies over them (2). The game drops a paint asked for before
-- the parts and the livery, so these go on after everything else, and once more.
local ORDER = { [0xFDB508CB] = 1, [0x96853611] = 1, [0x5A3D8325] = 1, [0xE2A9482F] = 1, [0xCA4430C4] = 1,
    [0x6111A819] = 1, [0x0EE0D415] = 1, [0xAF7C31EC] = 1, [0x6B7CD98D] = 1, [0xFCC27E2B] = 1, [0x45080836] = 1,
    [0x1B060A0C] = 1, [0x805D8F10] = 2, [0x46268FEE] = 2 }

local FIT_EACH = 0.05 -- seconds between two parts
local PASSES = 4 -- times the list is gone through at most
local PER_TICK = 24 -- slots read a tick
local LOOK_EVERY = 2 -- seconds between two looks at the car
local RESTLESS = 5 -- looks after which a car that is never twice the same is kept as it is

local function in_slot(vehicle: string, slot: number): number?
    local ok, item = pcall(vise.native.call, "VEHICLE::_GET_CURRENT_MOD_ITEM_IN_SLOT_ON_VEHICLE", "h,u32->u32", vehicle, slot)
    if ok and type(item) == "number" and item ~= 0 and item ~= 0xFFFFFFFF then
        return item
    end
    return nil
end

-- Keeping ---------------------------------------------------------------------
-- A script may keep 64 KB, and a car has some 140 parts, so a part is written in 5 characters (none that
-- JSON must escape). Its slot is not written: the game says which slot a part goes in. A part it says
-- another slot of, or none, is kept in full, as { slot, item } in entry.specs (all were before 1.9.0).

local DIGITS, VALUE = {}, {}
for c = 33, 126 do
    if c ~= 34 and c ~= 92 then
        table.insert(DIGITS, string.char(c))
        VALUE[c] = #DIGITS - 1
    end
end
local BASE = #DIGITS

local function slot_for(item: number): number?
    local ok, slot = pcall(vise.native.call, "VEHICLE::_GET_VEHICLE_MOD_ITEM_SLOT", "u32->u32", item)
    return if ok and type(slot) == "number" then slot else nil
end

-- Writes the parts in a garage entry.
function Specs.keep(entry: any, parts: { any })
    local packed, full = {}, {}
    for _, p in parts do
        if slot_for(p[2]) == p[1] then
            local n, s = p[2], ""
            for _ = 1, 5 do
                s ..= DIGITS[n % BASE + 1]
                n //= BASE
            end
            table.insert(packed, s)
        else
            table.insert(full, p)
        end
    end
    entry.packed = if #packed > 0 then table.concat(packed) else nil
    entry.specs, entry.whole = full, Specs.WHOLE
end

-- The parts a garage entry has: a list of { slot, item }, or nil when none were ever kept.
function Specs.of(entry: any): { any }?
    local parts = {}
    if type(entry.specs) == "table" then
        for _, p in entry.specs do
            if type(p) == "table" and type(p[1]) == "number" and type(p[2]) == "number" then
                table.insert(parts, p)
            end
        end
    end
    if type(entry.packed) == "string" then
        for i = 1, #entry.packed - 4, 5 do
            local n = 0
            for j = 4, 0, -1 do
                n = n * BASE + (VALUE[string.byte(entry.packed, i + j)] or 0)
            end
            local slot = slot_for(n)
            if slot and slot ~= 0 and slot ~= 0xFFFFFFFF then
                table.insert(parts, { slot, n })
            end
        end
    end
    return if #parts > 0 then parts else nil
end

-- How many parts an entry has, without asking the game.
function Specs.count(entry: any): number
    return (if type(entry.specs) == "table" then #entry.specs else 0)
        + (if type(entry.packed) == "string" then #entry.packed // 5 else 0)
end

-- Fitting ---------------------------------------------------------------------

local NAMES: { [number]: string } = {}
for _, s in Specs.SLOTS do
    NAMES[s[1]] = s[2]
end

-- `parts` is what watch() kept: a list of { slot, item }. `whole`: the list names every slot that was in
-- use, so what the game itself put in any other slot comes off (a new car comes with parts of the game's
-- own choosing). Returns a job for fit().
function Specs.fitter(vehicle: string, parts: { any }, whole: boolean): any
    local list, wanted = {}, {}
    for _, p in parts do
        if type(p) == "table" and type(p[1]) == "number" and type(p[2]) == "number" then
            wanted[p[1]] = true
        end
    end
    if whole then -- off first: a paint goes on last
        for _, s in Specs.SLOTS do
            if not wanted[s[1]] and not NOT_KEPT[s[1]] then
                table.insert(list, { s[1] })
            end
        end
    end
    for want = 0, 2 do
        for _, p in parts do
            if type(p) == "table" and type(p[1]) == "number" and type(p[2]) == "number" and (ORDER[p[1]] or 0) == want then
                table.insert(list, p)
            end
        end
    end
    return { vehicle = vehicle, list = list, at = 0, pass = 1, wait = 0, fitted = 0, removed = 0, wrong = {} }
end

-- Call every tick; true when done. A part that is on already is passed over. `wrong` then names the slots
-- that were still not as kept when the last pass came to them.
function Specs.fit(job: any, dt: number): boolean
    job.wait -= dt
    if job.wait > 0 then
        return false
    end
    for _ = 1, PER_TICK do
        job.at += 1
        local p = job.list[job.at]
        if p == nil then
            -- the second pass is made in any case, for the paints
            if job.pass >= PASSES or (job.pass > 1 and #job.wrong == 0) then
                return true
            end
            job.pass, job.at, job.wrong = job.pass + 1, 0, {}
            return false
        end
        local now = in_slot(job.vehicle, p[1])
        if now ~= p[2] then
            table.insert(job.wrong, NAMES[p[1]] or string.format("%08X", p[1]))
        end
        if p[2] == nil then
            if now ~= nil then
                pcall(vise.native.call, "VEHICLE::_REMOVE_MOD_ITEM_FROM_VEHICLE", "h,u32,b->", job.vehicle, now, false)
                job.removed += 1
                job.wait = FIT_EACH
                return false
            end
        elseif now ~= p[2] or (job.pass == 2 and ORDER[p[1]]) then
            pcall(vise.native.call, "VEHICLE::_ADD_MOD_ITEM_TO_VEHICLE", "h,u32,b->", job.vehicle, p[2], false)
            job.fitted += 1
            job.wait = FIT_EACH
            return false
        end
    end
    return false
end
-- Watching --------------------------------------------------------------------

local function key_of(parts: { any }): string
    local out = {}
    for _, p in parts do
        table.insert(out, string.format("%X=%X", p[1], p[2]))
    end
    table.sort(out)
    return table.concat(out, " ")
end

-- What is different between two records, in words for the log.
function Specs.change(old: { any }?, new: { any }): string
    local was, words = {}, {}
    for _, p in old or {} do
        was[p[1]] = p[2]
    end
    for _, p in new do
        if was[p[1]] ~= p[2] then
            table.insert(words, string.format("%s = %08X", NAMES[p[1]] or string.format("%08X", p[1]), p[2]))
        end
        was[p[1]] = nil
    end
    for slot in was do
        table.insert(words, (NAMES[slot] or string.format("%08X", slot)) .. " empty")
    end
    local more = #words - 12
    return table.concat(words, "; ", 1, math.min(#words, 12)) .. (if more > 0 then string.format("; and %d more", more) else "")
end

-- `known` is what the car is sure to have on now (it was just fitted, all of it), or nil: then what the
-- first full look finds is taken for that. `fresh`: no whole record is kept of this car yet, so what is
-- on it is kept as it is found.
function Specs.watcher(vehicle: string, fresh: boolean, known: { any }?): any
    return { vehicle = vehicle, fresh = fresh, wait = 1, at = 0, parts = {}, base = if known then key_of(known) else nil }
end

-- Reads the next slots; true when all have been read.
local function read(w: any, slots: number): boolean
    for _ = 1, slots do
        w.at += 1
        local slot = Specs.SLOTS[w.at]
        if slot == nil then
            break
        end
        if not NOT_KEPT[slot[1]] then
            local item = in_slot(w.vehicle, slot[1])
            if item then
                table.insert(w.parts, { slot[1], item })
            end
        end
    end
    return w.at >= #Specs.SLOTS
end

-- Call every tick; returns the parts when there is something new to keep. A change must be seen the
-- same twice, so a part only tried on in the shop is mostly passed over.
function Specs.watch(w: any, dt: number): { any }?
    w.wait -= dt
    if w.wait > 0 or not read(w, PER_TICK) then
        return nil
    end
    local parts = w.parts
    local key = key_of(parts)
    w.wait, w.at, w.parts = LOOK_EVERY, 0, {}
    local twice = key == w.last
    w.last = key
    -- (a part the game itself keeps changing must not stop the rest from being kept)
    w.restless = if twice then 0 else (w.restless or 0) + 1
    if #parts == 0 or not (twice or w.restless >= RESTLESS) or key == w.base then
        return nil
    end
    w.restless = 0
    local first = w.base == nil
    w.base = key
    if first and not w.fresh then
        return nil
    end
    w.fresh = false
    return parts
end

-- One last look, at a car about to be put away. Call last_look() once, then finish() every tick: true when it
-- is done, and the parts when they are not as last kept.
function Specs.last_look(w: any)
    w.at, w.parts = 0, {}
end

local LAST_PER_TICK = 80
function Specs.finish(w: any): (boolean, { any }?)
    if not read(w, LAST_PER_TICK) then
        return false, nil
    end
    local key = key_of(w.parts)
    if #w.parts == 0 or key == w.base or (w.base == nil and not w.fresh) then
        return true, nil
    end
    return true, w.parts
end

-- Whether a car read whole (last_look, then finish) is one that was put away with `parts`: as good as every
-- slot the same. Two cars of one model the game dressed itself differ in some 70.
local ALIKE = 10
function Specs.alike(w: any, parts: { any }): boolean
    local want, off = {}, 0
    for _, p in parts do
        if not NOT_KEPT[p[1]] then want[p[1]] = p[2] end
    end
    for _, p in w.parts do
        if want[p[1]] ~= p[2] then off += 1 end
        want[p[1]] = nil
    end
    for _ in want do off += 1 end
    return off <= ALIKE
end

return Specs