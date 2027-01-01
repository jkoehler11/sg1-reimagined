#!/usr/bin/env python3
"""Everything the game needs, from the original, on Linux and Windows; tools/build.py calls it.

    .venv/bin/python tools/exports.py all|missions|later --decomp decomp --dump GAME_DIR --bank SOUNDS [--defaults DIR --source DIR] [--dry]

SOUNDS is what the decompilation's sound-export.py wrote, DEFAULTS what its defaults-emit.py --emit wrote, SOURCE the original's classes in one folder.
all: the tutorial, mission 2, the people, menu, first sounds and music. missions: 1 and 5, which the original names but has no maps for: creatures, sounds and music are
the disc's; rooms, fights and the ship's surfaces are our own (newmap.py, thors_ship.py, asgard_rooms.py, shipskin.py). later: 3 to 21 but for 5; 56 maps are on the disc,
3, 6, 8, 9 and 11 are built by newmissions.py; who appears there is listed in later_people.txt. In this order. --dry only says what it would run.
"""
import argparse
import os
import re
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
C = "content/characters/"
FIRST = ["DM-Subterranean", "M00", "M02A", "M02B", "M02C", "M02D"]
OURS = ["M03A", "M06A", "M08A", "M09A", "M11A"]
P90 = ("p90_com_idle,P90_passive_idle,P90_passive_walk,p90_com_run,P90_com_run_bk,P90_com_run_strafe_l,P90_com_run_strafe_r,P90_com_walk,P90_com_fire,"
    "P90_reload_P90,P90_com_jump,P90_com_jump_loop,P90_com_land,P90_cr_idle,P90_cr_walk,P90_cr_walk_bk,p90_cr_strafe_l,p90_cr_strafe_r,fly_back2,land_back,"
    "lie_back_idle,stand1,stand3,P90_com_melee01,P90_passive_fidget1,P90_passive_fidget3,P90_passive_fidget4,P90_passive_fidget5,P90_signal_stop,"
    "hack_move02,P90_run_fast,P90_com_walk_bk,P90_com_strafe_l,P90_com_strafe_r,p90_com_turn_l,p90_com_turn_r,P90_cr_turn_l,P90_cr_turn_r")
STAFF = ("staff_com_idle,staff_com_run,staff_com_walk,staff_com_fire,staff_com_jump,staff_cr_idle,staff_cr_walk,staff_cr_fire,staff_passive_idle,"
    "staff_passive_fidget3,staff_passive_fidget1,staff_passive_fidget4,staff_run_fast")
JAFFA = ("staff_com_idle,staff_com_run,staff_com_run_bk,staff_com_run_strafe_L,staff_com_run_strafe_R,staff_com_walk,staff_com_fire,staff_passive_idle,"
    "staff_passive_walk,staff_hit_alarm,staff_fly_back1,staff_fly_back2,staff_fly_back3,staff_land_back,staff_lie_back_idle,staff_com_roar,staff_cr_idle,"
    "staff_cr_walk,staff_cr_fire,staff_hit_front,staff_dodge_rollleft,staff_dodge_jumpright,staff_spin_right,staff_melee_trans_hvy,staff_passive_fidget1,"
    "staff_passive_fidget3,staff_com_turn_l,staff_com_turn_r")
BASE = P90 + ",hack_keyboard,hack_think,hack_idle,hack_move01,hack_move03,c4_place_wall,grenade_throw_under,grenade_throw_over,ribbon_com_fire"
ARMS = ("pistol_com_idle,pistol_com_fire,pistol_com_run,pistol_com_reload,pistol_passive_idle,pistol_cr_idle,pistol_cr_reload,spas12_com_idle,spas12_com_fire,"
    "spas12_com_run,spas12_passive_idle,spas12_cr_idle,spas12_reload1,spas12_reload2,spas12_reload3,zat_com_idle,zat_com_fire,zat_com_run,zat_passive_idle,"
    "zat_cr_idle")
