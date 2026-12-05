//! Exact Browser's GPU module: a wgpu multi-pass progressive-blur and optical-refraction
//! glass surface for the on-device AI summary sheet (LLP 0003#glass).

use exact_gpu::json::number;
use exact_gpu::{wgpu, ChildrenMode, Frame, FrameUniform, Registry, Surface, SurfaceError, Value};
use std::cell::RefCell;
use std::rc::Rc;

const WGSL: &str = include_str!("summary_glass.wgsl");

/// Duration of the entrance refraction + progressive-blur rise wave (ms). Finishes cleanly
/// before `askModel` (~880–930 ms after tap) so model setup never hitches the optical sweep.
const ENTRANCE_MS: f64 = 780.0;
/// Short breath before the content emerges so the page menu fades clear first (ms).
const ENTRANCE_DELAY_MS: f64 = 40.0;
/// Duration of the opacity cross-fade under Reduce Motion (ms).
const REDUCED_ENTRANCE_MS: f64 = 220.0;
/// Exponential smoothing time constant for live streaming state (ms).
const SMOOTH_TAU_MS: f64 = 160.0;

#[repr(C)]
#[derive(Clone, Copy)]
struct BlurUniforms {
    step: [f32; 2],
    _pad: [f32; 2],
}

impl BlurUniforms {
    const SIZE: usize = 16;
    fn bytes(self) -> [u8; Self::SIZE] {
        let mut out = [0u8; Self::SIZE];
        let vals = [self.step[0], self.step[1], self._pad[0], self._pad[1]];
        for (i, v) in vals.iter().enumerate() {
            out[i * 4..(i + 1) * 4].copy_from_slice(&v.to_le_bytes());
        }
        out
    }
}

#[repr(C)]
#[derive(Clone, Copy)]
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

impl ComposeUniforms {
    const SIZE: usize = 48;
    fn bytes(self) -> [u8; Self::SIZE] {
        let vals = [
            self.time,
            self.enter_t,
            self.live,
            self.still,
            self.width,
            self.height,
            self.dpr,
            self.band,
            self.top_zone,
            self.has_children,
            self.is_srgb,
            self._pad,
        ];
        let mut out = [0u8; Self::SIZE];
        for (i, v) in vals.iter().enumerate() {
            out[i * 4..(i + 1) * 4].copy_from_slice(&v.to_le_bytes());
        }
        out
    }
}

/// Pipelines and layouts shared across instances on the same `(wgpu::Device, TextureFormat)`.
/// Cleared automatically on `device_lost` or when a different device arrives (matches Exact's
/// `@exact/shader` caching pattern).
struct SharedPipelines {
    device: wgpu::Device,
    format: wgpu::TextureFormat,
    blur_pipeline: wgpu::RenderPipeline,
    compose_pipeline: wgpu::RenderPipeline,
    blur_layout: wgpu::BindGroupLayout,
    compose_layout: wgpu::BindGroupLayout,
    sampler: wgpu::Sampler,
    blank: wgpu::TextureView,
}

thread_local! {
    static SHARED: RefCell<Option<Rc<SharedPipelines>>> = const { RefCell::new(None) };
}

fn shared_pipelines(
    device: &wgpu::Device,
    queue: &wgpu::Queue,
    format: wgpu::TextureFormat,
) -> (Rc<SharedPipelines>, bool) {
    SHARED.with_borrow_mut(|slot| {
        if let Some(existing) = slot.as_ref() {
            if existing.device == *device && existing.format == format {
                return (existing.clone(), false);
            }
        }
        let built = Rc::new(build_shared(device, queue, format));
        *slot = Some(built.clone());
        (built, true)
    })
}

fn clear_shared_pipelines() {
    SHARED.with_borrow_mut(|slot| {
        *slot = None;
    });
}

/// One level of the separable Gaussian blur pyramid: `tmp` (after horizontal pass) and `out`
/// (after vertical pass).
struct BlurLevel {
    width: u32,
    height: u32,
    div: u32,
    h_uniform: wgpu::Buffer,
    tmp_view: wgpu::TextureView,
    out_view: wgpu::TextureView,
    h_group: wgpu::BindGroup,
    v_group: wgpu::BindGroup,
}

struct Pyramid {
    src_width: u32,
    src_height: u32,
    base_div: u32,
    dpr_bits: u32,
    levels: [BlurLevel; 3],
}

struct Gpu {
    shared: Rc<SharedPipelines>,
    compose_uniforms: FrameUniform,
    pyramid: Option<Pyramid>,
    compose_groups: Vec<wgpu::BindGroup>,
}

