// Optical progressive-blur and refraction shader for the summary sheet (LLP 0003#glass).
//
// Pipeline:
//   1. Six tiny separable Gaussian passes build a 3-level blur pyramid (1/2, 1/4, 1/8) of the
//      live captured `children` texture whenever the children change.
//   2. `fs_compose` renders the live captured content through a sculpted curved optical glass
//      lens:
//      - On open (`enter_t: 0 -> 1`), content rises smoothly UP from out of the bottom of the
//        sheet through a sweeping convex glass meniscus (real optical refraction, whisper-subtle
//        crown-glass micro-dispersion, and continuous 26pt -> 0pt Gaussian deblurring).
//      - At rest / while streaming / while scrolling, content approaching the bottom edge curves
//        smoothly through a symmetric convex glass lens (gentle magnification with zero italic
//        shear, optical vertical lens bend, crisp micro-dispersion, and continuous 0 -> 26pt
//        progressive Gaussian blur) with zero milky fog over empty space.
//      - At the top of the sheet, scrolled content glides behind the full height of the floating
//        URL container (`top_zone`) and fades linearly to transparent before the top edge, with no
//        hard cutoff band below the URL bar.

struct BlurUniforms {
    step: vec2f,
    _pad: vec2f,
}

@group(0) @binding(0) var<uniform> bu: BlurUniforms;
@group(0) @binding(1) var blur_src: texture_2d<f32>;
@group(0) @binding(2) var blur_smp: sampler;

struct ComposeUniforms {
    time: f32,
    enter_t: f32,
    live: f32,
    still: f32,
    width: f32,
    height: f32,
    dpr: f32,
    band: f32,
    top_zone: f32,
    has_children: f32,
    is_srgb: f32,
    _pad: f32,
}

@group(0) @binding(0) var<uniform> u: ComposeUniforms;
@group(0) @binding(1) var tex0: texture_2d<f32>;
@group(0) @binding(2) var tex1: texture_2d<f32>;
@group(0) @binding(3) var tex2: texture_2d<f32>;
@group(0) @binding(4) var tex3: texture_2d<f32>;
@group(0) @binding(5) var smp: sampler;

struct VertexOut {
    @builtin(position) position: vec4f,
    @location(0) uv: vec2f,
}

@vertex
fn vs(@builtin(vertex_index) i: u32) -> VertexOut {
    var out: VertexOut;
    let x = f32(i32(i & 1u) * 4 - 1);
    let y = f32(i32(i >> 1u) * 4 - 1);
    out.position = vec4f(x, y, 0.0, 1.0);
    out.uv = vec2f(x * 0.5 + 0.5, 0.5 - y * 0.5);
    return out;
}

// 9-tap separable Gaussian using 5 hardware linear-filtered taps.
@fragment
fn fs_blur(in: VertexOut) -> @location(0) vec4f {
    let uv = in.uv;
    let o1 = bu.step * 1.38461538;
    let o2 = bu.step * 3.23076923;
    var acc = textureSampleLevel(blur_src, blur_smp, uv, 0.0) * 0.22702703;
    acc += (textureSampleLevel(blur_src, blur_smp, uv + o1, 0.0)
          + textureSampleLevel(blur_src, blur_smp, uv - o1, 0.0)) * 0.31621622;
    acc += (textureSampleLevel(blur_src, blur_smp, uv + o2, 0.0)
          + textureSampleLevel(blur_src, blur_smp, uv - o2, 0.0)) * 0.07027027;
    return acc;
}

fn hash(p: vec2f) -> f32 {
    let q = fract(p * vec2f(0.1031, 0.1030));
    let r = q + dot(q, q.yx + 33.33);
    return fract((r.x + r.y) * r.x);
}

fn safe_pow(x: f32, e: f32) -> f32 {
    return select(0.0, pow(max(x, 1e-6), e), x > 0.0);
}

fn srgb_to_linear_ch(c: f32) -> f32 {
    if c <= 0.04045 {
        return c / 12.92;
    }
    return pow((c + 0.055) / 1.055, 2.4);
}

