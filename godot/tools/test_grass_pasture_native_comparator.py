"""Synthetic comparator math test only; never native visual evidence."""
from PIL import Image
from compare_current_named_grass_pasture_native import alpha_area,pressure_alpha,occupied,repeat_confirmed
a=Image.new('L',(8,8),0);b=Image.new('L',(8,8),0)
for x in range(2,6):
    for y in range(2,6):
        a.putpixel((x,y),255);b.putpixel((x,y),128)
box=(0,0,8,8)
assert occupied(a,box)==16 and occupied(b,box)==16
assert alpha_area(a,box)['alpha_weighted_equivalent_pixels']==16
assert 8<alpha_area(b,box)['alpha_weighted_equivalent_pixels']<9
assert pressure_alpha({'on':a,'off':b,'restored':a},box)['confirmed_pressure_delta_gt_repeat_plus8']==16
assert pressure_alpha({'on':a,'off':b,'restored':b},box)['confirmed_pressure_delta_gt_repeat_plus8']==0
x=Image.new('RGB',(8,8),(0,0,0));y=Image.new('RGB',(8,8),(64,64,64))
assert repeat_confirmed(x,y,x,y)['confirmed_gt_same_arm_drift_plus8']==64
assert repeat_confirmed(x,y,y,y)['confirmed_gt_same_arm_drift_plus8']==0
print('Synthetic projected alpha/pressure/color repeat checks PASS (not actual native)')