/// Summary sheet optical refraction & progressive blur surface.
/// Inputs (positional, matching `REGISTRY` arity 5):
///   0: `run`      - `< 0` prewarms the GPU device & pipelines invisibly (Overlay mode);
///                   `>= 0` renders the captured children and restarts entrance when changed.
///   1: `live`     - 1 while the model is streaming, 0 otherwise
///   2: `band`     - bottom optical glass height in points
///   3: `still`    - 1 when Reduce Motion is requested
///   4: `top_zone` - height in points of the top URL container linear fade zone (0 disables)
pub struct SummaryGlass {
    run: f64,
    has_run: bool,
    prewarm: bool,
    live_target: f32,
    live_smooth: f32,
    top_zone: f32,
    band: f32,
    still_input: bool,
    reduced_motion: bool,
    /// True once pipelines have been compiled on a prior frame so `start_ms` never starts before
    /// pipeline compilation finishes.
    primed: bool,
    start_ms: Option<f64>,
    last_ms: Option<f64>,
    children: Option<wgpu::TextureView>,
    rebind: bool,
    pyramid_generation: u32,
    pyramid_dirty: bool,
    /// True when the cached blur pyramid covers the full frame (needed during the 780 ms
    /// entrance wave). At rest, blur passes scissor to the bottom optical band only.
    pyramid_full: bool,
    gpu: Option<Gpu>,
}

impl Default for SummaryGlass {
    fn default() -> Self {
        Self {
            run: -1.0,
            has_run: false,
            prewarm: false,
            live_target: 0.0,
            live_smooth: 0.0,
            top_zone: 0.0,
            band: 120.0,
            still_input: false,
            reduced_motion: false,
            primed: false,
            start_ms: None,
            last_ms: None,
            children: None,
            rebind: true,
            pyramid_generation: 0,
            pyramid_dirty: true,
            pyramid_full: false,
            gpu: None,
        }
    }
}

impl SummaryGlass {
    fn is_still(&self) -> bool {
        self.still_input || self.reduced_motion
    }
}

impl Surface for SummaryGlass {
    fn bind(&mut self, inputs: &[Value], _at_ms: Option<f64>) -> Result<(), SurfaceError> {
        let [run, live, band, still, top_zone] = inputs else {
            return Err(SurfaceError(format!(
                "summaryGlass: expected 5 inputs, got {}",
                inputs.len()
            )));
        };
        let next_run = number(run, "run")?;
        let next_prewarm = next_run < 0.0;
        let next_live = if number(live, "live")? > 0.5 {
            1.0
        } else {
            0.0
        };
        let next_band = (number(band, "band")? as f32).max(24.0);
        let next_still = number(still, "still")? > 0.5;
        let next_top = (number(top_zone, "top_zone")? as f32).max(0.0);

        self.prewarm = next_prewarm;
        if !next_prewarm && (!self.has_run || (next_run - self.run).abs() > 0.5) {
            self.run = next_run;
            self.has_run = true;
            self.start_ms = None;
        }
        self.live_target = next_live;
        self.band = next_band;
        self.still_input = next_still;
        self.top_zone = next_top;
        Ok(())
    }

    fn reduced_motion(&mut self, reduce: bool) {
        self.reduced_motion = reduce;
    }

    fn opaque(&self) -> bool {
        false
    }

    fn children_mode(&self) -> ChildrenMode {
        // Prewarm uses Composite too (with a tiny 2x2 child box) so `Shadow.shared` and
        // `CARenderer` initialize while the page menu is resting rather than on frame 0 of Summarize.
        ChildrenMode::Composite { previous: false }
    }

    fn children(
        &mut self,
        current: Option<&wgpu::TextureView>,
        _previous: Option<&wgpu::TextureView>,
    ) {
        self.children = current.cloned();
        self.rebind = true;
        self.pyramid_dirty = true;
    }

    fn device_lost(&mut self) -> bool {
        clear_shared_pipelines();
        self.gpu = None;
        self.children = None;
        self.primed = false;
        false
    }

