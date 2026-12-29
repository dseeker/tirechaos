"""Pure synthetic unit tests of pixel-difference logic, NOT actual game frames."""
from PIL import Image
from compare_current_named_grass_leaf_native import repeat_confirmed
def mono(x):return Image.new('RGB',(4,4),(x,x,x))
assert repeat_confirmed(mono(30),mono(51),mono(31),mono(52))['confirmed_gt_same_arm_drift_plus8']==16
assert repeat_confirmed(mono(30),mono(51),mono(51),mono(51))['confirmed_gt_same_arm_drift_plus8']==0
assert repeat_confirmed(mono(30),mono(38),mono(30),mono(38))['confirmed_gt_same_arm_drift_plus8']==0
assert repeat_confirmed(mono(30),mono(39),mono(30),mono(39))['confirmed_gt_same_arm_drift_plus8']==16
print('4/4 synthetic algorithm tests only; native review not executed')