// Convert premultiplied sRGB channels directly to linear so an `*Srgb` target's hardware
// linear->sRGB encode writes the exact premultiplied sRGB values without bright edge halos
// (matching Exact's ColorTarget::fragment convention).
fn premul_srgb_to_linear(c: vec4f) -> vec4f {
    let p = clamp(c.rgb, vec3f(0.0), vec3f(1.0));
    return vec4f(
        srgb_to_linear_ch(p.r),
        srgb_to_linear_ch(p.g),
        srgb_to_linear_ch(p.b),
        c.a,
    );
}

// Bounds-masked sample of one pyramid texture so out-of-frame pixels stay transparent.
fn sample_masked(tex: texture_2d<f32>, uv: vec2f) -> vec4f {
    let c = textureSampleLevel(tex, smp, uv, 0.0);
    let px = vec2f(2.0 / max(u.width, 1.0), 2.0 / max(u.height, 1.0));
    let mask_x = smoothstep(-px.x, px.x, uv.x) * smoothstep(-px.x, px.x, 1.0 - uv.x);
    let mask_y = smoothstep(-px.y, px.y, uv.y) * smoothstep(-px.y, px.y, 1.0 - uv.y);
    return c * (mask_x * mask_y);
}

// Smooth continuous blend across the 4-level Gaussian pyramid (0 = crystal sharp, 3 = deep defocus).
fn sample_progressive(uv: vec2f, level: f32) -> vec4f {
    let b = clamp(level, 0.0, 3.0);
    if b <= 0.001 {
        return sample_masked(tex0, uv);
    }
    if b < 1.0 {
        let f = smoothstep(0.0, 1.0, b);
        return mix(sample_masked(tex0, uv), sample_masked(tex1, uv), f);
    }
    if b < 2.0 {
        let f = smoothstep(0.0, 1.0, b - 1.0);
        return mix(sample_masked(tex1, uv), sample_masked(tex2, uv), f);
    }
    let f = smoothstep(0.0, 1.0, b - 2.0);
    return mix(sample_masked(tex2, uv), sample_masked(tex3, uv), f);
}

// Sculpted convex optical glass frontier:
// Returns (depth_norm 0..1, meniscus_bevel 0..1, horizontal_normal).
fn bottom_lens(pt: vec2f, size: vec2f, nx: f32, t: f32, entering: f32, live: f32) -> vec3f {
    let rest_band = mix(u.band * 0.82, u.band * 0.96, live);
    let rest_y = size.y - rest_band;

    // Smooth symmetric convex arch: gently crowned in the center like a sculpted curved glass
    // meniscus.
    let arch_amp = mix(10.0, 38.0, entering);
    let arch = -arch_amp * (1.0 - nx * nx);

    // Subtle organic liquid swell ONLY during the sweeping entrance wave and a faint breath
    // while streaming.
    let wave_amp = entering * 9.0 + live * 1.2;
    let wave = sin(nx * 2.1 + t * 2.2) * wave_amp;

    // Frontier starts just above the top edge and glides down through the title, hero image,
    // and skeleton into the resting bottom glass lens.
    let front_y = mix(rest_y, -70.0, entering) + arch + wave;
    let lens_thickness = mix(rest_band, max(rest_band * 2.1, 290.0), entering);

    let below = pt.y - front_y;
    let d = clamp(below / max(lens_thickness, 1.0), 0.0, 1.0);

    // Smooth C1 bevel curve peaking gently along the curved optical meniscus.
    let bevel = sin(clamp(d * 1.15, 0.0, 1.0) * 3.14159265) * smoothstep(0.0, 0.14, d);
    let dome_nx = nx * smoothstep(0.0, 0.5, d);

    return vec3f(d, bevel, dome_nx);
}