    fn render(
        &mut self,
        frame: &Frame,
        device: &wgpu::Device,
        queue: &wgpu::Queue,
        encoder: &mut wgpu::CommandEncoder,
        target: &wgpu::TextureView,
        format: wgpu::TextureFormat,
    ) -> bool {
        let mut just_compiled = false;
        if self
            .gpu
            .as_ref()
            .is_none_or(|g| g.shared.device != *device || g.shared.format != format)
        {
            let (shared, compiled) = shared_pipelines(device, queue, format);
            just_compiled = compiled;
            let compose_uniforms =
                FrameUniform::new(device, ComposeUniforms::SIZE, "summary-glass-u");
            self.gpu = Some(Gpu {
                shared,
                compose_uniforms,
                pyramid: None,
                compose_groups: Vec::new(),
            });
            self.rebind = true;
            self.pyramid_dirty = true;
        }

        // Prewarm mode: pipelines are now compiled and cached on this device; clear transparent
        // and rest immediately (0 GPU cost after warming).
        if self.prewarm {
            encoder.begin_render_pass(&wgpu::RenderPassDescriptor {
                label: Some("summary-glass-prewarm"),
                color_attachments: &[Some(wgpu::RenderPassColorAttachment {
                    view: target,
                    resolve_target: None,
                    depth_slice: None,
                    ops: wgpu::Operations {
                        load: wgpu::LoadOp::Clear(wgpu::Color::TRANSPARENT),
                        store: wgpu::StoreOp::Store,
                    },
                })],
                ..Default::default()
            });
            return false;
        }

        let (w, h) = frame.pixels();
        let w = w.max(1);
        let h = h.max(1);
        let has_children = self.children.is_some();

        // Advance smooth parameters on frame clock (frame-rate independent exponential decay).
        let now = frame.now_ms;
        let dt = self
            .last_ms
            .map(|prev| (now - prev).max(0.0))
            .unwrap_or(0.0);
        self.last_ms = Some(now);

        // If we just compiled pipelines synchronously on this frame, draw frame 0 at `enter_t = 0`
        // and anchor `start_ms` on the next display-link frame so shader compile time never eats
        // the entrance sweep! (Under seekable tests, start immediately at `now`.)
        if has_children
            && self.start_ms.is_none()
            && (!just_compiled || frame.seekable || self.primed)
        {
            self.start_ms = Some(now);
        }
        self.primed = true;

        let still = self.is_still();
        let entrance_dur = if still {
            REDUCED_ENTRANCE_MS
        } else {
            ENTRANCE_MS
        };
        let delay = if still || frame.seekable {
            0.0
        } else {
            ENTRANCE_DELAY_MS
        };
        let raw_elapsed = self.start_ms.map(|s| (now - s).max(0.0)).unwrap_or(0.0);
        let elapsed_ms = (raw_elapsed - delay).max(0.0);
        let enter_t = (elapsed_ms / entrance_dur).clamp(0.0, 1.0) as f32;

        let alpha_step = if still || dt <= 0.0 {
            1.0
        } else {
            (1.0 - (-dt / SMOOTH_TAU_MS).exp()) as f32
        };
        self.live_smooth += (self.live_target - self.live_smooth) * alpha_step;
        if (self.live_target - self.live_smooth).abs() < 0.002 {
            self.live_smooth = self.live_target;
        }

        let gpu = self.gpu.as_mut().unwrap();
        let shared = &gpu.shared;
        let dpr = frame.scale.max(1.0);
        // Scale the blur pyramid's base divisor to match display density (2x -> 1/2, 3x -> 1/3,
        // 4x -> 1/4) and normalize tap spreads by `dpr / base_div` so fractional Android scales
        // (such as 2.625x or 3.5x) produce identical point-space bokeh to 2x/3x Retina displays.
        let base_div = dpr.round().clamp(2.0, 4.0) as u32;
        let dpr_bits = dpr.to_bits();

        // Rebuild pyramid render targets ONLY when dimensions or DPR change. When only the
        // captured `children` texture view updates (`self.rebind`), reuse all 6 pyramid textures,
        // uniform buffers, and downstream blur bind groups, rebinding only level 0's input and
        // the compose bind groups (eliminating 6 texture allocations per scroll/stream frame).
        let need_new_pyramid = gpu.pyramid.as_ref().is_none_or(|p| {
            p.src_width != w
                || p.src_height != h
                || p.base_div != base_div
                || p.dpr_bits != dpr_bits
        });

        if need_new_pyramid {
            let src_view = self.children.as_ref().unwrap_or(&shared.blank);
            let pyramid = build_pyramid(
                device,
                queue,
                &shared.blur_layout,
                &shared.sampler,
                src_view,
                w,
                h,
                base_div,
                dpr,
            );
            gpu.compose_groups = build_compose_groups(
                device,
                &shared.compose_layout,
                &gpu.compose_uniforms,
                src_view,
                &pyramid.levels[0].out_view,
                &pyramid.levels[1].out_view,
                &pyramid.levels[2].out_view,
                &shared.sampler,
            );
            gpu.pyramid = Some(pyramid);
            self.rebind = false;
            self.pyramid_dirty = true;
            self.pyramid_full = false;
        } else if self.rebind {
            let src_view = self.children.as_ref().unwrap_or(&shared.blank);
            if let Some(pyramid) = gpu.pyramid.as_mut() {
                pyramid.levels[0].h_group = make_blur_group(
                    device,
                    &shared.blur_layout,
                    &pyramid.levels[0].h_uniform,
                    src_view,
                    &shared.sampler,
                );
                gpu.compose_groups = build_compose_groups(
                    device,
                    &shared.compose_layout,
                    &gpu.compose_uniforms,
                    src_view,
                    &pyramid.levels[0].out_view,
                    &pyramid.levels[1].out_view,
                    &pyramid.levels[2].out_view,
                    &shared.sampler,
                );
            }
            self.rebind = false;
            self.pyramid_dirty = true;
        }

        if frame.children_generation != self.pyramid_generation {
            self.pyramid_generation = frame.children_generation;
            self.pyramid_dirty = true;
        }

        // Only re-run the separable Gaussian pyramid passes when the captured children changed
        // (or when entering a fresh sweep after resting on a band-scissored pyramid). Under
        // Reduce Motion `fs_compose` samples only `tex0`, so all 6 blur passes are skipped.
        let need_full_pyramid = enter_t < 1.0;
        let need_blur = has_children
            && !still
            && (self.pyramid_dirty || (need_full_pyramid && !self.pyramid_full));
        if need_blur {
            if let Some(pyramid) = &gpu.pyramid {
                // Margin above the resting bottom lens (`band`) covering the 10 pt arch, 1.2 pt
                // swell, and 3-level 9-tap separable Gaussian kernel radius.
                let band_px = ((self.band + 64.0) * dpr).ceil() as u32;
                let band_top = h.saturating_sub(band_px);
                for level in &pyramid.levels {
                    let scissor = if need_full_pyramid {
                        None
                    } else {
                        let top = (band_top / level.div).saturating_sub(6);
                        (top > 0 && top < level.height).then_some((
                            0,
                            top,
                            level.width,
                            level.height - top,
                        ))
                    };
                    run_blur_pass(
                        encoder,
                        &shared.blur_pipeline,
                        &level.h_group,
                        &level.tmp_view,
                        scissor,
                    );
                    run_blur_pass(
                        encoder,
                        &shared.blur_pipeline,
                        &level.v_group,
                        &level.out_view,
                        scissor,
                    );
                }
            }
            self.pyramid_dirty = false;
            self.pyramid_full = need_full_pyramid;
        }

        let uniforms = ComposeUniforms {
            time: (elapsed_ms * 0.001) as f32,
            enter_t,
            live: self.live_smooth,
            still: if still { 1.0 } else { 0.0 },
            width: w as f32,
            height: h as f32,
            dpr: frame.scale.max(1.0),
            band: self.band,
            top_zone: self.top_zone,
            has_children: if has_children { 1.0 } else { 0.0 },
            is_srgb: if format.is_srgb() { 1.0 } else { 0.0 },
            _pad: 0.0,
        };
        let slot = gpu.compose_uniforms.write(queue, &uniforms.bytes());

        {
            let mut pass = encoder.begin_render_pass(&wgpu::RenderPassDescriptor {
                label: Some("summary-glass-compose"),
                color_attachments: &[Some(wgpu::RenderPassColorAttachment {
                    view: target,
                    resolve_target: None,
                    depth_slice: None,
                    ops: wgpu::Operations {
                        // Fullscreen triangle overwrites every pixel with no blending.
                        load: wgpu::LoadOp::DontCare(unsafe { wgpu::LoadOpDontCare::enabled() }),
                        store: wgpu::StoreOp::Store,
                    },
                })],
                depth_stencil_attachment: None,
                timestamp_writes: None,
                occlusion_query_set: None,
                multiview_mask: None,
            });
            pass.set_pipeline(&shared.compose_pipeline);
            pass.set_bind_group(0, &gpu.compose_groups[slot], &[]);
            pass.draw(0..3, 0..1);
        }

        // Only request continuous display-link frames during the 780 ms entrance sweep and brief
        // `live` easing; streaming updates and scrolls redraw on demand via `children_generation`
        // so the GPU never spins idle frames while Apple Intelligence generates tokens.
        let animating_entrance = has_children && (self.start_ms.is_none() || enter_t < 1.0);
        let easing_live = (self.live_target - self.live_smooth).abs() > 0.002;
        animating_entrance || easing_live
    }
}