CIVIL = ("passive_idle,passive_walk,com_run,cr_idle,cr_walk,hack_keyboard,hack_think,hack_idle,hack_move01,hack_move03,c4_place_wall,grenade_throw_under,"
    "grenade_throw_over,ribbon_com_fire")
# what he sees through his own eyes: each weapon and the hands that hold it, with the same moves
EYES = {"p90": "Idle,put_away,get_out,Move,Melee,Fire,Reload",
    "spas12": "Idle,put_away,get_out,Move,Fire,reload01,reload02,reload03,Melee,fidget01,fidget02,fidget03",
    "pistol": "idle_n,put_away_n,get_out,move_n,fire_n,reload_n,n_to_a,idle_a,put_away_a,move_a,reload_a,fire_a,a_to_n,melee_n",
    "staff": "charge_up,fidget1,fidget2,fire_charge,fire_quick,get_out,hold_charge,Idle,Melee,Move,put_away"}
BEASTS = [("ReplicatorAnims.bigrep", "ReplicatorAnims.repanim09", "Walk,Idle", "replicator"),
    ("replicator_queen.replicator_queen", "replicator_queen.replicator_queen_anim00", "Walk,Idle,turn_left,turn_right,melee01,fire_open,fire_close,damage01,flinch01,Open,Death", "queen"),
    ("Reetou_anim.Reetou", "Reetou_anim.Reetou_anim", "walk_slow,walk_fast,Run,Idle,leap,melee01,melee02,Fire,fidget1", "reetou")]
SINGLES = ("Goauld_Turret_anim.Goauld_Turret:cannon,M60_anim.M60_turret:m60,M15_hack_screen_anim.M15_hack_screen:hackpanel,M07_fresco_anim.M07_fresco:fresco,"
    "M21_Crystal_anim.M21_crystal_mesh:crystal,M10_train_anim.M10_train:train,veh_alkesh_anim.veh_alkesh:alkesh,"
    "Goauld_sentinel_anim.Goauld_sentinel:sentinel,sg1_weapons_3rd.sg1_stinger_3rd:stinger,sg1_weapons_3rd.sg1_haakenMK1_3rd:haakenmk1,"
    "sg1_weapons_3rd.sg1_sniper_3rd:sniper,sg1_weapons_1st.sg1_wep_c4_wall:c4,Gate_anim.dhd:dhd")
SOUNDS = ("P90fireloop,P90firetail,P90reload,P90select,footstep_neutral,oneill_death1,oneill_pain*,staffimpact,stargate_puddle_thru,Teleport,rings_up,rings_down,"
    "rings_teleport,@A@on_takcov_c*,on_takcov_ge_n*,@B@lija_wounded*,lija_spotenemy*,lija_dying*,lija_attack_ge_c*,meja_wounded*,meja_dying*,"
    "meja_attack_ge_c*,heja_wounded_ge_c_05,heja_wounded_ge_c_06,heja_wounded_ge_c_07,heja_wounded_ge_c_08,heja_wounded_ge_c_09,heja_wounded_ge_c_1*,"
    "heja_dying*,heja_attack_ge_c*,hummer_*,semektet_*,zatfire,zatimpact,zatselect,zatdeselect,shotgunfire,shotgunpump,shotgunshell,shotgunselect,"
    "handgunfire,handgunreload,handgunselect,staffselect,stafffireplayer,jump,land,clicksound,focussound,acceptsound,cancelsound,kawoosh,chevron_dialmenu,"
    "chevron_mover,stargatepuddle,iris_open,iris_close,@C@")
SOUNDS_1 = ("reetouclick*,reetoualert1,reetoufire,reetoudeath*,repstep*,rep_alert1,repacidspray,rephit*,m01_rep_drop*")
SOUNDS_LATER = ("haaken*,supersoldier*,super*,alkesh*,drone*,staffcannon*,stinger*,glider*,deathglider*,sniper*,ribbon*,hackcomputer*,M15_hack*,explosion*,m60*,"
    "ringplatform*,haakenchargefire,haakenimpact,HaakenCharge,kullfire,kullimpact,kullselect,C4*,DropTurret*,shockfire,terfire,glider_*,teltak*,decipher*")