@fragment
fn fs_compose(in: VertexOut) -> @location(0) vec4f {
    // Web fallback / prewarm canvas: stay transparent.
    if u.has_children < 0.5 {
        return vec4f(0.0);
    }

    let size = max(vec2f(u.width, u.height) / max(u.dpr, 1.0), vec2f(1.0));
    let pt = in.position.xy / max(u.dpr, 1.0);
    let uv = in.uv;
    let nx = (uv.x - 0.5) * 2.0;

    // Smooth linear alpha fade under the URL container above the summary content (`u.top_zone`
    // down to `fade_top = 38pt`, just past the pill's widest midline). Resting content starts at
    // `y = 94pt` (100% untouched), while scrolled content glides up underneath the floating URL
    // pill and fades cleanly to transparent before ever peeking around the pill's upper corners.
    var top_fade = 1.0;
    if u.top_zone > 38.0 {
        let fade_top = 38.0;
        top_fade = clamp((pt.y - fade_top) / max(u.top_zone - fade_top, 1.0), 0.0, 1.0);
    }

    // Under Reduce Motion: crisp sharp content with a clean opacity fade-in, no warp or blur.
    if u.still > 0.5 {
        let fade = smoothstep(0.0, 1.0, u.enter_t);
        let c = sample_masked(tex0, uv) * (fade * top_fade);
        if u.is_srgb > 0.5 {
            return premul_srgb_to_linear(c);
        }
        return c;
    }

    // Fast path at rest (`enter_t >= 1.0`) for the crisp reading area above the bottom optical
    // glass lens (~75–80% of screen pixels): one direct sharp texture sample, zero blur/lens/
    // Fresnel/bounds-mask work, and zero reads outside the band-scissored blur pyramid.
    if u.enter_t >= 0.999 && pt.y < size.y - u.band - 14.0 {
        let c = textureSampleLevel(tex0, smp, uv, 0.0) * top_fade;
        if u.is_srgb > 0.5 {
            return premul_srgb_to_linear(c);
        }
        return c;
    }

    // Cinematic smooth ease-out curve: controlled launch so the title, hero image, and skeleton
    // visibly glide upward through the curved refracting glass wave, then settle silkily.
    let p = clamp(u.enter_t, 0.0, 1.0);
    let ease = smoothstep(0.0, 1.0, safe_pow(p, 0.72));
    let entering = 1.0 - ease;

    // Progressive row-staggered rise from out of the bottom of the sheet.
    let local_p = clamp((p * 1.32 - uv.y * 0.32) / 1.00, 0.0, 1.0);
    let local_ease = smoothstep(0.0, 1.0, safe_pow(local_p, 0.78));
    let local_rem = 1.0 - local_ease;
    let rise_pt = local_rem * (116.0 + 96.0 * uv.y);
    let emerge_alpha = smoothstep(0.0, 0.22, local_p);

    // Bottom curved optical glass lens + sweeping entrance wave.
    let lens = bottom_lens(pt, size, nx, u.time, entering, u.live);
    let d = lens.x;
    let bevel = lens.y;
    let dome_nx = lens.z;

    // Real convex cylindrical glass refraction:
    //   - Vertically: smooth monotonic optical compression/bend along the curved crystal bottom
    //     lip + subtle convex dome lift across the center. Never stretches letters tall!
    //   - Horizontally: quadratic-onset (`d^2.3`) symmetric radial magnification so legible text
    //     near the top of the lip stays 100% upright (zero fake italic shear!), then bows cleanly
    //     outward as progressive Gaussian blur blooms into creamy defocus.
    let d_curve = safe_pow(d, 1.75);
    let d_radial = safe_pow(d, 2.35);

    let curve_dy = d_curve * mix(26.0, 46.0, entering)
        + (1.0 - nx * nx) * bevel * mix(5.0, 16.0, entering);

    let barrel_dx = -nx * (d_radial * mix(7.5, 22.0, entering));

    // Combine upward emergence shift + optical glass refraction.
    let sample_pt = vec2f(
        pt.x + barrel_dx,
        pt.y - rise_pt + curve_dy,
    );
    let sample_uv = sample_pt / size;

    // Continuous progressive Gaussian blur:
    // Ramps seamlessly from 0pt (razor sharp) -> 3.5pt -> 11pt -> 26pt silky bokeh defocus.
    let lens_blur = safe_pow(smoothstep(0.0, 0.94, d), 1.05) * 3.0;
    let emerge_blur = safe_pow(local_rem, 1.15) * 2.85;
    let blur_level = clamp(max(lens_blur, emerge_blur), 0.0, 3.0);

    // Whisper-subtle neutral crown-glass micro-dispersion along the curved optical bevel:
    // Tight enough (0.55pt at rest, 0.95pt on the entrance sweep) that pale neutral skeleton bars
    // stay pure neutral while high-contrast text and images catch crisp optical glass prism edges.
    let disp_pt = bevel * mix(0.55, 0.95, entering);
    let disp_dir = normalize(vec2f(nx * 0.4, 1.0));
    let disp_uv = (disp_dir * disp_pt) / size;

    var col: vec4f;
    if disp_pt > 0.12 {
        let s_r = sample_progressive(sample_uv + disp_uv, blur_level);
        let s_g = sample_progressive(sample_uv, blur_level);
        let s_b = sample_progressive(sample_uv - disp_uv, blur_level);
        let a = clamp((s_r.a + s_g.a * 2.0 + s_b.a) * 0.25, 0.0, 1.0);
        let rgb = min(vec3f(s_r.r, s_g.g, s_b.b), vec3f(a));
        col = vec4f(rgb, a);
    } else {
        col = sample_progressive(sample_uv, blur_level);
    }

    // Apply entrance emergence alpha and smooth top fade across the URL container height.
    col *= emerge_alpha * top_fade;

    // Only feather the very end of the 44pt off-screen bottom overhang (never on-screen pixels) so
    // blurred, refracted content overflows cleanly through the bottom safe area behind the home
    // indicator all the way past the bottom edge of the screen.
    let bottom_fade = smoothstep(0.0, 12.0, size.y - pt.y);
    let edge_fade = mix(1.0, bottom_fade, smoothstep(0.18, 0.72, d));
    col *= edge_fade;

    // Content-aware physical glass Fresnel specular catch-light along the curved optical bevel.
    // Modulated by `presence` at rest so an empty bottom has ZERO floating bar or fog!
    let presence = clamp(sample_masked(tex3, uv).a * 3.4, 0.0, 1.0);
    let active_glass = max(entering * 0.92, presence * 0.78);

    // 3D curved glass normal & crisp studio specular catch-light kissing the curved meniscus.
    let n3 = normalize(vec3f(-dome_nx * 0.38, -bevel * 0.90, 1.0));
    let light_dir = normalize(vec3f(0.10, -0.78, 0.62));
    let ndotl = max(dot(n3, light_dir), 0.0);
    let spec = safe_pow(ndotl, 9.0) * bevel * (1.0 - smoothstep(0.42, 0.88, d));
    let sweep_glint = safe_pow(max(0.0, 0.5 + 0.5 * cos(nx * 2.0 - u.time * 2.2)), 3.0);
    let spec_a = spec * (0.16 + 0.16 * sweep_glint * max(entering, u.live)) * active_glass;

    // Subtle optical glass sheen over refracted content (never opaque milky fog).
    let body_sheen = smoothstep(0.24, 1.0, d) * (0.065 * entering + 0.04 * presence) * bottom_fade;
    let grain = (hash(in.position.xy) - 0.5) * 0.006;
    let glass_a = clamp(spec_a + body_sheen, 0.0, 0.24);
    let glass_rgb = vec3f(clamp(0.99 + grain, 0.0, 1.0)) * glass_a;

    // Porter-Duff source-over: glass specular over refracted content.
    var out_rgb = glass_rgb + col.rgb * (1.0 - glass_a);
    var out_a = glass_a + col.a * (1.0 - glass_a);
    out_rgb = min(out_rgb, vec3f(out_a));

    if u.is_srgb > 0.5 {
        return premul_srgb_to_linear(vec4f(out_rgb, out_a));
    }

    return vec4f(out_rgb, out_a);
}