fn run_blur_pass(
    encoder: &mut wgpu::CommandEncoder,
    pipeline: &wgpu::RenderPipeline,
    group: &wgpu::BindGroup,
    target: &wgpu::TextureView,
    scissor: Option<(u32, u32, u32, u32)>,
) {
    let load = if scissor.is_some() {
        wgpu::LoadOp::Clear(wgpu::Color::TRANSPARENT)
    } else {
        // Fullscreen triangle overwrites every pixel in the render target.
        wgpu::LoadOp::DontCare(unsafe { wgpu::LoadOpDontCare::enabled() })
    };
    let mut pass = encoder.begin_render_pass(&wgpu::RenderPassDescriptor {
        label: Some("summary-glass-blur"),
        color_attachments: &[Some(wgpu::RenderPassColorAttachment {
            view: target,
            resolve_target: None,
            depth_slice: None,
            ops: wgpu::Operations {
                load,
                store: wgpu::StoreOp::Store,
            },
        })],
        depth_stencil_attachment: None,
        timestamp_writes: None,
        occlusion_query_set: None,
        multiview_mask: None,
    });
    if let Some((x, y, w, h)) = scissor {
        pass.set_scissor_rect(x, y, w, h);
    }
    pass.set_pipeline(pipeline);
    pass.set_bind_group(0, group, &[]);
    pass.draw(0..3, 0..1);
}