def sounds():
    """SOUNDS with its rows written out: calls of the team, cover, steps on each ground."""
    a = "".join("%s_%s*," % (w, k) for w in ("ca", "te", "ja", "on") for k in ("spotenemy_ge", "enmykilld_ge", "niceshot_ge", "wounded_ge", "mandown", "allenmykilld", "spotusevehicle"))
    b = "".join("%s_%s_ge_c*,%s_%s_ge_n*," % (w, k, w, k) for w in ("ca", "te", "ja") for k in ("takgcov", "abdgcov", "cantgetcov"))
    c = "".join("%s%s%d," % (n, w, i) for n in ("concrete", "rock", "metal", "dirt", "grass", "wood", "glass", "fabric") for w in ("impact", "run", "walk") for i in (1, 2, 3))
    return SOUNDS.replace("@A@", a).replace("@B@", b).replace("@C@", c)


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("part", choices=["all", "missions", "later"])
    for k in ("decomp", "dump", "bank"):
        ap.add_argument("--" + k, required=True)
    ap.add_argument("--defaults")
    ap.add_argument("--source")
    ap.add_argument("--lanes", type=int, default=6, help="maps at once")
    ap.add_argument("--dry", action="store_true")
    args = ap.parse_args()
    repo, dump = ["--decomp", args.decomp, "--dump", args.dump], ["--dump", args.dump]

    def run(tool, *more, python=sys.executable):
        if args.dry:
            print(" ".join([tool, *more]), flush=True)
            return
        subprocess.run([python, "tools/%s.py" % tool, *more], cwd=HERE, check=True)

    def one(mesh, out, moves=None, set_=None):
        run("export_character", *repo, "--mesh", mesh, *(["--set", set_] if set_ else []), *(["--moves", moves] if moves else []), "--out", out)

    def together(jobs, lanes=8):
        """Several at once; the first that fails ends it all."""
        with ThreadPoolExecutor(lanes) as pool:
            for f in [pool.submit(*j) for j in jobs]:
                f.result()

    def level(m, volumes=True):
        run("export_level", *repo, "--map", m)
        if volumes:
            run("volumes", *repo, "--map", m)

    def zat():
        """The Zat that folds is the one of the first-person view, set into the hand like the other."""
        with tempfile.TemporaryDirectory() as t:
            one("sg1_weapons_3rd.sg1_zat_3rd", t + "/third.glb")
            one("SG1_weapons_1st.sg1_wep_zat", t + "/hud.glb", "Holster,Idle,Shoot,load", "SG1_weapons_1st.sg1_wep_zat_HUD_anim")
            run("zat", t + "/hud.glb", t + "/third.glb", C + "zat.glb")

    actors = lambda maps: ["content/%s/actors.json" % m for m in maps]
    os.chdir(HERE)
    if args.part == "all":
        everybody, jaffa, eye = "sg1_anim.sg1_p90_anim_default", "Jaffa_serpent_anim.Jaffa_Serpent_Light", "SG1_weapons_1st.sg1_wep_"
        run("export_cast", "--defaults", args.defaults, "--source", args.source)
        crew = {"sg1_crew_oneill": "oneill", "sg1_crew_carter": "carter", "sg1_crew_jackson": "jackson", "sg1_crew_tealc": "tealc", "grey": "grey", "SGC_soldier_thomas": "soldier"}
        base = {"Female_Doctor": "doctor", "General_Hammond": "hammond", "sg_command_walter": "walter", "sgc_engineer_generic": "engineer"}      # for the tutorial
        together([(one, "sg1_anim." + k, C + n + ".glb", P90 + "," + STAFF, everybody) for k, n in crew.items()]
            + [(one, jaffa, C + "jaffa.glb", JAFFA, "Jaffa_serpent_anim.jaffa_anims"), (one, jaffa, C + "jaffa_up.glb", "staff_stand1,staff_stand3", "Jaffa_serpent_anim.jaffa_anims")]
            + [(one, "sg1_weapons_3rd.sg1_%s_3rd" % k, C + n + ".glb") for k, n in (("P90", "p90"), ("staff", "staff"), ("spas12", "spas12"), ("pistol", "pistol"))]
            + [(zat,), (one, "sg1_anim.sg1_crew_oneill", C + "oneill_arms.glb", ARMS, everybody)]
            + [(one, "sg1_anim." + k, C + n + ".glb", BASE, everybody) for k, n in base.items()]
            + [(one, "sg1_anim.SGC_soldier_thomas", C + "civil.glb", CIVIL, everybody)]
            + [(one, eye + part, "content/first/%s.glb" % n, moves, eye + w + "_HUD_anim") for w, moves in EYES.items() for part, n in ((w, w), ("hands", "hands_" + w))]
            + [(one, "veh_Hummer_anim.veh_hummer", C + "hummer.glb"), (one, "veh_semektet.veh_semektet", C + "semektet.glb")])
        for m in FIRST:
            level(m, False)
        one("Stargate_GATE_Anim.Gate_Iris", C + "iris.glb", "Iris_Close,Iris_Open", "Stargate_GATE_Anim.Iris_anims")
        one("Stargate_GATE_Anim.Gate_chevrons_anim", C + "chevrons.glb")
        one("Thor_Anim.Thor", C + "thor.glb", "Idle,Walk,getup", "StargateCharAnims.thor_all")
        level("MainMenu", False)
        run("export_menu", *repo)
        run("export_sounds", *dump, "--bank", args.bank, *actors(["MainMenu"] + FIRST), "--also", sounds())
        run("export_music", *dump, *actors(FIRST), "--whole", "M20")      # the last for the prologue
        run("briefing", *dump)                                # the talk before mission 2
        run("prologue", *repo)                                # what is seen before the tutorial
        run("export_faces", *dump)
        for m in FIRST:
            run("volumes", *repo, "--map", m)
    elif args.part == "missions":
        for d in ("hd", "people", "source"):
            os.makedirs("content/" + d, exist_ok=True)
        for mesh, set_, moves, n in BEASTS:
            one(mesh, C + n + ".glb", moves, set_)
        run("replicators")                                    # new bodies on their old bones: blocks that hook into each other, as in the show
        run("newmap", *repo)
        run("newmissions", *repo, "M01A")
        run("shipskin")
        run("newmissions", *repo, "M01A")                     # the small pictures come from the large ones
        run("export_sounds", *dump, "--bank", args.bank, *actors(["M01A", "M05A"]), "--also", SOUNDS_1)
        run("export_music", *dump, *actors(["M01A", "M05A"]))
    else:
        people = [l.split() for l in open("tools/later_people.txt") if l.strip() and not l.startswith("#")]
        together([(one, mesh, C + n + ".glb", *((moves[0], set_) if set_ != "-" else ())) for n, mesh, set_, *moves in people]
            + [(one, x.split(":")[0], C + x.split(":")[1] + ".glb") for x in SINGLES.split(",")])
        maps = sorted(m.split(".")[0].upper() for m in os.listdir(os.path.join(args.dump, "Maps")) if re.match(r"m\d\d[a-z]\.", m, re.I) and not m.lower().startswith("m02"))
        together([(level, m) for m in maps], args.lanes)
        run("newmissions", *repo)                             # needs the ship's surfaces of mission 1
        run("export_sounds", *dump, "--bank", args.bank, *actors(maps + OURS), "--also", SOUNDS_LATER)
        run("export_music", *dump, *actors(maps + OURS))
        run("export_faces", *dump)


if __name__ == "__main__":
    main()
