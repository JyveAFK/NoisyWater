#ifndef NOISY_WATER_CAUSTICS
#define NOISY_WATER_CAUSTICS
// Light gathered by the waves on the ground below, 0 to 1. at: world x and z on the ground.
float caustic_light(sampler2D lines, vec2 at, vec4 time) {
	float a = textureLod(lines, at * 0.25 + time.zw, 0.0).r;
	float b = textureLod(lines, at.yx * 0.21875 - time.wz, 0.0).r; // Both repeat every 32 m, which the world wrap keeps.
	return pow(smoothstep(0.5, 1.0, min(a, b)), 1.8);
}
#endif