fn make_rt(device: &wgpu::Device, label: &str, width: u32, height: u32) -> wgpu::TextureView {
    let tex = device.create_texture(&wgpu::TextureDescriptor {
        label: Some(label),
        size: wgpu::Extent3d {
            width: width.max(1),
            height: height.max(1),
            depth_or_array_layers: 1,
        },
        mip_level_count: 1,
        sample_count: 1,
        dimension: wgpu::TextureDimension::D2,
        format: wgpu::TextureFormat::Rgba8Unorm,
        usage: wgpu::TextureUsages::RENDER_ATTACHMENT | wgpu::TextureUsages::TEXTURE_BINDING,
        view_formats: &[],
    });
    tex.create_view(&Default::default())
}

fn make_blur_uniform(device: &wgpu::Device, queue: &wgpu::Queue, step: [f32; 2]) -> wgpu::Buffer {
    let buf = device.create_buffer(&wgpu::BufferDescriptor {
        label: Some("summary-glass-blur-u"),
        size: BlurUniforms::SIZE as u64,
        usage: wgpu::BufferUsages::UNIFORM | wgpu::BufferUsages::COPY_DST,
        mapped_at_creation: false,
    });
    let bytes = BlurUniforms {
        step,
        _pad: [0.0, 0.0],
    }
    .bytes();
    queue.write_buffer(&buf, 0, &bytes);
    buf
}

fn make_blur_group(
    device: &wgpu::Device,
    layout: &wgpu::BindGroupLayout,
    uniform: &wgpu::Buffer,
    src: &wgpu::TextureView,
    sampler: &wgpu::Sampler,
) -> wgpu::BindGroup {
    device.create_bind_group(&wgpu::BindGroupDescriptor {
        label: Some("summary-glass-blur-bg"),
        layout,
        entries: &[
            wgpu::BindGroupEntry {
                binding: 0,
                resource: uniform.as_entire_binding(),
            },
            wgpu::BindGroupEntry {
                binding: 1,
                resource: wgpu::BindingResource::TextureView(src),
            },
            wgpu::BindGroupEntry {
                binding: 2,
                resource: wgpu::BindingResource::Sampler(sampler),
            },
        ],
    })
}

#[allow(clippy::too_many_arguments)]
fn build_pyramid(
    device: &wgpu::Device,
    queue: &wgpu::Queue,
    layout: &wgpu::BindGroupLayout,
    sampler: &wgpu::Sampler,
    src0: &wgpu::TextureView,
    w: u32,
    h: u32,
    base_div: u32,
    dpr: f32,
) -> Pyramid {
    let d0 = base_div.max(2);
    let d1 = d0 * 2;
    let d2 = d0 * 4;
    let density_scale = (dpr / d0 as f32).clamp(0.75, 1.35);
    let dims = [
        (
            (w / d0).max(1),
            (h / d0).max(1),
            d0,
            1.15f32 * density_scale,
        ),
        (
            (w / d1).max(1),
            (h / d1).max(1),
            d1,
            1.35f32 * density_scale,
        ),
        (
            (w / d2).max(1),
            (h / d2).max(1),
            d2,
            1.55f32 * density_scale,
        ),
    ];

    let mut prev_w = w;
    let mut levels: Vec<BlurLevel> = Vec::with_capacity(3);

    for (idx, (lw, lh, div, spread)) in dims.into_iter().enumerate() {
        let tmp_view = make_rt(device, "summary-glass-blur-tmp", lw, lh);
        let out_view = make_rt(device, "summary-glass-blur-out", lw, lh);
        let h_uniform = make_blur_uniform(device, queue, [spread / prev_w as f32, 0.0]);
        let v_uniform = make_blur_uniform(device, queue, [0.0, spread / lh as f32]);
        let input_view = if idx == 0 {
            src0
        } else {
            &levels[idx - 1].out_view
        };
        let h_group = make_blur_group(device, layout, &h_uniform, input_view, sampler);
        let v_group = make_blur_group(device, layout, &v_uniform, &tmp_view, sampler);
        levels.push(BlurLevel {
            width: lw,
            height: lh,
            div,
            h_uniform,
            tmp_view,
            out_view,
            h_group,
            v_group,
        });
        prev_w = lw;
    }

    let [l0, l1, l2]: [BlurLevel; 3] = levels.try_into().ok().expect("3 blur levels");
    Pyramid {
        src_width: w,
        src_height: h,
        base_div: d0,
        dpr_bits: dpr.to_bits(),
        levels: [l0, l1, l2],
    }
}

