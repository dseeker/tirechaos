// Actual Foliage008 opacity-connected components 1,3,2, measured at 17 longitudinal knots.
// Coordinates are exact source image x, centre y, half-width of alpha>=128.
const vec3 LUSH_LEAF_0[17] = vec3[17](vec3(55.0,75.5,5.0),vec3(113.0,88.0,8.5),vec3(171.0,97.5,9.0),vec3(229.0,106.0,9.5),vec3(287.0,111.5,10.0),vec3(345.0,115.5,11.0),vec3(403.0,116.5,13.0),vec3(461.0,116.5,15.0),vec3(518.0,117.5,16.0),vec3(576.0,118.0,17.5),vec3(634.0,118.0,18.5),vec3(692.0,115.5,19.0),vec3(750.0,112.0,18.5),vec3(808.0,106.5,18.0),vec3(866.0,99.0,17.5),vec3(924.0,89.5,15.0),vec3(982.0,76.0,6.5));
const vec3 LUSH_LEAF_1[17] = vec3[17](vec3(111.0,458.5,6.0),vec3(158.0,441.5,6.0),vec3(206.0,431.5,6.0),vec3(253.0,421.5,7.0),vec3(300.0,410.0,8.5),vec3(348.0,398.5,10.0),vec3(395.0,389.0,12.5),vec3(443.0,382.0,14.5),vec3(490.0,377.5,16.0),vec3(537.0,376.5,18.0),vec3(585.0,380.0,19.5),vec3(632.0,386.5,20.0),vec3(680.0,396.5,19.0),vec3(727.0,409.0,19.5),vec3(774.0,423.5,18.0),vec3(822.0,439.5,16.0),vec3(869.0,455.0,7.5));
const vec3 LUSH_LEAF_2[17] = vec3[17](vec3(66.0,209.0,5.5),vec3(122.0,220.0,7.5),vec3(177.0,243.0,7.5),vec3(232.0,257.5,7.0),vec3(288.0,266.0,6.5),vec3(344.0,271.5,7.0),vec3(399.0,276.5,9.0),vec3(454.0,281.0,10.5),vec3(510.0,285.5,14.0),vec3(566.0,286.0,16.5),vec3(621.0,284.0,16.5),vec3(676.0,279.5,17.0),vec3(732.0,272.0,17.5),vec3(788.0,260.5,17.0),vec3(843.0,242.0,15.5),vec3(898.0,213.5,14.0),vec3(954.0,174.5,6.0));
vec3 lush_leaf_knot(int variant,int index){
 int k=clamp(index,0,16);
 if(variant==0)return LUSH_LEAF_0[k];
 if(variant==1)return LUSH_LEAF_1[k];
 return LUSH_LEAF_2[k];
}
vec3 lush_leaf_profile(int variant,float t){
 float f=clamp(t,0.0,1.0)*16.0;
 int i=clamp(int(floor(f)),0,15);
 return mix(lush_leaf_knot(variant,i),lush_leaf_knot(variant,i+1),f-float(i));
}
float lush_leaf_span(int variant){return lush_leaf_knot(variant,16).x-lush_leaf_knot(variant,0).x;}
