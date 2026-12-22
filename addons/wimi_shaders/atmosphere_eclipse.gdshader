shader_type spatial;
// atmosphere.gdshader plus eclipses: air under a moon's shadow goes dark and
// clear the way night air does. Feed eclipse_sun_position, eclipse_sun_radius
// and eclipse_occluders[4] every frame (see eclipse.gdshaderinc).
#define WIMI_ATMOSPHERE_ECLIPSE
#include "atmosphere.gdshaderinc"