#[allow(clippy::too_many_arguments)]
fn build_compose_groups(
    device: &wgpu::Device,
    layout: &wgpu::BindGroupLayout,
    uniforms: &FrameUniform,
    t0: &wgpu::TextureView,
    t1: &wgpu::TextureView,
    t2: &wgpu::TextureView,
    t3: &wgpu::TextureView,
    sampler: &wgpu::Sampler,
) -> Vec<wgpu::BindGroup> {
    (0..uniforms.slots())
        .map(|slot| {
            device.create_bind_group(&wgpu::BindGroupDescriptor {
                label: Some("summary-glass-compose-bg"),
                layout,
                entries: &[
                    wgpu::BindGroupEntry {
                        binding: 0,
                        resource: uniforms.buffer(slot).as_entire_binding(),
                    },
                    wgpu::BindGroupEntry {
                        binding: 1,
                        resource: wgpu::BindingResource::TextureView(t0),
                    },
                    wgpu::BindGroupEntry {
                        binding: 2,
                        resource: wgpu::BindingResource::TextureView(t1),
                    },
                    wgpu::BindGroupEntry {
                        binding: 3,
                        resource: wgpu::BindingResource::TextureView(t2),
                    },
                    wgpu::BindGroupEntry {
                        binding: 4,
                        resource: wgpu::BindingResource::TextureView(t3),
                    },
                    wgpu::BindGroupEntry {
                        binding: 5,
                        resource: wgpu::BindingResource::Sampler(sampler),
                    },
                ],
            })
        })
        .collect()
}

fn tex_entry(binding: u32) -> wgpu::BindGroupLayoutEntry {
    wgpu::BindGroupLayoutEntry {
        binding,
        visibility: wgpu::ShaderStages::FRAGMENT,
        ty: wgpu::BindingType::Texture {
            sample_type: wgpu::TextureSampleType::Float { filterable: true },
            view_dimension: wgpu::TextureViewDimension::D2,
            multisampled: false,
        },
        count: None,
    }
}

fn smp_entry(binding: u32) -> wgpu::BindGroupLayoutEntry {
    wgpu::BindGroupLayoutEntry {
        binding,
        visibility: wgpu::ShaderStages::FRAGMENT,
        ty: wgpu::BindingType::Sampler(wgpu::SamplerBindingType::Filtering),
        count: None,
    }
}

fn uniform_entry(binding: u32) -> wgpu::BindGroupLayoutEntry {
    wgpu::BindGroupLayoutEntry {
        binding,
        visibility: wgpu::ShaderStages::FRAGMENT,
        ty: wgpu::BindingType::Buffer {
            ty: wgpu::BufferBindingType::Uniform,
            has_dynamic_offset: false,
            min_binding_size: None,
        },
        count: None,
    }
}

