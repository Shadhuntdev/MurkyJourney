"""Mockup: poses del salto de Murky (no toca Assets/). Lo usa jump-build.py."""
import importlib.util
import os

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
_s = importlib.util.spec_from_file_location("fall", os.path.join(ROOT, "scripts", "fall.py"))
fall = importlib.util.module_from_spec(_s)
_s.loader.exec_module(fall)
mp, ba = fall.mp, fall.ba

POSES = {
    # se encoge al tocar el objetivo, brazos atras
    "crouch": dict(bob=16, near_leg=((86, 104), (76, 114)), far_leg=((44, 104), (52, 114)),
                   near_arm=((58, 98), (42, 98)), far_arm=((50, 92), (36, 88)), look=(0.5, -0.9)),
    # sale disparado: brazos arriba, piernas estiradas hacia atras
    "leap": dict(bob=-2, near_leg=((66, 106), (56, 117)), far_leg=((54, 104), (42, 113)),
                 near_arm=((94, 66), (106, 46)), far_arm=((52, 56), (42, 36)), arm_behind=True,
                 open_=0.5, look=(0.6, -0.8)),
    # hecho una bola para la voltereta
    "tuck": dict(bob=12, near_leg=((94, 94), (88, 107)), far_leg=((84, 92), (78, 106)),
                 near_arm=((84, 98), (96, 96)), far_arm=((60, 96), (74, 100)), look=(0.8, 0.2)),
}


def pose(name):
    mp.POSES[name] = POSES[name]
    cv = fall.canvas()
    mp.murky_profile(cv, name)
    cv.transform()
    return cv