fn build_shared(
    device: &wgpu::Device,
    queue: &wgpu::Queue,
    format: wgpu::TextureFormat,
) -> SharedPipelines {
    let shader = device.create_shader_module(wgpu::ShaderModuleDescriptor {
        label: Some("summary-glass"),
        source: wgpu::ShaderSource::Wgsl(WGSL.into()),
    });

    let sampler = device.create_sampler(&wgpu::SamplerDescriptor {
        label: Some("summary-glass-smp"),
        address_mode_u: wgpu::AddressMode::ClampToEdge,
        address_mode_v: wgpu::AddressMode::ClampToEdge,
        mag_filter: wgpu::FilterMode::Linear,
        min_filter: wgpu::FilterMode::Linear,
        ..Default::default()
    });

    let blank_tex = device.create_texture(&wgpu::TextureDescriptor {
        label: Some("summary-glass-blank"),
        size: wgpu::Extent3d {
            width: 1,
            height: 1,
            depth_or_array_layers: 1,
        },
        mip_level_count: 1,
        sample_count: 1,
        dimension: wgpu::TextureDimension::D2,
        format: wgpu::TextureFormat::Rgba8Unorm,
        usage: wgpu::TextureUsages::TEXTURE_BINDING | wgpu::TextureUsages::COPY_DST,
        view_formats: &[],
    });
    queue.write_texture(
        wgpu::TexelCopyTextureInfo {
            texture: &blank_tex,
            mip_level: 0,
            origin: wgpu::Origin3d::ZERO,
            aspect: wgpu::TextureAspect::All,
        },
        &[0, 0, 0, 0],
        wgpu::TexelCopyBufferLayout {
            offset: 0,
            bytes_per_row: Some(4),
            rows_per_image: None,
        },
        wgpu::Extent3d {
            width: 1,
            height: 1,
            depth_or_array_layers: 1,
        },
    );
    let blank = blank_tex.create_view(&Default::default());

    let blur_layout = device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
        label: Some("summary-glass-blur-layout"),
        entries: &[uniform_entry(0), tex_entry(1), smp_entry(2)],
    });
    let blur_pl = device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
        label: Some("summary-glass-blur-pl"),
        bind_group_layouts: &[Some(&blur_layout)],
        immediate_size: 0,
    });
    let blur_pipeline = device.create_render_pipeline(&wgpu::RenderPipelineDescriptor {
        label: Some("summary-glass-blur"),
        layout: Some(&blur_pl),
        vertex: wgpu::VertexState {
            module: &shader,
            entry_point: Some("vs"),
            buffers: &[],
            compilation_options: Default::default(),
        },
        fragment: Some(wgpu::FragmentState {
            module: &shader,
            entry_point: Some("fs_blur"),
            targets: &[Some(wgpu::TextureFormat::Rgba8Unorm.into())],
            compilation_options: Default::default(),
        }),
        primitive: Default::default(),
        depth_stencil: None,
        multisample: Default::default(),
        multiview_mask: None,
        cache: None,
    });

    let compose_layout = device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
        label: Some("summary-glass-compose-layout"),
        entries: &[
            uniform_entry(0),
            tex_entry(1),
            tex_entry(2),
            tex_entry(3),
            tex_entry(4),
            smp_entry(5),
        ],
    });
    let compose_pl = device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
        label: Some("summary-glass-compose-pl"),
        bind_group_layouts: &[Some(&compose_layout)],
        immediate_size: 0,
    });
    let compose_pipeline = device.create_render_pipeline(&wgpu::RenderPipelineDescriptor {
        label: Some("summary-glass-compose"),
        layout: Some(&compose_pl),
        vertex: wgpu::VertexState {
            module: &shader,
            entry_point: Some("vs"),
            buffers: &[],
            compilation_options: Default::default(),
        },
        fragment: Some(wgpu::FragmentState {
            module: &shader,
            entry_point: Some("fs_compose"),
            targets: &[Some(format.into())],
            compilation_options: Default::default(),
        }),
        primitive: Default::default(),
        depth_stencil: None,
        multisample: Default::default(),
        multiview_mask: None,
        cache: None,
    });

    SharedPipelines {
        device: device.clone(),
        format,
        blur_pipeline,
        compose_pipeline,
        blur_layout,
        compose_layout,
        sampler,
        blank,
    }
}

fn summary_glass() -> Box<dyn Surface> {
    Box::new(SummaryGlass::default())
}

pub static REGISTRY: Registry = Registry {
    surfaces: &[("summaryGlass", 5, summary_glass)],
    shaders: &[],
};

exact_gpu::module!(REGISTRY);

#[cfg(test)]
mod tests {
    use super::*;
    use exact_gpu::fixture;

    #[test]
    fn renders_progressive_blur_and_refraction_over_children() {
        let Some(gpu) = fixture::device_or_skip(fixture::device()) else {
            return;
        };

        // Prewarm shares pipelines cleanly and rests immediately.
        let mut warm = SummaryGlass::default();
        let warm_args = exact_gpu::json::parse_values("[-1, 0, 100, 1, 0]").unwrap();
        warm.bind(&warm_args, None).unwrap();
        assert_eq!(
            warm.children_mode(),
            ChildrenMode::Composite { previous: false }
        );
        let warm_frame = Frame {
            width: 4.0,
            height: 4.0,
            scale: 1.0,
            now_ms: 0.0,
            seekable: true,
            period_ms: 16.6,
            children_generation: 0,
            shader_generation: 0,
            headroom: 1.0,
        };
        let (_, warm_wants) = fixture::render(&gpu, &mut warm, &warm_frame).unwrap();
        assert!(
            !warm_wants,
            "prewarm surface rests after compiling pipelines"
        );

        let mut surface = SummaryGlass::default();
        let args = exact_gpu::json::parse_values("[1, 1, 100, 0, 92]").unwrap();
        surface.bind(&args, None).unwrap();
        assert_eq!(
            surface.children_mode(),
            ChildrenMode::Composite { previous: false }
        );

        let (w, h) = (128u32, 256u32);
        let tex = gpu.device.create_texture(&wgpu::TextureDescriptor {
            label: Some("test-children"),
            size: wgpu::Extent3d {
                width: w,
                height: h,
                depth_or_array_layers: 1,
            },
            mip_level_count: 1,
            sample_count: 1,
            dimension: wgpu::TextureDimension::D2,
            format: wgpu::TextureFormat::Rgba8Unorm,
            usage: wgpu::TextureUsages::TEXTURE_BINDING | wgpu::TextureUsages::COPY_DST,
            view_formats: &[],
        });
        let mut bytes = vec![0u8; (w * h * 4) as usize];
        for y in 0..h {
            if (y % 24) < 6 {
                for x in 16..(w - 16) {
                    let i = ((y * w + x) * 4) as usize;
                    bytes[i] = 23;
                    bytes[i + 1] = 23;
                    bytes[i + 2] = 23;
                    bytes[i + 3] = 255;
                }
            }
        }
        gpu.queue.write_texture(
            wgpu::TexelCopyTextureInfo {
                texture: &tex,
                mip_level: 0,
                origin: wgpu::Origin3d::ZERO,
                aspect: wgpu::TextureAspect::All,
            },
            &bytes,
            wgpu::TexelCopyBufferLayout {
                offset: 0,
                bytes_per_row: Some(w * 4),
                rows_per_image: None,
            },
            wgpu::Extent3d {
                width: w,
                height: h,
                depth_or_array_layers: 1,
            },
        );
        let view = tex.create_view(&Default::default());
        surface.children(Some(&view), None);

        let base_frame = Frame {
            width: w as f32,
            height: h as f32,
            scale: 1.0,
            now_ms: 0.0,
            seekable: true,
            period_ms: 16.6,
            children_generation: 1,
            shader_generation: 0,
            headroom: 1.0,
        };
        let (_, wants0) = fixture::render(&gpu, &mut surface, &base_frame).unwrap();
        assert!(wants0, "entrance wants more frames");

        let mid_frame = Frame {
            now_ms: 450.0,
            ..base_frame
        };
        let (mid_px, wants_mid) = fixture::render(&gpu, &mut surface, &mid_frame).unwrap();
        assert!(wants_mid);
        let mut non_zero = 0usize;
        for y in 0..h {
            for x in 0..w {
                if mid_px.at(x, y)[3] > 10 {
                    non_zero += 1;
                }
            }
        }
        assert!(
            non_zero > 500,
            "expected refracted content pixels, got {non_zero}"
        );

        let args_done = exact_gpu::json::parse_values("[1, 0, 100, 0, 92]").unwrap();
        surface.bind(&args_done, None).unwrap();
        let end_frame = Frame {
            now_ms: 2500.0,
            ..base_frame
        };
        let (end_px, wants_end) = fixture::render(&gpu, &mut surface, &end_frame).unwrap();
        assert!(
            !wants_end,
            "settled resting summary should stop requesting frames"
        );
        assert_eq!(
            end_px.at(64, 2)[3],
            0,
            "content above URL container fades completely transparent"
        );
        let mid_top_alpha = end_px.at(64, 74)[3];
        assert!(
            mid_top_alpha > 20 && mid_top_alpha < 230,
            "content approaching URL container fades smoothly linearly, got alpha={mid_top_alpha}"
        );
        assert_eq!(
            end_px.at(64, 98)[3],
            255,
            "reading area below URL container stays crystal sharp"
        );
        // Bottom safe area (y = h - 44 = 212, where the physical screen edge sits above the 44pt
        // off-screen overhang) must still receive blurred refracted content, never cut off white.
        let mut bottom_visible = 0usize;
        for y in (h - 56)..(h - 36) {
            if end_px.at(64, y)[3] > 20 {
                bottom_visible += 1;
            }
        }
        assert!(
            bottom_visible >= 10,
            "expected refracted content overflowing through bottom safe area, got {bottom_visible} rows"
        );

        // Simulate a scroll update at rest where the host hands a new TextureView at the same
        // dimensions (`children()` sets `rebind = true`): pyramid render targets must be reused
        // in place while still rendering sharp reading text and blurred bottom glass.
        let view2 = tex.create_view(&Default::default());
        surface.children(Some(&view2), None);
        let scroll_frame = Frame {
            now_ms: 2600.0,
            children_generation: 2,
            ..base_frame
        };
        let (scroll_px, wants_scroll) = fixture::render(&gpu, &mut surface, &scroll_frame).unwrap();
        assert!(
            !wants_scroll,
            "resting scroll frame settles after one render"
        );
        assert!(
            !surface.rebind && !surface.pyramid_dirty,
            "rebind consumed and blur pyramid refreshed in place"
        );
        assert_eq!(scroll_px.at(64, 98)[3], 255);
        let mut scroll_bottom = 0usize;
        for y in (h - 56)..(h - 36) {
            if scroll_px.at(64, y)[3] > 20 {
                scroll_bottom += 1;
            }
        }
        assert!(
            scroll_bottom >= 10,
            "band-scissored pyramid keeps bottom glass overflow, got {scroll_bottom} rows"
        );
    }
}
